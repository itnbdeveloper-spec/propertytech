import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_shadows.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/design_system/widgets/cards.dart';
import '../../../core/design_system/widgets/crm_brand_lockup.dart';
import '../../../core/design_system/widgets/crm_network_image.dart';
import '../../../core/design_system/widgets/drawers.dart';
import '../../../core/network/sync_manager.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/models/user_model.dart';
import '../bloc/properties_bloc.dart';
import '../models/property_list_fallback.dart';
import '../models/property_model.dart';
import '../models/property_view_model.dart';
import '../repository/properties_repository.dart';
import '../widgets/properties_ui/add_property_ui_widgets.dart';
import '../widgets/properties_ui/properties_tokens.dart';

class PropertySearchScreen extends StatefulWidget {
  final String? initialSearch;
  final String? initialListingType;
  final String? initialCategoryTab;
  final String? initialBhk;

  const PropertySearchScreen({
    super.key,
    this.initialSearch,
    this.initialListingType,
    this.initialCategoryTab,
    this.initialBhk,
  });

  @override
  State<PropertySearchScreen> createState() => _PropertySearchScreenState();
}

class _PropertySearchScreenState extends State<PropertySearchScreen> {
  late final TextEditingController _searchController;
  final TextEditingController _minPriceController = TextEditingController();
  final TextEditingController _maxPriceController = TextEditingController();

  late String _activeListingTab; // 'Rent', 'Re-Sale', 'All'
  late String _activeCategoryTab; // 'Residential', 'Commercial', 'Industrial', 'Land & Plot', 'All'
  String? _activeBhkFilter;
  String? _selectedPropertyType;
  String? _selectedAreaFilter;
  String? _selectedFurnishing;
  String _mediaFilter = 'All'; // 'All', 'With Photos', 'No Images'
  String? _selectedPriceSort; // null (Relevance), 'l2h', 'h2l', 'newest'
  bool _showShortlistedOnly = false;

  final Set<String> _shortlistedPropertyIds = {};
  List<PropertyModel> _cachedSearchProperties = [];
  List<PropertyModel>? _serverSearchProperties;
  List<PropertyModel>? _archivedShortlistedProps;
  bool _propertySearchStale = false;
  int _propertySearchRequest = 0;
  StreamSubscription<Set<String>>? _propertySearchRefreshSub;
  PropertyMetadataModel? _cachedSearchMetadata;

  Timer? _searchDebounceTimer;
  List<PropertyModel>? _memoizedFilteredProps;
  String? _lastFilterCacheKey;
  List<PropertyModel>? _lastSourceProps;

  static const _typeKeywords = [
    'Flat',
    'Villa',
    'Penthouse',
    'Bungalow',
    'Office',
    'Shop',
    'Showroom',
    'Warehouse',
    'Factory',
    'Industrial',
    'Commercial',
    'Plot',
    'Agricultural',
    'Land',
  ];

  String _getInitials(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return 'PA';
    final parts = clean.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  String _getUpdatedTimeText(PropertyModel p) {
    final date = p.createdAt;
    final diff = DateTime.now().difference(date);
    if (diff.inDays == 0) {
      if (diff.inHours == 0) {
        return 'Updated just now';
      }
      return 'Updated ${diff.inHours} ${diff.inHours == 1 ? "hour" : "hours"} ago';
    } else if (diff.inDays == 1) {
      return 'Updated 1 day ago';
    } else if (diff.inDays < 30) {
      return 'Updated ${diff.inDays} days ago';
    } else {
      return 'Updated ${DateFormat('dd MMM yyyy').format(date)}';
    }
  }

  @override
  void initState() {
    super.initState();
    String initSearch = widget.initialSearch ?? '';
    for (final kw in _typeKeywords) {
      final re = RegExp(r'\b' + RegExp.escape(kw) + r'\b', caseSensitive: false);
      if (re.hasMatch(initSearch)) {
        if (kw != 'Commercial' && kw != 'Industrial' && kw != 'Land') {
          _selectedPropertyType = kw;
        }
        break;
      }
    }

    _searchController = TextEditingController(text: initSearch);
    _searchController.addListener(_onSearchChanged);

    final lt = (widget.initialListingType ?? '').trim().toLowerCase();
    if (lt == 're-sale' || lt == 'resale' || lt.contains('sale')) {
      _activeListingTab = 'Re-Sale';
    } else if (lt == 'all') {
      _activeListingTab = 'All';
    } else {
      _activeListingTab = 'Rent';
    }

    final catTab = widget.initialCategoryTab ?? 'Residential';
    if (catTab == 'Shortlisted') {
      _showShortlistedOnly = true;
      _activeCategoryTab = 'Residential';
    } else {
      _activeCategoryTab = catTab;
    }

    if (widget.initialBhk != null && widget.initialBhk!.isNotEmpty) {
      _activeBhkFilter =
          widget.initialBhk == '5' ? '5+ BHK' : '${widget.initialBhk} BHK';
    }

    _loadShortlistedIds();
    _propertySearchRefreshSub = SyncManager().tableChanges.listen((tables) {
      if (!mounted || _searchController.text.trim().isEmpty) return;
      if (tables.contains('properties')) _fetchServerPropertySearch();
    });
    context.read<PropertiesBloc>().add(LoadPropertiesEvent(activeTab: 'All'));
    if (initSearch.trim().isNotEmpty && !_showShortlistedOnly) {
      _fetchServerPropertySearch();
    }
    if (_showShortlistedOnly) {
      _ensureShortlistedArchiveLoaded();
    }
  }

  void _onSearchChanged() {
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(const Duration(milliseconds: 250), () {
      if (mounted) _fetchServerPropertySearch();
    });
  }

  Future<void> _fetchServerPropertySearch() async {
    final query = _searchController.text.trim();
    final request = ++_propertySearchRequest;
    if (query.isEmpty) {
      if (!mounted || request != _propertySearchRequest) return;
      setState(() => _serverSearchProperties = null);
      return;
    }
    try {
      final models =
          await PropertiesRepository().searchPropertiesServer(query, limit: 50);
      if (!mounted || request != _propertySearchRequest) return;
      setState(() {
        _serverSearchProperties = models;
        _propertySearchStale = false;
      });
    } catch (_) {
      if (!mounted || request != _propertySearchRequest) return;
      final fallback = PropertyListFallback.serverFailed(_cachedSearchProperties);
      setState(() {
        _serverSearchProperties = null;
        _propertySearchStale = fallback.stale;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Showing saved properties. The latest server search did not complete.'),
        ),
      );
    }
  }

  Future<void> _ensureShortlistedArchiveLoaded() async {
    try {
      final allWithArchived = await PropertiesRepository().getProperties(
        refreshFromServer: false,
      );
      if (!mounted) return;
      setState(() {
        _archivedShortlistedProps = allWithArchived;
      });
    } catch (_) {}
  }

  Future<void> _loadShortlistedIds() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('shortlisted_properties') ?? [];
      if (mounted) {
        setState(() {
          _shortlistedPropertyIds
            ..clear()
            ..addAll(list);
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleShortlist(String id) async {
    final wasShortlisted = _shortlistedPropertyIds.contains(id);
    setState(() {
      if (wasShortlisted) {
        _shortlistedPropertyIds.remove(id);
      } else {
        _shortlistedPropertyIds.add(id);
      }
    });

    try {
      context.read<PropertiesBloc>().add(
            ToggleBookmarkEvent(id, activeTab: 'All'),
          );
    } catch (_) {
      // Fallback direct prefs sync if bloc unavailable
      try {
        final prefs = await SharedPreferences.getInstance();
        final list =
            (prefs.getStringList('shortlisted_properties') ?? []).toSet();
        if (wasShortlisted) {
          list.remove(id);
        } else {
          list.add(id);
        }
        await prefs.setStringList('shortlisted_properties', list.toList());
      } catch (_) {}
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(!wasShortlisted
              ? 'Added to Shortlisted'
              : 'Removed from Shortlisted'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _minPriceController.clear();
      _maxPriceController.clear();
      _activeListingTab = 'All';
      _activeCategoryTab = 'All';
      _activeBhkFilter = null;
      _selectedPropertyType = null;
      _selectedAreaFilter = null;
      _selectedFurnishing = null;
      _mediaFilter = 'All';
      _selectedPriceSort = null;
      _showShortlistedOnly = false;
      _serverSearchProperties = null;
    });
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _propertySearchRefreshSub?.cancel();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _minPriceController.dispose();
    _maxPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final currentUser = authState is Authenticated ? authState.user : null;
    final dark = PvTokens.isDark(context);

    return Scaffold(
      backgroundColor: PvTokens.pageBg(context),
      appBar: PreferredSize(
        preferredSize: Size.fromHeight(
          MediaQuery.of(context).size.width < 680 ? 114 : 68,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            border: Border(
              bottom: BorderSide(color: PvTokens.line(context)),
            ),
            boxShadow: CRMShadows.small,
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: CRMSpacing.l, vertical: 8),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isMobile = constraints.maxWidth < 680;

                  // Exact AppShell Sidebar Logo (NB PropKart CRM)
                  final logoWidget = InkWell(
                    onTap: () {
                      if (kIsWeb) {
                        context.go('/properties');
                      } else {
                        Navigator.of(context).pop();
                      }
                    },
                    borderRadius: BorderRadius.circular(10),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                      child: CRMBrandLockup(
                        expanded: true,
                        markSize: 34,
                      ),
                    ),
                  );

                  final searchBoxWidget = Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF0F172A)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: PvTokens.line(context)),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 14),
                        Icon(Icons.search_rounded,
                            color: PvTokens.muted(context), size: 19),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            style: TextStyle(
                              color: PvTokens.ink(context),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              hintText:
                                  'Search locality, society, BHK, property code or type…',
                              hintStyle: TextStyle(
                                color: PvTokens.muted(context),
                                fontSize: 13,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                            onSubmitted: (_) {
                              setState(() {
                                _showShortlistedOnly = false;
                              });
                              _fetchServerPropertySearch();
                            },
                          ),
                        ),
                        if (_searchController.text.isNotEmpty)
                          IconButton(
                            icon: Icon(Icons.close_rounded,
                                size: 16, color: PvTokens.muted(context)),
                            onPressed: () {
                              setState(() {
                                _searchController.clear();
                                _serverSearchProperties = null;
                              });
                            },
                          ),
                        Padding(
                          padding: const EdgeInsets.all(4),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PvTokens.green,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 0),
                              minimumSize: const Size(0, 36),
                            ),
                            onPressed: () {
                              setState(() {
                                _showShortlistedOnly = false;
                              });
                              _fetchServerPropertySearch();
                            },
                            child: const Text(
                              'Search',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );

                  final shortlistWidget = Tooltip(
                    message: _showShortlistedOnly
                        ? 'Back to Search Results'
                        : 'View Shortlisted Properties (${_shortlistedPropertyIds.length})',
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _showShortlistedOnly = !_showShortlistedOnly;
                        });
                        if (_showShortlistedOnly) {
                          _ensureShortlistedArchiveLoaded();
                        }
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: _showShortlistedOnly
                              ? const Color(0xFFFDF2F8)
                              : PvTokens.panelBg(context),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _showShortlistedOnly
                                ? PvTokens.rose
                                : PvTokens.line(context),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _shortlistedPropertyIds.isNotEmpty ||
                                      _showShortlistedOnly
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: _shortlistedPropertyIds.isNotEmpty ||
                                      _showShortlistedOnly
                                  ? PvTokens.rose
                                  : PvTokens.muted(context),
                              size: 18,
                            ),
                            if (!isMobile) ...[
                              const SizedBox(width: 6),
                              Text(
                                'Shortlisted',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _showShortlistedOnly
                                      ? const Color(0xFFBE185D)
                                      : PvTokens.ink(context),
                                ),
                              ),
                            ],
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 7, vertical: 1),
                              decoration: BoxDecoration(
                                color: _shortlistedPropertyIds.isNotEmpty
                                    ? PvTokens.rose
                                    : PvTokens.softBg(context),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_shortlistedPropertyIds.length}',
                                style: TextStyle(
                                  color: _shortlistedPropertyIds.isNotEmpty
                                      ? Colors.white
                                      : PvTokens.muted(context),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );

                  if (isMobile) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            logoWidget,
                            shortlistWidget,
                          ],
                        ),
                        const SizedBox(height: 8),
                        searchBoxWidget,
                      ],
                    );
                  }

                  return Row(
                    children: [
                      logoWidget,
                      const SizedBox(width: 24),
                      Expanded(child: searchBoxWidget),
                      const SizedBox(width: 12),
                      shortlistWidget,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
      body: BlocConsumer<PropertiesBloc, PropertiesState>(
        listenWhen: (previous, current) =>
            current is PropertiesError || current is PropertiesLoaded,
        listener: (context, state) {
          if (state is PropertiesError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.message),
                backgroundColor: CRMColors.danger,
              ),
            );
          } else if (state is PropertiesLoaded) {
            if (_shortlistedPropertyIds.length != state.bookmarkedIds.length ||
                !_shortlistedPropertyIds.containsAll(state.bookmarkedIds)) {
              setState(() {
                _shortlistedPropertyIds
                  ..clear()
                  ..addAll(state.bookmarkedIds);
              });
            }
          }
        },
        builder: (context, state) {
          if (state is PropertiesLoaded) {
            _cachedSearchProperties = state.properties;
            if (state.metadata != null) _cachedSearchMetadata = state.metadata;
            if (state.bookmarkedIds.isNotEmpty || _shortlistedPropertyIds.isNotEmpty) {
              _shortlistedPropertyIds
                ..clear()
                ..addAll(state.bookmarkedIds);
            }
          }

          if ((state is PropertiesLoading || state is PropertiesInitial) &&
              _cachedSearchProperties.isEmpty) {
            return const Center(
              child: CircularProgressIndicator(color: PvTokens.green),
            );
          }

          final List<PropertyModel> allProps = _showShortlistedOnly
              ? (_archivedShortlistedProps ?? _cachedSearchProperties)
              : (_serverSearchProperties ?? _cachedSearchProperties);

          final PropertyMetadataModel? metadata = state is PropertiesLoaded
              ? (state.metadata ?? _cachedSearchMetadata)
              : _cachedSearchMetadata;

          final rawLoc = _selectedAreaFilter ??
              (_searchController.text.trim().isNotEmpty
                  ? _searchController.text.trim()
                  : 'Ahmedabad');
          final cleanLoc = rawLoc
              .replaceAll(RegExp(r'\b\d+\s*BHK\b', caseSensitive: false), '')
              .replaceAll(RegExp(r'\b(Flat|Villa|Penthouse|Office|Shop|Showroom|Warehouse|Factory|Plot|Land|Commercial|Industrial)\b', caseSensitive: false), '')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          final locationText = cleanLoc.isNotEmpty ? cleanLoc : 'Ahmedabad';

          final filteredProps = _getFilteredProperties(
            allProps,
            serverMatched: !_showShortlistedOnly && _serverSearchProperties != null,
          );

          final availableAreas = _collectAreaNames(allProps, metadata);
          final availableTypes = _collectPropertyTypes(allProps, metadata);
          final availableListingTypes = _collectListingTypes(allProps, metadata);

          return LayoutBuilder(
            builder: (context, constraints) {
              final isDesktop = constraints.maxWidth >= 920;

              final sidebar = _buildSidebarFilters(
                context,
                availableAreas: availableAreas,
                availableTypes: availableTypes,
                availableListingTypes: availableListingTypes,
              );

              final resultsPane = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_propertySearchStale && !_showShortlistedOnly)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        'Showing saved properties. The latest server search did not complete.',
                        style: TextStyle(
                          fontSize: 12,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ),
                  // Breadcrumb
                  Text(
                    _showShortlistedOnly
                        ? 'Home / Properties / Shortlisted Properties'
                        : 'Home / Ahmedabad / $_activeCategoryTab Property${_activeListingTab == 'All' ? '' : ' for $_activeListingTab'} in $locationText',
                    style: TextStyle(
                      color: PvTokens.muted(context),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Context Results Sub-Header Bar with NwDropdownField Sort
                  _buildResultsContextBar(filteredProps.length, locationText),
                  const SizedBox(height: 14),

                  if (filteredProps.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(36),
                      decoration: BoxDecoration(
                        color: PvTokens.panelBg(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: PvTokens.line(context)),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            _showShortlistedOnly
                                ? Icons.favorite_border_rounded
                                : Icons.location_city_outlined,
                            size: 46,
                            color: PvTokens.green.withValues(alpha: 0.45),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _showShortlistedOnly
                                ? 'No Shortlisted Properties Yet'
                                : 'No Properties Available in $locationText',
                            style: TextStyle(
                              color: PvTokens.ink(context),
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _showShortlistedOnly
                                ? 'Tap the heart icon on any property card to save it here — synced with Properties → Shortlisted.'
                                : 'Try adjusting the filters in the sidebar or clearing your search.',
                            style: TextStyle(
                              color: PvTokens.muted(context),
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 14),
                          OutlinedButton(
                            onPressed: _clearAllFilters,
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: PvTokens.line(context)),
                              foregroundColor: PvTokens.emeraldPillText(context),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('Reset Filters'),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filteredProps.map(
                      (p) => _buildHousingCard(p, currentUser, metadata),
                    ),
                ],
              );

              if (!isDesktop) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      sidebar,
                      const SizedBox(height: 16),
                      resultsPane,
                    ],
                  ),
                );
              }

              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1320),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 296,
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context)
                              .copyWith(scrollbars: false),
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 18, 0, 32),
                            child: sidebar,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(0, 18, 20, 36),
                          child: resultsPane,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  List<String> _collectAreaNames(
      List<PropertyModel> allProps, PropertyMetadataModel? metadata) {
    final set = <String>{};
    if (metadata != null) {
      for (final a in metadata.areas) {
        if (a.name.trim().isNotEmpty) set.add(a.name.trim());
      }
    }
    for (final p in allProps) {
      if (p.areaName.trim().isNotEmpty) set.add(p.areaName.trim());
    }
    final list = set.toList()..sort();
    return list;
  }

  List<String> _collectPropertyTypes(
      List<PropertyModel> allProps, PropertyMetadataModel? metadata) {
    return PropertyFilterEngine.propertyTypesForCategory(
      categoryTab: _activeCategoryTab,
      metadata: metadata,
      properties: allProps,
    );
  }

  List<String> _collectListingTypes(
      List<PropertyModel> allProps, PropertyMetadataModel? metadata) {
    final result = <String>['Rent', 'Re-Sale'];
    final seen = <String>{'rent', 're-sale', 'resale', 'all'};
    for (final lt in metadata?.listingTypes ?? const <LookupItem>[]) {
      final raw = lt.name.trim();
      final lower = raw.toLowerCase();
      if (raw.isEmpty || seen.contains(lower)) continue;
      seen.add(lower);
      final label = raw == raw.toUpperCase() && raw.length > 1
          ? '${raw[0].toUpperCase()}${raw.substring(1).toLowerCase()}'
          : raw;
      result.add(label);
    }
    for (final p in allProps) {
      final raw = p.listingTypeName.trim();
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

  Widget _buildSidebarFilters(
    BuildContext context, {
    required List<String> availableAreas,
    required List<String> availableTypes,
    required List<String> availableListingTypes,
  }) {
    final isResidentialOrAll =
        _activeCategoryTab == 'Residential' || _activeCategoryTab == 'All';
    final isRent = _activeListingTab == 'Rent';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.tune_rounded,
                  size: 17, color: PvTokens.emeraldPillText(context)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Filters',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: PvTokens.ink(context),
                  ),
                ),
              ),
              InkWell(
                onTap: _clearAllFilters,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    'Clear all',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.emeraldPillText(context),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: PvTokens.line(context)),
          const SizedBox(height: 14),

          // 1. Listing Type (Rent / Re-Sale / Sale / ... / All)
          _sidebarLabel('LISTING TYPE'),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: PvTokens.softBg(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: availableListingTypes.length <= 4
                ? Row(
                    children: availableListingTypes.map((tab) {
                      final on = _activeListingTab == tab;
                      return Expanded(
                        child: InkWell(
                          onTap: () => setState(() {
                            _activeListingTab = tab;
                            _showShortlistedOnly = false;
                            _minPriceController.clear();
                            _maxPriceController.clear();
                          }),
                          borderRadius: BorderRadius.circular(8),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: on ? PvTokens.panelBg(context) : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow: on
                                  ? [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.06),
                                        blurRadius: 4,
                                        offset: const Offset(0, 1),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Text(
                              tab,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                                color: on
                                    ? PvTokens.emeraldPillText(context)
                                    : PvTokens.muted(context),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  )
                : Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: availableListingTypes.map((tab) {
                      final on = _activeListingTab == tab;
                      return InkWell(
                        onTap: () => setState(() {
                          _activeListingTab = tab;
                          _showShortlistedOnly = false;
                          _minPriceController.clear();
                          _maxPriceController.clear();
                        }),
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: on ? PvTokens.panelBg(context) : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: on
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.06),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            tab,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                              color: on
                                  ? PvTokens.emeraldPillText(context)
                                  : PvTokens.muted(context),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 16),

          // 2. Category
          _sidebarLabel('CATEGORY'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['Residential', 'Commercial', 'Industrial', 'Land & Plot', 'All']
                .map((cat) {
              final on = _activeCategoryTab == cat;
              return _filterPill(
                label: cat,
                selected: on,
                onTap: () {
                  setState(() {
                    _activeCategoryTab = cat;
                    _showShortlistedOnly = false;
                    _selectedPropertyType = null;
                    if (cat != 'Residential' && cat != 'All') {
                      _activeBhkFilter = null;
                      // Strip BHK / Residential words from search so new category shows results
                      final cleaned = _searchController.text
                          .replaceAll(
                              RegExp(r'\b\d+\+?\s*BHK\b', caseSensitive: false),
                              '')
                          .replaceAll(
                              RegExp(r'\b(Flat|Villa|Penthouse)\b',
                                  caseSensitive: false),
                              '')
                          .replaceAll(RegExp(r'\s+'), ' ')
                          .trim();
                      if (cleaned != _searchController.text.trim()) {
                        _searchController.text = cleaned;
                      }
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // 3. Category-wise Configuration (BHK for Residential)
          if (isResidentialOrAll) ...[
            _sidebarLabel('CONFIGURATION (BHK)'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: ['All BHK', '1 BHK', '2 BHK', '3 BHK', '4 BHK', '5+ BHK']
                  .map((bhk) {
                final on = (_activeBhkFilter == bhk) ||
                    (_activeBhkFilter == null && bhk == 'All BHK');
                return _filterPill(
                  label: bhk,
                  selected: on,
                  onTap: () {
                    setState(() {
                      _activeBhkFilter = bhk == 'All BHK' ? null : bhk;
                      _showShortlistedOnly = false;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
          ],

          // 4. Category-wise Property Type Dropdown (NwDropdownField)
          _sidebarLabel('PROPERTY TYPE'),
          const SizedBox(height: 6),
          NwDropdownField<String?>(
            value: availableTypes.contains(_selectedPropertyType)
                ? _selectedPropertyType
                : null,
            hintText: 'All Property Types',
            showSearch: availableTypes.length > 7,
            options: [
              const NwDropdownOption<String?>(
                  value: null, label: 'All Property Types'),
              ...availableTypes.map(
                (t) => NwDropdownOption<String?>(value: t, label: t),
              ),
            ],
            onChanged: (v) => setState(() {
              _selectedPropertyType = v;
              _showShortlistedOnly = false;
            }),
          ),
          const SizedBox(height: 16),

          // 5. Area / Locality Dropdown (NwDropdownField)
          _sidebarLabel('AREA / LOCALITY'),
          const SizedBox(height: 6),
          NwDropdownField<String?>(
            value: availableAreas.contains(_selectedAreaFilter)
                ? _selectedAreaFilter
                : null,
            hintText: 'All Areas',
            showSearch: true,
            options: [
              const NwDropdownOption<String?>(value: null, label: 'All Areas'),
              ...availableAreas.map(
                (a) => NwDropdownOption<String?>(value: a, label: a),
              ),
            ],
            onChanged: (v) => setState(() {
              _selectedAreaFilter = v;
              _showShortlistedOnly = false;
            }),
          ),
          const SizedBox(height: 16),

          // 6. Price Range
          _sidebarLabel(isRent ? 'MONTHLY RENT RANGE (₹)' : 'PRICE RANGE (₹)'),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _minPriceController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontSize: 12.5, color: PvTokens.ink(context)),
                  onChanged: (_) => setState(() {}),
                  decoration: nwInputDecoration(context, hintText: 'Min'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text('–', style: TextStyle(color: PvTokens.muted(context))),
              ),
              Expanded(
                child: TextField(
                  controller: _maxPriceController,
                  keyboardType: TextInputType.number,
                  style: TextStyle(fontSize: 12.5, color: PvTokens.ink(context)),
                  onChanged: (_) => setState(() {}),
                  decoration: nwInputDecoration(context, hintText: 'Max'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: (isRent
                    ? const [
                        (label: 'Under ₹20K', min: '', max: '20000'),
                        (label: '₹20K–50K', min: '20000', max: '50000'),
                        (label: '₹50K+', min: '50000', max: ''),
                      ]
                    : const [
                        (label: 'Under ₹50L', min: '', max: '5000000'),
                        (label: '₹50L–1Cr', min: '5000000', max: '10000000'),
                        (label: '₹1Cr+', min: '10000000', max: ''),
                      ])
                .map((preset) {
              final active = _minPriceController.text == preset.min &&
                  _maxPriceController.text == preset.max;
              return _filterPill(
                label: preset.label,
                selected: active,
                onTap: () => setState(() {
                  if (active) {
                    _minPriceController.clear();
                    _maxPriceController.clear();
                  } else {
                    _minPriceController.text = preset.min;
                    _maxPriceController.text = preset.max;
                  }
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // 7. Furnishing (for Residential / Commercial / All)
          if (_activeCategoryTab != 'Land & Plot') ...[
            _sidebarLabel('FURNISHING'),
            const SizedBox(height: 6),
            NwDropdownField<String?>(
              value: _selectedFurnishing,
              hintText: 'Any Furnishing',
              showSearch: false,
              options: const [
                NwDropdownOption<String?>(value: null, label: 'Any Furnishing'),
                NwDropdownOption<String?>(
                    value: 'Fully Furnished', label: 'Fully Furnished'),
                NwDropdownOption<String?>(
                    value: 'Semi Furnished', label: 'Semi Furnished'),
                NwDropdownOption<String?>(
                    value: 'Unfurnished', label: 'Unfurnished'),
              ],
              onChanged: (v) => setState(() => _selectedFurnishing = v),
            ),
            const SizedBox(height: 16),
          ],

          // 8. Media
          _sidebarLabel('PHOTOS'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: ['All', 'With Photos', 'No Images'].map((m) {
              return _filterPill(
                label: m,
                selected: _mediaFilter == m,
                onTap: () => setState(() => _mediaFilter = m),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _sidebarLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: PvTokens.muted(context),
      ),
    );
  }

  Widget _filterPill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? PvTokens.emeraldPillBg(context)
              : PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? PvTokens.emeraldPillBorder(context)
                : PvTokens.line(context),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected
                ? PvTokens.emeraldPillText(context)
                : PvTokens.ink2(context),
          ),
        ),
      ),
    );
  }

  List<PropertyModel> _getFilteredProperties(List<PropertyModel> allProps,
      {bool serverMatched = false}) {
    final searchText = _searchController.text.trim();
    final minP = _minPriceController.text.trim();
    final maxP = _maxPriceController.text.trim();
    final cacheKey =
        '$_showShortlistedOnly|$_activeListingTab|$_activeCategoryTab|$_activeBhkFilter|$_selectedPropertyType|$_selectedAreaFilter|$_selectedFurnishing|$_mediaFilter|$minP|$maxP|$_selectedPriceSort|$searchText|$serverMatched|${_shortlistedPropertyIds.length}';

    if (identical(allProps, _lastSourceProps) &&
        _lastFilterCacheKey == cacheKey &&
        _memoizedFilteredProps != null) {
      return _memoizedFilteredProps!;
    }

    _lastSourceProps = allProps;
    _lastFilterCacheKey = cacheKey;
    _memoizedFilteredProps = _computeFilteredAndSorted(
      allProps,
      searchText,
      serverMatched: serverMatched,
    );
    return _memoizedFilteredProps!;
  }

  List<PropertyModel> _computeFilteredAndSorted(
      List<PropertyModel> allProps, String searchText,
      {bool serverMatched = false}) {
    if (!_showShortlistedOnly && searchText.isNotEmpty) {
      final bhkMatch = RegExp(r'(\d+\+?)\s*-?\s*BHK', caseSensitive: false)
          .firstMatch(searchText);
      if (bhkMatch != null &&
          (_activeCategoryTab == 'Residential' || _activeCategoryTab == 'All')) {
        final bhkVal = bhkMatch.group(1)!;
        final extractedFilter = bhkVal == '5' ? '5+ BHK' : '$bhkVal BHK';
        _activeBhkFilter ??= extractedFilter;
      }
    }

    final minPrice = double.tryParse(_minPriceController.text.trim());
    final maxPrice = double.tryParse(_maxPriceController.text.trim());

    final filteredProps = allProps.where((p) {
      if (_showShortlistedOnly) {
        return _shortlistedPropertyIds.contains(p.id);
      }

      // Listing Type filter
      final matchesListing = _activeListingTab == 'All'
          ? true
          : PropertyFilterEngine.matchesListingTab(
              p.listingTypeName,
              _activeListingTab,
              metadata: _cachedSearchMetadata,
            );
      if (!matchesListing) return false;

      // Category Tab filter
      final cat = p.categoryName.toLowerCase();
      bool matchesCategoryTab = false;
      if (_activeCategoryTab == 'All') {
        matchesCategoryTab = true;
      } else if (_activeCategoryTab == 'Residential') {
        matchesCategoryTab = cat.contains('resident') ||
            cat.contains('apartment') ||
            cat.contains('flat') ||
            cat.contains('villa') ||
            cat.contains('house') ||
            cat.contains('bhk') ||
            (!cat.contains('commercial') &&
                !cat.contains('industrial') &&
                !cat.contains('land') &&
                !cat.contains('plot'));
      } else if (_activeCategoryTab == 'Commercial') {
        matchesCategoryTab = cat.contains('commercial') ||
            cat.contains('office') ||
            cat.contains('shop') ||
            cat.contains('showroom') ||
            cat.contains('retail');
      } else if (_activeCategoryTab == 'Industrial') {
        matchesCategoryTab = cat.contains('industrial') ||
            cat.contains('factory') ||
            cat.contains('warehouse') ||
            cat.contains('shed');
      } else if (_activeCategoryTab == 'Land & Plot') {
        matchesCategoryTab = cat.contains('land') || cat.contains('plot');
      }
      if (!matchesCategoryTab) return false;

      // Property Type filter
      if (_selectedPropertyType != null && _selectedPropertyType!.isNotEmpty) {
        final sel = _selectedPropertyType!.toLowerCase();
        final pType = p.propertyTypeName.toLowerCase();
        final title = p.title.toLowerCase();
        if (!pType.contains(sel) && !title.contains(sel)) return false;
      }

      // Area / Locality filter
      if (_selectedAreaFilter != null && _selectedAreaFilter!.isNotEmpty) {
        if (!p.areaName
            .toLowerCase()
            .contains(_selectedAreaFilter!.toLowerCase())) {
          return false;
        }
      }

      // Furnishing filter
      if (_selectedFurnishing != null && _selectedFurnishing!.isNotEmpty) {
        final f = (p.furnishingTypeName ?? '').toLowerCase();
        if (!f.contains(_selectedFurnishing!.toLowerCase())) return false;
      }

      // Price range filter
      if (minPrice != null && p.price < minPrice) return false;
      if (maxPrice != null && p.price > maxPrice) return false;

      // Media filter
      if (_mediaFilter == 'With Photos' && p.images.isEmpty) return false;
      if (_mediaFilter == 'No Images' && p.images.isNotEmpty) return false;

      // BHK filter
      if (_activeBhkFilter != null && _activeBhkFilter != 'All BHK') {
        final titleLower = p.title.toLowerCase();
        final descLower = (p.description ?? '').toLowerCase();
        final configName = (p.configurationName ?? '').toLowerCase();
        final pTypeName = p.propertyTypeName.toLowerCase();

        bool matchesBhk = false;
        if (_activeBhkFilter == '1 BHK') {
          matchesBhk = p.bedrooms == 1 ||
              configName.contains('1') ||
              titleLower.contains('1 bhk') ||
              titleLower.contains('1bhk') ||
              descLower.contains('1 bhk') ||
              pTypeName.contains('1 bhk');
        } else if (_activeBhkFilter == '2 BHK') {
          matchesBhk = p.bedrooms == 2 ||
              configName.contains('2') ||
              titleLower.contains('2 bhk') ||
              titleLower.contains('2bhk') ||
              descLower.contains('2 bhk') ||
              pTypeName.contains('2 bhk');
        } else if (_activeBhkFilter == '3 BHK') {
          matchesBhk = p.bedrooms == 3 ||
              configName.contains('3') ||
              titleLower.contains('3 bhk') ||
              titleLower.contains('3bhk') ||
              descLower.contains('3 bhk') ||
              pTypeName.contains('3 bhk');
        } else if (_activeBhkFilter == '4 BHK') {
          matchesBhk = p.bedrooms == 4 ||
              configName.contains('4') ||
              titleLower.contains('4 bhk') ||
              titleLower.contains('4bhk') ||
              descLower.contains('4 bhk') ||
              pTypeName.contains('4 bhk');
        } else if (_activeBhkFilter == '5+ BHK') {
          matchesBhk = p.bedrooms >= 5 ||
              configName.contains('5') ||
              titleLower.contains('5 bhk') ||
              titleLower.contains('5bhk') ||
              descLower.contains('5 bhk') ||
              pTypeName.contains('5 bhk');
        }
        if (!matchesBhk) return false;
      }

      // Search query filter
      if (searchText.isNotEmpty && !serverMatched) {
        final cleanQuery = searchText
            .replaceAll(RegExp(r'(\d+\+?)\s*-?\s*bhk', caseSensitive: false), '')
            .trim();
        if (cleanQuery.isNotEmpty) {
          final words = cleanQuery
              .split(RegExp(r'\s+'))
              .where((w) => w.isNotEmpty)
              .toList();
          final matchesSearch = words.every((word) {
            final w = word.toLowerCase();
            return p.propertyCode.toLowerCase().contains(w) ||
                p.title.toLowerCase().contains(w) ||
                p.areaName.toLowerCase().contains(w) ||
                p.cityName.toLowerCase().contains(w) ||
                p.address.toLowerCase().contains(w) ||
                (p.landmark?.toLowerCase().contains(w) ?? false) ||
                (p.description?.toLowerCase().contains(w) ?? false) ||
                p.categoryName.toLowerCase().contains(w) ||
                p.propertyTypeName.toLowerCase().contains(w) ||
                (p.configurationName?.toLowerCase().contains(w) ?? false) ||
                (p.furnishingTypeName?.toLowerCase().contains(w) ?? false) ||
                (p.remarks?.toLowerCase().contains(w) ?? false);
          });
          if (!matchesSearch) return false;
        }
      }

      return true;
    }).toList();

    // Sorting
    if (_selectedPriceSort == 'l2h') {
      filteredProps.sort((a, b) => a.price.compareTo(b.price));
    } else if (_selectedPriceSort == 'h2l') {
      filteredProps.sort((a, b) => b.price.compareTo(a.price));
    } else {
      filteredProps.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return filteredProps;
  }

  Widget _buildResultsContextBar(int totalCount, String locationText) {
    final categoryLabel =
        _activeCategoryTab == 'All' ? '' : '$_activeCategoryTab ';
    final bhkLabel = _activeBhkFilter != null ? '$_activeBhkFilter ' : '';
    final listingLabel =
        _activeListingTab == 'All' ? '' : 'for $_activeListingTab ';

    final titleText = _showShortlistedOnly
        ? 'Shortlisted Properties ($totalCount)'
        : '$bhkLabel${categoryLabel}Property ${listingLabel}in $locationText';

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Showing ${totalCount == 0 ? 0 : 1} - $totalCount of $totalCount',
                style: TextStyle(
                  color: PvTokens.muted(context),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                titleText,
                style: TextStyle(
                  color: PvTokens.ink(context),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Sort by:',
              style: TextStyle(
                color: PvTokens.muted(context),
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 176,
              child: NwDropdownField<String?>(
                value: _selectedPriceSort,
                showSearch: false,
                options: const [
                  NwDropdownOption<String?>(value: null, label: 'Relevance'),
                  NwDropdownOption<String?>(
                      value: 'l2h', label: 'Price: Low to High'),
                  NwDropdownOption<String?>(
                      value: 'h2l', label: 'Price: High to Low'),
                ],
                onChanged: (val) => setState(() => _selectedPriceSort = val),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHousingCard(
      PropertyModel p, UserModel? currentUser, PropertyMetadataModel? metadata) {
    final catNameLower = p.categoryName.toLowerCase();
    final propTypeNameLower = p.propertyTypeName.toLowerCase();
    final isCommercialOrLand = catNameLower.contains('commercial') ||
        catNameLower.contains('industrial') ||
        catNameLower.contains('land') ||
        catNameLower.contains('plot') ||
        propTypeNameLower.contains('office') ||
        propTypeNameLower.contains('showroom') ||
        propTypeNameLower.contains('shop') ||
        propTypeNameLower.contains('warehouse') ||
        propTypeNameLower.contains('factory');

    final bhkText = isCommercialOrLand
        ? (p.propertyTypeName.isNotEmpty ? p.propertyTypeName : p.categoryName)
        : (p.configurationName ?? '${p.bedrooms} BHK');
    final isRent = p.listingTypeName.toLowerCase().contains('rent');
    final priceStr = p.price >= 100000
        ? '₹ ${(p.price / 100000).toStringAsFixed(2)} L'
        : '₹ ${p.price.toStringAsFixed(0)}';
    final priceLabel = isRent ? '$priceStr /month' : priceStr;

    final locationFull = [
      if (p.areaName.isNotEmpty) p.areaName,
      if (p.cityName.isNotEmpty && !p.areaName.contains(p.cityName)) p.cityName,
    ].join(', ');

    final hasImages = p.images.isNotEmpty;
    final isShortlisted = _shortlistedPropertyIds.contains(p.id);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: CRMCard(
        padding: EdgeInsets.zero,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isNarrow = constraints.maxWidth < 650;

            Widget imageSection = Container(
              width: isNarrow ? double.infinity : 270,
              height: isNarrow ? 210 : 200,
              decoration: BoxDecoration(
                color: PvTokens.softBg(context),
                borderRadius: isNarrow
                    ? const BorderRadius.vertical(top: Radius.circular(12))
                    : const BorderRadius.horizontal(left: Radius.circular(12)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImages)
                    _PropertyImageSlider(
                      images: p.images,
                      onTap: () async {
                        await showCRMPropertyDrawer(context, p);
                        _loadShortlistedIds();
                      },
                    )
                  else
                    InkWell(
                      onTap: () async {
                        await showCRMPropertyDrawer(context, p);
                        _loadShortlistedIds();
                      },
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.home_work_outlined,
                                size: 42,
                                color: PvTokens.muted(context)
                                    .withValues(alpha: 0.45)),
                            const SizedBox(height: 6),
                            Text(
                              'No Photos',
                              style: TextStyle(
                                color: PvTokens.muted(context),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (p.isVerified)
                    Positioned(
                      top: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF047857),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified_rounded,
                                color: Colors.white, size: 12),
                            SizedBox(width: 4),
                            Text(
                              'Verified',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (hasImages)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '1/${p.images.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );

            Widget detailsSection = Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (p.createdByName.trim().isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: PvTokens.emeraldPillBg(context),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${_getInitials(p.createdByName)} ${p.createdByName.toUpperCase()}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.emeraldPillText(context),
                                ),
                              ),
                            ),
                          Text(
                            'ID: ${p.propertyCode}',
                            style: TextStyle(
                              fontSize: 11,
                              color: PvTokens.muted(context),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.title.isNotEmpty
                            ? p.title
                            : '$bhkText ${p.propertyTypeName} in $locationFull',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.ink(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 22,
                        runSpacing: 8,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                priceLabel,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              Text(
                                isRent ? 'Monthly rent' : 'Asking price',
                                style: TextStyle(
                                  color: PvTokens.muted(context),
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                          if (p.superBuiltupArea != null &&
                              p.superBuiltupArea! > 0)
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${p.superBuiltupArea!.toStringAsFixed(0)} Sq.Ft',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: PvTokens.ink(context),
                                  ),
                                ),
                                Text(
                                  'Built Up Area',
                                  style: TextStyle(
                                    color: PvTokens.muted(context),
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (p.floorNo != null && p.floorNo! > 0)
                                    ? ((p.totalFloor != null &&
                                            p.totalFloor! > 0)
                                        ? '${p.floorNo}th / ${p.totalFloor} Flr'
                                        : 'Floor ${p.floorNo}')
                                    : (p.configurationName ?? bhkText),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              Text(
                                (p.floorNo != null && p.floorNo! > 0)
                                    ? 'Floor / BHK'
                                    : 'Config',
                                style: TextStyle(
                                  color: PvTokens.muted(context),
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (p.amenities.isNotEmpty)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Amenities: ',
                              style: TextStyle(
                                color: PvTokens.muted(context),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                p.amenities.join(' • '),
                                style: TextStyle(
                                  color: PvTokens.ink(context),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        _getUpdatedTimeText(p),
                        style: TextStyle(
                          color: PvTokens.muted(context),
                          fontSize: 11,
                        ),
                      ),
                      Row(
                        children: [
                          Container(
                            height: 36,
                            width: 36,
                            decoration: BoxDecoration(
                              color: PvTokens.panelBg(context),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isShortlisted
                                    ? PvTokens.rose.withValues(alpha: 0.6)
                                    : PvTokens.line(context),
                              ),
                            ),
                            child: IconButton(
                              icon: Icon(
                                isShortlisted
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 18,
                                color: isShortlisted
                                    ? PvTokens.rose
                                    : PvTokens.muted(context),
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () => _toggleShortlist(p.id),
                            ),
                          ),
                          const SizedBox(width: 10),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: PvTokens.green,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 20, vertical: 10),
                            ),
                            onPressed: () async {
                              await showCRMPropertyDrawer(context, p);
                              _loadShortlistedIds();
                            },
                            child: const Text(
                              'Contact / View',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );

            if (isNarrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  imageSection,
                  detailsSection,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                imageSection,
                Expanded(child: detailsSection),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PropertyImageSlider extends StatelessWidget {
  final List<String> images;
  final VoidCallback onTap;

  const _PropertyImageSlider({required this.images, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      onTap: onTap,
      child: CrmNetworkImage(
        url: images.first,
        fit: BoxFit.cover,
        cacheLogicalWidth: 220,
        error: (_) => Container(
          color: Colors.grey.shade200,
          child: Icon(
            Icons.home_work_outlined,
            size: 36,
            color: Colors.grey.shade400,
          ),
        ),
      ),
    );
  }
}
