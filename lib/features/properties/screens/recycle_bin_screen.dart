import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

// New_UI Recycle Bin — Not Interested tab removed; leads = listing + requirement only.
// NI removed — compile against disk (2026-11-25 13:59:52).

import '../../../core/design_system/mobile/mobile_screen.dart';
import '../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/network/sync_manager.dart';
import '../../../core/security/permission_matrix_service.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/storage/local_repositories.dart';
import '../../../core/storage/model_mappers.dart';
import '../../../core/storage/repository_coordinator.dart';
import '../../../core/utils/currency.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/models/user_model.dart' as auth_model;
import '../../requirements/models/requirement_model.dart';
import '../../requirements/services/requirements_service.dart';
import '../../users/models/user_model.dart' as user_settings_model;
import '../../users/repository/users_repository.dart';
import '../models/property_model.dart';
import '../models/property_view_model.dart';
import '../repository/properties_repository.dart';
import '../services/properties_service.dart';
import '../widgets/recycle_bin/recycle_bin_tokens.dart';
import '../widgets/recycle_bin/recycle_bin_widgets.dart';

class RecycleBinScreen extends StatefulWidget {
  /// Set by a search link: 'properties' or 'requirements'.
  final String? initialTab;
  /// Set by a search link: 'rent' or 'resale'.
  final String? initialListing;
  final String? initialSearch;
  /// Changes on every search link, so opening the same record twice still applies it.
  final String? linkStamp;
  /// Optional test/preview overrides to avoid live API calls during hermetic widget tests.
  final List<PropertyModel>? overrideBinProperties;
  final List<RequirementModel>? overrideBinRequirements;
  final int? overrideAutoDeleteDays;
  final Future<void> Function(String id)? onRestoreProperty;
  final Future<void> Function(String id)? onPermanentDeleteProperty;
  final Future<void> Function(RequirementModel r)? onRestoreRequirement;
  final Future<void> Function(String id)? onPermanentDeleteRequirement;
  final Future<void> Function(String kind)? onEmptyBin;
  final bool Function(String action)? canAction;

  const RecycleBinScreen({
    super.key,
    this.initialTab,
    this.initialListing,
    this.initialSearch,
    this.linkStamp,
    this.overrideBinProperties,
    this.overrideBinRequirements,
    this.overrideAutoDeleteDays,
    this.onRestoreProperty,
    this.onPermanentDeleteProperty,
    this.onRestoreRequirement,
    this.onPermanentDeleteRequirement,
    this.onEmptyBin,
    this.canAction,
  });

  @override
  State<RecycleBinScreen> createState() => _RecycleBinScreenState();
}

class _RestoredSessionItem {
  final String id;
  final String name;
  final String kind; // prop | lead

  const _RestoredSessionItem({
    required this.id,
    required this.name,
    required this.kind,
  });
}

class _RecycleBinScreenState extends State<RecycleBinScreen>
    with SingleTickerProviderStateMixin {
  final PropertiesService _propertiesService = PropertiesService();
  final RequirementsService _requirementsService = RequirementsService();

  late final AnimationController _enterController;
  final FocusNode _searchFocusNode = FocusNode();
  bool _searchFocused = false;

  bool _isLoading = true;
  /// HTML kind: Properties (`prop`) or Leads (`lead`).
  String _kind = 'prop';
  /// Rent | Re-sale | All
  String _typeFilter = 'Rent';
  /// list | req  (leads only)
  String _leadKind = 'list';
  int _autoDeleteDays = 30;

  List<PropertyModel> _binProperties = [];
  List<RequirementModel> _binRequirements = [];
  PropertyMetadataModel? _metadata;
  final Map<String, String> _binDeletedFrom = {};
  final Map<String, DateTime> _deletedAtById = {};
  final Map<String, user_settings_model.UserModel> _usersMap = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _serverPropertySearch;
  String? _serverRequirementSearch;
  int _binSearchRequest = 0;
  Timer? _binSearchDebounce;
  StreamSubscription<Set<String>>? _binRefreshSub;

  int _perPage = 10;
  int _currentPage = 1;

  final Set<String> _selectedIds = {};
  final Set<String> _exitingRestoreIds = {};
  final Set<String> _exitingDeleteIds = {};
  final List<_RestoredSessionItem> _restoredSession = [];

  late String _binActionSignature;

  bool _can(String key) => widget.canAction != null ? widget.canAction!(key) : RoleGuard.canAction(key);

  String _currentBinActionSignature() => PermissionMatrixService.adminActionKeys
      .where((k) => k.startsWith('page.recycle_bin.'))
      .map((k) => _can(k) ? '1' : '0')
      .join();

  void _onBinActionPermissionsChanged() {
    final next = _currentBinActionSignature();
    if (next == _binActionSignature || !mounted) return;
    setState(() => _binActionSignature = next);
  }

  bool _isRentProperty(PropertyModel p) {
    final typeName = p.listingTypeName.toLowerCase();
    if (typeName.contains('re-sale') || typeName.contains('resale') || typeName.contains('sell') || typeName.contains('sale')) {
      return false;
    }
    if (typeName.contains('rent')) return true;
    final lookupName = LookupLocalRepository.getLookupNameSync(p.listingTypeId)?.toLowerCase() ?? '';
    if (lookupName.contains('re-sale') || lookupName.contains('resale') || lookupName.contains('sell') || lookupName.contains('sale')) {
      return false;
    }
    if (lookupName.contains('rent')) return true;
    return false;
  }

  bool _isRentRequirement(RequirementModel r) {
    final metaMode = (r.metaCustomFields?['service_type'] ??
            r.metaCustomFields?['serviceType'] ??
            r.metaCustomFields?['listing_mode'] ??
            r.metaCustomFields?['listing_type'] ??
            '')
        .toString()
        .toLowerCase();
    if (metaMode.contains('re-sale') || metaMode.contains('resale') || metaMode.contains('sell') || metaMode.contains('sale')) {
      return false;
    }
    if (metaMode.contains('rent')) return true;
    final typeName = (r.listingTypeName ?? '').toLowerCase();
    if (typeName.contains('re-sale') || typeName.contains('resale') || typeName.contains('sell') || typeName.contains('sale')) {
      return false;
    }
    if (typeName.contains('rent')) return true;
    final lookupName = LookupLocalRepository.getLookupNameSync(r.listingTypeId ?? '')?.toLowerCase() ?? '';
    if (lookupName.contains('re-sale') || lookupName.contains('resale') || lookupName.contains('sell') || lookupName.contains('sale')) {
      return false;
    }
    if (lookupName.contains('rent')) return true;
    final code = r.requirementCode.toUpperCase();
    if (code.startsWith('REQ-RS')) return false;
    return true;
  }

  bool _matchesTypeProperty(PropertyModel p) {
    if (_typeFilter == 'All') return true;
    final resolvedListingName = p.listingTypeName.trim().isNotEmpty
        ? p.listingTypeName
        : (LookupLocalRepository.getLookupNameSync(p.listingTypeId) ?? '');
    return PropertyFilterEngine.matchesListingTab(
      resolvedListingName,
      _typeFilter,
      metadata: _metadata,
    );
  }

  List<String> _availablePropertyTypeChips() {
    final result = <String>['Rent', 'Re-sale'];
    final seen = <String>{'rent', 're-sale', 'resale', 'all'};
    for (final lt in _metadata?.listingTypes ?? const <LookupItem>[]) {
      final raw = lt.name.trim();
      final lower = raw.toLowerCase();
      if (raw.isEmpty || seen.contains(lower)) continue;
      seen.add(lower);
      final label = raw == raw.toUpperCase() && raw.length > 1
          ? '${raw[0].toUpperCase()}${raw.substring(1).toLowerCase()}'
          : raw;
      result.add(label);
    }
    for (final p in _binProperties) {
      final raw = (p.listingTypeName.trim().isNotEmpty
              ? p.listingTypeName
              : (LookupLocalRepository.getLookupNameSync(p.listingTypeId) ?? ''))
          .trim();
      final lower = raw.toLowerCase();
      if (raw.isEmpty || seen.contains(lower)) continue;
      seen.add(lower);
      final label = raw == raw.toUpperCase() && raw.length > 1
          ? '${raw[0].toUpperCase()}${raw.substring(1).toLowerCase()}'
          : raw;
      result.add(label);
    }
    result.add('All');
    return result;
  }

  Future<void> _loadMetadata() async {
    try {
      final meta = await PropertiesRepository().getPropertyMetadata(forceRefresh: true);
      if (mounted) {
        setState(() => _metadata = meta);
      }
    } catch (_) {
      try {
        final meta = await PropertiesRepository().getPropertyMetadata();
        if (mounted) {
          setState(() => _metadata = meta);
        }
      } catch (_) {}
    }
  }

  bool _matchesTypeRequirement(RequirementModel r) {
    if (_typeFilter == 'All') return true;
    return _typeFilter == 'Rent' ? _isRentRequirement(r) : !_isRentRequirement(r);
  }

  bool _isListingLead(RequirementModel r) =>
      _binDeletedFrom[r.id] == RecycleBinSource.campaignPropertyListing;

  String _leadDisplayCode(RequirementModel r) {
    final rawId = r.id.trim();
    if (rawId.startsWith('REQ-') || rawId.startsWith('LST-')) return rawId;
    final typeName = (r.listingTypeName ?? '').trim().toLowerCase();
    if (typeName.isNotEmpty) {
      return r.requirementCode;
    }
    final lookupName =
        LookupLocalRepository.getLookupNameSync(r.listingTypeId ?? '')?.toLowerCase() ?? '';
    final prefix = lookupName.contains('rent')
        ? 'REQ-R'
        : ((lookupName.contains('sale') || lookupName.contains('sell')) ? 'REQ-RS' : 'REQ');
    final hashVal = r.id.hashCode.abs() % 1000000;
    return '$prefix-${hashVal.toString().padLeft(6, '0')}';
  }

  List<PropertyModel> get _visibleBinProperties =>
      _binProperties.where(_matchesTypeProperty).where(_propertyMatchesSearch).toList();

  List<RequirementModel> get _binListingLeads =>
      _binRequirements.where(_isListingLead).where(_matchesTypeRequirement).where(_requirementMatchesSearch).toList();

  List<RequirementModel> get _binRequirementLeads =>
      _binRequirements.where((r) => !_isListingLead(r)).where(_matchesTypeRequirement).where(_requirementMatchesSearch).toList();

  List<RequirementModel> get _visibleLeads =>
      _leadKind == 'list' ? _binListingLeads : _binRequirementLeads;

  bool _propertyMatchesSearch(PropertyModel p) {
    final q = _searchQuery;
    if (q.isEmpty || _serverPropertySearch == q) return true;
    final haystack = [
      p.propertyCode,
      p.title,
      p.ownerName,
      p.ownerMobile,
      p.areaName,
      p.cityName,
      p.address,
      p.createdByName,
      p.propertyTypeName,
      p.configurationName ?? '',
      p.listingTypeName,
      CRMCurrencyFormatter.formatShort(p.price),
      p.price.toString(),
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  bool _requirementMatchesSearch(RequirementModel r) {
    final q = _searchQuery;
    if (q.isEmpty || _serverRequirementSearch == q) return true;
    final salesperson = r.creatorName ?? r.assigneeName ?? '';
    final mappedUser = r.assignedTo != null ? _usersMap[r.assignedTo]?.fullName ?? '' : '';
    final haystack = [
      _leadDisplayCode(r),
      r.id,
      r.clientName,
      r.clientMobile,
      r.propertyTypeName,
      r.configurationName ?? '',
      r.listingTypeName ?? '',
      r.areaNames.join(' '),
      salesperson,
      mappedUser,
      r.creatorMobile ?? '',
      r.creatorEmail ?? '',
      r.remarks ?? '',
      CRMCurrencyFormatter.formatShort(r.minBudget),
      CRMCurrencyFormatter.formatShort(r.maxBudget),
    ].join(' ').toLowerCase();
    return haystack.contains(q);
  }

  int _daysLeft(String id) {
    final deletedAt = _deletedAtById[id];
    if (deletedAt == null) return _autoDeleteDays;
    final elapsed = DateTime.now().difference(deletedAt).inDays;
    final left = _autoDeleteDays - elapsed;
    return left < 0 ? 0 : left;
  }

  DateTime? _parseDeletedAt(dynamic raw) {
    if (raw is! Map) return null;
    final str = raw['deleted_at'] ?? raw['deletedAt'] ?? raw['updated_at'] ?? raw['updatedAt'];
    if (str == null) return null;
    return DateTime.tryParse(str.toString());
  }

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _searchFocusNode.addListener(() {
      if (mounted && _searchFocused != _searchFocusNode.hasFocus) {
        setState(() => _searchFocused = _searchFocusNode.hasFocus);
      }
    });
    _binActionSignature = _currentBinActionSignature();
    if (widget.canAction == null) {
      PermissionMatrixService.instance.addListener(_onBinActionPermissionsChanged);
    }
    _applySearchLink();

    if (widget.overrideAutoDeleteDays != null) {
      _autoDeleteDays = widget.overrideAutoDeleteDays!;
    } else {
      _loadAutoDeleteDays();
    }

    if (widget.overrideBinProperties != null || widget.overrideBinRequirements != null) {
      _binProperties = List<PropertyModel>.from(widget.overrideBinProperties ?? const []);
      _binRequirements = List<RequirementModel>.from(widget.overrideBinRequirements ?? const []);
      for (final p in _binProperties) {
        _deletedAtById[p.id] = p.createdAt;
      }
      for (final r in _binRequirements) {
        _deletedAtById[r.id] = r.createdAt;
      }
      _isLoading = false;
    } else {
      _binRefreshSub = SyncManager().tableChanges.listen((tables) {
        if (!mounted) return;
        if (tables.contains('properties') || tables.contains('requirements')) {
          _loadMetadata();
      _fetchAllBinData();
        }
      });
      _loadMetadata();
      _fetchAllBinData();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _enterController.value = 1.0;
      } else {
        _enterController.forward();
      }
    });
  }

  @override
  void didUpdateWidget(covariant RecycleBinScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = widget.linkStamp != oldWidget.linkStamp ||
        widget.initialSearch != oldWidget.initialSearch ||
        widget.initialTab != oldWidget.initialTab ||
        widget.initialListing != oldWidget.initialListing;
    if (!changed) return;
    var applied = false;
    setState(() => applied = _applySearchLink());
    if (applied) _fetchAllBinData();
  }

  bool _applySearchLink() {
    final tab = widget.initialTab?.trim().toLowerCase() ?? '';
    final search = widget.initialSearch?.trim() ?? '';
    if (tab.isEmpty && search.isEmpty) return false;
    final listing = widget.initialListing?.trim().toLowerCase() ?? '';
    final listingTab = listing == 'rent'
        ? 'Rent'
        : listing == 'resale'
            ? 'Re-sale'
            : null;
    if (tab == 'properties') {
      _kind = 'prop';
      if (listingTab != null) _typeFilter = listingTab;
    } else if (tab == 'requirements') {
      _kind = 'lead';
      _leadKind = 'req';
      if (listingTab != null) _typeFilter = listingTab;
    }
    if (search.isNotEmpty) {
      _searchController.text = search;
      _searchQuery = search.toLowerCase();
    }
    _currentPage = 1;
    _selectedIds.clear();
    return true;
  }

  @override
  void dispose() {
    if (widget.canAction == null) {
      PermissionMatrixService.instance.removeListener(_onBinActionPermissionsChanged);
    }
    _binSearchDebounce?.cancel();
    _binRefreshSub?.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _enterController.dispose();
    super.dispose();
  }

  Widget _staggerSection({required int index, required Widget child}) {
    final start = (index * 0.08).clamp(0.0, 0.5);
    final end = (start + 0.5).clamp(0.0, 1.0);
    final curved = CurvedAnimation(
      parent: _enterController,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (_, itemChild) {
        final v = curved.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, (1 - v) * 8),
            child: itemChild,
          ),
        );
      },
      child: child,
    );
  }

  void _showToast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          textAlign: TextAlign.center,
          style: RbTokens.text(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.white,
          ),
        ),
        backgroundColor: RbTokens.bulkBg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        width: 340,
        duration: const Duration(milliseconds: 2400),
      ),
    );
  }

  Future<void> _loadAutoDeleteDays() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _autoDeleteDays = prefs.getInt('auto_delete_days') ?? 30);
  }

  Future<void> _saveAutoDeleteDays(int days) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('auto_delete_days', days);
    if (!mounted) return;
    setState(() => _autoDeleteDays = days);
  }

  Future<void> _fetchAllBinData() async {
    final request = ++_binSearchRequest;
    final query = _searchQuery;
    setState(() {
      _isLoading = true;
      _currentPage = 1;
    });

    try {
      if (_usersMap.isEmpty) {
        try {
          final usersList = await UsersRepository().getUsers();
          for (final u in usersList) {
            _usersMap[u.id] = u;
          }
        } catch (_) {}
      }

      final results = await Future.wait([
        _propertiesService.getBinProperties(search: query),
        _requirementsService.getBinRequirements(search: query),
      ]);

      if (!mounted || request != _binSearchRequest) return;

      final propRes = results[0];
      final reqRes = results[1];

      final propList = (propRes['data'] as Map<String, dynamic>? ?? {})['properties'] as List? ?? [];
      final reqList = (reqRes['data'] as Map<String, dynamic>? ?? {})['requirements'] as List? ?? [];

      propList.sort(_compareDeletedDesc);
      reqList.sort(_compareDeletedDesc);

      final deletedAt = <String, DateTime>{};
      for (final raw in [...propList, ...reqList]) {
        final id = raw is Map ? raw['id']?.toString() : null;
        final at = _parseDeletedAt(raw);
        if (id != null && at != null) deletedAt[id] = at;
      }

      final deletedFrom = <String, String>{
        for (final raw in reqList)
          if (raw is Map && raw['id'] != null && (raw['deleted_from'] ?? '').toString().isNotEmpty)
            raw['id'].toString(): raw['deleted_from'].toString(),
      };

      var parsedReqs = reqList.map((r) => RequirementModel.fromJson(r)).toList();
      parsedReqs = _filterRequirementsForRole(parsedReqs, deletedFromMap: deletedFrom);

      setState(() {
        _binProperties = propList.map((p) => PropertyModel.fromJson(p)).toList();
        _binRequirements = parsedReqs;
        _binDeletedFrom
          ..clear()
          ..addAll(deletedFrom);
        _deletedAtById
          ..clear()
          ..addAll(deletedAt);
        _serverPropertySearch = query;
        _serverRequirementSearch = query;
        _isLoading = false;
        _selectedIds.removeWhere(
          (id) =>
              !_binProperties.any((p) => p.id == id) &&
              !_binRequirements.any((r) => r.id == id),
        );
      });
    } catch (e) {
      if (!mounted || request != _binSearchRequest) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load recycle bin: $e'), backgroundColor: CRMColors.danger),
      );
    }
  }

  int _compareDeletedDesc(dynamic a, dynamic b) {
    DateTime dateA = DateTime.fromMillisecondsSinceEpoch(0);
    DateTime dateB = DateTime.fromMillisecondsSinceEpoch(0);
    final parsedA = _parseDeletedAt(a);
    final parsedB = _parseDeletedAt(b);
    if (parsedA != null) dateA = parsedA;
    if (parsedB != null) dateB = parsedB;
    return dateB.compareTo(dateA);
  }

  List<RequirementModel> _filterRequirementsForRole(
    List<RequirementModel> parsedList, {
    Map<String, String>? deletedFromMap,
  }) {
    final authState = context.read<AuthBloc>().state;
    if (authState is! Authenticated) return parsedList;
    final currentUser = authState.user;

    final role = currentUser.role;
    final uName = currentUser.fullName.trim().toLowerCase();
    final currentUserId = currentUser.id;
    final currentAdminId = currentUser.adminId;
    final sourceMap = deletedFromMap ?? _binDeletedFrom;

    bool isCampaignBinItem(RequirementModel r) {
      final src = sourceMap[r.id];
      return src == RecycleBinSource.campaignPropertyListing ||
          src == RecycleBinSource.campaignRequirement;
    }

    if (role == 'Admin') {
      return parsedList.where((r) {
        if (isCampaignBinItem(r) && (r.adminId == null || r.adminId == currentUserId)) {
          return true;
        }
        final isCreator = r.createdBy == currentUserId ||
            (r.createdBy != null && uName.isNotEmpty && r.createdBy!.trim().toLowerCase() == uName) ||
            (r.creatorName != null && uName.isNotEmpty && r.creatorName!.trim().toLowerCase() == uName);
        return isCreator || r.adminId == currentUserId;
      }).toList();
    }
    if (role == 'Telecaller') {
      return parsedList.where((r) {
        final isCreator = r.createdBy == currentUserId ||
            (r.createdBy != null && uName.isNotEmpty && r.createdBy!.trim().toLowerCase() == uName) ||
            (r.creatorName != null && uName.isNotEmpty && r.creatorName!.trim().toLowerCase() == uName);
        return isCreator || r.adminId == currentAdminId;
      }).toList();
    }
    if (role != 'Super Admin') {
      return parsedList.where((r) {
        final isCreator = r.createdBy == currentUserId ||
            (r.createdBy != null && uName.isNotEmpty && r.createdBy!.trim().toLowerCase() == uName) ||
            (r.creatorName != null && uName.isNotEmpty && r.creatorName!.trim().toLowerCase() == uName);
        final isAssignee = (r.assignedTo != null &&
                (r.assignedTo == currentUserId || (uName.isNotEmpty && r.assignedTo!.trim().toLowerCase() == uName))) ||
            (r.assigneeName != null && uName.isNotEmpty && r.assigneeName!.trim().toLowerCase() == uName);
        return isCreator || isAssignee;
      }).toList();
    }
    return parsedList;
  }

  Future<void> _animateRowExit(Set<String> targetSet, List<String> ids) async {
    if (!mounted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    setState(() => targetSet.addAll(ids));
    await Future<void>.delayed(const Duration(milliseconds: 280));
    if (mounted) {
      targetSet.removeAll(ids);
    }
  }

  Future<void> _restoreProperty(String id, {bool showBanner = true}) async {
    final item = _binProperties.firstWhereOrNull((p) => p.id == id);
    await _animateRowExit(_exitingRestoreIds, [id]);
    if (!mounted) return;
    setState(() {
      _binProperties.removeWhere((p) => p.id == id);
      _selectedIds.remove(id);
      if (item != null) {
        _restoredSession.insert(
          0,
          _RestoredSessionItem(
            id: item.propertyCode.isNotEmpty ? item.propertyCode : id,
            name: item.title,
            kind: 'prop',
          ),
        );
      }
    });

    if (item != null) {
      try {
        final restoredItem = item.copyWith(portalStatus: 'Active');
        await RepositoryCoordinator().propertyLocal.saveProperties([restoredItem.toLocal()]);
        RepositoryCoordinator().refreshProperties();
        RepositoryCoordinator().refreshDashboard();
      } catch (_) {}
    }

    if (showBanner && mounted) {
      _showToast('↺ 1 item restored to Properties');
    }

    try {
      if (widget.onRestoreProperty != null) {
        await widget.onRestoreProperty!(id);
      } else {
        await _propertiesService.restoreProperty(id);
      }
    } catch (e) {
      debugPrint('⚠️ Restore property API error: $e');
    }
  }

  Future<void> _restoreRequirement(RequirementModel r, {bool showBanner = true}) async {
    await _animateRowExit(_exitingRestoreIds, [r.id]);
    if (!mounted) return;
    setState(() {
      _binRequirements.removeWhere((item) => item.id == r.id);
      _selectedIds.remove(r.id);
      _restoredSession.insert(
        0,
        _RestoredSessionItem(id: _leadDisplayCode(r), name: r.clientName, kind: 'lead'),
      );
    });

    final restoredReq = r.copyWith(status: r.status);
    try {
      await RepositoryCoordinator().requirementLocal.saveRequirements([restoredReq.toLocal()]);
      RepositoryCoordinator().refreshRequirements();
      RepositoryCoordinator().refreshDashboard();
    } catch (_) {}

    final source = _binDeletedFrom.remove(r.id);
    if (showBanner && mounted) {
      _showToast(
        source == null
            ? '↺ 1 item restored to Leads'
            : '↺ 1 item restored to ${RecycleBinSource.label(source)}',
      );
    }

    try {
      if (widget.onRestoreRequirement != null) {
        await widget.onRestoreRequirement!(r);
      } else {
        await _requirementsService.restoreRequirement(r.id);
      }
    } catch (e) {
      debugPrint('⚠️ Restore requirement API error: $e');
    }
  }

  Future<void> _permanentDeleteProperty(String id) async {
    final item = _binProperties.firstWhereOrNull((p) => p.id == id);
    final ok = await showRbDangerDialog(
      context: context,
      title: 'Delete this item forever?',
      subtitle: 'This can’t be undone — the item will not come back to Properties.',
      confirmLabel: 'Delete forever',
      items: item != null
          ? [
              (
                name: item.title.isNotEmpty ? item.title : 'Property',
                id: item.propertyCode.isNotEmpty ? item.propertyCode : id,
              ),
            ]
          : const [],
    );
    if (!ok) return;

    await _animateRowExit(_exitingDeleteIds, [id]);
    if (!mounted) return;
    setState(() {
      _binProperties.removeWhere((p) => p.id == id);
      _selectedIds.remove(id);
    });

    try {
      await RepositoryCoordinator().propertyLocal.deleteProperty(id);
      RepositoryCoordinator().refreshProperties();
    } catch (_) {}

    _showToast('🗑 1 item deleted forever');

    try {
      if (widget.onPermanentDeleteProperty != null) {
        await widget.onPermanentDeleteProperty!(id);
      } else {
        await _propertiesService.permanentDeleteProperty(id);
      }
    } catch (e) {
      debugPrint('⚠️ Permanent delete property error: $e');
    }
  }

  Future<void> _permanentDeleteRequirement(String id) async {
    final item = _binRequirements.firstWhereOrNull((r) => r.id == id);
    final ok = await showRbDangerDialog(
      context: context,
      title: 'Delete this item forever?',
      subtitle: 'This can’t be undone — the item will not come back to Leads.',
      confirmLabel: 'Delete forever',
      items: item != null
          ? [
              (
                name: item.clientName.isNotEmpty ? item.clientName : 'Lead',
                id: _leadDisplayCode(item),
              ),
            ]
          : const [],
    );
    if (!ok) return;

    await _animateRowExit(_exitingDeleteIds, [id]);
    if (!mounted) return;
    setState(() {
      _binRequirements.removeWhere((r) => r.id == id);
      _selectedIds.remove(id);
    });

    try {
      await RepositoryCoordinator().requirementLocal.deleteRequirement(id);
      RepositoryCoordinator().refreshRequirements();
    } catch (_) {}

    _showToast('🗑 1 item deleted forever');

    try {
      if (widget.onPermanentDeleteRequirement != null) {
        await widget.onPermanentDeleteRequirement!(id);
      } else {
        await _requirementsService.permanentDeleteRequirement(id);
      }
    } catch (e) {
      debugPrint('⚠️ Permanent delete requirement error: $e');
    }
  }

  Future<void> _emptyCurrentBin() async {
    final total = _binProperties.length + _binRequirements.length;
    if (total == 0) {
      _showToast('The bin is already empty');
      return;
    }

    final ok = await showRbDangerDialog(
      context: context,
      title: 'Empty the whole bin?',
      subtitle:
          'All $total properties and leads in the bin will be removed permanently. There’s no undo.',
      confirmLabel: 'Empty bin',
      warningBanner:
          '${_binProperties.length} properties and ${_binRequirements.length} leads will be deleted.',
      requireDeleteTyped: true,
    );
    if (!ok) return;

    try {
      if (widget.onEmptyBin != null) {
        await widget.onEmptyBin!(_kind);
      } else if (_kind == 'prop') {
        await _propertiesService.emptyBin();
      } else {
        await _requirementsService.emptyBin();
      }
      if (!mounted) return;
      _showToast('🗑 Bin emptied');
      if (widget.overrideBinProperties != null ||
          widget.overrideBinRequirements != null) {
        setState(() {
          if (_kind == 'prop') {
            _binProperties.clear();
          } else {
            _binRequirements.clear();
          }
          _selectedIds.clear();
        });
      } else {
        await _fetchAllBinData();
      }
    } catch (e) {
      _showToast('Failed to empty bin: $e');
    }
  }

  Future<void> _restoreSelected() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;

    if (_kind == 'prop') {
      final restored = <PropertyModel>[];
      await _animateRowExit(_exitingRestoreIds, ids);
      if (!mounted) return;
      setState(() {
        for (final id in ids) {
          final item = _binProperties.firstWhereOrNull((p) => p.id == id);
          if (item != null) {
            restored.add(item);
            _restoredSession.insert(
              0,
              _RestoredSessionItem(
                id: item.propertyCode.isNotEmpty ? item.propertyCode : id,
                name: item.title,
                kind: 'prop',
              ),
            );
          }
          _binProperties.removeWhere((p) => p.id == id);
        }
        _selectedIds.clear();
      });
      for (final item in restored) {
        try {
          await RepositoryCoordinator().propertyLocal.saveProperties([
            item.copyWith(portalStatus: 'Active').toLocal(),
          ]);
        } catch (_) {}
        try {
          if (widget.onRestoreProperty != null) {
            await widget.onRestoreProperty!(item.id);
          } else {
            await _propertiesService.restoreProperty(item.id);
          }
        } catch (_) {}
      }
      RepositoryCoordinator().refreshProperties();
      RepositoryCoordinator().refreshDashboard();
      _showToast('↺ ${ids.length} item${ids.length == 1 ? '' : 's'} restored to Properties');
    } else {
      final items = _visibleLeads.where((r) => ids.contains(r.id)).toList();
      await _animateRowExit(_exitingRestoreIds, items.map((e) => e.id).toList());
      if (!mounted) return;
      setState(() {
        for (final r in items) {
          _binRequirements.removeWhere((item) => item.id == r.id);
          _restoredSession.insert(
            0,
            _RestoredSessionItem(id: _leadDisplayCode(r), name: r.clientName, kind: 'lead'),
          );
          _binDeletedFrom.remove(r.id);
        }
        _selectedIds.clear();
      });
      for (final r in items) {
        try {
          await RepositoryCoordinator().requirementLocal.saveRequirements([
            r.copyWith(status: r.status).toLocal(),
          ]);
        } catch (_) {}
        try {
          if (widget.onRestoreRequirement != null) {
            await widget.onRestoreRequirement!(r);
          } else {
            await _requirementsService.restoreRequirement(r.id);
          }
        } catch (_) {}
      }
      RepositoryCoordinator().refreshRequirements();
      RepositoryCoordinator().refreshDashboard();
      _showToast('↺ ${items.length} item${items.length == 1 ? '' : 's'} restored to Leads');
    }
  }

  Future<void> _deleteSelectedForever() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;

    final previewItems = _kind == 'prop'
        ? ids
            .map((id) => _binProperties.firstWhereOrNull((p) => p.id == id))
            .whereType<PropertyModel>()
            .map((p) => (
                  name: p.title.isNotEmpty ? p.title : 'Property',
                  id: p.propertyCode.isNotEmpty ? p.propertyCode : p.id,
                ))
            .toList()
        : ids
            .map((id) => _binRequirements.firstWhereOrNull((r) => r.id == id))
            .whereType<RequirementModel>()
            .map((r) => (
                  name: r.clientName.isNotEmpty ? r.clientName : 'Lead',
                  id: _leadDisplayCode(r),
                ))
            .toList();

    final ok = await showRbDangerDialog(
      context: context,
      title: 'Delete ${ids.length} item${ids.length == 1 ? '' : 's'} forever?',
      subtitle: 'This can’t be undone — the item will not come back to ${_kind == 'prop' ? 'Properties' : 'Leads'}.',
      confirmLabel: 'Delete forever',
      items: previewItems,
    );
    if (!ok) return;

    await _animateRowExit(_exitingDeleteIds, ids);
    if (!mounted) return;
    if (_kind == 'prop') {
      setState(() {
        _binProperties.removeWhere((p) => ids.contains(p.id));
        _selectedIds.clear();
      });
      for (final id in ids) {
        try {
          await RepositoryCoordinator().propertyLocal.deleteProperty(id);
        } catch (_) {}
        try {
          if (widget.onPermanentDeleteProperty != null) {
            await widget.onPermanentDeleteProperty!(id);
          } else {
            await _propertiesService.permanentDeleteProperty(id);
          }
        } catch (_) {}
      }
      RepositoryCoordinator().refreshProperties();
    } else {
      setState(() {
        _binRequirements.removeWhere((r) => ids.contains(r.id));
        _selectedIds.clear();
      });
      for (final id in ids) {
        try {
          await RepositoryCoordinator().requirementLocal.deleteRequirement(id);
        } catch (_) {}
        try {
          if (widget.onPermanentDeleteRequirement != null) {
            await widget.onPermanentDeleteRequirement!(id);
          } else {
            await _requirementsService.permanentDeleteRequirement(id);
          }
        } catch (_) {}
      }
      RepositoryCoordinator().refreshRequirements();
    }
    _showToast('🗑 ${ids.length} item${ids.length == 1 ? '' : 's'} deleted forever');
  }

  String get _crumbLabel {
    if (_kind == 'prop') {
      return 'Properties · ${_typeFilter == 'All' ? 'All' : _typeFilter}';
    }
    final kindLabel = _leadKind == 'list' ? 'Property listing' : 'Requirement';
    return 'Leads · ${_typeFilter == 'All' ? 'All' : _typeFilter} · $kindLabel';
  }

  String get _listTitle {
    if (_kind == 'prop') {
      return 'Deleted properties · ${_typeFilter == 'All' ? 'Rent & re-sale' : _typeFilter}';
    }
    final noun = _leadKind == 'list' ? 'property listing leads' : 'requirement leads';
    return 'Deleted $noun · ${_typeFilter == 'All' ? 'Rent & re-sale' : _typeFilter}';
  }

  String get _leadListingSubtitle {
    if (_typeFilter == 'Rent') return 'Owners listing a home for rent';
    if (_typeFilter == 'Re-sale') return 'Owners selling a property';
    return 'Owners listing for rent or re-sale';
  }

  String get _leadRequirementSubtitle {
    if (_typeFilter == 'Rent') return 'Tenants looking for a home';
    if (_typeFilter == 'Re-sale') return 'Buyers looking for a property';
    return 'Tenants and buyers looking for a home';
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    var isAdmin = false;
    auth_model.UserModel? currentUser;
    if (authState is Authenticated) {
      currentUser = authState.user;
      final role = currentUser.role.toLowerCase();
      isAdmin = role == 'admin' || role == 'super admin' || role == 'telecaller';
    }

    final isMobile = CRMBreakpoints.isPhone(context);
    final wide = CRMBreakpoints.widthOf(context) >= 1200;
    final canPermanentlyDeleteProps = currentUser != null &&
        (currentUser.role.toLowerCase() == 'admin' ||
            currentUser.role.toLowerCase() == 'super admin') &&
        _can('page.recycle_bin.properties_delete');
    final canRestoreCurrent = _kind == 'prop'
        ? _can('page.recycle_bin.properties_restore')
        : _can('page.recycle_bin.requirements_restore');
    final canDeleteCurrent = _kind == 'prop'
        ? canPermanentlyDeleteProps
        : (isAdmin && _can('page.recycle_bin.requirements_delete'));

    final body = _buildPageBody(
      context: context,
      isMobile: isMobile,
      wide: wide,
      isAdmin: isAdmin,
      currentUser: currentUser,
    );

    final pagePad = CRMBreakpoints.pagePadding(context);
    final bottomInset = _selectedIds.isNotEmpty ? 84.0 : pagePad;

    final floatingBar = Positioned(
      left: 0,
      right: 0,
      bottom: 20,
      child: Center(
        child: RbFloatingBulkBar(
          count: _selectedIds.length,
          onClear: () => setState(_selectedIds.clear),
          onRestore: canRestoreCurrent ? _restoreSelected : null,
          onDelete: canDeleteCurrent ? _deleteSelectedForever : null,
        ),
      ),
    );

    if (isMobile) {
      return Stack(
        children: [
          MobileScreenScaffold(
            title: 'Recycle Bin',
            onRefresh: _fetchAllBinData,
            padding: EdgeInsets.fromLTRB(pagePad, pagePad, pagePad, bottomInset),
            body: body,
          ),
          floatingBar,
        ],
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          RefreshIndicator(
            onRefresh: _fetchAllBinData,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(pagePad, pagePad, pagePad, bottomInset),
              child: body,
            ),
          ),
          floatingBar,
        ],
      ),
    );
  }

  Widget _buildPageBody({
    required BuildContext context,
    required bool isMobile,
    required bool wide,
    required bool isAdmin,
    required auth_model.UserModel? currentUser,
  }) {
    final listingCount = _binRequirements.where(_isListingLead).where(_matchesTypeRequirement).length;
    final requirementCount = _binRequirements.where((r) => !_isListingLead(r)).where(_matchesTypeRequirement).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        final contentWidth = constraints.maxWidth;
        final twoColBody = contentWidth >= 900;
        final inlineTools = contentWidth >= 760;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _staggerSection(
              index: 0,
              child: _buildHeader(context, isMobile: isMobile, isAdmin: isAdmin),
            ),
            const SizedBox(height: CRMSpacing.m),
            _staggerSection(
              index: 1,
              child: RbInfoBanner(
                autoDeleteDays: _autoDeleteDays,
                countLabel: '${_binProperties.length} properties · ${_binRequirements.length} leads in the bin',
              ),
            ),
            const SizedBox(height: CRMSpacing.m),
            _staggerSection(
              index: 2,
              child: _buildTools(context, isMobile: isMobile, wide: inlineTools),
            ),
            if (_kind == 'lead') ...[
              const SizedBox(height: CRMSpacing.m),
              _staggerSection(
                index: 3,
                child: RbLeadKindCards(
                  selected: _leadKind,
                  listingCount: listingCount,
                  requirementCount: requirementCount,
                  listingSubtitle: _leadListingSubtitle,
                  requirementSubtitle: _leadRequirementSubtitle,
                  onChanged: (v) {
                    setState(() {
                      _leadKind = v;
                      _currentPage = 1;
                      _selectedIds.clear();
                    });
                  },
                ),
              ),
            ],
            const SizedBox(height: CRMSpacing.m),
            _staggerSection(
              index: 4,
              child: twoColBody
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _buildListPanel(context, currentUser: currentUser)),
                        const SizedBox(width: 14),
                        SizedBox(width: 330, child: _buildSidebar(context)),
                      ],
                    )
                  : Column(
                      children: [
                        _buildListPanel(context, currentUser: currentUser),
                        const SizedBox(height: CRMSpacing.m),
                        _buildSidebar(context),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, {required bool isMobile, required bool isAdmin}) {
    final controls = Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        RbDropdown<int>(
          value: _autoDeleteDays,
          height: 38,
          borderRadius: 9,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          fontSize: 13.5,
          matchTriggerWidth: true,
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.schedule_rounded, size: 15, color: RbTokens.muted(context)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  'Auto-delete after',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RbTokens.text(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: RbTokens.muted(context),
                  ),
                ),
              ),
            ],
          ),
          options: const [
            RbDropdownOption(value: 15, label: '15 days'),
            RbDropdownOption(value: 30, label: '30 days'),
            RbDropdownOption(value: 60, label: '60 days'),
          ],
          onChanged: !_can('page.recycle_bin.auto_delete')
              ? null
              : (v) {
                  _saveAutoDeleteDays(v);
                  _showToast('Auto-delete period set to $v days');
                },
        ),
        if (isAdmin && _can('page.recycle_bin.empty_bin'))
          _EmptyBinButton(onTap: _emptyCurrentBin),
      ],
    );

    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            style: RbTokens.text(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: RbTokens.muted(context),
            ),
            children: [
              const TextSpan(text: 'Recycle Bin / '),
              TextSpan(
                text: _crumbLabel,
                style: TextStyle(
                  color: RbTokens.greenTextOf(context),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          'Recycle Bin',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RbTokens.text(
            color: RbTokens.ink(context),
            fontWeight: FontWeight.w700,
            fontSize: isMobile ? 24 : 26,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Deleted properties and leads wait here, so nothing is lost by mistake.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: RbTokens.text(
            color: RbTokens.muted(context),
            fontSize: 13,
          ),
        ),
      ],
    );

    if (isMobile || CRMBreakpoints.widthOf(context) < 960) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: CRMSpacing.s),
          controls,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        Flexible(child: Align(alignment: Alignment.topRight, child: controls)),
      ],
    );
  }

  Widget _buildTools(
    BuildContext context, {
    required bool isMobile,
    required bool wide,
  }) {
    final search = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: double.infinity,
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: RbTokens.panelBg(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: _searchFocused ? RbTokens.green2 : RbTokens.line(context),
        ),
        boxShadow: _searchFocused
            ? [
                BoxShadow(
                  color: RbTokens.green2.withValues(alpha: 0.12),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, size: 16, color: RbTokens.muted(context)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              focusNode: _searchFocusNode,
              controller: _searchController,
              style: RbTokens.text(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: RbTokens.ink(context),
              ),
              decoration: InputDecoration(
                hintText: _kind == 'prop'
                    ? 'Search code, property name, owner or area'
                    : 'Search lead ID, client name, owner or area',
                hintStyle: RbTokens.text(
                  fontSize: 13.5,
                  color: RbTokens.muted2(context),
                ),
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
              ),
              onChanged: (value) {
                final next = value.trim().toLowerCase();
                setState(() {
                  _searchQuery = next;
                  _currentPage = 1;
                });
                _binSearchDebounce?.cancel();
                _binSearchDebounce = Timer(const Duration(milliseconds: 250), () {
                  if (mounted &&
                      widget.overrideBinProperties == null &&
                      widget.overrideBinRequirements == null) {
                    _loadMetadata();
      _fetchAllBinData();
                  }
                });
              },
            ),
          ),
          if (_searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                setState(() {
                  _searchQuery = '';
                  _currentPage = 1;
                });
                if (widget.overrideBinProperties == null &&
                    widget.overrideBinRequirements == null) {
                  _loadMetadata();
      _fetchAllBinData();
                }
              },
              child: Icon(Icons.close_rounded, size: 16, color: RbTokens.muted(context)),
            ),
        ],
      ),
    );

    final kindSegment = RbKindSegment(
      selected: _kind,
      propertyCount: _binProperties.length,
      leadCount: _binRequirements.length,
      onChanged: (v) {
        setState(() {
          _kind = v;
          if (_kind == 'lead' &&
              _typeFilter != 'Rent' &&
              _typeFilter != 'Re-sale' &&
              _typeFilter != 'All') {
            _typeFilter = 'Rent';
          }
          _currentPage = 1;
          _selectedIds.clear();
        });
      },
    );

    final typeChips = RbTypeChips(
      selected: _typeFilter,
      types: _kind == 'prop'
          ? _availablePropertyTypeChips()
          : const ['Rent', 'Re-sale', 'All'],
      onChanged: (v) {
        setState(() {
          _typeFilter = v;
          _currentPage = 1;
          _selectedIds.clear();
        });
      },
    );

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          kindSegment,
          const SizedBox(width: 10),
          typeChips,
          const SizedBox(width: 16),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: search,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [kindSegment, typeChips],
        ),
        const SizedBox(height: 10),
        search,
      ],
    );
  }

  Widget _buildListPanel(BuildContext context, {required auth_model.UserModel? currentUser}) {
    final isUserAdminOrSuperAdmin = currentUser != null &&
        (currentUser.role == 'Admin' || currentUser.role == 'Super Admin' || currentUser.role == 'Telecaller');
    final canPermanentlyDeleteProps = currentUser != null &&
        (currentUser.role.toLowerCase() == 'admin' || currentUser.role.toLowerCase() == 'super admin') &&
        _can('page.recycle_bin.properties_delete');

    final itemsProp = _visibleBinProperties;
    final itemsLead = _visibleLeads;
    final totalItems = _kind == 'prop' ? itemsProp.length : itemsLead.length;
    final totalPages = totalItems <= 0 ? 1 : (totalItems / _perPage).ceil();
    final safePage = _currentPage.clamp(1, totalPages);
    final startIndex = (safePage - 1) * _perPage;
    final endIndex = (startIndex + _perPage).clamp(0, totalItems);

    final pageProp = _kind == 'prop' ? itemsProp.sublist(startIndex, endIndex) : const <PropertyModel>[];
    final pageLead = _kind == 'lead' ? itemsLead.sublist(startIndex, endIndex) : const <RequirementModel>[];

    final pageIds = _kind == 'prop' ? pageProp.map((e) => e.id).toList() : pageLead.map((e) => e.id).toList();
    final selectedOnPage = pageIds.where(_selectedIds.contains).length;
    final allSelected = pageIds.isNotEmpty && selectedOnPage == pageIds.length;
    final bool? selectAllState = pageIds.isEmpty
        ? false
        : (allSelected ? true : (selectedOnPage > 0 ? null : false));

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: RbTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RbTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _listTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: RbTokens.text(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: RbTokens.ink(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Showing ${totalItems == 0 ? 0 : startIndex + 1}–$endIndex of $totalItems',
                        style: RbTokens.text(
                          fontSize: 12,
                          color: RbTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: pageIds.isEmpty
                      ? null
                      : () {
                          setState(() {
                            if (allSelected) {
                              _selectedIds.removeAll(pageIds);
                            } else {
                              _selectedIds.addAll(pageIds);
                            }
                          });
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: Checkbox(
                            tristate: true,
                            value: selectAllState,
                            onChanged: pageIds.isEmpty
                                ? null
                                : (_) {
                                    setState(() {
                                      if (allSelected) {
                                        _selectedIds.removeAll(pageIds);
                                      } else {
                                        _selectedIds.addAll(pageIds);
                                      }
                                    });
                                  },
                            activeColor: RbTokens.green,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            visualDensity: VisualDensity.compact,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Select all',
                          style: RbTokens.text(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: RbTokens.ink(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_isLoading)
            Container(
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: RbTokens.line(context))),
              ),
              child: const Center(child: CircularProgressIndicator()),
            )
          else if (totalItems == 0)
            RbEmptyState(
              noun: _kind == 'prop'
                  ? 'properties'
                  : (_leadKind == 'list' ? 'property listing leads' : 'requirement leads'),
              typeLabel: _typeFilter,
            )
          else if (_kind == 'prop')
            ...pageProp.map((p) {
              final days = _daysLeft(p.id);
              final isRent = _isRentProperty(p);
              return RbItemRow(
                selected: _selectedIds.contains(p.id),
                exiting: _exitingRestoreIds.contains(p.id) || _exitingDeleteIds.contains(p.id),
                exitingDelete: _exitingDeleteIds.contains(p.id),
                onSelected: (v) {
                  setState(() {
                    if (v == true) {
                      _selectedIds.add(p.id);
                    } else {
                      _selectedIds.remove(p.id);
                    }
                  });
                },
                thumbIcon: Icons.home_rounded,
                tags: [
                  RbBadge(label: p.propertyCode.isEmpty ? p.id : p.propertyCode, mono: true),
                  RbBadge(
                    label: isRent ? 'RENT' : 'RE-SALE',
                    background: RbTokens.green,
                    foreground: Colors.white,
                  ),
                  RbBadge(
                    label: 'Deleted',
                    background: RbTokens.redSoftBadgeBg(context),
                    foreground: RbTokens.redTextOf(context),
                  ),
                  RbBadge(
                    label: '$days days left',
                    background: days <= 7 ? RbTokens.amberBgOf(context) : RbTokens.soft(context),
                    foreground: days <= 7 ? RbTokens.amberTextOf(context) : RbTokens.ink2(context),
                    borderColor: days <= 7 ? RbTokens.amberLineOf(context) : null,
                  ),
                ],
                title: p.title.isNotEmpty ? p.title : 'Property (${p.propertyCode})',
                metaItems: [
                  (prefix: '📍 ', value: p.areaName.isEmpty ? '—' : p.areaName, bold: false),
                  (prefix: 'Owner: ', value: p.ownerName.isEmpty ? '—' : p.ownerName, bold: true),
                  if (isUserAdminOrSuperAdmin)
                    (prefix: 'Listed by ', value: p.createdByName.isEmpty ? '—' : p.createdByName, bold: true),
                  if ((p.remarks ?? '').trim().isNotEmpty)
                    (prefix: 'Reason: ', value: p.remarks!.trim(), bold: false),
                ],
                price: _formatPropertyPrice(p.price),
                priceHint: isRent ? 'per month' : 'price',
                canRestore: _can('page.recycle_bin.properties_restore'),
                canDeleteForever: canPermanentlyDeleteProps,
                onRestore: () => _restoreProperty(p.id),
                onDeleteForever: () => _permanentDeleteProperty(p.id),
              );
            })
          else
            ...pageLead.map((r) {
              final days = _daysLeft(r.id);
              final isRent = _isRentRequirement(r);
              final isListing = _leadKind == 'list' || _isListingLead(r);
              final salesperson = r.creatorName ?? r.assigneeName ?? '—';
              final reasonText = (r.rejectionRemark ?? r.remarks ?? '').trim();
              final configRaw = (r.configurationName?.trim().isNotEmpty == true)
                  ? r.configurationName!.trim()
                  : r.propertyTypeName.trim();
              final budgetText = _formatLeadBudget(r.minBudget, r.maxBudget, perMonth: isRent && isListing);
              final priceLabel = configRaw.isNotEmpty ? '$configRaw · $budgetText' : budgetText;

              return RbItemRow(
                selected: _selectedIds.contains(r.id),
                exiting: _exitingRestoreIds.contains(r.id) || _exitingDeleteIds.contains(r.id),
                exitingDelete: _exitingDeleteIds.contains(r.id),
                onSelected: (v) {
                  setState(() {
                    if (v == true) {
                      _selectedIds.add(r.id);
                    } else {
                      _selectedIds.remove(r.id);
                    }
                  });
                },
                thumbIcon: isListing ? Icons.home_rounded : Icons.vpn_key_rounded,
                tags: [
                  RbBadge(label: _leadDisplayCode(r), mono: true),
                  RbBadge(
                    label: isRent ? 'RENT' : 'RE-SALE',
                    background: RbTokens.green,
                    foreground: Colors.white,
                  ),
                  RbBadge(
                    label: 'Deleted',
                    background: RbTokens.redSoftBadgeBg(context),
                    foreground: RbTokens.redTextOf(context),
                  ),
                  RbBadge(
                    label: '$days days left',
                    background: days <= 7 ? RbTokens.amberBgOf(context) : RbTokens.soft(context),
                    foreground: days <= 7 ? RbTokens.amberTextOf(context) : RbTokens.ink2(context),
                    borderColor: days <= 7 ? RbTokens.amberLineOf(context) : null,
                  ),
                ],
                title: r.clientName.isNotEmpty ? r.clientName : 'Lead',
                metaItems: [
                  (prefix: '📍 ', value: r.areaNames.isEmpty ? '—' : r.areaNames.join(', '), bold: false),
                  if (isUserAdminOrSuperAdmin)
                    (prefix: 'Salesperson: ', value: salesperson, bold: true),
                  (prefix: 'Source ', value: (r.leadSource?.trim().isNotEmpty == true ? r.leadSource!.trim() : '—'), bold: true),
                ],
                secondaryMetaLine: reasonText.isNotEmpty ? 'Reason: $reasonText' : null,
                price: priceLabel,
                priceHint: isListing ? 'listing' : 'requirement',
                canRestore: _can('page.recycle_bin.requirements_restore'),
                canDeleteForever: isUserAdminOrSuperAdmin && _can('page.recycle_bin.requirements_delete'),
                onRestore: () => _restoreRequirement(r),
                onDeleteForever: () => _permanentDeleteRequirement(r.id),
              );
            }),
          _buildPager(
            context,
            startIndex: totalItems == 0 ? 0 : startIndex + 1,
            endIndex: endIndex,
            totalItems: totalItems,
            totalPages: totalPages,
            currentPage: safePage,
          ),
        ],
      ),
    );
  }

  String _formatCompactRupee(double amount) {
    if (amount <= 0) return '₹0';
    if (amount >= 10000000) {
      final cr = amount / 10000000;
      final str = cr.toStringAsFixed(cr == cr.toInt() ? 0 : 1);
      return '₹${str}Cr';
    }
    if (amount >= 100000) {
      final l = amount / 100000;
      final str = l.toStringAsFixed(l == l.toInt() ? 0 : 1);
      return '₹${str}L';
    }
    if (amount >= 1000) {
      final k = amount / 1000;
      final str = k.toStringAsFixed(k == k.toInt() ? 0 : 1);
      return '₹${str}K';
    }
    return '₹${amount.toStringAsFixed(0)}';
  }

  String _formatPropertyPrice(double price) {
    if (price <= 0) return '₹0';
    if (price >= 10000000) return _formatCompactRupee(price);
    return CRMCurrencyFormatter.format(price);
  }

  String _formatLeadBudget(double min, double max, {required bool perMonth}) {
    if (min > 0 && max > 0 && min != max) {
      return '${_formatCompactRupee(min)}–${_formatCompactRupee(max)}';
    }
    final single = max > 0 ? max : min;
    if (single <= 0) return '₹0';
    final formatted = _formatCompactRupee(single);
    return perMonth ? '$formatted/mo' : formatted;
  }

  List<int> _pageNumbers(int page, int total) {
    if (total <= 7) {
      return [for (var i = 1; i <= total; i++) i];
    }
    final list = <int>[1];
    if (page > 3) list.add(0);
    final start = (page - 1).clamp(2, total - 1);
    final end = (page + 1).clamp(2, total - 1);
    for (var j = start; j <= end; j++) {
      list.add(j);
    }
    if (page < total - 2) list.add(0);
    list.add(total);
    return list;
  }

  Widget _buildPager(
    BuildContext context, {
    required int startIndex,
    required int endIndex,
    required int totalItems,
    required int totalPages,
    required int currentPage,
  }) {
    if (totalItems == 0) return const SizedBox.shrink();
    final nums = _pageNumbers(currentPage, totalPages);

    final leftGroup = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 6,
      children: [
        Text.rich(
          TextSpan(
            style: RbTokens.text(fontSize: 12.5, color: RbTokens.muted(context)),
            children: [
              const TextSpan(text: 'Showing '),
              TextSpan(
                text: '$startIndex–$endIndex',
                style: TextStyle(fontWeight: FontWeight.w600, color: RbTokens.ink(context)),
              ),
              const TextSpan(text: ' of '),
              TextSpan(
                text: '$totalItems',
                style: TextStyle(fontWeight: FontWeight.w600, color: RbTokens.ink(context)),
              ),
              const TextSpan(text: ' items'),
            ],
          ),
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Rows per page',
              style: RbTokens.text(fontSize: 12.5, color: RbTokens.muted(context)),
            ),
            const SizedBox(width: 8),
            RbDropdown<int>(
              value: _perPage,
              height: 30,
              borderRadius: 8,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              fontSize: 12.5,
              minMenuWidth: 110,
              matchTriggerWidth: false,
              options: const [
                RbDropdownOption(value: 10, label: '10'),
                RbDropdownOption(value: 25, label: '25'),
                RbDropdownOption(value: 50, label: '50'),
              ],
              onChanged: (v) {
                setState(() {
                  _perPage = v;
                  _currentPage = 1;
                });
              },
            ),
          ],
        ),
      ],
    );

    final rightGroup = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _PagerNavButton(
          label: '‹ Prev',
          enabled: currentPage > 1,
          onTap: () => setState(() => _currentPage = currentPage - 1),
        ),
        const SizedBox(width: 6),
        for (final k in nums) ...[
          if (k == 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '…',
                style: RbTokens.text(fontSize: 12.5, color: RbTokens.muted(context)),
              ),
            )
          else
            _PagerNavButton(
              label: '$k',
              active: k == currentPage,
              onTap: () => setState(() => _currentPage = k),
            ),
          const SizedBox(width: 6),
        ],
        _PagerNavButton(
          label: 'Next ›',
          enabled: currentPage < totalPages,
          onTap: () => setState(() => _currentPage = currentPage + 1),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: RbTokens.pageBg(context),
        border: Border(top: BorderSide(color: RbTokens.line(context))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 560) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(child: leftGroup),
                const SizedBox(width: 12),
                rightGroup,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              leftGroup,
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: rightGroup,
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    final rentProps = _binProperties.where(_isRentProperty).length;
    final saleProps = _binProperties.length - rentProps;
    final listingLeads = _binRequirements.where(_isListingLead).length;
    final reqLeads = _binRequirements.length - listingLeads;
    final deletingSoon = [..._binProperties.map((p) => p.id), ..._binRequirements.map((r) => r.id)]
        .where((id) => _daysLeft(id) <= 7)
        .length;

    return Column(
      children: [
        RbSidePanel(
          title: 'Restored this session',
          trailing: Text(
            '${_restoredSession.length} item${_restoredSession.length == 1 ? '' : 's'}',
            style: RbTokens.text(fontSize: 12, color: RbTokens.muted(context)),
          ),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: RbTokens.pageBg(context),
              borderRadius: BorderRadius.circular(9),
            ),
            child: _restoredSession.isEmpty
                ? Text.rich(
                    TextSpan(
                      style: RbTokens.text(
                        fontSize: 12.5,
                        color: RbTokens.ink2(context),
                        height: 1.4,
                      ),
                      children: [
                        const TextSpan(text: 'Nothing restored yet. Click '),
                        TextSpan(
                          text: 'Restore',
                          style: TextStyle(
                            color: RbTokens.greenTextOf(context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const TextSpan(text: ' on any item.'),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _restoredSession.take(8).map((x) {
                      final destLabel = x.kind == 'prop' ? 'Properties' : 'Leads';
                      final destRoute = x.kind == 'prop' ? '/properties' : '/requirements';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text.rich(
                                    TextSpan(
                                      style: RbTokens.text(
                                        fontSize: 12.5,
                                        color: RbTokens.ink2(context),
                                        height: 1.4,
                                      ),
                                      children: [
                                        const TextSpan(text: '✓ '),
                                        TextSpan(
                                          text: x.id,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: RbTokens.ink(context),
                                          ),
                                        ),
                                        TextSpan(text: ' ${x.name} → back in '),
                                      ],
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => GoRouter.maybeOf(context)?.go(destRoute),
                                    child: Text(
                                      destLabel,
                                      style: RbTokens.text(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: RbTokens.greenTextOf(context),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ),
        const SizedBox(height: 14),
        RbSidePanel(
          title: 'Bin settings',
          child: Column(
            children: [
              _settingRow(
                context,
                icon: Icons.schedule_rounded,
                iconBg: RbTokens.violetBgOf(context),
                iconColor: RbTokens.violetTextOf(context),
                title: 'Auto-delete after $_autoDeleteDays days',
                subtitle: 'Change it from the menu at the top',
              ),
              const SizedBox(height: 12),
              _settingRow(
                context,
                icon: Icons.replay_rounded,
                iconBg: RbTokens.greenBgOf(context),
                iconColor: RbTokens.greenTextOf(context),
                title: 'Restore returns it to its list',
                subtitle: 'Find it again under Properties or Leads',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        RbSidePanel(
          title: 'In the bin',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sumRow(context, '🏠 Properties · Rent', rentProps),
              _sumRow(context, '🏠 Properties · Re-sale', saleProps),
              _sumRow(context, '🏠 Property listing leads', listingLeads),
              _sumRow(context, '🔑 Requirement leads', reqLeads),
              _sumRow(context, '⏳ Deleting within 7 days', deletingSoon),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: RbTokens.text(fontSize: 11.5, color: RbTokens.muted(context)),
                  children: [
                    const TextSpan(text: 'To remove everything now, use '),
                    TextSpan(
                      text: 'Empty bin',
                      style: TextStyle(fontWeight: FontWeight.w700, color: RbTokens.ink2(context)),
                    ),
                    const TextSpan(text: ' at the top of the page.'),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _settingRow(
    BuildContext context, {
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
          child: Icon(icon, size: 16, color: iconColor),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: RbTokens.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: RbTokens.ink(context),
                ),
              ),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: RbTokens.text(
                  fontSize: 12,
                  color: RbTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sumRow(BuildContext context, String label, int value) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RbTokens.text(fontSize: 12.5, color: RbTokens.ink2(context)),
                ),
              ),
              Text(
                '$value',
                style: RbTokens.text(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: RbTokens.ink(context),
                ),
              ),
            ],
          ),
        ),
        RbDashedDivider(color: RbTokens.line(context)),
      ],
    );
  }
}

class _EmptyBinButton extends StatefulWidget {
  final VoidCallback onTap;

  const _EmptyBinButton({required this.onTap});

  @override
  State<_EmptyBinButton> createState() => _EmptyBinButtonState();
}

class _EmptyBinButtonState extends State<_EmptyBinButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovered
        ? (RbTokens.isDark(context) ? const Color(0xFF4C1D1D) : const Color(0xFFFEE2E2))
        : RbTokens.redBgOf(context);
    final fg = RbTokens.redTextOf(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: RbTokens.redLineOf(context)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.delete_outline_rounded, size: 15, color: fg),
              const SizedBox(width: 8),
              Text(
                'Empty bin',
                style: RbTokens.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PagerNavButton extends StatefulWidget {
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  const _PagerNavButton({
    required this.label,
    this.active = false,
    this.enabled = true,
    required this.onTap,
  });

  @override
  State<_PagerNavButton> createState() => _PagerNavButtonState();
}

class _PagerNavButtonState extends State<_PagerNavButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.active;
    final enabled = widget.enabled;
    final bg = on
        ? RbTokens.ink(context)
        : (_hovered && enabled ? RbTokens.pageBg(context) : RbTokens.panelBg(context));
    final fg = on
        ? (RbTokens.isDark(context) ? const Color(0xFF0F172A) : Colors.white)
        : RbTokens.ink2(context);

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: enabled ? widget.onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: enabled ? 1.0 : 0.4,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minWidth: 32),
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: on ? RbTokens.ink(context) : RbTokens.line(context),
              ),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                widget.label,
                style: RbTokens.text(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
