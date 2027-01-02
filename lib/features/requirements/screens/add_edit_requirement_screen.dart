import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/requirements_bloc.dart';
import '../models/requirement_model.dart';
import '../../properties/repository/properties_repository.dart';
import '../../properties/services/properties_service.dart';
import '../../properties/models/property_model.dart';
import '../../../core/design_system/crm_design_system.dart';
import '../../../core/storage/crm_draft_repository.dart';
import '../../owners/repository/owners_repository.dart';
import '../../owners/models/owner_model.dart';
import '../../requirements/repository/requirements_repository.dart';
import '../../../core/storage/repository_coordinator.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/models/user_model.dart';
import 'package:dio/dio.dart';
import '../../integration/services/integration_service.dart';
import '../../../core/storage/local_repositories.dart';
import '../../../core/design_system/widgets/app_status_snackbar.dart';

class AddEditRequirementScreen extends StatefulWidget {
  final RequirementModel? requirement;
  final VoidCallback onSaved;
  final bool isInline;
  final bool asPage;
  final VoidCallback? onClose;
  final String? initialListingTypeId;
  final String? initialListingTab;
  final int initialStep;

  const AddEditRequirementScreen({
    super.key,
    this.requirement,
    required this.onSaved,
    this.isInline = false,
    this.asPage = false,
    this.onClose,
    this.initialListingTypeId,
    this.initialListingTab,
    this.initialStep = 0,
  });

  @override
  State<AddEditRequirementScreen> createState() => _AddEditRequirementScreenState();
}

class _AddEditRequirementScreenState extends State<AddEditRequirementScreen> {
  final _formKey = GlobalKey<FormState>();
  final PropertiesRepository _propertiesRepository = PropertiesRepository();
  late PageController _pageController;
  int _activeStep = 0;
  bool _editingFromReview = false;

  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _budgetController = TextEditingController();
  final _minAreaController = TextEditingController();
  final _maxAreaController = TextEditingController();
  final _remarksController = TextEditingController();
  final _referralNameController = TextEditingController();

  String? _selectedCategoryId;
  String? _selectedLeadSource;
  String? _selectedTypeId;
  final List<String> _selectedTypeIds = [];
  List<LookupItem> _cities = [];
  String? _selectedConfigId;
  final List<String> _selectedConfigIds = [];
  String? _selectedListingTypeId;
  final List<String> _selectedFurnishingIds = [];
  final List<String> _selectedFacingIds = [];
  String _selectedStatus = "New";
  final List<String> _selectedAreaIds = [];
  String? _selectedLocationCityId;
  String _areaSearchQuery = '';
  String? _customerFoundMessage;
  bool _isSaved = false;

  bool _isLoadingMetadata = true;
  List<LookupItem> _categories = [];
  List<LookupItem> _types = [];
  List<LookupItem> _configurations = [];
  List<AreaLookup> _areas = [];
  List<LookupItem> _listingTypes = [];
  List<LookupItem> _furnishings = [];
  List<LookupItem> _facings = [];

  @override
  void initState() {
    super.initState();
    _activeStep = widget.initialStep;
    _pageController = PageController(initialPage: widget.initialStep);
    _mobileController.addListener(_handleMobileChange);
    _loadMetadata();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.requirement == null && CRMDraftRepository().hasDraft('requirement')) {
        _showRestoreDraftDialog();
      }
    });
  }

  @override
  void dispose() {
    _mobileController.removeListener(_handleMobileChange);
    _nameController.dispose();
    _mobileController.dispose();
    _emailController.dispose();
    _budgetController.dispose();
    _minAreaController.dispose();
    _maxAreaController.dispose();
    _remarksController.dispose();
    _referralNameController.dispose();
    _pageController.dispose();
    if (!_isSaved && widget.requirement == null) {
      _saveCurrentDraft();
    }
    super.dispose();
  }



  Future<void> _loadMetadata() async {
    try {
      final metadata = await _propertiesRepository.getPropertyMetadata();
      setState(() {
        _categories = metadata.categories;
        _types = metadata.types;
        _configurations = metadata.configurations;
        _areas = metadata.areas;
        _listingTypes = metadata.listingTypes;
        _furnishings = metadata.furnishings;
        _facings = metadata.facings;
        _cities = metadata.cities;
        
        if (widget.requirement == null) {
          if (_categories.isNotEmpty) {
            _selectedCategoryId = _categories.first.id;
            final firstCatTypes = _types.where((t) => t.categoryId == _selectedCategoryId && t.name.toLowerCase() != 'apartment').toList();
            if (firstCatTypes.isNotEmpty) {
              _selectedTypeId = firstCatTypes.first.id;
              _selectedTypeIds.add(firstCatTypes.first.id);
            }
          }
          if (_listingTypes.isNotEmpty) {
            if (widget.initialListingTypeId != null &&
                widget.initialListingTypeId!.isNotEmpty &&
                _listingTypes.any((lt) => lt.id == widget.initialListingTypeId)) {
              _selectedListingTypeId = widget.initialListingTypeId;
            } else if (widget.initialListingTab != null && widget.initialListingTab!.isNotEmpty) {
              final targetStr = widget.initialListingTab!.toLowerCase();
              final matched = _listingTypes.firstWhere(
                (lt) => lt.name.toLowerCase().contains(targetStr == 'rent' ? 'rent' : 'sale'),
                orElse: () => _listingTypes.first,
              );
              _selectedListingTypeId = matched.id;
            } else {
              _selectedListingTypeId = _listingTypes.first.id;
            }
          }
        } else {
          final req = widget.requirement!;
          _nameController.text = req.clientName;
          _mobileController.text = req.clientMobile;
          _emailController.text = req.metaCustomFields?['client_email']?.toString() ?? '';
          if (req.minBudget > 0 && req.maxBudget > 0 && req.minBudget != req.maxBudget) {
            _budgetController.text = '${CRMCurrencyFormatter.format(req.minBudget)} - ${CRMCurrencyFormatter.format(req.maxBudget)}';
          } else {
            final double avgBudget = req.minBudget == req.maxBudget ? req.minBudget : (req.minBudget + req.maxBudget) / 2;
            _budgetController.text = avgBudget > 0 ? CRMCurrencyFormatter.format(avgBudget) : '';
          }
          _minAreaController.text = req.minArea?.toStringAsFixed(0) ?? '';
          _maxAreaController.text = req.maxArea?.toStringAsFixed(0) ?? '';
          _remarksController.text = req.remarks ?? '';
          _selectedCategoryId = req.categoryId;
          _selectedTypeId = req.propertyTypeId;
          _selectedTypeIds.addAll(req.propertyTypeIds);
          if (_selectedTypeIds.isEmpty && req.propertyTypeId.isNotEmpty) {
            _selectedTypeIds.add(req.propertyTypeId);
          }
          if ((_selectedTypeId == null || _selectedTypeId!.isEmpty) && _types.isNotEmpty) {
            final targetType = (req.propertyTypeName.isNotEmpty && req.propertyTypeName != 'Unknown')
                ? req.propertyTypeName
                : (req.metaCustomFields?['property_field'] is List && (req.metaCustomFields!['property_field'] as List).isNotEmpty
                    ? (req.metaCustomFields!['property_field'] as List).first?.toString() ?? ''
                    : (req.metaCustomFields?['property_type']?.toString() ?? ''));
            if (targetType.isNotEmpty) {
              final matched = _types.where((t) => t.name.toLowerCase().trim() == targetType.toLowerCase().trim()).firstOrNull;
              if (matched != null) {
                _selectedTypeId = matched.id;
                if (!_selectedTypeIds.contains(matched.id)) {
                  _selectedTypeIds.add(matched.id);
                }
              }
            }
          }
          _canonicalizeSelectedPropertyTypes(_getFilteredTypes());
          _selectedConfigId = req.configurationId;
          _selectedConfigIds.addAll(req.configurationIds);
          if (_selectedConfigIds.isEmpty && req.configurationId != null) {
            _selectedConfigIds.add(req.configurationId!);
          }
          if (_selectedConfigIds.isEmpty) {
            final targetConfig = (req.configurationName != null && req.configurationName!.isNotEmpty)
                ? req.configurationName!
                : (req.metaCustomFields?['configuration']?.toString() ?? '');
            if (targetConfig.isNotEmpty) {
              final parts = targetConfig
                  .split(RegExp(r'[,/|]'))
                  .map((p) => p.trim().toLowerCase())
                  .where((p) => p.isNotEmpty)
                  .toList();
              for (final cfg in _configurations) {
                final cfgLower = cfg.name.trim().toLowerCase();
                if (parts.any((p) => p == cfgLower || p.replaceAll(' ', '') == cfgLower.replaceAll(' ', ''))) {
                  _selectedConfigIds.add(cfg.id);
                  _selectedConfigId ??= cfg.id;
                }
              }
            }
          }
          if (req.listingTypeId != null && req.listingTypeId != 'Unknown' && req.listingTypeId!.isNotEmpty) {
            _selectedListingTypeId = req.listingTypeId;
          } else if (_listingTypes.isNotEmpty) {
            _selectedListingTypeId = _listingTypes.first.id;
          }
          _selectedFurnishingIds.addAll(req.furnishingIds);
          _selectedFacingIds.addAll(req.facingIds);
          
          _selectedStatus = req.status;

          if (req.isAllAreas && _areas.isNotEmpty) {
            _selectedAreaIds.clear();
            _selectedAreaIds.addAll(_areas.map((a) => a.id));
          } else {
            for (final id in req.areaIds) {
              if (!_selectedAreaIds.contains(id)) {
                _selectedAreaIds.add(id);
              }
            }
            if (_selectedAreaIds.isEmpty && req.metaCustomFields?['target_area_ids'] is List) {
              for (final id in (req.metaCustomFields!['target_area_ids'] as List)) {
                final sId = id?.toString();
                if (sId != null && sId.isNotEmpty && !_selectedAreaIds.contains(sId)) {
                  _selectedAreaIds.add(sId);
                }
              }
            }
            if (_selectedAreaIds.isEmpty && req.areaNames.isNotEmpty) {
              for (final name in req.areaNames) {
                final matched = _areas.where((a) => a.name.toLowerCase().trim() == name.toLowerCase().trim()).firstOrNull;
                if (matched != null && !_selectedAreaIds.contains(matched.id)) {
                  _selectedAreaIds.add(matched.id);
                }
              }
            }
            if (_selectedAreaIds.isEmpty && _areas.isNotEmpty) {
              final loc = (req.metaCustomFields?['locality']?.toString() ?? req.displayAreasText).toLowerCase().trim();
              if (loc.isNotEmpty && loc != 'all areas') {
                for (final a in _areas) {
                  if (loc.contains(a.name.toLowerCase().trim())) {
                    _selectedAreaIds.add(a.id);
                  }
                }
              }
            }
          }
          _selectedLeadSource = req.leadSource;
          _referralNameController.text = req.referralName ?? '';
        }

        _ensureLocationCity();
        _isLoadingMetadata = false;
      });
      if (widget.initialStep > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients && _activeStep != _pageController.page?.round()) {
            _pageController.jumpToPage(_activeStep);
          }
        });
      }
    } catch (e) {
      setState(() {
        _isLoadingMetadata = false;
      });
    }
  }

  void _showAddAreaDialog() {
    if (_cities.isEmpty) {
      AppStatusSnackBar.show(
        context,
        message: 'No cities available. Please add a city first.',
        isSuccess: false,
      );
      return;
    }

    String? dialogSelectedCityId = _cities.first.id;
    final nameController = TextEditingController();
    final pincodeController = TextEditingController();
    bool isFetching = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          Future<void> lookupPincode(String pincode) async {
            setState(() => isFetching = true);
            try {
              final dio = Dio();
              final response = await dio.get('https://api.postalpincode.in/pincode/$pincode');
              if (response.statusCode == 200 && response.data is List && response.data.isNotEmpty) {
                final data = response.data[0] as Map<String, dynamic>;
                final status = data['Status']?.toString();
                final postOffices = data['PostOffice'] as List?;
                if (status == 'Success' && postOffices != null && postOffices.isNotEmpty) {
                  final firstOffice = postOffices[0] as Map<String, dynamic>;
                  final name = firstOffice['Name']?.toString() ?? '';
                  if (name.isNotEmpty) {
                    nameController.text = name;
                  }
                }
              }
            } catch (_) {
              // Fail silently
            } finally {
              setState(() => isFetching = false);
            }
          }

          return AlertDialog(
            backgroundColor: CRMColors.cardBgOf(context),
            title: const Text('Add New Area'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: dialogSelectedCityId,
                  decoration: const InputDecoration(labelText: 'City *'),
                  items: _cities.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                  onChanged: (v) => setState(() => dialogSelectedCityId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Area Name *'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: pincodeController,
                  decoration: InputDecoration(
                    labelText: 'Pincode (6 Digits) *',
                    suffixIcon: isFetching
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : null,
                  ),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  onChanged: (v) {
                    final pincode = v.trim();
                    if (pincode.length == 6 && !isFetching) {
                      lookupPincode(pincode);
                    }
                  },
                  onSubmitted: (v) {
                    final pincode = v.trim();
                    if (pincode.length == 6 && !isFetching) {
                      lookupPincode(pincode);
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                child: const Text('Cancel'),
                onPressed: () => Navigator.pop(ctx),
              ),
              TextButton(
                child: const Text('Add'),
                onPressed: () async {
                  final name = nameController.text.trim();
                  final pincode = pincodeController.text.trim();
                  if (name.isNotEmpty && pincode.isNotEmpty && dialogSelectedCityId != null) {
                    try {
                      final service = PropertiesService();
                      final result = await service.createArea(dialogSelectedCityId!, name, pincode);
                      final AreaLookup newArea = AreaLookup(
                        id: result['data']['area']['id'],
                        name: result['data']['area']['area_name'],
                        cityId: result['data']['area']['city_id'],
                        pincode: result['data']['area']['pincode'],
                      );
                      this.setState(() {
                        _areas.add(newArea);
                        _selectedAreaIds.add(newArea.id);
                        if (newArea.cityId.isNotEmpty) {
                          _selectedLocationCityId = newArea.cityId;
                        }
                      });
                      if (mounted) Navigator.pop(ctx);
                    } catch (e) {
                      AppStatusSnackBar.show(
                        context,
                        message: 'Failed to add area: $e',
                        isSuccess: false,
                      );
                    }
                  }
                },
              ),
            ],
          );
        },
      ),
    );
  }

  void _saveCurrentDraft() {
    if (widget.requirement != null) return;
    final draftData = {
      'activeStep': _activeStep,
      'clientName': _nameController.text,
      'clientMobile': _mobileController.text,
      'clientEmail': _emailController.text,
      'category_id': _selectedCategoryId,
      'property_type_id': _selectedTypeId,
      'property_type_ids': _selectedTypeIds,
      'configuration_id': _selectedConfigId,
      'configuration_ids': _selectedConfigIds,
      'listing_type_id': _selectedListingTypeId,
      'budget': _budgetController.text,
      'minArea': _minAreaController.text,
      'maxArea': _maxAreaController.text,
      'remarks': _remarksController.text,
      'leadSource': _selectedLeadSource,
      'referralName': _referralNameController.text,
      'status': _selectedStatus,
      'areaIds': _selectedAreaIds,
      'location_city_id': _selectedLocationCityId,
      'furnishings': _selectedFurnishingIds,
      'facings': _selectedFacingIds,
    };
    CRMDraftRepository().saveDraft('requirement', draftData);
  }

  void _showRestoreDraftDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: CRMColors.cardBg,
        title: Text('Restore Unsaved Draft?', style: TextStyle(color: CRMColors.textOf(ctx))),
        content: Text('We found an unsaved draft from your previous session. Would you like to restore it?', style: TextStyle(color: CRMColors.textSecondaryOf(ctx))),
        actions: [
          TextButton(
            child: const Text('Discard'),
            onPressed: () {
              CRMDraftRepository().clearDraft('requirement');
              Navigator.pop(ctx);
            },
          ),
          TextButton(
            child: const Text('Restore'),
            onPressed: () {
              final draft = CRMDraftRepository().getDraft('requirement');
              if (draft != null) {
                setState(() {
                  _activeStep = draft['activeStep'] ?? 0;
                  _nameController.text = draft['clientName'] ?? '';
                  _mobileController.text = draft['clientMobile'] ?? '';
                  _emailController.text = draft['clientEmail'] ?? '';
                  _selectedCategoryId = draft['category_id'];
                  _selectedTypeId = draft['property_type_id'];
                  final List<String> types = List<String>.from(draft['property_type_ids'] ?? []);
                  _selectedTypeIds.clear();
                  _selectedTypeIds.addAll(types);
                  _selectedConfigId = draft['configuration_id'];
                  final List<String> configs = List<String>.from(draft['configuration_ids'] ?? []);
                  _selectedConfigIds.clear();
                  _selectedConfigIds.addAll(configs);
                  _selectedListingTypeId = draft['listing_type_id'];
                  _budgetController.text = draft['budget'] ?? '';
                  _minAreaController.text = draft['minArea'] ?? '';
                  _maxAreaController.text = draft['maxArea'] ?? '';
                  _remarksController.text = draft['remarks'] ?? '';
                  _selectedLeadSource = draft['leadSource'];
                  _referralNameController.text = draft['referralName'] ?? '';
                  _selectedStatus = draft['status'] ?? 'New';
                  
                  final List<String> areas = List<String>.from(draft['areaIds'] ?? []);
                  _selectedAreaIds.clear();
                  _selectedAreaIds.addAll(areas);
                  final draftCityId = draft['location_city_id']?.toString();
                  if (draftCityId != null && draftCityId.isNotEmpty) {
                    _selectedLocationCityId = draftCityId;
                  }
                  _ensureLocationCity();
                  _selectedFurnishingIds.clear();
                  _selectedFurnishingIds.addAll(List<String>.from(draft['furnishings'] ?? []));
                  _selectedFacingIds.clear();
                  _selectedFacingIds.addAll(List<String>.from(draft['facings'] ?? []));
                });
                if (_pageController.hasClients) {
                  _pageController.jumpToPage(_activeStep);
                }
              }
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _handleMobileChange() {
    _onMobileChanged(_mobileController.text);
  }

  Future<void> _onMobileChanged(String mobile) async {
    if (mobile.length < 10) {
      setState(() {
        _customerFoundMessage = null;
      });
      return;
    }
    
    // 1. Search Owners repository
    try {
      final owners = await OwnersRepository().getOwners();
      final cleanMobile = mobile.replaceAll(RegExp(r'\D'), '');
      final matchedOwner = owners.firstWhere(
        (o) => o.mobile.replaceAll(RegExp(r'\D'), '').contains(cleanMobile),
        orElse: () => OwnerModel(id: '', name: '', mobile: '', email: '', createdAt: DateTime.now()),
      );
      
      if (matchedOwner.id.isNotEmpty) {
        setState(() {
          _nameController.text = matchedOwner.name;
          _customerFoundMessage = "🟢 Found in Contacts: ${matchedOwner.name}";
        });
        return;
      }
    } catch (_) {}
    
    // 2. Search existing local requirements
    try {
      final reqs = await RequirementsRepository().getRequirements();
      final cleanMobile = mobile.replaceAll(RegExp(r'\D'), '');
      final matchedReq = reqs.firstWhere(
        (r) => r.clientMobile.replaceAll(RegExp(r'\D'), '').contains(cleanMobile),
        orElse: () => RequirementModel(
          id: '', clientName: '', clientMobile: '', categoryId: '', categoryName: '',
          propertyTypeId: '', propertyTypeName: '', minBudget: 0, maxBudget: 0,
          areaIds: [], areaNames: [], status: '', createdAt: DateTime.now()
        ),
      );
      
      if (matchedReq.id.isNotEmpty) {
        setState(() {
          _nameController.text = matchedReq.clientName;
          _customerFoundMessage = "🔵 Found in Requirements: ${matchedReq.clientName}";
        });
        return;
      }
    } catch (_) {}
    
    setState(() {
      _customerFoundMessage = null;
    });
  }

  List<LookupItem> _getFilteredTypes() {
    if (_selectedCategoryId == null) return [];
    return _types
        .where((t) => t.categoryId == _selectedCategoryId && t.name.toLowerCase() != 'apartment')
        .toList();
  }

  bool _isApartmentOrFlatLabel(String raw) {
    final n = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    if (n.isEmpty) return false;
    if (n.contains('apartment') || n.contains('flat')) return true;
    final tokens = n.split(' ');
    return tokens.contains('apt') || tokens.contains('apts') || tokens.contains('flats');
  }

  void _canonicalizeSelectedPropertyTypes(List<LookupItem> filteredTypes) {
    if (_selectedTypeIds.isEmpty &&
        _selectedTypeId != null &&
        _selectedTypeId!.trim().isNotEmpty) {
      _selectedTypeIds.add(_selectedTypeId!);
    }
    if (filteredTypes.isEmpty) {
      _selectedTypeIds.clear();
      _selectedTypeId = null;
      return;
    }

    LookupItem? flatType;
    for (final t in filteredTypes) {
      if (t.name.toLowerCase().trim() == 'flat' || _isApartmentOrFlatLabel(t.name)) {
        flatType = t;
        break;
      }
    }

    final next = <String>[];
    for (final id in List<String>.from(_selectedTypeIds)) {
      if (filteredTypes.any((t) => t.id == id)) {
        if (!next.contains(id)) next.add(id);
        continue;
      }
      LookupItem? original;
      for (final t in _types) {
        if (t.id == id) {
          original = t;
          break;
        }
      }
      if (original != null && _isApartmentOrFlatLabel(original.name) && flatType != null) {
        if (!next.contains(flatType.id)) next.add(flatType.id);
      }
    }

    _selectedTypeIds
      ..clear()
      ..addAll(next);
    _selectedTypeId = _selectedTypeIds.isNotEmpty ? _selectedTypeIds.first : null;
  }

  List<LookupItem> _getFilteredConfigs() {
    if (_selectedCategoryId == null) return [];
    return _configurations.where((c) => c.categoryId == _selectedCategoryId).toList();
  }

  bool _validateStatusTransition(String newStatus) {
    return true;
  }

  void _submitForm() async {
    if (_nameController.text.trim().isEmpty || _mobileController.text.trim().isEmpty) {
      _jumpToStep(0);
      AppStatusSnackBar.show(
        context,
        message: "Please fill Customer Name and Mobile.",
        isSuccess: false,
      );
      return;
    }

    if (_selectedListingTypeId == null) {
      _jumpToStep(1);
      AppStatusSnackBar.show(
        context,
        message: "Please select a Listing Type (Rent or Re-Sale).",
        isSuccess: false,
      );
      return;
    }

    if (_selectedCategoryId == null || _selectedTypeId == null) {
      _jumpToStep(2);
      AppStatusSnackBar.show(
        context,
        message: "Please select a Category and Property Type.",
        isSuccess: false,
      );
      return;
    }

    if (_selectedAreaIds.isEmpty) {
      _jumpToStep(3);
      AppStatusSnackBar.show(
        context,
        message: "Please select at least one Target Area.",
        isSuccess: false,
      );
      return;
    }

    if (_budgetController.text.isEmpty) {
      _jumpToStep(4);
      AppStatusSnackBar.show(
        context,
        message: "Please enter a Target Budget.",
        isSuccess: false,
      );
      return;
    }

    final clientName = _nameController.text.trim().toLowerCase();
    final clientMobile = _mobileController.text.trim().toLowerCase();

    if (clientName.isNotEmpty && clientMobile.isNotEmpty) {
      try {
        final allReqs = await RepositoryCoordinator().requirementLocal.getRequirements();
        final isDuplicate = allReqs.any((r) =>
          r.id != widget.requirement?.id &&
          r.clientName.toLowerCase() == clientName &&
          r.clientMobile == clientMobile
        );
        if (isDuplicate) {
          if (mounted) {
            final proceed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.card)),
                backgroundColor: CRMColors.surfaceElevatedOf(context),
                title: Text('Duplicate Requirement Detected', style: CRMTypography.sectionTitle),
                content: Text(
                  'A requirement for client "${_nameController.text}" with mobile number "${_mobileController.text}" already exists.\n\nAre you sure you want to save this duplicate requirement?',
                  style: CRMTypography.body,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Save Anyway'),
                  ),
                ],
              ),
            );
            if (proceed != true) return;
          }
        }
      } catch (e) {
        print("⚠️ [DUPLICATE CHECK ERROR] $e");
      }
    }

    final cat = _categories.firstWhere(
      (c) => c.id == _selectedCategoryId,
      orElse: () => LookupItem(id: '', name: 'N/A'),
    );
    final type = _types.firstWhere(
      (t) => t.id == _selectedTypeId,
      orElse: () => LookupItem(id: '', name: 'N/A'),
    );
    final typeNames = _selectedTypeIds.map((id) {
      final match = _types.firstWhere((t) => t.id == id, orElse: () => LookupItem(id: id, name: id));
      return match.name;
    }).where((n) => n.isNotEmpty && n != 'N/A').toList();
    final configNames = _selectedConfigIds.map((id) {
      final match = _configurations.firstWhere((c) => c.id == id, orElse: () => LookupItem(id: id, name: id));
      return match.name;
    }).toList();
    final listingType = _listingTypes.firstWhere(
      (lt) => lt.id == _selectedListingTypeId,
      orElse: () => LookupItem(id: '', name: 'N/A'),
    );

    final bool isAllAreasSelected = _areas.length > 5 && _selectedAreaIds.length >= _areas.length;
    final selectedCity = _cities.where((c) => c.id == _selectedLocationCityId).firstOrNull;

    final List<String> areaNames = isAllAreasSelected
        ? ['All Areas']
        : _selectedAreaIds.map((id) {
            final match = _areas.where((a) => a.id == id).firstOrNull;
            if (match != null && match.name.isNotEmpty && match.name != id) {
              return match.name;
            }
            final lookupName = LookupLocalRepository.getLookupNameSync(id);
            return (lookupName != null && lookupName.trim().isNotEmpty) ? lookupName.trim() : id;
          }).toList();

    final authState = context.read<AuthBloc>().state;
    UserModel? currentUser;
    if (authState is Authenticated) {
      currentUser = authState.user;
    }

    final parsedRange = IntegrationService.parseBudgetRange(_budgetController.text);
    double minBudget = 0.0;
    double maxBudget = 0.0;
    if (parsedRange.minBudget > 0 || parsedRange.maxBudget > 0) {
      minBudget = parsedRange.minBudget;
      maxBudget = parsedRange.maxBudget;
    } else {
      final budgetVal = CRMCurrencyFormatter.parse(_budgetController.text);
      minBudget = budgetVal * 0.8;
      maxBudget = budgetVal * 1.2;
    }

    final userRole = (currentUser?.role ?? '').toLowerCase();
    final bool isAdminOrTelecaller = userRole == 'admin' || userRole == 'super admin' || userRole == 'telecaller';

    final String? defaultAssignedTo = widget.requirement?.assignedTo ??
        (!isAdminOrTelecaller && currentUser != null ? currentUser.id : null);
    final String? defaultAssigneeName = widget.requirement?.assigneeName ??
        (!isAdminOrTelecaller && currentUser != null ? currentUser.fullName : null);

    final bool isCreatingNew = widget.requirement == null || widget.requirement!.id.isEmpty;
    final bool isPreviouslyManual = widget.requirement?.isManuallyAdded == true;
    final bool shouldMarkManual = isCreatingNew || isPreviouslyManual;

    final req = RequirementModel(
      id: widget.requirement?.id ?? '',
      clientName: _nameController.text.trim(),
      clientMobile: _mobileController.text.trim(),
      categoryId: _selectedCategoryId ?? '',
      categoryName: cat.name,
      propertyTypeId: _selectedTypeId ?? '',
      propertyTypeName: typeNames.isNotEmpty ? typeNames.join(', ') : type.name,
      propertyTypeIds: _selectedTypeIds,
      configurationId: _selectedConfigId,
      configurationIds: _selectedConfigIds,
      configurationName: configNames.isNotEmpty ? configNames.join(', ') : null,
      listingTypeId: _selectedListingTypeId,
      listingTypeName: listingType.id.isNotEmpty ? listingType.name : null,
      minBudget: minBudget,
      maxBudget: maxBudget,
      minArea: double.tryParse(_minAreaController.text),
      maxArea: double.tryParse(_maxAreaController.text),
      areaIds: _selectedAreaIds,
      areaNames: areaNames,
      remarks: _remarksController.text.trim().isEmpty ? null : _remarksController.text.trim(),
      notes: widget.requirement?.notes,
      leadSource: (_selectedLeadSource != null && _selectedLeadSource!.trim().isNotEmpty)
          ? _selectedLeadSource
          : (isCreatingNew ? 'Manual' : widget.requirement?.leadSource),
      referralName: _selectedLeadSource?.toLowerCase() == 'referral' ? _referralNameController.text.trim() : null,
      status: widget.requirement?.status ?? _selectedStatus,
      createdAt: widget.requirement?.createdAt ?? DateTime.now(),
      furnishingIds: _selectedFurnishingIds,
      facingIds: _selectedFacingIds,
      adminId: widget.requirement?.adminId ?? (currentUser?.role == 'Admin' ? currentUser?.id : currentUser?.adminId),
      creatorName: widget.requirement?.creatorName ?? currentUser?.fullName,
      createdBy: widget.requirement?.createdBy ?? currentUser?.id,
      assignedTo: defaultAssignedTo,
      assigneeName: defaultAssigneeName,
      metaLeadId: widget.requirement?.metaLeadId,
      metaPageId: widget.requirement?.metaPageId,
      metaFormId: widget.requirement?.metaFormId,
      metaCampaignId: widget.requirement?.metaCampaignId,
      metaCampaignName: widget.requirement?.metaCampaignName,
      metaAdsetId: widget.requirement?.metaAdsetId,
      metaAdsetName: widget.requirement?.metaAdsetName,
      metaAdId: widget.requirement?.metaAdId,
      metaAdName: widget.requirement?.metaAdName,
      metaCustomFields: {
        ...(widget.requirement?.metaCustomFields ?? {}),
        if (shouldMarkManual) 'is_manually_added': true,
        if (isCreatingNew) 'created_via': 'add_lead',
        if (isCreatingNew) 'entry_source': 'manual',
        if (_emailController.text.trim().isNotEmpty) 'client_email': _emailController.text.trim(),
        if (isCreatingNew && currentUser?.role != null)
          'created_by_role': currentUser!.role,
        'target_area_ids': _selectedAreaIds,
        'target_area_names': areaNames,
        if (selectedCity != null) 'city': selectedCity.name,
        if (selectedCity != null) 'city_name': selectedCity.name,
        if (selectedCity != null) 'city_id': selectedCity.id,
        if (_selectedAreaIds.isNotEmpty) 'match_engine_status': 'READY',
        if (isAllAreasSelected) 'is_all_areas': true,
        if (!isAllAreasSelected) 'is_all_areas': false,
      },
    );

    _isSaved = true;
    CRMDraftRepository().clearDraft('requirement');

    if (widget.requirement == null) {
      context.read<RequirementsBloc>().add(CreateRequirementEvent(req));
    } else {
      context.read<RequirementsBloc>().add(UpdateRequirementEvent(req));
    }

    widget.onSaved();
    _closeForm();
  }

  void _closeForm() {
    if (widget.asPage) {
      widget.onClose?.call();
      return;
    }
    Navigator.pop(context);
  }

  void _nextStep() {
    if (_formKey.currentState!.validate()) {
      if (_activeStep < 6) {
        setState(() {
          _activeStep++;
        });
        _pageController.nextPage(
          duration: CRMMotion.pageTransition,
          curve: CRMMotion.easeInOut,
        );
      } else {
        _submitForm();
      }
    }
  }

  void _prevStep() {
    if (_activeStep > 0) {
      setState(() {
        _activeStep--;
      });
      _pageController.previousPage(
        duration: CRMMotion.pageTransition,
        curve: CRMMotion.easeInOut,
      );
    }
  }

  void _cancelForm() {
    _saveCurrentDraft();
    _closeForm();
  }

  void _editFromReview(int step) {
    setState(() => _editingFromReview = true);
    _jumpToStep(step);
  }

  void _finishReviewEdit() {
    _saveCurrentDraft();
    setState(() {
      _editingFromReview = false;
      _activeStep = 6;
    });
    _pageController.animateToPage(
      6,
      duration: CRMMotion.pageTransition,
      curve: CRMMotion.easeInOut,
    );
  }

  void _jumpToStep(int step) {
    final returningToReview = _editingFromReview && step == 6;
    if (step > _activeStep && !returningToReview) {
      if (!_formKey.currentState!.validate()) {
        return;
      }
    }
    setState(() {
      _activeStep = step;
      if (step == 6) _editingFromReview = false;
    });
    _pageController.animateToPage(
      step,
      duration: CRMMotion.pageTransition,
      curve: CRMMotion.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingMetadata) {
      if (widget.asPage) {
        return const Center(child: CircularProgressIndicator());
      }
      return const Dialog(
        child: Padding(
          padding: EdgeInsets.all(CRMSpacing.xl),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(width: CRMSpacing.m),
              Text("Loading parameters..."),
            ],
          ),
        ),
      );
    }

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 700;

    final filteredTypes = _getFilteredTypes();
    _canonicalizeSelectedPropertyTypes(filteredTypes);
    final filteredConfigs = _getFilteredConfigs();
    _selectedConfigIds.retainWhere((id) => filteredConfigs.any((c) => c.id == id));
    if (_selectedConfigId != null && !filteredConfigs.any((c) => c.id == _selectedConfigId)) {
      _selectedConfigId = null;
    }

    final formContent = Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header (only if not inline)
          if (!widget.isInline && !widget.asPage) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.requirement != null ? "Edit Lead" : "Add Lead",
                  style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(context)),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _closeForm,
                ),
              ],
            ),
            const SizedBox(height: CRMSpacing.s),
          ] else if (!widget.asPage) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Edit Lead Details",
                  style: CRMTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold, color: CRMColors.textOf(context)),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: _closeForm,
                ),
              ],
            ),
            const SizedBox(height: CRMSpacing.xs),
          ],
          
          Expanded(
            child: isMobile
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLeadStepRail(horizontal: true),
                      const SizedBox(height: 8),
                      Expanded(child: _leadPage(filteredTypes, filteredConfigs)),
                      _buildLeadFooter(),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 248,
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: CRMColors.cardBgOf(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: CRMColors.borderOf(context)),
                        ),
                        child: _buildLeadStepRail(horizontal: false),
                      ),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: CRMColors.cardBgOf(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: CRMColors.borderOf(context)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: _leadPage(filteredTypes, filteredConfigs)),
                              _buildLeadFooter(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );

    final container = Container(
      width: isMobile ? double.infinity : 980,
      height: widget.isInline ? 520 : 720,
      padding: EdgeInsets.fromLTRB(isMobile ? 12 : 16, 12, isMobile ? 12 : 16, 12),
      child: formContent,
    );

    if (widget.asPage) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildAddLeadPageHeader(),
          const SizedBox(height: 16),
          Expanded(child: formContent),
        ],
      );
    }

    if (widget.isInline) {
      return container;
    }

    return Dialog(
      backgroundColor: CRMColors.cardBgOf(context),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.l)),
      child: container,
    );
  }

  static const List<List<String>> _leadSteps = [
    ['Customer', 'Name & mobile'],
    ['Type', 'Rent or buy, home or office'],
    ['Preferences', 'BHK, furnishing, move-in'],
    ['Location', 'Areas they want'],
    ['Budget', 'Monthly rent or price'],
    ['Notes', 'Source, owner, remarks'],
    ['Review', 'Check and save'],
  ];

  Widget _leadPage(List<LookupItem> filteredTypes, List<LookupItem> filteredConfigs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
      child: PageView(
      controller: _pageController,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _buildStep1Customer(),
        _buildStep2Type(),
        _buildStep3Preference(filteredTypes, filteredConfigs),
        _buildStep4Location(),
        _buildStep5BudgetAndArea(),
        _buildStep6Notes(),
        _buildStep7Review(),
      ],
    ),
    );
  }

  Widget _leadStepHeading(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: CRMColors.textOf(context),
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(fontSize: 13, color: CRMColors.textSecondaryOf(context), height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _buildLeadStepRail({required bool horizontal}) {
    final steps = List.generate(_leadSteps.length, (index) {
      final isCurrent = index == _activeStep;
      final isPassed = index < _activeStep;
      final title = _leadSteps[index][0];
      final sub = _leadSteps[index][1];
      final green = CRMColors.primaryOf(context);
      return Padding(
        padding: EdgeInsets.only(right: horizontal ? 6 : 0, bottom: horizontal ? 0 : 2),
        child: Material(
          color: isCurrent ? green.withValues(alpha: 0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => _jumpToStep(index),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Row(
                mainAxisSize: horizontal ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCurrent
                          ? green
                          : isPassed
                              ? green.withValues(alpha: 0.12)
                              : CRMColors.backgroundOf(context),
                    ),
                    child: Text(
                      isPassed && !isCurrent ? '✓' : '${index + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isCurrent
                            ? Colors.white
                            : isPassed
                                ? green
                                : CRMColors.textSecondaryOf(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  horizontal
                      ? Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                            color: isCurrent ? green : CRMColors.textOf(context),
                          ),
                        )
                      : Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                                  color: isCurrent ? green : CRMColors.textOf(context),
                                ),
                              ),
                              Text(
                                sub,
                                style: TextStyle(fontSize: 11.5, color: CRMColors.textSecondaryOf(context)),
                              ),
                            ],
                          ),
                        ),
                ],
              ),
            ),
          ),
        ),
      );
    });

    if (horizontal) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: steps),
      );
    }
    return ListView(padding: EdgeInsets.zero, children: steps);
  }

  Widget _buildLeadFooter() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF18213B) : const Color(0xFFF9FAFB),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
        border: Border(top: BorderSide(color: CRMColors.borderOf(context))),
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          Text(
            'Step ${_activeStep + 1} of 7',
            style: TextStyle(fontSize: 12, color: CRMColors.textSecondaryOf(context)),
          ),
          const SizedBox(width: 10),
          _leadFootButton(label: 'Cancel', onTap: _cancelForm),
          const Spacer(),
          if (widget.requirement != null && _activeStep != 6) ...[
            _leadFootButton(label: 'Save Changes', onTap: _submitForm),
            const SizedBox(width: 8),
          ],
          if (_activeStep > 0) ...[
            _leadFootButton(label: '← Back', onTap: _prevStep),
            const SizedBox(width: 8),
          ],
          _leadFootButton(
            label: _editingFromReview && _activeStep != 6
                ? 'Done'
                : (_activeStep == 6 ? '✓ Save lead' : 'Next →'),
            onTap: _editingFromReview && _activeStep != 6 ? _finishReviewEdit : _nextStep,
            primary: true,
          ),
        ],
      ),
    );
  }

  Widget _leadFootButton({
    required String label,
    required VoidCallback onTap,
    bool primary = false,
  }) {
    final green = CRMColors.primaryOf(context);
    return Material(
      color: primary ? green : CRMColors.cardBgOf(context),
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: primary ? green : CRMColors.borderOf(context)),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: primary ? Colors.white : CRMColors.textOf(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddLeadPageHeader() {
    final green = CRMColors.primaryOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            InkWell(
              onTap: _closeForm,
              child: Text(
                'Leads',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: green),
              ),
            ),
            Text(
              ' / Add lead',
              style: TextStyle(fontSize: 12.5, color: CRMColors.textSecondaryOf(context)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Add lead',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: CRMColors.textOf(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Seven short steps. You can jump back to any step before saving.',
                    style: TextStyle(fontSize: 13, color: CRMColors.textSecondaryOf(context)),
                  ),
                ],
              ),
            ),
            _leadFootButton(
              label: 'Save as draft',
              onTap: () {
                _saveCurrentDraft();
                AppStatusSnackBar.show(
                  context,
                  message: '✓ Draft saved — it will be here next time',
                  isSuccess: true,
                );
              },
            ),
          ],
        ),
      ],
    );
  }

  // --- STEPS ---

  Widget _buildStep1Customer() {
    final phone = CRMPhoneField(
      controller: _mobileController,
      labelText: 'Client mobile *',
      isRequired: true,
    );
    final name = CRMTextField(
      controller: _nameController,
      labelText: 'Client name *',
      hintText: 'Full name',
      validator: (v) => v == null || v.trim().isEmpty ? 'Client name required' : null,
    );
    final email = CRMTextField(
      controller: _emailController,
      labelText: 'Email (optional)',
      hintText: 'name@email.com',
    );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leadStepHeading('1. Customer', 'Name & mobile'),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    phone,
                    const SizedBox(height: 14),
                    name,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: phone),
                  const SizedBox(width: 12),
                  Expanded(child: name),
                ],
              );
            },
          ),
          if (_customerFoundMessage != null) ...[
            const SizedBox(height: CRMSpacing.xs),
            Text(
              _customerFoundMessage!,
              style: CRMTypography.caption.copyWith(color: CRMColors.primary, fontWeight: FontWeight.bold),
            ),
          ],
          const SizedBox(height: 14),
          email,
        ],
      ),
    );
  }

  Widget _buildStep2Type() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leadStepHeading('2. Type', 'Rent or buy, home or office'),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    final rentType = _listingTypes.firstWhere(
                      (lt) => lt.name.toLowerCase().contains('rent'),
                      orElse: () => LookupItem(id: 'rent', name: 'Rent'),
                    );
                    setState(() {
                      _selectedListingTypeId = rentType.id;
                    });
                  },
                  child: Container(
                    height: 100,
                    decoration: BoxDecoration(
                      color: (_selectedListingTypeId != null &&
                              _listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('rent'))
                          ? CRMColors.primary.withValues(alpha: 0.1)
                          : CRMColors.backgroundOf(context),
                      borderRadius: BorderRadius.circular(CRMBorderRadius.m),
                      border: Border.all(
                        color: (_selectedListingTypeId != null &&
                                _listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('rent'))
                            ? CRMColors.primary
                            : CRMColors.borderOf(context),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.vpn_key_rounded,
                            color: (_selectedListingTypeId != null &&
                                    _listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('rent'))
                                ? CRMColors.primary
                                : CRMColors.textSecondaryOf(context)),
                        const SizedBox(height: 8),
                        Text("For Rent", style: CRMTypography.body.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: CRMSpacing.m),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    final saleType = _listingTypes.firstWhere(
                      (lt) => lt.name.toLowerCase().contains('sale') || lt.name.toLowerCase().contains('resale'),
                      orElse: () => LookupItem(id: 'resale', name: 'Re-Sale'),
                    );
                    setState(() {
                      _selectedListingTypeId = saleType.id;
                    });
                  },
                  child: Container(
                    height: 100,
                    decoration: BoxDecoration(
                      color: (_selectedListingTypeId != null &&
                              (_listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('sale') ||
                               _listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('resale')))
                          ? CRMColors.primary.withValues(alpha: 0.1)
                          : CRMColors.backgroundOf(context),
                      borderRadius: BorderRadius.circular(CRMBorderRadius.m),
                      border: Border.all(
                        color: (_selectedListingTypeId != null &&
                                (_listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('sale') ||
                                 _listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('resale')))
                            ? CRMColors.primary
                            : CRMColors.borderOf(context),
                        width: 2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.monetization_on_rounded,
                            color: (_selectedListingTypeId != null &&
                                    (_listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('sale') ||
                                     _listingTypes.firstWhere((lt) => lt.id == _selectedListingTypeId, orElse: () => LookupItem(id: '', name: '')).name.toLowerCase().contains('resale')))
                                ? CRMColors.primary
                                : CRMColors.textSecondaryOf(context)),
                        const SizedBox(height: 8),
                        Text("For Re-Sale", style: CRMTypography.body.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (widget.requirement != null) ...[
            const SizedBox(height: CRMSpacing.l),
            _buildDropdown(
              label: 'Pipeline Status Stage *',
              value: _selectedStatus,
              items: [
                const DropdownMenuItem(value: "New", child: Text("New")),
                if (_selectedStatus == "Not Started" || _selectedStatus == "Call Attempted")
                  DropdownMenuItem(value: _selectedStatus, child: Text(_selectedStatus)),
                const DropdownMenuItem(value: "Follow-up", child: Text("Follow-up")),
                const DropdownMenuItem(value: "Interested", child: Text("Interested")),
                const DropdownMenuItem(value: "Site Visit", child: Text("Site Visit Sche.")),
                const DropdownMenuItem(value: "Site Visit Done", child: Text("Site Visit Done")),
                if (_selectedStatus == "Negotiation")
                  const DropdownMenuItem(value: "Negotiation", child: Text("Negotiation")),
                const DropdownMenuItem(value: "Won", child: Text("Won")),
                const DropdownMenuItem(value: "Rejected", child: Text("Rejected")),
              ],
              onChanged: (val) {
                if (val != null && _validateStatusTransition(val)) {
                  setState(() => _selectedStatus = val);
                }
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _preferenceChoiceGrid({
    required String label,
    required List<LookupItem> items,
    required bool Function(String id) isSelected,
    required ValueChanged<LookupItem> onTap,
    String emptyLabel = 'No options for this choice yet.',
    String? Function(LookupItem item)? subtitleOf,
  }) {
    final green = CRMColors.primaryOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: CRMColors.textOf(context),
          ),
        ),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Text(
            emptyLabel,
            style: TextStyle(fontSize: 12.5, color: CRMColors.textSecondaryOf(context)),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 8.0;
              final columns = math.max(1, ((constraints.maxWidth + gap) / 148).floor());
              final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final item in items)
                    SizedBox(
                      width: cardWidth,
                      child: Material(
                        color: isSelected(item.id)
                            ? (Theme.of(context).brightness == Brightness.dark
                                ? green.withValues(alpha: 0.18)
                                : const Color(0xFFECFDF5))
                            : CRMColors.cardBgOf(context),
                        borderRadius: BorderRadius.circular(11),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: () => onTap(item),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: isSelected(item.id) ? green : CRMColors.borderOf(context),
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.centerLeft,
                            child: _preferenceChoiceLabel(
                              item,
                              selected: isSelected(item.id),
                              green: green,
                              subtitle: subtitleOf?.call(item),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }

  Widget _preferenceChoiceLabel(
    LookupItem item, {
    required bool selected,
    required Color green,
    required String? subtitle,
  }) {
    final name = Text(
      item.name,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        height: 1.25,
        color: selected ? green : CRMColors.textOf(context),
      ),
    );
    final pin = subtitle?.trim() ?? '';
    if (pin.isEmpty) return name;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        name,
        const SizedBox(height: 2),
        Text(
          pin,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
            height: 1.2,
            color: selected ? green.withValues(alpha: 0.85) : CRMColors.textSecondaryOf(context),
          ),
        ),
      ],
    );
  }

  Widget _buildStep3Preference(List<LookupItem> filteredTypes, List<LookupItem> filteredConfigs) {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leadStepHeading('3. Preferences', 'BHK, furnishing, move-in'),
          _preferenceChoiceGrid(
            label: 'Category *',
            items: _categories,
            isSelected: (id) => id == _selectedCategoryId,
            onTap: (item) => setState(() {
              if (_selectedCategoryId == item.id) return;
              _selectedCategoryId = item.id;
              _selectedTypeId = null;
              _selectedTypeIds.clear();
              _selectedConfigId = null;
              _selectedConfigIds.clear();
            }),
          ),
          const SizedBox(height: 16),
          _preferenceChoiceGrid(
            label: 'Property Type *',
            items: filteredTypes,
            isSelected: _selectedTypeIds.contains,
            onTap: (item) => setState(() {
              if (_selectedTypeIds.contains(item.id)) {
                _selectedTypeIds.remove(item.id);
              } else {
                _selectedTypeIds.add(item.id);
              }
              _selectedTypeId = _selectedTypeIds.isEmpty ? null : _selectedTypeIds.first;
            }),
          ),
          const SizedBox(height: 16),
          _preferenceChoiceGrid(
            label: 'Furnishing',
            items: _furnishings,
            isSelected: _selectedFurnishingIds.contains,
            onTap: (item) => setState(() {
              if (_selectedFurnishingIds.contains(item.id)) {
                _selectedFurnishingIds.remove(item.id);
              } else {
                _selectedFurnishingIds.add(item.id);
              }
            }),
          ),
          const SizedBox(height: 16),
          _preferenceChoiceGrid(
            label: 'Facing',
            items: _facings,
            isSelected: _selectedFacingIds.contains,
            onTap: (item) => setState(() {
              if (_selectedFacingIds.contains(item.id)) {
                _selectedFacingIds.remove(item.id);
              } else {
                _selectedFacingIds.add(item.id);
              }
            }),
          ),
          if (filteredConfigs.isNotEmpty) ...[
            const SizedBox(height: 16),
            _preferenceChoiceGrid(
              label: 'Configuration',
              items: filteredConfigs,
              isSelected: _selectedConfigIds.contains,
              onTap: (item) => setState(() {
                if (_selectedConfigIds.contains(item.id)) {
                  _selectedConfigIds.remove(item.id);
                } else {
                  _selectedConfigIds.add(item.id);
                }
                _selectedConfigId = _selectedConfigIds.firstOrNull;
              }),
            ),
          ],
        ],
      ),
    );
  }

  void _ensureLocationCity() {
    if (_selectedLocationCityId != null &&
        _cities.any((city) => city.id == _selectedLocationCityId)) {
      return;
    }
    final req = widget.requirement;
    final meta = req?.metaCustomFields;
    final metaId = meta?['city_id']?.toString();
    if (metaId != null && metaId.isNotEmpty && _cities.any((city) => city.id == metaId)) {
      _selectedLocationCityId = metaId;
      return;
    }
    final metaName = (meta?['city'] ?? meta?['cityName'] ?? meta?['city_name'])
        ?.toString()
        .trim()
        .toLowerCase();
    if (metaName != null && metaName.isNotEmpty) {
      final named = _cities.where((city) => city.name.trim().toLowerCase() == metaName).firstOrNull;
      if (named != null) {
        _selectedLocationCityId = named.id;
        return;
      }
    }
    final counts = <String, int>{};
    for (final id in _selectedAreaIds) {
      final area = _areas.where((item) => item.id == id).firstOrNull;
      if (area != null && area.cityId.isNotEmpty) {
        counts[area.cityId] = (counts[area.cityId] ?? 0) + 1;
      }
    }
    if (counts.isNotEmpty) {
      final best = counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
      if (_cities.any((city) => city.id == best)) {
        _selectedLocationCityId = best;
        return;
      }
    }
    _selectedLocationCityId = _cities.isNotEmpty ? _cities.first.id : null;
  }

  List<AreaLookup> _areasForSelectedCity() {
    return _areas.where((area) {
      if (_selectedLocationCityId != null &&
          _selectedLocationCityId!.isNotEmpty &&
          area.cityId.isNotEmpty &&
          area.cityId != _selectedLocationCityId) {
        return false;
      }
      if (_areaSearchQuery.isEmpty) return true;
      final query = _areaSearchQuery.toLowerCase();
      return area.name.toLowerCase().contains(query) || area.pincode.contains(query);
    }).toList();
  }

  Widget _buildStep4Location() {
    final double screenWidth = MediaQuery.of(context).size.width;
    final bool isMobile = screenWidth < 500;

    final titleWidget = _leadStepHeading('4. Location', 'Areas they want');
    final filterWidget = Row(
      children: [
        if (isMobile)
          Expanded(
            child: SizedBox(
              height: 32,
              child: TextField(
                style: const TextStyle(fontSize: 12),
                decoration: InputDecoration(
                  hintText: 'Filter areas...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 14),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  filled: true,
                  fillColor: CRMColors.backgroundOf(context),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.s)),
                ),
                onChanged: (val) => setState(() => _areaSearchQuery = val.trim()),
              ),
            ),
          )
        else
          SizedBox(
            width: 160,
            height: 32,
            child: TextField(
              style: const TextStyle(fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Filter areas...',
                prefixIcon: const Icon(Icons.search_rounded, size: 14),
                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                filled: true,
                fillColor: CRMColors.backgroundOf(context),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.s)),
              ),
              onChanged: (val) => setState(() => _areaSearchQuery = val.trim()),
            ),
          ),
        const SizedBox(width: 8),
        IconButton(
          icon: Icon(Icons.add_circle_outline_rounded, color: CRMColors.primaryOf(context), size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onPressed: () => _showAddAreaDialog(),
          tooltip: 'Add New Area',
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.requirement?.hasUnmappedArea == true)
          Container(
            margin: const EdgeInsets.only(bottom: CRMSpacing.s),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFFF59E0B)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded, size: 16, color: Color(0xFFD97706)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Unmapped Locality: "${widget.requirement!.areaNames.isNotEmpty ? widget.requirement!.areaNames.join(', ') : 'Unmapped'}" - Please select one or more CRM areas below.',
                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        isMobile
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleWidget,
                  const SizedBox(height: CRMSpacing.s),
                  filterWidget,
                ],
              )
            : Row(
                children: [
                  titleWidget,
                  const Spacer(),
                  filterWidget,
                ],
              ),
        const SizedBox(height: CRMSpacing.m),
        if (_areaSearchQuery.isEmpty && _areas.isNotEmpty) ...[
          Builder(
            builder: (context) {
              final bool isAllAreasSelected = _areas.length > 5 && _selectedAreaIds.length >= _areas.length;
              return Container(
                margin: const EdgeInsets.only(bottom: CRMSpacing.s),
                decoration: BoxDecoration(
                  color: isAllAreasSelected ? CRMColors.primaryOf(context).withValues(alpha: 0.08) : CRMColors.cardBgOf(context),
                  borderRadius: BorderRadius.circular(CRMBorderRadius.m),
                  border: Border.all(
                    color: isAllAreasSelected ? CRMColors.primaryOf(context) : CRMColors.borderOf(context),
                    width: isAllAreasSelected ? 1.5 : 1.0,
                  ),
                ),
                child: CheckboxListTile(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.m)),
                  secondary: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: isAllAreasSelected ? CRMColors.primaryOf(context) : CRMColors.primaryOf(context).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.public_rounded,
                      color: isAllAreasSelected ? Colors.white : CRMColors.primaryOf(context),
                      size: 18,
                    ),
                  ),
                  title: const Text(
                    'All Areas (Entire City)',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    isAllAreasSelected
                        ? 'Selected all ${_areas.length} areas across the city'
                        : 'Select to cover all ${_areas.length} areas across the city',
                    style: TextStyle(fontSize: 11.5, color: CRMColors.textMutedOf(context)),
                  ),
                  value: isAllAreasSelected,
                  activeColor: CRMColors.primaryOf(context),
                  onChanged: (val) {
                    setState(() {
                      if (val == true) {
                        _selectedAreaIds.clear();
                        _selectedAreaIds.addAll(_areas.map((a) => a.id));
                      } else {
                        _selectedAreaIds.clear();
                      }
                    });
                  },
                ),
              );
            },
          ),
        ],
        if (_cities.isNotEmpty) ...[
          const SizedBox(height: 8),
          _buildDropdown<String?>(
            label: 'City',
            value: _selectedLocationCityId,
            items: [
              for (final city in _cities)
                DropdownMenuItem<String?>(value: city.id, child: Text(city.name)),
            ],
            onChanged: (val) {
              if (val == null || val == _selectedLocationCityId) return;
              setState(() => _selectedLocationCityId = val);
            },
          ),
        ],
        const SizedBox(height: 16),
        Expanded(
          child: SingleChildScrollView(
            child: _preferenceChoiceGrid(
              label: 'Preferred areas · pick one or more',
              emptyLabel: 'No areas found.',
              items: [for (final area in _areasForSelectedCity()) area],
              isSelected: _selectedAreaIds.contains,
              subtitleOf: (item) {
                if (item is AreaLookup) {
                  final pin = item.pincode.trim();
                  return pin.isEmpty ? null : pin;
                }
                return null;
              },
              onTap: (item) => setState(() {
                if (_selectedAreaIds.contains(item.id)) {
                  _selectedAreaIds.remove(item.id);
                } else {
                  _selectedAreaIds.add(item.id);
                }
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStep5BudgetAndArea() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leadStepHeading('5. Budget', 'Monthly rent or price'),
          CRMCurrencyField(
            controller: _budgetController,
            labelText: 'Target Budget *',
            isRequired: true,
          ),
          const SizedBox(height: CRMSpacing.m),
          Row(
            children: [
              Expanded(
                child: CRMTextField(
                  controller: _minAreaController,
                  labelText: 'Min Area (Sq.Ft)',
                  hintText: 'e.g. 800',
                  prefixIcon: Icons.square_foot_rounded,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: CRMSpacing.m),
              Expanded(
                child: CRMTextField(
                  controller: _maxAreaController,
                  labelText: 'Max Area (Sq.Ft)',
                  hintText: 'e.g. 1500',
                  prefixIcon: Icons.square_foot_rounded,
                  keyboardType: TextInputType.number,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStep6Notes() {
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leadStepHeading('6. Notes', 'Source, owner, remarks'),
          CRMTextField(
            controller: _remarksController,
            labelText: 'Internal CRM Remarks',
            hintText: 'Enter preferences, customer remarks, or internal notes...',
            prefixIcon: Icons.chat_bubble_outline_rounded,
            maxLines: 4,
          ),
          const SizedBox(height: CRMSpacing.m),
          _buildDropdown<String?>(
            label: 'Lead Source',
            value: _selectedLeadSource,
            items: const [
              DropdownMenuItem<String?>(value: 'Social Media', child: Text('Social Media')),
              DropdownMenuItem<String?>(value: 'MagicBricks', child: Text('MagicBricks')),
              DropdownMenuItem<String?>(value: '99acres', child: Text('99acres')),
              DropdownMenuItem<String?>(value: 'housing.com', child: Text('housing.com')),
              DropdownMenuItem<String?>(value: 'WhatsApp', child: Text('WhatsApp')),
              DropdownMenuItem<String?>(value: 'Direct', child: Text('Direct')),
              DropdownMenuItem<String?>(value: 'Referral', child: Text('Referral')),
            ],
            onChanged: (val) => setState(() {
              _selectedLeadSource = val;
            }),
          ),
          if (_selectedLeadSource?.toLowerCase() == 'referral') ...[
            const SizedBox(height: CRMSpacing.m),
            CRMTextField(
              controller: _referralNameController,
              labelText: 'Referral Name',
              hintText: 'Enter referrer name...',
              prefixIcon: Icons.person_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }

  String _reviewNames(List<String> ids, List<LookupItem> items) {
    return ids
        .map((id) => items.where((item) => item.id == id).firstOrNull?.name ?? '')
        .where((name) => name.trim().isNotEmpty)
        .join(', ');
  }

  String _reviewListing() {
    final match = _listingTypes.where((item) => item.id == _selectedListingTypeId).firstOrNull;
    if (match == null || match.name.trim().isEmpty) return '';
    final name = match.name.toLowerCase();
    if (name.contains('rent')) return 'Rent';
    if (name.contains('sale') || name.contains('resale')) return 'Buy / Re-Sale';
    return match.name;
  }

  String _reviewAreas() {
    if (_selectedAreaIds.isEmpty) return '';
    final coversAll = _areas.length > 5 && _selectedAreaIds.length >= _areas.length;
    if (coversAll) return 'All areas (${_areas.length})';
    return _selectedAreaIds.map((id) {
      final area = _areas.where((item) => item.id == id).firstOrNull;
      if (area == null) return id;
      final pin = area.pincode.trim();
      return pin.isEmpty ? area.name : '${area.name} · $pin';
    }).join(', ');
  }

  String _reviewSize() {
    final min = _minAreaController.text.trim();
    final max = _maxAreaController.text.trim();
    if (min.isEmpty && max.isEmpty) return '';
    if (min.isNotEmpty && max.isNotEmpty) return '$min – $max sq.ft';
    if (min.isNotEmpty) return 'From $min sq.ft';
    return 'Up to $max sq.ft';
  }

  Widget _buildStep7Review() {
    final category = _categories.where((item) => item.id == _selectedCategoryId).firstOrNull?.name ?? '';
    final propertyTypes = _reviewNames(_selectedTypeIds, _types);
    final typeFallback = _types.where((item) => item.id == _selectedTypeId).firstOrNull?.name ?? '';
    final city = _cities.where((item) => item.id == _selectedLocationCityId).firstOrNull?.name ?? '';
    final source = _selectedLeadSource?.trim() ?? '';
    final warnings = <String>[
      if (_selectedConfigIds.isEmpty) 'Missing Configuration',
      if (_budgetController.text.trim().isEmpty) 'Missing Budget',
      if (_selectedAreaIds.isEmpty) 'Missing Target Area',
    ];

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _leadStepHeading('7. Review', 'Check and save'),
          if (warnings.isNotEmpty) ...[
            Text(
              'Missing Requirements Details:',
              style: CRMTypography.bodyMedium.copyWith(color: CRMColors.danger, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            for (final warning in warnings)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 14, color: CRMColors.danger),
                    const SizedBox(width: 4),
                    Text(warning, style: CRMTypography.caption.copyWith(color: CRMColors.danger)),
                  ],
                ),
              ),
            const SizedBox(height: 14),
          ],
          _reviewSection('Customer', 0, [
            ('Name', _nameController.text.trim()),
            ('Mobile', _mobileController.text.trim()),
            ('Email', _emailController.text.trim()),
          ]),
          _reviewSection('Type', 1, [
            ('Looking to', _reviewListing()),
            ('Pipeline status', _selectedStatus.trim()),
          ]),
          _reviewSection('Preferences', 2, [
            ('Category', category),
            ('Property type', propertyTypes.isNotEmpty ? propertyTypes : typeFallback),
            ('Furnishing', _reviewNames(_selectedFurnishingIds, _furnishings)),
            ('Facing', _reviewNames(_selectedFacingIds, _facings)),
            ('Configuration', _reviewNames(_selectedConfigIds, _configurations)),
          ]),
          _reviewSection('Location', 3, [
            ('City', city),
            ('Areas', _reviewAreas()),
          ]),
          _reviewSection('Budget', 4, [
            ('Budget', _budgetController.text.trim()),
            ('Size', _reviewSize()),
          ]),
          _reviewSection('Notes', 5, [
            ('Remarks', _remarksController.text.trim()),
            ('Lead source', source),
            if (source.toLowerCase() == 'referral') ('Referral', _referralNameController.text.trim()),
          ]),
        ],
      ),
    );
  }

  Widget _reviewSection(String title, int step, List<(String, String)> rows) {
    final green = CRMColors.primaryOf(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 6),
      decoration: BoxDecoration(
        color: CRMColors.cardBgOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: CRMColors.borderOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: CRMColors.textOf(context)),
                ),
              ),
              InkWell(
                onTap: () => _editFromReview(step),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text('Edit', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: green)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoUp = constraints.maxWidth >= 520;
              final itemWidth = twoUp ? (constraints.maxWidth - 16) / 2 : constraints.maxWidth;
              return Wrap(
                spacing: 16,
                runSpacing: 2,
                children: [
                  for (final row in rows)
                    SizedBox(width: itemWidth, child: _reviewValue(row.$1, row.$2)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _reviewValue(String label, String value) {
    final shown = value.trim();
    final empty = shown.isEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: CRMColors.textSecondaryOf(context)),
          ),
          const SizedBox(height: 2),
          Text(
            empty ? 'Not set' : shown,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.35,
              fontWeight: empty ? FontWeight.w500 : FontWeight.w600,
              color: empty ? CRMColors.textSecondaryOf(context) : CRMColors.textOf(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    bool searchable = false,
  }) {
    return _LeadSelectField<T>(
      label: label,
      value: value,
      items: items,
      onChanged: onChanged,
      searchable: searchable,
    );
  }
}

String _leadMenuLabel(Widget child) {
  if (child is Text) {
    return child.data ?? child.textSpan?.toPlainText() ?? '';
  }
  return '';
}

class _LeadSelectField<T> extends StatefulWidget {
  const _LeadSelectField({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.searchable = false,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final bool searchable;

  @override
  State<_LeadSelectField<T>> createState() => _LeadSelectFieldState<T>();
}

class _LeadSelectFieldState<T> extends State<_LeadSelectField<T>> {
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;
  bool _open = false;

  void _close() {
    _entry?.remove();
    _entry = null;
    if (mounted) setState(() => _open = false);
  }

  void _openMenu() {
    final box = context.findRenderObject() as RenderBox;
    final field = box.size;
    final origin = box.localToGlobal(Offset.zero);
    final media = MediaQuery.of(context).size;
    final options = widget.items
        .map((item) => (value: item.value, label: _leadMenuLabel(item.child)))
        .where((item) => item.label.isNotEmpty || item.value != null)
        .toList();
    final menuWidth = math.min(field.width, media.width - 16);
    final showSearch = widget.searchable || options.length > 8;
    final listHeight = math.min(290.0, options.length * 36.0 + 8);
    final menuHeight = listHeight + (showSearch ? 46 : 0) + 12;
    final below = media.height - (origin.dy + field.height);
    final openUp = below < menuHeight + 12 && origin.dy > below;

    _entry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _close,
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              showWhenUnlinked: false,
              offset: Offset(0, openUp ? -(menuHeight + 4) : field.height + 4),
              child: _LeadMenuPop(
                width: menuWidth,
                openUp: openUp,
                child: _LeadOptionList(
                  options: options.map((e) => e.label).toList(),
                  selectedIndex: options.indexWhere((e) => e.value == widget.value),
                  showSearch: showSearch,
                  onPick: (index) {
                    widget.onChanged(options[index].value);
                    _close();
                  },
                ),
              ),
            ),
          ],
        );
      },
    );
    Overlay.of(context).insert(_entry!);
    setState(() => _open = true);
  }

  @override
  void dispose() {
    _entry?.remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final match = widget.items.cast<DropdownMenuItem<T>?>().firstWhere(
          (item) => item?.value == widget.value,
          orElse: () => null,
        );
    final shown = match == null ? 'Select ${widget.label}' : _leadMenuLabel(match.child);
    final hasValue = match != null;
    final green = CRMColors.primaryOf(context);
    return CompositedTransformTarget(
      link: _link,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: CRMColors.textSecondaryOf(context),
            ),
          ),
          const SizedBox(height: 5),
          Material(
            color: CRMColors.cardBgOf(context),
            borderRadius: BorderRadius.circular(9),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => _open ? _close() : _openMenu(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _open ? const Color(0xFF10B981) : CRMColors.borderOf(context)),
                  boxShadow: _open
                      ? [BoxShadow(color: green.withValues(alpha: 0.16), spreadRadius: 3)]
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        shown,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: hasValue ? CRMColors.textOf(context) : CRMColors.textSecondaryOf(context),
                        ),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: _open ? green : CRMColors.textSecondaryOf(context)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _LeadMenuPop extends StatefulWidget {
  const _LeadMenuPop({required this.width, required this.openUp, required this.child});
  final double width;
  final bool openUp;
  final Widget child;

  @override
  State<_LeadMenuPop> createState() => _LeadMenuPopState();
}

class _LeadMenuPopState extends State<_LeadMenuPop> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 140))..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeOut.transform(_controller.value);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (widget.openUp ? 4 : -4) * (1 - t)),
            child: Transform.scale(
              scale: 0.98 + (0.02 * t),
              alignment: widget.openUp ? Alignment.bottomCenter : Alignment.topCenter,
              child: child,
            ),
          ),
        );
      },
      child: Material(
        color: CRMColors.cardBgOf(context),
        elevation: 0,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: widget.width,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: CRMColors.borderOf(context)),
            boxShadow: const [
              BoxShadow(color: Color(0x1A0F172A), blurRadius: 28, offset: Offset(0, 10)),
              BoxShadow(color: Color(0x0F0F172A), blurRadius: 6, offset: Offset(0, 2)),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

class _LeadOptionList extends StatefulWidget {
  const _LeadOptionList({
    required this.options,
    required this.selectedIndex,
    required this.showSearch,
    required this.onPick,
  });

  final List<String> options;
  final int selectedIndex;
  final bool showSearch;
  final ValueChanged<int> onPick;

  @override
  State<_LeadOptionList> createState() => _LeadOptionListState();
}

class _LeadOptionListState extends State<_LeadOptionList> {
  String _query = '';
  int _hover = -1;

  @override
  Widget build(BuildContext context) {
    final visible = <int>[];
    for (var i = 0; i < widget.options.length; i++) {
      if (_query.isEmpty || widget.options[i].toLowerCase().contains(_query.toLowerCase())) {
        visible.add(i);
      }
    }
    final green = CRMColors.primaryOf(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.showSearch)
          Container(
            height: 36,
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: CRMColors.borderOf(context)),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded, size: 15, color: CRMColors.textSecondaryOf(context)),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    autofocus: true,
                    onChanged: (value) => setState(() => _query = value.trim()),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: CRMColors.textOf(context)),
                    decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: 'Search…'),
                  ),
                ),
              ],
            ),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 290),
          child: ListView.builder(
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            itemCount: visible.isEmpty ? 1 : visible.length,
            itemBuilder: (context, index) {
              if (visible.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text('No matches', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: CRMColors.textSecondaryOf(context))),
                );
              }
              final optionIndex = visible[index];
              final selected = optionIndex == widget.selectedIndex;
              final hot = _hover == optionIndex;
              return MouseRegion(
                onEnter: (_) => setState(() => _hover = optionIndex),
                onExit: (_) => setState(() => _hover = -1),
                child: GestureDetector(
                  onTap: () => widget.onPick(optionIndex),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected
                          ? (Theme.of(context).brightness == Brightness.dark
                              ? green.withValues(alpha: 0.18)
                              : const Color(0xFFECFDF5))
                          : hot
                              ? (Theme.of(context).brightness == Brightness.dark
                                  ? const Color(0xFF1C2644)
                                  : const Color(0xFFF8FAFC))
                              : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.options[optionIndex],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                              color: selected ? green : CRMColors.textOf(context),
                            ),
                          ),
                        ),
                        if (selected) Icon(Icons.check_rounded, size: 16, color: green),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
