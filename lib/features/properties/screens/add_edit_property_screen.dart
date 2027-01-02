import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/design_system/crm_design_system.dart';
import 'package:url_launcher/url_launcher.dart';
import '../bloc/properties_bloc.dart';
import '../models/property_model.dart';
import '../services/properties_service.dart';
import '../repository/properties_repository.dart';
import '../../../core/storage/crm_draft_repository.dart';
import '../../../core/storage/repository_coordinator.dart';
import '../../../core/design_system/widgets/form/crm_video_picker.dart';
import 'package:dio/dio.dart';
import '../../settings/services/upload_limits_manager.dart';
import '../services/property_sharing_controller.dart';
import '../../../core/design_system/widgets/app_status_snackbar.dart';
import '../widgets/properties_ui/add_property_ui_widgets.dart';
import '../widgets/properties_ui/properties_tokens.dart';
import '../../requirements/repository/requirements_repository.dart';
import '../../auth/bloc/auth_bloc.dart';

class AddEditPropertyScreen extends StatefulWidget {
  final PropertyMetadataModel metadata;
  final PropertyModel? property;
  final String activeTab;
  final String? activeListingTab;
  final int initialStep;
  final String? highlightFieldKey;
  final Map<String, dynamic>? prefillData;

  const AddEditPropertyScreen({
    super.key,
    required this.metadata,
    this.property,
    required this.activeTab,
    this.activeListingTab,
    this.initialStep = 0,
    this.highlightFieldKey,
    this.prefillData,
  });

  @override
  State<AddEditPropertyScreen> createState() => _AddEditPropertyScreenState();
}

class _AddEditPropertyScreenState extends State<AddEditPropertyScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  int _currentStep = 0;
  AnimationController? _blinkController;
  String? _activeHighlightKey;
  final Map<String, GlobalKey> _fieldKeys = {};

  GlobalKey _fieldKeyFor(String fieldKey) =>
      _fieldKeys.putIfAbsent(fieldKey, () => GlobalKey());

  Widget _wrapHighlight(String fieldKey, Widget child) {
    final key = _fieldKeyFor(fieldKey);
    if (_activeHighlightKey != fieldKey || _blinkController == null) {
      return KeyedSubtree(key: key, child: child);
    }
    return KeyedSubtree(
      key: key,
      child: AnimatedBuilder(
        animation: _blinkController!,
        builder: (context, c) {
          final pulse = math.sin(_blinkController!.value * math.pi).clamp(0.0, 1.0);
          return Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.14 * pulse),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF16A34A).withValues(alpha: 0.9 * pulse),
                width: 1.8,
              ),
            ),
            child: c,
          );
        },
        child: child,
      ),
    );
  }

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _street1Controller = TextEditingController();
  final _street2Controller = TextEditingController();
  TextEditingController get _addressController => _street1Controller;
  final _landmarkController = TextEditingController();
  final _superBuiltupController = TextEditingController();
  final _carpetController = TextEditingController();
  final _plotController = TextEditingController();
  final _priceController = TextEditingController();
  final _depositController = TextEditingController();
  final _maintenanceController = TextEditingController();
  final _brokerageController = TextEditingController();
  final _bedroomsController = TextEditingController(text: '1');
  final _bathroomsController = TextEditingController(text: '1');
  final _balconiesController = TextEditingController(text: '0');
  final _parkingController = TextEditingController(text: '0');
  final _floorNoController = TextEditingController();
  final _totalFloorController = TextEditingController();
  final _ageController = TextEditingController();
  final _ownerNameController = TextEditingController();
  final _ownerMobileController = TextEditingController();
  final _brokerNameController = TextEditingController();
  final _remarksController = TextEditingController();
  final _blockWingController = TextEditingController();
  final _flatNoController = TextEditingController();
  TextEditingController _facingController = TextEditingController();
  
  final List<String> _propertyImages = [];
  final List<String> _propertyVideos = [];
  Map<String, dynamic> _additionalDetails = {};
  final Map<String, TextEditingController> _customControllers = {};

  String? _selectedCategory;
  String? _selectedType;
  String? _selectedConfig;
  String? _selectedListingType;
  String? _selectedStatus;
  String? _selectedCity;
  String? _selectedArea;
  String? _selectedFurnishing;
  String? _selectedFacing;
  String? _selectedOwnership;
  String? _googlePlaceId;
  double? _latitude;
  double? _longitude;
  int _mapKeyVersion = 0;
  bool _isReverseGeocoding = false;
  Map<String, dynamic>? _selectedPlaceDetails;
  String? _selectedBrokerage;
  bool _isSaved = false;
  bool _isSubmitting = false;
  String? _selectedParkingType;
  String? _selectedParkingOption;
  bool _isVerified = false;
  bool _shareWithAdmins = true;
  DateTime? _availableDate;
  String? _selectedParkingSlot;
  String? _selectedSection;
  String? _selectedKeysWith;
  static const List<String> _sectionOptions = [
    'Section 1',
    'Section 2',
    'Section 3',
    'Section 4',
    'Section 5',
    'Section 6',
    'Section 7',
    'Section 8',
    'Section 9',
    'Section 10',
    'Section 11',
    'Section 12',
    'Section 13',
    'Section 14',
    'Section 15',
  ];

  final List<String> _selectedAmenities = [];
  List<AreaLookup> _filteredAreas = [];
  List<LookupItem> _cities = [];
  List<AreaLookup> _areas = [];
  List<LookupItem> _localAmenities = [];
  final List<String> _depositMonthOptions = ['1 Month', '2 Month', '3 Month', '4 Month', '5 Month', '6 Month'];
  String? _selectedDepositMonth;
  final FocusNode _titleFocusNode = FocusNode();
  List<String> _propertyNameSuggestions = [];
  double _titleFieldWidth = 360;
  final MapController _mapController = MapController();
  final _areaSearchController = TextEditingController();
  final _alternatePhoneController = TextEditingController();
  final _ownerEmailController = TextEditingController();
  bool _isSavingDraft = false;
  bool _draftJustSaved = false;

  void _onPreviewChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _currentStep = widget.initialStep.clamp(0, 3);
    if (widget.highlightFieldKey != null) {
      _activeHighlightKey = widget.highlightFieldKey;
      _blinkController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 900),
      )..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            setState(() => _activeHighlightKey = null);
          }
        });
    }
    _initializeForm();
    _priceController.addListener(_onPriceChanged);
    _remarksController.addListener(_onPreviewChanged);
    _titleController.addListener(_onPreviewChanged);
    _superBuiltupController.addListener(_onPreviewChanged);
    _plotController.addListener(_onPreviewChanged);
    _street1Controller.addListener(_onPreviewChanged);
    _street2Controller.addListener(_onPreviewChanged);
    _ownerNameController.addListener(_onPreviewChanged);
    _ownerMobileController.addListener(_onPreviewChanged);
    UploadLimitsManager().addListener(_onUploadLimitsChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPropertyNameSuggestions();
      if (widget.property == null) PropertySharingController.instance.load();
      UploadLimitsManager().fetchFromBackend(silent: true);
      if (widget.property == null &&
          widget.prefillData == null &&
          CRMDraftRepository().hasDraft('property')) {
        _showRestoreDraftDialog();
      }
      if (widget.highlightFieldKey != null) {
        Future<void>.delayed(const Duration(milliseconds: 120), () {
          if (!mounted) return;
          final targetCtx = _fieldKeys[widget.highlightFieldKey]?.currentContext;
          if (targetCtx != null) {
            Scrollable.ensureVisible(
              targetCtx,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutCubic,
              alignment: 0.35,
            );
          }
          _blinkController?.forward(from: 0);
        });
      }
    });
  }

  void _onUploadLimitsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _blinkController?.dispose();
    UploadLimitsManager().removeListener(_onUploadLimitsChanged);
    _priceController.removeListener(_onPriceChanged);
    _titleFocusNode.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _street1Controller.dispose();
    _street2Controller.dispose();
    _landmarkController.dispose();
    _superBuiltupController.dispose();
    _carpetController.dispose();
    _plotController.dispose();
    _priceController.dispose();
    _depositController.dispose();
    _maintenanceController.dispose();
    _brokerageController.dispose();
    _bedroomsController.dispose();
    _bathroomsController.dispose();
    _balconiesController.dispose();
    _parkingController.dispose();
    _floorNoController.dispose();
    _totalFloorController.dispose();
    _ageController.dispose();
    _ownerNameController.dispose();
    _ownerMobileController.dispose();
    _alternatePhoneController.dispose();
    _ownerEmailController.dispose();
    _areaSearchController.dispose();
    _mapController.dispose();
    _brokerNameController.dispose();
    _remarksController.dispose();
    _blockWingController.dispose();
    _flatNoController.dispose();
    _facingController.dispose();
    _titleController.removeListener(_onPreviewChanged);
    _superBuiltupController.removeListener(_onPreviewChanged);
    _plotController.removeListener(_onPreviewChanged);
    _street1Controller.removeListener(_onPreviewChanged);
    _street2Controller.removeListener(_onPreviewChanged);
    _ownerNameController.removeListener(_onPreviewChanged);
    _ownerMobileController.removeListener(_onPreviewChanged);
    _remarksController.removeListener(_onPreviewChanged);
    _customControllers.forEach((_, c) => c.dispose());
    if (!_isSaved && widget.property == null) {
      _saveCurrentDraft();
    }
    super.dispose();
  }

  void _initializeParkingFields() {
    final parkingVal = int.tryParse(_parkingController.text) ?? 0;
    if (parkingVal >= 11) {
      _selectedParkingType = 'Allocated';
      final optIndex = parkingVal ~/ 10;
      final slotVal = parkingVal % 10;
      if (optIndex == 1) {
        _selectedParkingOption = 'Basement 1';
      } else if (optIndex == 2) {
        _selectedParkingOption = 'Basement 2';
      } else if (optIndex == 3) {
        _selectedParkingOption = 'Ground Floor';
      } else {
        _selectedParkingOption = 'Basement 1';
      }
      _selectedParkingSlot = (slotVal >= 1 && slotVal <= 5) ? slotVal.toString() : '1';
    } else if (parkingVal == 1) {
      _selectedParkingType = 'Allocated';
      _selectedParkingOption = 'Basement 1';
      _selectedParkingSlot = '1';
    } else if (parkingVal == 2) {
      _selectedParkingType = 'Allocated';
      _selectedParkingOption = 'Ground Floor';
      _selectedParkingSlot = '1';
    } else {
      _selectedParkingType = 'Open';
      _selectedParkingOption = null;
      _selectedParkingSlot = null;
    }
  }

  void _updateParkingController() {
    if (_selectedParkingType == 'Open') {
      _parkingController.text = '0';
    } else if (_selectedParkingType == 'Allocated') {
      int optIndex = 1;
      if (_selectedParkingOption == 'Basement 1') {
        optIndex = 1;
      } else if (_selectedParkingOption == 'Basement 2') {
        optIndex = 2;
      } else if (_selectedParkingOption == 'Ground Floor') {
        optIndex = 3;
      }
      final slotVal = int.tryParse(_selectedParkingSlot ?? '1') ?? 1;
      _parkingController.text = '${optIndex * 10 + slotVal}';
    } else {
      _parkingController.text = '0';
    }
  }

  void _initializeForm() {
    _cities = List.from(widget.metadata.cities);
    _areas = List.from(widget.metadata.areas);
    _localAmenities = List.from(widget.metadata.amenities);
    _additionalDetails = widget.property?.additionalDetails != null
        ? Map<String, dynamic>.from(widget.property!.additionalDetails!)
        : {};
    _customControllers.clear();
    _additionalDetails.forEach((key, val) {
      _customControllers[key] = TextEditingController(text: val?.toString() ?? '');
    });
    _alternatePhoneController.text = _additionalDetails['alt_mobile']?.toString() ?? '';
    _ownerEmailController.text = widget.property?.ownerEmail ?? _additionalDetails['owner_email']?.toString() ?? '';
    _selectedKeysWith = (widget.property?.keysWith != null && widget.property!.keysWith!.trim().isNotEmpty)
        ? widget.property!.keysWith!.trim()
        : _additionalDetails['keys_with']?.toString();
    if (widget.property != null && widget.property!.isNegotiable) {
      _additionalDetails['negotiable'] = true;
    }

    if (widget.metadata.categories.isNotEmpty) _selectedCategory = widget.metadata.categories.first.id;
    if (widget.metadata.types.isNotEmpty) _selectedType = widget.metadata.types.first.id;
    if (widget.metadata.listingTypes.isNotEmpty) {
      if (widget.property == null && widget.activeListingTab != null) {
        final match = widget.metadata.listingTypes.firstWhere(
          (l) {
            final name = l.name.toLowerCase();
            if (widget.activeListingTab == 'Rent') {
              return name == 'rent' || l.id == 'rent';
            } else {
              return name.contains('sale') || l.id.contains('sale');
            }
          },
          orElse: () => LookupItem(id: '', name: ''),
        );
        _selectedListingType = match.id.isNotEmpty ? match.id : widget.metadata.listingTypes.first.id;
      } else {
        _selectedListingType = widget.metadata.listingTypes.first.id;
      }
    }
    if (widget.metadata.statuses.isNotEmpty) {
      final statuses = List<LookupItem>.from(widget.metadata.statuses);
      final availIndex = statuses.indexWhere((s) => s.name.trim().toLowerCase() == 'available');
      if (availIndex != -1) {
        final avail = statuses.removeAt(availIndex);
        statuses.insert(0, avail);
      }
      _selectedStatus = statuses.first.id;
    }
    if (_cities.isNotEmpty) {
      _selectedCity = _cities.first.id;
      _updateAreasForCity(_selectedCity!);
    }

    final p = widget.property;
    if (p != null) {
      _titleController.text = p.title;
      _descriptionController.text = p.description ?? '';
      _selectedCategory = p.categoryId;
      _selectedType = p.propertyTypeId;
      _selectedConfig = p.configurationId;
      _selectedListingType = p.listingTypeId;
      _selectedStatus = p.propertyStatusId;
      _isVerified = p.isVerified;
      _availableDate = p.possessionDate;
      _selectedCity = p.cityId;
      _updateAreasForCity(p.cityId);
      _selectedArea = p.areaId;
      _street1Controller.text = (p.addressStreet1 != null && p.addressStreet1!.trim().isNotEmpty) ? p.addressStreet1! : p.address;
      _street2Controller.text = p.addressStreet2 ?? '';
      _landmarkController.text = p.landmark ?? '';
      _superBuiltupController.text = p.superBuiltupArea?.toStringAsFixed(0) ?? '';
      _carpetController.text = p.carpetArea?.toStringAsFixed(0) ?? '';
      _plotController.text = p.plotArea?.toStringAsFixed(0) ?? '';
      _priceController.text = CRMCurrencyFormatter.format(p.price).replaceAll('₹', '').trim();
      _depositController.text = CRMCurrencyFormatter.format(p.deposit).replaceAll('₹', '').trim();
      _maintenanceController.text = p.maintenance.toStringAsFixed(0);
      if (p.brokerage != null && p.brokerage! > 0) {
        _brokerageController.text = CRMCurrencyFormatter.format(p.brokerage!).replaceAll('₹', '').trim();
      }
      final price = p.price;
      final deposit = p.deposit;
      if (price > 0 && deposit > 0) {
        final months = deposit / price;
        final formattedOption = months % 1 == 0 ? '${months.toInt()} Month' : '${months.toStringAsFixed(1)} Month';
        if (!_depositMonthOptions.contains(formattedOption)) {
          _depositMonthOptions.add(formattedOption);
        }
        _selectedDepositMonth = formattedOption;
      }
      _selectedFurnishing = p.furnishingTypeId;
      _selectedFacing = p.facingTypeId;
      if (p.facingTypeId != null) {
        final match = widget.metadata.facings.firstWhere(
          (f) => f.id == p.facingTypeId,
          orElse: () => LookupItem(id: '', name: ''),
        );
        if (match.id.isNotEmpty) {
          _facingController.text = match.name;
        }
      }
      _selectedOwnership = p.ownershipTypeId;
      _googlePlaceId = p.googlePlaceId;
      _latitude = p.latitude;
      _longitude = p.longitude;
      _selectedBrokerage = p.brokerageTypeId;
      _blockWingController.text = p.blockWing ?? '';
      _flatNoController.text = p.flatNo ?? '';
      _selectedSection = p.section;
      _propertyImages.addAll(p.images);
      _propertyVideos.addAll(p.videos);
      _bedroomsController.text = p.bedrooms.toString();
      _bathroomsController.text = p.bathrooms.toString();
      _balconiesController.text = p.balconies.toString();
      _parkingController.text = p.parking.toString();
      _initializeParkingFields();
      _floorNoController.text = p.floorNo?.toString() ?? '';
      _totalFloorController.text = p.totalFloor?.toString() ?? '';
      _ageController.text = p.ageOfProperty?.toString() ?? '';
      _ownerNameController.text = p.ownerName;
      _ownerMobileController.text = p.ownerMobile;
      _brokerNameController.text = p.brokerName ?? '';
      _remarksController.text = p.remarks ?? '';

      for (final amName in p.amenities) {
        final matched = widget.metadata.amenities.firstWhere(
          (a) => a.name.toLowerCase() == amName.toLowerCase() || a.id == amName,
          orElse: () => LookupItem(id: '', name: ''),
        );
        if (matched.id.isNotEmpty) {
          if (!_selectedAmenities.contains(matched.id)) {
            _selectedAmenities.add(matched.id);
          }
        }
      }
    } else {
      _selectedParkingType = 'Open';
      _selectedParkingOption = null;
      _parkingController.text = '0';
      if (widget.prefillData != null) {
        _applyLeadPrefill(widget.prefillData!);
      }
    }
  }

  void _applyLeadPrefill(Map<String, dynamic> prefill) {
    final ownerName = prefill['ownerName']?.toString().trim() ?? '';
    if (ownerName.isNotEmpty) {
      _ownerNameController.text = ownerName;
    }

    final ownerMobile = prefill['ownerMobile']?.toString().trim() ?? '';
    if (ownerMobile.isNotEmpty) {
      final digits = ownerMobile.replaceAll(RegExp(r'[^0-9]'), '');
      _ownerMobileController.text =
          digits.length > 10 ? digits.substring(digits.length - 10) : (digits.isNotEmpty ? digits : ownerMobile);
    }

    final ownerEmail = prefill['ownerEmail']?.toString().trim() ?? '';
    if (ownerEmail.isNotEmpty) {
      _ownerEmailController.text = ownerEmail;
    }

    final rawPrice = prefill['price']?.toString().trim() ?? '';
    if (rawPrice.isNotEmpty) {
      final numStr = rawPrice.replaceAll(RegExp(r'[^0-9.]'), '');
      final parsed = double.tryParse(numStr);
      if (parsed != null && parsed > 0) {
        _priceController.text =
            CRMCurrencyFormatter.format(parsed).replaceAll('₹', '').trim();
      } else {
        _priceController.text = rawPrice;
      }
    }

    final cityName = prefill['city']?.toString().trim() ?? '';
    if (cityName.isNotEmpty && _cities.isNotEmpty) {
      final cityLc = cityName.toLowerCase();
      final matchedCity = _cities.firstWhere(
        (c) => c.name.trim().toLowerCase() == cityLc,
        orElse: () => _cities.firstWhere(
          (c) => c.name.trim().toLowerCase().contains(cityLc) || cityLc.contains(c.name.trim().toLowerCase()),
          orElse: () => LookupItem(id: '', name: ''),
        ),
      );
      if (matchedCity.id.isNotEmpty) {
        _selectedCity = matchedCity.id;
        _updateAreasForCity(matchedCity.id);
      }
    }

    final locality = prefill['locality']?.toString().trim() ?? '';
    if (locality.isNotEmpty) {
      final locLc = locality.toLowerCase();
      final pool = _filteredAreas.isNotEmpty ? _filteredAreas : _areas;
      final matchedArea = pool.firstWhere(
        (a) => a.name.trim().toLowerCase() == locLc,
        orElse: () => pool.firstWhere(
          (a) => a.name.trim().toLowerCase().contains(locLc) || locLc.contains(a.name.trim().toLowerCase()),
          orElse: () => AreaLookup(id: '', name: '', cityId: '', pincode: ''),
        ),
      );
      if (matchedArea.id.isNotEmpty) {
        if (matchedArea.cityId.isNotEmpty && matchedArea.cityId != _selectedCity) {
          _selectedCity = matchedArea.cityId;
          _updateAreasForCity(matchedArea.cityId);
        }
        _selectedArea = matchedArea.id;
      } else {
        _street1Controller.text = locality;
      }
    }

    final propTypeRaw = prefill['propertyType']?.toString().trim() ?? '';
    if (propTypeRaw.isNotEmpty) {
      final ptLc = propTypeRaw.toLowerCase();

      // Match category first by keyword or matched type
      String? matchedCategoryId;
      for (final cat in widget.metadata.categories) {
        final cn = cat.name.toLowerCase();
        if ((ptLc.contains('commercial') || ptLc.contains('office') || ptLc.contains('shop') || ptLc.contains('showroom')) &&
            cn.contains('commercial')) {
          matchedCategoryId = cat.id;
          break;
        }
        if ((ptLc.contains('industrial') || ptLc.contains('shed') || ptLc.contains('warehouse') || ptLc.contains('factory')) &&
            cn.contains('industrial')) {
          matchedCategoryId = cat.id;
          break;
        }
        if ((ptLc.contains('land') || ptLc.contains('plot')) &&
            (cn.contains('land') || cn.contains('plot'))) {
          matchedCategoryId = cat.id;
          break;
        }
        if ((ptLc.contains('bhk') || ptLc.contains('flat') || ptLc.contains('apartment') || ptLc.contains('villa') || ptLc.contains('bungalow') || ptLc.contains('penthouse')) &&
            cn.contains('residential')) {
          matchedCategoryId = cat.id;
          break;
        }
      }

      // Match property type
      final matchedType = widget.metadata.types.firstWhere(
        (t) => t.name.trim().toLowerCase() == ptLc,
        orElse: () => widget.metadata.types.firstWhere(
          (t) {
            final tn = t.name.trim().toLowerCase();
            return tn != 'apartment' && (ptLc.contains(tn) || tn.contains(ptLc));
          },
          orElse: () => LookupItem(id: '', name: ''),
        ),
      );
      if (matchedType.id.isNotEmpty) {
        _selectedType = matchedType.id;
        if (matchedType.categoryId != null && matchedType.categoryId!.isNotEmpty) {
          _selectedCategory = matchedType.categoryId;
        } else if (matchedCategoryId != null) {
          _selectedCategory = matchedCategoryId;
        }
      } else if (matchedCategoryId != null) {
        _selectedCategory = matchedCategoryId;
        final typesForCat = _getFilteredTypes();
        if (typesForCat.isNotEmpty) {
          _selectedType = typesForCat.first.id;
        }
      }

      // Match configuration (e.g., 2 BHK, 3 BHK, Office, Plot)
      final compactPt = ptLc.replaceAll(RegExp(r'\s+'), '');
      final matchedConfig = widget.metadata.configurations.firstWhere(
        (c) => c.name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '') == compactPt,
        orElse: () => widget.metadata.configurations.firstWhere(
          (c) {
            final cn = c.name.trim().toLowerCase();
            return ptLc.contains(cn) || cn.contains(ptLc);
          },
          orElse: () => LookupItem(id: '', name: ''),
        ),
      );
      if (matchedConfig.id.isNotEmpty) {
        _selectedConfig = matchedConfig.id;
      }

      // Extract bedrooms if BHK is mentioned (e.g., "3 BHK")
      final bhkMatch = RegExp(r'(\d+)\s*bhk', caseSensitive: false).firstMatch(propTypeRaw);
      if (bhkMatch != null) {
        _bedroomsController.text = bhkMatch.group(1)!;
      }
    }
  }


  void _showAddCityDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add New City'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'City Name'),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          TextButton(
            child: const Text('Add'),
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                try {
                  final service = PropertiesService();
                  final result = await service.createCity(name);
                  final LookupItem newCity = LookupItem(
                    id: result['data']['city']['id'],
                    name: result['data']['city']['city_name'],
                  );
                  setState(() {
                    _cities.add(newCity);
                    _selectedCity = newCity.id;
                  });
                  _updateAreasForCity(newCity.id);
                  if (mounted) Navigator.pop(ctx);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to add city: $e')),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openInGoogleMaps() async {
    final lat = _latitude ?? 23.0225;
    final lng = _longitude ?? 72.5714;
    final url = Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _confirmLocation() async {
    if (_selectedPlaceDetails == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select a location on the map first."),
          backgroundColor: CRMColors.warning,
        ),
      );
      return;
    }

    setState(() {
      final place = _selectedPlaceDetails!;
      _street1Controller.text = place['formattedAddress'] ?? '';
      _street2Controller.text = '';
      _googlePlaceId = place['placeId'] ?? '';
      _latitude = place['latitude'];
      _longitude = place['longitude'];

      final String propName = place['propertyName'] ?? '';
      if (propName.isNotEmpty && _titleController.text.trim().isEmpty) {
        _titleController.text = propName;
      }
      
      final String landmark = place['addressLine1'] ?? '';
      if (landmark.isNotEmpty) {
        _landmarkController.text = landmark;
      }

      final String city = place['city'] ?? '';
      if (city.isNotEmpty) {
        final matchedCity = widget.metadata.cities.firstWhere(
          (c) => c.name.toLowerCase() == city.toLowerCase(),
          orElse: () => LookupItem(id: '', name: ''),
        );
        if (matchedCity.id.isNotEmpty) {
          _selectedCity = matchedCity.id;
          _updateAreasForCity(matchedCity.id);
        }
      }

      final String area = place['locality'] ?? '';
      if (area.isNotEmpty) {
        final matchedArea = widget.metadata.areas.firstWhere(
          (a) => a.name.toLowerCase() == area.toLowerCase(),
          orElse: () => AreaLookup(id: '', name: '', cityId: '', pincode: ''),
        );
        if (matchedArea.id.isNotEmpty) {
          _selectedArea = matchedArea.id;
        } else if (_selectedCity != null) {
          _showAddAreaDialog(initialName: area, initialPincode: place['postalCode'] ?? '');
        }
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Location confirmed and address updated!"),
        backgroundColor: CRMColors.success,
      ),
    );
  }

  void _showAddAreaDialog({String? initialName, String? initialPincode}) {
    final nameController = TextEditingController(text: initialName);
    final pincodeController = TextEditingController(text: initialPincode);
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
            title: const Text('Add New Area'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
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
                  if (name.isNotEmpty && pincode.isNotEmpty && _selectedCity != null) {
                    try {
                      final service = PropertiesService();
                      final result = await service.createArea(_selectedCity!, name, pincode);
                      final AreaLookup newArea = AreaLookup(
                        id: result['data']['area']['id'],
                        name: result['data']['area']['area_name'],
                        cityId: result['data']['area']['city_id'],
                        pincode: result['data']['area']['pincode'],
                      );
                      this.setState(() {
                        _areas.add(newArea);
                        _filteredAreas.add(newArea);
                        _selectedArea = newArea.id;
                      });
                      if (mounted) Navigator.pop(ctx);
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Failed to add area: $e')),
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

  Future<void> _refreshLocationMetadata() async {
    try {
      final service = PropertiesService();
      final response = await service.getPropertyMetadata();
      final data = response['data'] as Map<String, dynamic>? ?? {};
      final meta = PropertyMetadataModel.fromJson(data['metadata'] ?? {});
      
      final oldAreaIds = _areas.map((a) => a.id).toSet();
      final newAreas = meta.areas;
      
      setState(() {
        _areas = newAreas;
        if (_selectedCity != null) {
          _filteredAreas = _areas.where((a) => a.cityId == _selectedCity).toList();
          
          // Auto-select the newly created area if it belongs to the current city
          final addedArea = newAreas.firstWhere(
            (a) => !oldAreaIds.contains(a.id) && a.cityId == _selectedCity,
            orElse: () => AreaLookup(id: '', name: '', cityId: '', pincode: ''),
          );
          if (addedArea.id.isNotEmpty) {
            _selectedArea = addedArea.id;
          }
        }
      });
    } catch (_) {
      // Fail silently
    }
  }

  void _showAddBrokerageDialog() {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add New Brokerage Option'),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(labelText: 'Option Name (e.g. Direct, Broker)'),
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
              if (name.isNotEmpty) {
                try {
                  final repository = PropertiesRepository();
                  final newItem = await repository.createLookup('brokerage', {'name': name});
                  setState(() {
                    widget.metadata.brokerages.add(newItem);
                    _selectedBrokerage = newItem.id;
                  });
                  if (mounted) Navigator.pop(ctx);
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to add brokerage: $e')),
                    );
                  }
                }
              }
            },
          ),
        ],
      ),
    );
  }

  void _saveCurrentDraft() {
    if (widget.property != null) return;
    final draftData = {
      'title': _titleController.text,
      'description': _descriptionController.text,
      'category_id': _selectedCategory,
      'property_type_id': _selectedType,
      'configuration_id': _selectedConfig,
      'listing_type_id': _selectedListingType,
      'property_status_id': _selectedStatus,
      'city_id': _selectedCity,
      'area_id': _selectedArea,
      'address_street_1': _street1Controller.text,
      'address_street_2': _street2Controller.text,
      'address': [_street1Controller.text.trim(), _street2Controller.text.trim()].where((s) => s.isNotEmpty).join(', '),
      'landmark': _landmarkController.text,
      'block_wing': _blockWingController.text,
      'flat_no': _flatNoController.text,
      'section': _selectedSection,
      'google_place_id': _googlePlaceId,
      'latitude': _latitude,
      'longitude': _longitude,
      'brokerage_type_id': _selectedBrokerage,
      'super_builtup_area': _superBuiltupController.text,
      'carpet_area': _carpetController.text,
      'plot_area': _plotController.text,
      'price': _priceController.text,
      'deposit': _depositController.text,
      'maintenance': _maintenanceController.text,
      'brokerage': _brokerageController.text,
      'furnishing_type_id': _selectedFurnishing,
      'facing_type_id': _selectedFacing,
      'facing_name': _facingController.text,
      'ownership_type_id': _selectedOwnership,
      'bedrooms': _bedroomsController.text,
      'bathrooms': _bathroomsController.text,
      'balconies': _balconiesController.text,
      'parking': _parkingController.text,
      'floor_no': _floorNoController.text,
      'total_floor': _totalFloorController.text,
      'age_of_property': _ageController.text,
      'owner_name': _ownerNameController.text,
      'owner_mobile': _ownerMobileController.text,
      'broker_name': _brokerNameController.text,
      'owner_email': _ownerEmailController.text,
      'keys_with': _selectedKeysWith,
      'remarks': _remarksController.text,
      'amenities': _selectedAmenities,
      'images': _propertyImages,
      'videos': _propertyVideos,
    };
    CRMDraftRepository().saveDraft('property', draftData);
  }

  void _showRestoreDraftDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Unsaved Draft?'),
        content: const Text('We found an unsaved draft from your previous session. Would you like to restore it?'),
        actions: [
          TextButton(
            child: const Text('Discard'),
            onPressed: () {
              CRMDraftRepository().clearDraft('property');
              Navigator.pop(ctx);
            },
          ),
          TextButton(
            child: const Text('Restore'),
            onPressed: () {
              final draft = CRMDraftRepository().getDraft('property');
              if (draft != null) {
                setState(() {
                  _titleController.text = draft['title'] ?? '';
                  _descriptionController.text = draft['description'] ?? '';
                  _selectedCategory = draft['category_id'];
                  _selectedType = draft['property_type_id'];
                  _selectedConfig = draft['configuration_id'];
                  _selectedListingType = draft['listing_type_id'];
                  _selectedStatus = draft['property_status_id'];
                  _selectedCity = draft['city_id'];
                  if (_selectedCity != null) {
                    _updateAreasForCity(_selectedCity!);
                  }
                  _selectedArea = draft['area_id'];
                  _street1Controller.text = draft['address_street_1'] ?? draft['address'] ?? '';
                  _street2Controller.text = draft['address_street_2'] ?? '';
                  _landmarkController.text = draft['landmark'] ?? '';
                  _blockWingController.text = draft['block_wing'] ?? '';
                  _flatNoController.text = draft['flat_no'] ?? '';
                  _selectedSection = draft['section'];
                  _googlePlaceId = draft['google_place_id'];
                  _latitude = draft['latitude'];
                  _longitude = draft['longitude'];
                  _selectedBrokerage = draft['brokerage_type_id'];
                  _superBuiltupController.text = draft['super_builtup_area'] ?? '';
                  _carpetController.text = draft['carpet_area'] ?? '';
                  _plotController.text = draft['plot_area'] ?? '';
                  _priceController.text = draft['price'] ?? '';
                  _depositController.text = draft['deposit'] ?? '';
                  _maintenanceController.text = draft['maintenance'] ?? '';
                  _brokerageController.text = draft['brokerage'] ?? '';
                  _selectedFurnishing = draft['furnishing_type_id'];
                  _selectedFacing = draft['facing_type_id'];
                  _facingController.text = draft['facing_name'] ?? '';
                  _selectedOwnership = draft['ownership_type_id'];
                  _bedroomsController.text = draft['bedrooms'] ?? '0';
                  _bathroomsController.text = draft['bathrooms'] ?? '0';
                  _balconiesController.text = draft['balconies'] ?? '0';
                  _parkingController.text = draft['parking'] ?? '0';
                  _initializeParkingFields();
                  _floorNoController.text = draft['floor_no'] ?? '';
                  _totalFloorController.text = draft['total_floor'] ?? '';
                  _ageController.text = draft['age_of_property'] ?? '';
                  _ownerNameController.text = draft['owner_name'] ?? '';
                  _ownerMobileController.text = draft['owner_mobile'] ?? '';
                  _brokerNameController.text = draft['broker_name'] ?? '';
                  _ownerEmailController.text = draft['owner_email'] ?? (_additionalDetails['owner_email']?.toString() ?? '');
                  _selectedKeysWith = draft['keys_with']?.toString() ?? _additionalDetails['keys_with']?.toString();
                  _remarksController.text = draft['remarks'] ?? '';
                  
                  final List<String> ams = List<String>.from(draft['amenities'] ?? []);
                  _selectedAmenities.clear();
                  _selectedAmenities.addAll(ams);

                  final List<String> imgs = List<String>.from(draft['images'] ?? []);
                  _propertyImages.clear();
                  _propertyImages.addAll(imgs);

                  final List<String> vids = List<String>.from(draft['videos'] ?? []);
                  _propertyVideos.clear();
                  _propertyVideos.addAll(vids);
                });
              }
              Navigator.pop(ctx);
            },
          ),
        ],
      ),
    );
  }

  void _updateAreasForCity(String cityId) {
    setState(() {
      _filteredAreas = _areas.where((a) => a.cityId == cityId).toList();
      if (_filteredAreas.isNotEmpty) {
        _selectedArea = _filteredAreas.first.id;
      } else {
        _selectedArea = null;
      }
    });
  }

  List<LookupItem> _getFilteredTypes() {
    if (_selectedCategory == null) return [];
    return widget.metadata.types
        .where((t) => t.categoryId == _selectedCategory && t.name.toLowerCase() != 'apartment')
        .toList();
  }

  List<LookupItem> _getFilteredConfigs() {
    if (_selectedCategory == null) return [];
    final category = widget.metadata.categories.firstWhere(
      (cat) => cat.id == _selectedCategory,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final catName = category.name.toLowerCase();

    return widget.metadata.configurations.where((c) {
      final configName = c.name.toLowerCase();

      if (catName.contains('commercial')) {
        return configName.contains('office') ||
            configName.contains('shop') ||
            configName.contains('showroom');
      } else if (catName.contains('land') || catName.contains('plot')) {
        return configName.contains('plot');
      } else if (catName.contains('industrial')) {
        return configName.contains('warehouse') ||
            configName.contains('shed') ||
            configName.contains('industrial');
      } else if (catName.contains('residential')) {
        return !configName.contains('office') &&
            !configName.contains('shop') &&
            !configName.contains('showroom') &&
            !configName.contains('plot') &&
            !configName.contains('warehouse') &&
            !configName.contains('shed') &&
            !configName.contains('industrial');
      }

      return c.categoryId == _selectedCategory;
    }).toList();
  }

  void _onConfigurationChanged(String? val) {
    setState(() {
      _selectedConfig = val;
      if (val != null) {
        final config = widget.metadata.configurations.firstWhere(
          (c) => c.id == val,
          orElse: () => LookupItem(id: '', name: ''),
        );
        final name = config.name.trim();
        final match = RegExp(r'^(\d+)\s*(?:BHK|RK)', caseSensitive: false).firstMatch(name);
        if (match != null) {
          final bedroomsStr = match.group(1);
          if (bedroomsStr != null) {
            _bedroomsController.text = bedroomsStr;
          }
        }
      }
    });
  }

  void _onPriceChanged() {
    if (_selectedListingType != null) {
      final selectedType = widget.metadata.listingTypes.firstWhere(
        (l) => l.id == _selectedListingType,
        orElse: () => LookupItem(id: '', name: ''),
      );
      final isRent = selectedType.name.toLowerCase().contains('rent');
      if (isRent) {
        final price = CRMCurrencyFormatter.parse(_priceController.text);
        if (price > 1000000.0) {
          _priceController.removeListener(_onPriceChanged);
          _priceController.text = CRMCurrencyFormatter.format(1000000.0);
          _priceController.selection = TextSelection.fromPosition(
            TextPosition(offset: _priceController.text.length),
          );
          _priceController.addListener(_onPriceChanged);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Rent price cannot exceed 10 Lakh rupees (1,000,000)."),
              backgroundColor: CRMColors.danger,
              duration: Duration(seconds: 2),
            ),
          );
        }
        _brokerageController.text = _priceController.text;
      }
    }
    _calculateDeposit();
  }

  void _calculateDeposit() {
    if (_selectedDepositMonth == null) {
      _depositController.text = CRMCurrencyFormatter.format(0.0);
      return;
    }
    final numberStr = _selectedDepositMonth!.replaceAll(RegExp(r'[^0-9.]'), '');
    final months = double.tryParse(numberStr) ?? 0.0;
    final price = CRMCurrencyFormatter.parse(_priceController.text);
    if (price > 0 && months > 0) {
      final deposit = price * months;
      _depositController.text = CRMCurrencyFormatter.format(deposit);
    } else {
      _depositController.text = CRMCurrencyFormatter.format(0.0);
    }
  }

  void _showAddCustomMonthsDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: CRMColors.cardBgOf(dialogContext),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.dialog)),
          title: Text("Custom Deposit Month", style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(dialogContext))),
          content: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: CRMTypography.body.copyWith(color: CRMColors.textOf(context)),
            decoration: InputDecoration(
              hintText: "Enter number of months (e.g. 8, 12 or 2.5)",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.s)),
            ),
          ),
          actions: [
            CRMButton(
              label: "Cancel",
              variant: CRMButtonVariant.outline,
              onPressed: () => Navigator.pop(dialogContext),
            ),
            CRMButton(
              label: "Add",
              onPressed: () {
                final text = controller.text.trim();
                final val = double.tryParse(text);
                if (val != null && val > 0) {
                  final option = val % 1 == 0 ? '${val.toInt()} Month' : '$val Month';
                  setState(() {
                    if (!_depositMonthOptions.contains(option)) {
                      _depositMonthOptions.add(option);
                    }
                    _selectedDepositMonth = option;
                    _calculateDeposit();
                  });
                  Navigator.pop(dialogContext);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Please enter a valid positive number')),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  void _showAddMasterDialog(String masterType) {
    final controller = TextEditingController();
    final String friendlyTitle = masterType == 'property-type' ? 'Property Type' :
                                 masterType == 'listing-type' ? 'Listing Type' :
                                 masterType[0].toUpperCase() + masterType.substring(1);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Add New $friendlyTitle'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: '$friendlyTitle Name *',
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.pop(ctx),
          ),
          TextButton(
            child: const Text('Add'),
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                try {
                  final payload = {'name': name};
                  
                  if (masterType == 'property-type' || masterType == 'configuration') {
                    if (_selectedCategory == null) {
                      throw Exception("Please select a Category first.");
                    }
                    payload['category_id'] = _selectedCategory!;
                  }
                  
                  final repository = PropertiesRepository();
                  final response = await repository.createLookup(masterType, payload);
                  
                  setState(() {
                    if (masterType == 'category') {
                      widget.metadata.categories.add(response);
                      _selectedCategory = response.id;
                      _selectedType = null;
                      _selectedConfig = null;
                    } else if (masterType == 'property-type') {
                      widget.metadata.types.add(response);
                      _selectedType = response.id;
                    } else if (masterType == 'configuration') {
                      widget.metadata.configurations.add(response);
                      _selectedConfig = response.id;
                    } else if (masterType == 'listing-type') {
                      widget.metadata.listingTypes.add(response);
                      _selectedListingType = response.id;
                    }
                  });
                  
                  if (mounted) Navigator.pop(ctx);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceAll("Exception: ", "")),
                      backgroundColor: CRMColors.danger,
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
    );
  }

  String get _currentUserRole {
    try {
      final authState = context.read<AuthBloc>().state;
      if (authState is Authenticated) return authState.user.role.trim();
    } catch (_) {}
    return '';
  }

  bool get _isAdminOrSuperAdmin {
    final role = _currentUserRole.toLowerCase();
    return role == 'admin' || role == 'super admin';
  }

  bool get _isSuperAdmin => _currentUserRole.toLowerCase() == 'super admin';

  Future<void> _confirmDeleteMaster(
    String masterType,
    String id,
    String label,
  ) async {
    if (!_isSuperAdmin || id.trim().isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove "$label"?'),
        content: Text(
          'This will permanently remove "$label" from the database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: CRMColors.danger),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await PropertiesRepository().deleteLookup(masterType, id);
      if (!mounted) return;
      setState(() {
        if (masterType == 'category') {
          widget.metadata.categories.removeWhere((c) => c.id == id);
          if (_selectedCategory == id) {
            _selectedCategory = null;
            _selectedType = null;
            _selectedConfig = null;
          }
        } else if (masterType == 'listing-type') {
          widget.metadata.listingTypes.removeWhere((l) => l.id == id);
          if (_selectedListingType == id) _selectedListingType = null;
        } else if (masterType == 'property-type') {
          widget.metadata.types.removeWhere((t) => t.id == id);
          if (_selectedType == id) _selectedType = null;
        } else if (masterType == 'configuration') {
          widget.metadata.configurations.removeWhere((c) => c.id == id);
          if (_selectedConfig == id) _selectedConfig = null;
        } else if (masterType == 'city') {
          _cities.removeWhere((c) => c.id == id);
          widget.metadata.cities.removeWhere((c) => c.id == id);
          if (_selectedCity == id) {
            _selectedCity = null;
            _selectedArea = null;
            _filteredAreas = [];
          }
        } else if (masterType == 'area') {
          _filteredAreas.removeWhere((a) => a.id == id);
          widget.metadata.areas.removeWhere((a) => a.id == id);
          if (_selectedArea == id) _selectedArea = null;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$label" removed successfully'),
          backgroundColor: CRMColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceAll("Exception: ", "")),
          backgroundColor: CRMColors.danger,
        ),
      );
    }
  }

  void _submitForm() async {
    if (_isSubmitting) return;
    if (!CRMFormUtils.validateAndScroll(_formKey, context)) return;
    setState(() => _isSubmitting = true);

    final selectedType = widget.metadata.listingTypes.firstWhere(
      (l) => l.id == _selectedListingType,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final isRent = selectedType.name.toLowerCase().contains('rent');
    final price = CRMCurrencyFormatter.parse(_priceController.text);
    if (isRent && price > 1000000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Warning: Rent price exceeds 10 Lakh rupees (1,000,000)."),
          backgroundColor: Colors.orange,
        ),
      );
    }

    final toBeAvailableStatus = widget.metadata.statuses.firstWhere(
      (s) => s.name.toLowerCase().contains('to be available'),
      orElse: () => LookupItem(id: '', name: ''),
    );
    final String toBeAvailableId = toBeAvailableStatus.id;

    if (toBeAvailableId.isNotEmpty && _selectedStatus == toBeAvailableId && _availableDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please select an Available Date for 'To Be Available' status."),
          backgroundColor: CRMColors.danger,
        ),
      );
      if (mounted) setState(() => _isSubmitting = false);
      return;
    }

    final flat = _flatNoController.text.trim().toLowerCase();
    final block = _blockWingController.text.trim().toLowerCase();
    final landmark = _landmarkController.text.trim().toLowerCase();

    if (flat.isNotEmpty) {
      try {
        final allProps = await RepositoryCoordinator().propertyLocal.getProperties();
        final isDuplicate = allProps.any((p) =>
          p.id != widget.property?.id &&
          p.flatNo?.toLowerCase() == flat &&
          p.blockWing?.toLowerCase() == block &&
          p.landmark?.toLowerCase() == landmark
        );
        if (isDuplicate) {
          if (mounted) {
            final proceed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.card)),
                backgroundColor: CRMColors.surfaceElevatedOf(context),
                title: Text('Duplicate Property Detected', style: CRMTypography.sectionTitle),
                content: Text(
                  'An active property with the same Flat No ("${_flatNoController.text}"), Block/Wing ("${_blockWingController.text}"), and Landmark ("${_landmarkController.text}") already exists.\n\nAre you sure you want to save this duplicate property?',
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
            if (proceed != true) {
              if (mounted) setState(() => _isSubmitting = false);
              return;
            }
          }
        }
      } catch (e) {
        print("⚠️ [DUPLICATE CHECK ERROR] $e");
      }
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final toBeAvailableStatus = widget.metadata.statuses.firstWhere(
        (s) => s.name.toLowerCase().contains('to be available'),
        orElse: () => LookupItem(id: '', name: ''),
      );
      final String toBeAvailableId = toBeAvailableStatus.id;

      final selectedTypeItem = widget.metadata.types.firstWhere(
        (t) => t.id == _selectedType,
        orElse: () => LookupItem(id: '', name: ''),
      );
      final propertyTypeName = selectedTypeItem.name.trim().toLowerCase();
      final selectedCategoryItem = widget.metadata.categories.firstWhere(
        (c) => c.id == _selectedCategory,
        orElse: () => LookupItem(id: '', name: ''),
      );
      final categoryName = selectedCategoryItem.name.trim().toLowerCase();
      final isLandOrIndustrial = categoryName.contains('land') || 
                                 categoryName.contains('plot') || 
                                 categoryName.contains('industrial');
      final isBungalow = !isLandOrIndustrial && (
                         propertyTypeName.contains('bungalow') || 
                         propertyTypeName.contains('villa') || 
                         propertyTypeName.contains('rowhouse') || 
                         propertyTypeName.contains('house') || 
                         propertyTypeName.contains('tenament'));

      final String typedFacing = _facingController.text.trim();
      if (typedFacing.isNotEmpty) {
        final match = widget.metadata.facings.firstWhere(
          (f) => f.name.trim().toLowerCase() == typedFacing.toLowerCase(),
          orElse: () => LookupItem(id: '', name: ''),
        );
        if (match.id.isNotEmpty) {
          _selectedFacing = match.id;
        } else {
          final repository = PropertiesRepository();
          final newFacing = await repository.createLookup("facing", {"name": typedFacing});
          widget.metadata.facings.add(newFacing);
          _selectedFacing = newFacing.id;
        }
      } else {
        _selectedFacing = null;
      }

      final propertyData = {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim(),
        'category_id': (_selectedCategory != null && _selectedCategory!.isNotEmpty) ? _selectedCategory : null,
        'property_type_id': (_selectedType != null && _selectedType!.isNotEmpty) ? _selectedType : null,
        'configuration_id': (_selectedConfig != null && _selectedConfig!.isNotEmpty) ? _selectedConfig : null,
        'listing_type_id': (_selectedListingType != null && _selectedListingType!.isNotEmpty) ? _selectedListingType : null,
        'property_status_id': (_selectedStatus != null && _selectedStatus!.isNotEmpty) ? _selectedStatus : null,
        'city_id': (_selectedCity != null && _selectedCity!.isNotEmpty) ? _selectedCity : null,
        'area_id': (_selectedArea != null && _selectedArea!.isNotEmpty) ? _selectedArea : null,
        'address': [_street1Controller.text.trim(), _street2Controller.text.trim()].where((s) => s.isNotEmpty).join(', '),
        'address_street_1': _street1Controller.text.trim().isEmpty ? null : _street1Controller.text.trim(),
        'address_street_2': _street2Controller.text.trim().isEmpty ? null : _street2Controller.text.trim(),
        'landmark': _landmarkController.text.trim().isEmpty ? null : _landmarkController.text.trim(),
        'block_wing': _blockWingController.text.trim().isEmpty ? null : _blockWingController.text.trim(),
        'flat_no': _flatNoController.text.trim().isEmpty ? null : _flatNoController.text.trim(),
        'section': (_selectedSection != null && _selectedSection!.trim().isNotEmpty) ? _selectedSection!.trim() : null,
        'google_place_id': _googlePlaceId,
        'formatted_address': [_street1Controller.text.trim(), _street2Controller.text.trim()].where((s) => s.isNotEmpty).join(', '),
        'address_line1': _selectedPlaceDetails != null ? _selectedPlaceDetails!['addressLine1'] : _landmarkController.text.trim(),
        'locality': _selectedPlaceDetails != null ? _selectedPlaceDetails!['locality'] : null,
        'city': _selectedPlaceDetails != null ? _selectedPlaceDetails!['city'] : null,
        'state': _selectedPlaceDetails != null ? _selectedPlaceDetails!['state'] : null,
        'country': _selectedPlaceDetails != null ? _selectedPlaceDetails!['country'] : null,
        'postal_code': _selectedPlaceDetails != null ? _selectedPlaceDetails!['postalCode'] : null,
        'latitude': _latitude,
        'longitude': _longitude,
        'brokerage_type_id': (_selectedBrokerage != null && _selectedBrokerage!.isNotEmpty) ? _selectedBrokerage : null,
        'super_builtup_area': double.tryParse(_superBuiltupController.text.replaceAll(',', '').trim()),
        'carpet_area': double.tryParse(_carpetController.text.replaceAll(',', '').trim()),
        'plot_area': double.tryParse(_plotController.text.replaceAll(',', '').trim()),
        'price': CRMCurrencyFormatter.parse(_priceController.text),
        'deposit': CRMCurrencyFormatter.parse(_depositController.text),
        'maintenance': CRMCurrencyFormatter.parse(_maintenanceController.text),
        'brokerage': CRMCurrencyFormatter.parse(_brokerageController.text),
        'is_negotiable': _additionalDetails['negotiable'] == true,
        'furnishing_type_id': (_selectedFurnishing != null && _selectedFurnishing!.isNotEmpty) ? _selectedFurnishing : null,
        'facing_type_id': (_selectedFacing != null && _selectedFacing!.isNotEmpty) ? _selectedFacing : null,
        'ownership_type_id': (_selectedOwnership != null && _selectedOwnership!.isNotEmpty) ? _selectedOwnership : null,
        'bedrooms': int.tryParse(_bedroomsController.text) ?? 0,
        'bathrooms': int.tryParse(_bathroomsController.text) ?? 0,
        'balconies': int.tryParse(_balconiesController.text) ?? 0,
        'parking': int.tryParse(_parkingController.text) ?? 0,
        'floor_no': isBungalow ? null : int.tryParse(_floorNoController.text),
        'total_floor': isBungalow ? null : int.tryParse(_totalFloorController.text),
        'age_of_property': int.tryParse(_ageController.text),
        'owner_name': _ownerNameController.text.trim().isEmpty ? null : _ownerNameController.text.trim(),
        'owner_mobile': _ownerMobileController.text.trim().isEmpty ? null : _ownerMobileController.text.trim(),
        'owner_email': _ownerEmailController.text.trim().isEmpty ? null : _ownerEmailController.text.trim(),
        'broker_name': _brokerNameController.text.trim().isEmpty ? null : _brokerNameController.text.trim(),
        'keys_with': (_selectedKeysWith != null && _selectedKeysWith!.trim().isNotEmpty)
            ? _selectedKeysWith!.trim()
            : null,
        'remarks': _remarksController.text.trim().isEmpty ? null : _remarksController.text.trim(),
        'amenities': _selectedAmenities,
        'images': _propertyImages,
        'videos': _propertyVideos,
        'additional_details': _additionalDetails,
        'possession_date': (toBeAvailableId.isNotEmpty && _selectedStatus == toBeAvailableId)
            ? _availableDate?.toIso8601String().substring(0, 10)
            : null,
      };
      if (widget.property == null && PropertySharingController.instance.canManageProperties) {
        propertyData['share_with_admins'] = _shareWithAdmins;
      }

      if (widget.property == null) {
        final repository = PropertiesRepository();
        final duplicateResult = await repository.checkDuplicate({
          'property_type_id': _selectedType,
          'title': _titleController.text.trim(),
          'flat_no': _flatNoController.text.trim(),
          'block_wing': _blockWingController.text.trim(),
          'latitude': _latitude,
          'longitude': _longitude,
          'google_place_id': _googlePlaceId,
          'owner_mobile': _ownerMobileController.text.trim(),
        });

        if (duplicateResult['duplicate'] == true) {
          if (mounted) {
            Navigator.of(context, rootNavigator: true).pop(); // pop loading spinner
          }

          final details = duplicateResult['details'] as Map<String, dynamic>? ?? {};
          final propName = details['propertyName'] ?? 'Unknown';
          final ownerName = details['ownerName'] ?? 'Unknown';
          final createdBy = details['createdBy'] ?? 'Unknown';

          final bool proceed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: CRMColors.warning),
                  SizedBox(width: 8),
                  Text('Possible Duplicate'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('A similar property already exists:'),
                  const SizedBox(height: 8),
                  Text('Property: $propName', style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('Owner: $ownerName'),
                  Text('Added by: $createdBy'),
                  const SizedBox(height: 16),
                  const Text('Do you want to create this anyway?'),
                ],
              ),
              actions: [
                TextButton(
                  child: const Text('Cancel'),
                  onPressed: () => Navigator.pop(ctx, false),
                ),
                TextButton(
                  child: const Text('Create Anyway'),
                  onPressed: () => Navigator.pop(ctx, true),
                ),
              ],
            ),
          ) ?? false;

          if (!proceed) {
            if (mounted) setState(() => _isSubmitting = false);
            return; // Abort submission
          }

          // Show loader again
          if (mounted) {
            showDialog(
              context: context,
              barrierDismissible: false,
              builder: (context) => const Center(child: CircularProgressIndicator()),
            );
          }
        }
      }

      final propertiesBloc = context.read<PropertiesBloc>();
      final bool awaitPersist = propertiesBloc.runtimeType == PropertiesBloc;
      final completer = awaitPersist ? Completer<PropertyModel>() : null;

      if (widget.property == null) {
        propertiesBloc.add(
          CreatePropertyEvent(propertyData, activeTab: widget.activeTab, completer: completer),
        );
      } else {
        propertiesBloc.add(
          UpdatePropertyEvent(widget.property!.id, propertyData, activeTab: widget.activeTab, completer: completer),
        );
      }

      if (completer != null) {
        await completer.future;
      }

      final sourceLeadId = widget.prefillData?['sourceLeadId']?.toString().trim() ?? '';
      if (widget.property == null && sourceLeadId.isNotEmpty) {
        try {
          await RequirementsRepository().updateSalesLeadStatus(
            leadId: sourceLeadId,
            status: 'Listed',
          );
        } catch (_) {
          // Property was saved; don't block closing the form if status sync fails
        }
      }

      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop(); // pop loading spinner
      }

      _isSaved = true;
      CRMDraftRepository().clearDraft('property');
      if (mounted) {
        Navigator.pop(context, true); // close form screen
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        Navigator.of(context, rootNavigator: true).pop(); // pop loading spinner
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to publish property: $e"), backgroundColor: CRMColors.danger),
        );
      }
    }
  }

  static const _areaCentersLookup = <String, LatLng>{
    'sanand': LatLng(22.992, 72.381),
    'gota': LatLng(23.101, 72.541),
    'vaishnodevi': LatLng(23.136, 72.542),
    'bhadaj': LatLng(23.090, 72.496),
    'shela': LatLng(23.001, 72.466),
    'science city': LatLng(23.079, 72.493),
    'sola': LatLng(23.075, 72.517),
    'gurukul': LatLng(23.048, 72.530),
    'ambli': LatLng(23.030, 72.497),
    'thaltej': LatLng(23.050, 72.508),
    'bodakdev': LatLng(23.040, 72.510),
    'satellite': LatLng(23.026, 72.525),
    'prahlad nagar': LatLng(23.012, 72.510),
    'chandlodia': LatLng(23.083, 72.552),
    'ranip': LatLng(23.080, 72.565),
    'bopal': LatLng(23.033, 72.464),
    'south bopal': LatLng(23.018, 72.470),
    'vastrapur': LatLng(23.037, 72.529),
    'changodar': LatLng(22.926, 72.448),
    'chandkheda': LatLng(23.112, 72.583),
    'tragad': LatLng(23.133, 72.559),
    'ghatlodia': LatLng(23.069, 72.536),
    'naranpura': LatLng(23.058, 72.556),
    'navrangpura': LatLng(23.037, 72.561),
    'powai': LatLng(19.1176, 72.9060),
  };

  void _pinAreaOnMap(String areaName) {
    final norm = areaName.trim().toLowerCase();
    LatLng? match;
    for (final entry in _areaCentersLookup.entries) {
      if (norm == entry.key || norm.contains(entry.key) || entry.key.contains(norm)) {
        match = entry.value;
        break;
      }
    }
    if (match != null) {
      setState(() {
        _latitude = match!.latitude;
        _longitude = match.longitude;
      });
      if (!AppShellTokens.isTestEnvironment) {
        try {
          _mapController.move(match, 14);
        } catch (_) {}
      }
    }
  }

  void _triggerDraftSaveFlash() {
    _saveCurrentDraft();
    setState(() {
      _isSavingDraft = true;
      _draftJustSaved = true;
    });
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _isSavingDraft = false);
    });
    Future.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _draftJustSaved = false);
    });
  }

  void _onStepChipTap(int targetStep) {
    if (targetStep == _currentStep) return;
    if (targetStep < _currentStep) {
      setState(() => _currentStep = targetStep);
      return;
    }
    if (_isAddMode) {
      for (var s = _currentStep; s < targetStep; s++) {
        final missing = _missingRequiredFields(s);
        if (missing.isNotEmpty) {
          if (s != _currentStep) setState(() => _currentStep = s);
          _showRequiredFieldsWarning(missing);
          return;
        }
      }
      if (!CRMFormUtils.validateAndScroll(_formKey, context)) {
        _showRequiredFieldsWarning(_missingRequiredFields(_currentStep));
        return;
      }
    }
    setState(() => _currentStep = targetStep);
  }

  String _formatIndianWords(double amount) {
    if (amount >= 1e7) {
      final cr = (amount / 1e7).toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
      return '₹$cr Cr';
    }
    if (amount >= 1e5) {
      final lk = (amount / 1e5).toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '');
      return '₹$lk Lakh';
    }
    if (amount >= 1e3) {
      final k = (amount / 1e3).toStringAsFixed(1).replaceAll(RegExp(r'\.0$'), '');
      return '₹${k}K';
    }
    if (amount > 0) return '₹${amount.round()}';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.property != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 640;
        final showSideBySide = constraints.maxWidth >= 1080;
        final sidePadding = _addFormSidePadding(constraints.maxWidth);

        return Scaffold(
          backgroundColor: PvTokens.pageBg(context),
          body: CRMForm(
            formKey: _formKey,
            isDirty: true,
            onSave: () async {
              _onSavePressed();
              return true;
            },
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      sidePadding,
                      isMobile ? 16 : 22,
                      sidePadding,
                      28,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1180),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            NwHeader(
                              isEdit: isEdit,
                              editCode: widget.property?.propertyCode,
                              isSavingDraft: _isSavingDraft,
                              onBack: () => Navigator.pop(context),
                            ),
                            const SizedBox(height: 18),
                            _buildWizardProgress(isMobile, sidePadding: sidePadding),
                            const SizedBox(height: 20),
                            if (showSideBySide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildActiveStepContent(isMobile)),
                                  const SizedBox(width: 22),
                                  SizedBox(
                                    width: 340,
                                    child: _buildRightSidebar(),
                                  ),
                                ],
                              )
                            else ...[
                              _buildActiveStepContent(isMobile),
                              const SizedBox(height: 20),
                              _buildRightSidebar(),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _buildWizardActions(isEdit, sidePadding: sidePadding),
              ],
            ),
          ),
        );
      },
    );
  }

  EdgeInsets _stepCardPadding(bool isMobile) {
    return isMobile
        ? const EdgeInsets.fromLTRB(16, 18, 16, 20)
        : const EdgeInsets.fromLTRB(24, 22, 24, 24);
  }

  Widget _twoCol(bool isMobile, Widget left, Widget right, {double gap = 14}) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          left,
          SizedBox(height: gap),
          right,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        SizedBox(width: gap),
        Expanded(child: right),
      ],
    );
  }

  Widget _threeCol(bool isMobile, List<Widget> items, {double gap = 14}) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1) SizedBox(height: gap),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++) ...[
          Expanded(child: items[i]),
          if (i < items.length - 1) SizedBox(width: gap),
        ],
      ],
    );
  }

  Widget _fourCol(
    bool isMobile,
    List<Widget> items, {
    List<int>? flexes,
    double gap = 12,
  }) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < items.length; i++) ...[
            items[i],
            if (i < items.length - 1) SizedBox(height: gap),
          ],
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < items.length; i++) ...[
          Expanded(
            flex: (flexes != null && i < flexes.length) ? flexes[i] : 1,
            child: items[i],
          ),
          if (i < items.length - 1) SizedBox(width: gap),
        ],
      ],
    );
  }

  double _addFormSidePadding(double availableWidth) {
    if (availableWidth < 600) return 14;
    if (availableWidth < 1024) return 22;
    return 28;
  }

  Widget _buildWizardProgress(bool isMobile, {double? sidePadding}) {
    bool isStepReady(int step) => _missingRequiredFieldsForPreview(step).isEmpty;
    return NwStepBar(
      currentStep: _currentStep,
      stepCompleted: [
        isStepReady(0),
        isStepReady(1),
        isStepReady(2),
        isStepReady(3),
      ],
      onStepTap: _onStepChipTap,
    );
  }

  /// Evaluates step completeness even in Edit mode for the progress bar and checklist.
  List<String> _missingRequiredFieldsForPreview(int step) {
    bool isEmpty(String? v) => v == null || v.trim().isEmpty;
    final categoryName = widget.metadata.categories
        .firstWhere((c) => c.id == _selectedCategory, orElse: () => LookupItem(id: '', name: ''))
        .name
        .trim()
        .toLowerCase();
    final listingItem = widget.metadata.listingTypes
        .firstWhere((l) => l.id == _selectedListingType, orElse: () => LookupItem(id: '', name: ''));
    final isLand = categoryName.contains('land') || categoryName.contains('plot');
    final isRent = listingItem.name.trim().toLowerCase() == 'rent' || listingItem.id == 'rent';

    final missing = <String>[];
    switch (step) {
      case 0:
        if (isEmpty(_titleController.text)) missing.add('Location / Property Name');
        if (isEmpty(_selectedCategory)) missing.add('Category');
        if (isEmpty(_selectedListingType)) missing.add('Listing Type');
        if (isEmpty(_selectedType)) missing.add('Property Type');
        if (isEmpty(_selectedStatus)) missing.add('Property Status');
        break;
      case 1:
        if (isEmpty(_selectedCity)) missing.add('City');
        if (isEmpty(_selectedArea)) missing.add('Area');
        if (isEmpty(_street1Controller.text) && isEmpty(_street2Controller.text)) {
          missing.add('Address Street 1 or Street 2');
        }
        break;
      case 2:
        if (isEmpty(_priceController.text)) missing.add('Price');
        if (!isLand && isEmpty(_superBuiltupController.text)) missing.add('Super Builtup Area');
        if (isLand && isEmpty(_plotController.text)) missing.add('Plot Area Size');
        if (isRent && isEmpty(_selectedDepositMonth)) missing.add('Deposit Months');
        break;
      case 3:
        if (isEmpty(_ownerNameController.text)) missing.add('Contact Name');
        if (_ownerMobileController.text.replaceAll(RegExp(r'\D'), '').length < 10) {
          missing.add('Contact Mobile');
        }
        break;
    }
    return missing;
  }

  Widget _buildRightSidebar() {
    final categoryItem = widget.metadata.categories.firstWhere(
      (c) => c.id == _selectedCategory,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final catLower = categoryItem.name.trim().toLowerCase();
    final isLand = catLower.contains('land') || catLower.contains('plot');
    final isIndustrial = catLower.contains('industrial');
    final isRes = catLower.contains('residential');

    final listingItem = widget.metadata.listingTypes.firstWhere(
      (l) => l.id == _selectedListingType,
      orElse: () => LookupItem(id: '', name: 'Rent'),
    );
    final isRent = listingItem.name.toLowerCase().contains('rent') || listingItem.id == 'rent';

    final statusItem = widget.metadata.statuses.firstWhere(
      (s) => s.id == _selectedStatus,
      orElse: () => LookupItem(id: '', name: 'Available'),
    );

    final typeItem = widget.metadata.types.firstWhere(
      (t) => t.id == _selectedType,
      orElse: () => LookupItem(id: '', name: ''),
    );

    final configItem = widget.metadata.configurations.firstWhere(
      (c) => c.id == _selectedConfig,
      orElse: () => LookupItem(id: '', name: ''),
    );

    final cityItem = _cities.firstWhere(
      (c) => c.id == _selectedCity,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final areaItem = _areas.firstWhere(
      (a) => a.id == _selectedArea,
      orElse: () => AreaLookup(id: '', name: '', cityId: '', pincode: ''),
    );

    final priceNum = CRMCurrencyFormatter.parse(_priceController.text);
    final formattedPrice = priceNum > 0 ? _priceController.text.trim() : '';

    final sizeStr = isLand
        ? _plotController.text.trim()
        : (_superBuiltupController.text.trim().isNotEmpty
            ? _superBuiltupController.text.trim()
            : _plotController.text.trim());
    final areaUnit = _additionalDetails['area_unit']?.toString() ?? 'Sq.ft';

    final chips = <String>[
      if (typeItem.name.isNotEmpty) typeItem.name,
      if (isRes && configItem.name.isNotEmpty) configItem.name,
      if (sizeStr.isNotEmpty) '$sizeStr $areaUnit',
      if (_additionalDetails['corner_plot'] == true) 'Corner plot',
      if (_facingController.text.trim().isNotEmpty) '${_facingController.text.trim()} facing',
      if (_additionalDetails['title_clear'] == true) 'Title clear',
    ];

    final hasPin = _latitude != null &&
        _longitude != null &&
        _latitude != 0 &&
        _longitude != 0 &&
        !((_latitude! - 23.0225).abs() < 0.0001 && (_longitude! - 72.5714).abs() < 0.0001);

    final hasLegal = (_additionalDetails['survey_number']?.toString().trim().isNotEmpty ?? false) ||
        (_additionalDetails['tp_scheme']?.toString().trim().isNotEmpty ?? false) ||
        (_additionalDetails['final_plot_number']?.toString().trim().isNotEmpty ?? false) ||
        (_additionalDetails['rera']?.toString().trim().isNotEmpty ?? false) ||
        _additionalDetails['title_clear'] == true;

    final hasDetails = _facingController.text.trim().isNotEmpty ||
        _selectedConfig != null ||
        _selectedFurnishing != null;

    final checks = [
      NwQualityCheck('Name, type & status', _missingRequiredFieldsForPreview(0).isEmpty),
      NwQualityCheck('3+ photos', _propertyImages.length >= 3),
      NwQualityCheck('Walkthrough video', _propertyVideos.isNotEmpty),
      NwQualityCheck('City, area & address', _missingRequiredFieldsForPreview(1).isEmpty),
      NwQualityCheck('Map pin', hasPin),
      NwQualityCheck('Price & size', _missingRequiredFieldsForPreview(2).isEmpty),
      NwQualityCheck(
        (isLand || isIndustrial) ? 'Legal details' : 'Facing / details',
        (isLand || isIndustrial) ? hasLegal : hasDetails,
      ),
      NwQualityCheck('Contact details', _missingRequiredFieldsForPreview(3).isEmpty),
    ];

    return NwRightSidebar(
      title: _titleController.text,
      areaName: areaItem.name,
      cityName: cityItem.name,
      listingTag: listingItem.name.isNotEmpty ? listingItem.name : 'Rent',
      statusLabel: statusItem.name.isNotEmpty ? statusItem.name : 'Available',
      formattedPrice: formattedPrice,
      isRent: isRent,
      isNegotiable: _additionalDetails['negotiable'] == true,
      coverImageUrl: _propertyImages.isNotEmpty ? _propertyImages.first : null,
      featureChips: chips,
      checks: checks,
    );
  }

  Widget _buildActiveStepContent(bool isMobile) {
    switch (_currentStep) {
      case 0:
        return _buildBasicStep(isMobile);
      case 1:
        return _buildLocationStep(isMobile);
      case 2:
        return _buildPricingStep(isMobile);
      case 3:
        return _buildContactsStep(isMobile);
      default:
        return const SizedBox.shrink();
    }
  }

  String _compactPropertyName(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  List<String> _propertyNameTokens(String value) {
    return value
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((token) => token.isNotEmpty)
        .toList();
  }

  bool _propertyNameMatchesQuery(String propertyName, String query) {
    final trimmedQuery = query.trim();
    if (trimmedQuery.isEmpty) return false;

    final compactName = _compactPropertyName(propertyName);
    final compactQuery = _compactPropertyName(trimmedQuery);
    if (compactQuery.isEmpty) return false;
    if (compactName.contains(compactQuery)) return true;

    final nameTokens = _propertyNameTokens(propertyName);
    final queryTokens = _propertyNameTokens(trimmedQuery);
    if (nameTokens.isEmpty || queryTokens.isEmpty) return false;

    final wordsMatch = queryTokens.every(
      (queryToken) => nameTokens.any((nameToken) => nameToken.contains(queryToken)),
    );
    if (wordsMatch) return true;

    final sortedName = ([...nameTokens]..sort()).join();
    final sortedQuery = ([...queryTokens]..sort()).join();
    return sortedName.contains(sortedQuery);
  }

  int _propertyNameMatchRank(String propertyName, String query) {
    final compactName = _compactPropertyName(propertyName);
    final compactQuery = _compactPropertyName(query);
    if (compactName == compactQuery) return 0;
    if (compactName.startsWith(compactQuery)) return 1;
    if (compactName.contains(compactQuery)) return 2;
    return 3;
  }

  void _setPropertyNameSuggestions(Iterable<String> titles) {
    final unique = <String, String>{};
    for (final title in titles) {
      final trimmed = title.trim();
      if (trimmed.isEmpty) continue;
      unique.putIfAbsent(trimmed.toLowerCase(), () => trimmed);
    }
    _propertyNameSuggestions = unique.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  Future<void> _loadPropertyNameSuggestions() async {
    try {
      final blocState = context.read<PropertiesBloc>().state;
      if (blocState is PropertiesLoaded) {
        _setPropertyNameSuggestions(blocState.properties.map((p) => p.title));
        if (mounted) setState(() {});
      }

      final titles = await PropertiesService().getDistinctPropertyTitles();
      if (!mounted) return;
      setState(() => _setPropertyNameSuggestions(titles));
    } catch (_) {}
  }

  Iterable<String> _matchingPropertyNames(String query) {
    final matches = _propertyNameSuggestions
        .where((name) => _propertyNameMatchesQuery(name, query))
        .toList()
      ..sort((a, b) {
        final rank = _propertyNameMatchRank(a, query).compareTo(_propertyNameMatchRank(b, query));
        if (rank != 0) return rank;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });
    if (matches.length <= 12) return matches;
    return matches.take(12);
  }

  Widget _buildPropertyNameField() {
    return RawAutocomplete<String>(
      textEditingController: _titleController,
      focusNode: _titleFocusNode,
      optionsBuilder: (textEditingValue) {
        return _matchingPropertyNames(textEditingValue.text);
      },
      displayStringForOption: (option) => option,
      onSelected: (selection) {
        _titleController.value = TextEditingValue(
          text: selection,
          selection: TextSelection.collapsed(offset: selection.length),
        );
      },
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth.isFinite && constraints.maxWidth > 0) {
              _titleFieldWidth = constraints.maxWidth;
            }
            return NwFieldShell(
              label: 'Location / property name',
              required: true,
              child: TextFormField(
                controller: controller,
                focusNode: focusNode,
                style: AppShellTokens.inter(
                  fontSize: 13.5,
                  color: PvTokens.ink(context),
                ),
                decoration: nwInputDecoration(
                  context,
                  hintText: 'e.g. Sakar Heights, Tower B',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 17,
                    color: PvTokens.muted(context),
                  ),
                  suffixIcon: IconButton(
                    icon: const Icon(
                      Icons.manage_search_rounded,
                      color: Color(0xFF047857),
                      size: 19,
                    ),
                    onPressed: _showSearchPropertyDialog,
                    tooltip: 'Search existing properties',
                  ),
                ),
                validator: (v) =>
                    v!.isEmpty ? 'Location / Property Name is required' : null,
                onFieldSubmitted: (_) => onFieldSubmitted(),
              ),
            );
          },
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        final fieldWidth = _titleFieldWidth;
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            color: CRMColors.cardBgOf(context),
            borderRadius: BorderRadius.circular(CRMBorderRadius.s),
            child: SizedBox(
              width: fieldWidth,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  shrinkWrap: true,
                  itemCount: options.length,
                  separatorBuilder: (_, __) => Divider(
                    height: 1,
                    color: CRMColors.borderOf(context).withValues(alpha: 0.5),
                  ),
                  itemBuilder: (context, index) {
                    final option = options.elementAt(index);
                    return ListTile(
                      dense: true,
                      title: Text(
                        option,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CRMTypography.bodyMedium.copyWith(color: CRMColors.textOf(context)),
                      ),
                      onTap: () => onSelected(option),
                    );
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildShareWithAdminsToggle(bool isRent, {String? listingLabel}) {
    final sharing = PropertySharingController.instance;
    return ListenableBuilder(
      listenable: sharing,
      builder: (context, _) {
        if (!sharing.canManageProperties) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: NwShareAdminsCard(
            value: _shareWithAdmins,
            isRent: isRent,
            listingLabel: listingLabel,
            onChanged: (v) => setState(() => _shareWithAdmins = v),
          ),
        );
      },
    );
  }

  Widget _buildBasicStep(bool isMobile) {
    final selectedCategoryItem = widget.metadata.categories.firstWhere(
      (c) => c.id == _selectedCategory,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final categoryName = selectedCategoryItem.name.trim().toLowerCase();
    final isLandOrIndustrial = categoryName.contains('land') ||
        categoryName.contains('plot') ||
        categoryName.contains('industrial');

    final filteredTypes = _getFilteredTypes();
    if (_selectedType != null &&
        !filteredTypes.any((t) => t.id == _selectedType)) {
      _selectedType = filteredTypes.isNotEmpty ? filteredTypes.first.id : null;
    }
    final filteredConfigs = _getFilteredConfigs();
    if (_selectedConfig != null &&
        !filteredConfigs.any((c) => c.id == _selectedConfig)) {
      _selectedConfig = null;
    }

    final selectedListingTypeItem = widget.metadata.listingTypes.firstWhere(
      (l) => l.id == _selectedListingType,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final listingName = selectedListingTypeItem.name.trim().toLowerCase();
    final isRent = listingName.contains('rent');

    final filteredStatuses = widget.metadata.statuses.where((s) {
      final name = s.name.toLowerCase();
      if (isRent) {
        return name == 'available' ||
            name.contains('rented out') ||
            name.contains('to be available');
      } else {
        return name == 'available' ||
            name.contains('to be available') ||
            name.contains('sold out') ||
            name == 'sold';
      }
    }).toList()
      ..sort((a, b) {
        int rank(LookupItem s) {
          final n = s.name.toLowerCase();
          if (n == 'available') return 0;
          if (n.contains('to be available')) return 1;
          return 2;
        }

        return rank(a).compareTo(rank(b));
      });

    final toBeAvailableStatus = widget.metadata.statuses.firstWhere(
      (s) => s.name.toLowerCase().contains('to be available'),
      orElse: () => LookupItem(id: '', name: ''),
    );
    final String toBeAvailableId = toBeAvailableStatus.id;

    if (_selectedStatus != null &&
        !filteredStatuses.any((s) => s.id == _selectedStatus)) {
      _selectedStatus =
          filteredStatuses.isNotEmpty ? filteredStatuses.first.id : null;
    }

    final categoryField = NwFieldShell(
      label: 'Category',
      required: true,
      child: NwChipSelector<String>(
        options: widget.metadata.categories
            .map((c) => NwChipOption(value: c.id, label: c.name))
            .toList(),
        selectedValue:
            widget.metadata.categories.any((c) => c.id == _selectedCategory)
                ? _selectedCategory
                : null,
        onSelected: (v) {
          setState(() {
            _selectedCategory = v;
            _selectedType = null;
            _selectedConfig = null;
          });
        },
        onAddTap: _isSuperAdmin ? () => _showAddMasterDialog('category') : null,
        onDeleteTap: _isSuperAdmin
            ? (id) {
                final item = widget.metadata.categories.firstWhere(
                  (c) => c.id == id,
                  orElse: () => LookupItem(id: id, name: id),
                );
                _confirmDeleteMaster('category', id, item.name);
              }
            : null,
      ),
    );

    final listingTypeField = NwFieldShell(
      label: 'Listing type',
      required: true,
      child: NwChipSelector<String>(
        options: widget.metadata.listingTypes
            .map((l) => NwChipOption(value: l.id, label: l.name))
            .toList(),
        selectedValue: widget.metadata.listingTypes
                .any((l) => l.id == _selectedListingType)
            ? _selectedListingType
            : null,
        onSelected: (v) {
          setState(() {
            _selectedListingType = v;
            final matched = widget.metadata.listingTypes.firstWhere(
              (l) => l.id == _selectedListingType,
              orElse: () => LookupItem(id: '', name: ''),
            );
            final nowRent = matched.name.trim().toLowerCase() == 'rent' ||
                matched.id == 'rent';
            if (!nowRent) {
              _selectedDepositMonth = null;
              _depositController.text = CRMCurrencyFormatter.format(0.0);
              _maintenanceController.text = '';
              _brokerageController.text = '';
            }
            _onPriceChanged();
          });
        },
        onAddTap: _isSuperAdmin ? () => _showAddMasterDialog('listing-type') : null,
        onDeleteTap: _isSuperAdmin
            ? (id) {
                final item = widget.metadata.listingTypes.firstWhere(
                  (l) => l.id == id,
                  orElse: () => LookupItem(id: id, name: id),
                );
                _confirmDeleteMaster('listing-type', id, item.name);
              }
            : null,
      ),
    );

    final propertyTypeField = NwFieldShell(
      label: 'Property type',
      required: true,
      hint: 'options change with category',
      child: NwChipSelector<String>(
        options: filteredTypes
            .map((t) => NwChipOption(value: t.id, label: t.name))
            .toList(),
        selectedValue: filteredTypes.any((t) => t.id == _selectedType)
            ? _selectedType
            : null,
        onSelected: (v) => setState(() => _selectedType = v),
        onAddTap: _isAdminOrSuperAdmin ? () => _showAddMasterDialog('property-type') : null,
        onDeleteTap: _isSuperAdmin
            ? (id) {
                final item = filteredTypes.firstWhere(
                  (t) => t.id == id,
                  orElse: () => LookupItem(id: id, name: id),
                );
                _confirmDeleteMaster('property-type', id, item.name);
              }
            : null,
        emptyLabel: 'No property types in this category${_isAdminOrSuperAdmin ? ' — tap + Add' : ''}',
      ),
    );

    final configField = !isLandOrIndustrial
        ? NwFieldShell(
            label: 'Configuration / BHK',
            hint: 'options change with category',
            child: NwChipSelector<String?>(
              options: [
                const NwChipOption<String?>(value: null, label: 'None', deletable: false),
                ...filteredConfigs
                    .map((c) => NwChipOption<String?>(value: c.id, label: c.name)),
              ],
              selectedValue: (_selectedConfig != null &&
                      filteredConfigs.any((c) => c.id == _selectedConfig))
                  ? _selectedConfig
                  : null,
              onSelected: _onConfigurationChanged,
              onAddTap: _isAdminOrSuperAdmin ? () => _showAddMasterDialog('configuration') : null,
              onDeleteTap: _isSuperAdmin
                  ? (id) {
                      if (id == null) return;
                      final item = filteredConfigs.firstWhere(
                        (c) => c.id == id,
                        orElse: () => LookupItem(id: id, name: id),
                      );
                      _confirmDeleteMaster('configuration', id, item.name);
                    }
                  : null,
            ),
          )
        : null;

    final statusField = NwFieldShell(
      label: 'Property status',
      required: true,
      child: NwChipSelector<String>(
        options: filteredStatuses
            .map((s) => NwChipOption(value: s.id, label: s.name))
            .toList(),
        selectedValue: filteredStatuses.any((s) => s.id == _selectedStatus)
            ? _selectedStatus
            : null,
        onSelected: (v) {
          setState(() {
            _selectedStatus = v;
            if (v == toBeAvailableId && _availableDate == null) {
              _availableDate = DateTime.now();
            }
          });
        },
      ),
    );

    return NwCard(
      title: 'Basic property setup',
      subtitle: 'Listing definitions, categories and media',
      padding: _stepCardPadding(isMobile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildPropertyNameField(),
          const SizedBox(height: 16),
          if (widget.property == null)
            _buildShareWithAdminsToggle(
              isRent,
              listingLabel: isRent
                  ? 'Rent'
                  : (listingName == 'resale' || listingName == 're-sale')
                      ? 'Re-Sale'
                      : (selectedListingTypeItem.name.trim().isNotEmpty
                          ? selectedListingTypeItem.name.trim()
                          : 'Re-Sale'),
            ),
          _twoCol(isMobile, categoryField, listingTypeField),
          const SizedBox(height: 16),
          propertyTypeField,
          if (configField != null) ...[
            const SizedBox(height: 16),
            configField,
          ],
          const SizedBox(height: 16),
          statusField,
          if (toBeAvailableId.isNotEmpty &&
              _selectedStatus == toBeAvailableId) ...[
            const SizedBox(height: 14),
            CRMDatePicker(
              labelText: 'Available Date',
              initialDate: _availableDate,
              isRequired: true,
              onDateSelected: (date) => setState(() => _availableDate = date),
            ),
          ],
          const SizedBox(height: 18),
          NwFieldShell(
            label: 'Photos / attachments',
            hint:
                '${_propertyImages.length} / ${UploadLimitsManager().maxImages} · first is cover',
            child: CRMImagePicker(
              imageUrls: _propertyImages,
              onImageAdded: (url) => setState(() => _propertyImages.add(url)),
              onImageRemoved: (index) =>
                  setState(() => _propertyImages.removeAt(index)),
              onImageReplaced: (index, url) =>
                  setState(() => _propertyImages[index] = url),
              onImagesReordered: (newUrls) => setState(() {
                _propertyImages
                  ..clear()
                  ..addAll(newUrls);
              }),
              maxImages: UploadLimitsManager().maxImages,
              uploadEndpoint: '/properties/upload-media',
              compactThumbnails: true,
            ),
          ),
          const SizedBox(height: 16),
          NwFieldShell(
            label: 'Property videos',
            hint: '${_propertyVideos.length} / ${UploadLimitsManager().maxVideos}',
            child: CRMVideoPicker(
              videoUrls: _propertyVideos,
              onVideoAdded: (url) => setState(() => _propertyVideos.add(url)),
              onVideoRemoved: (index) =>
                  setState(() => _propertyVideos.removeAt(index)),
              maxVideos: UploadLimitsManager().maxVideos,
              uploadEndpoint: '/properties/upload-media',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStep(bool isMobile) {
    final selectedCategoryItem = widget.metadata.categories.firstWhere(
      (c) => c.id == _selectedCategory,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final categoryName = selectedCategoryItem.name.trim().toLowerCase();
    final isCommercial = categoryName.contains('commercial') ||
        selectedCategoryItem.id == 'commercial';
    final flatNoLabel = isCommercial ? 'Office / Shop Number' : 'Flat Number';

    final cityField = NwFieldShell(
      label: 'City',
      required: true,
      child: NwChipSelector<String>(
        options:
            _cities.map((c) => NwChipOption(value: c.id, label: c.name)).toList(),
        selectedValue: _cities.any((c) => c.id == _selectedCity)
            ? _selectedCity
            : null,
        onSelected: (v) {
          setState(() => _selectedCity = v);
          _updateAreasForCity(v);
        },
        onAddTap: _isSuperAdmin ? _showAddCityDialog : null,
        onDeleteTap: _isSuperAdmin
            ? (id) {
                final item = _cities.firstWhere(
                  (c) => c.id == id,
                  orElse: () => LookupItem(id: id, name: id),
                );
                _confirmDeleteMaster('city', id, item.name);
              }
            : null,
      ),
    );

    final sectionField = NwFieldShell(
      label: 'Section (વિભાગ)',
      hint: 'optional',
      child: NwDropdownField<String?>(
        value: _sectionOptions.contains(_selectedSection) ? _selectedSection : null,
        hintText: 'None',
        options: [
          const NwDropdownOption<String?>(value: null, label: 'None'),
          ..._sectionOptions
              .map((s) => NwDropdownOption<String?>(value: s, label: s)),
        ],
        onChanged: (v) => setState(() => _selectedSection = v),
      ),
    );

    final areaQuery = _areaSearchController.text.trim().toLowerCase();
    final matchingAreas = areaQuery.isEmpty
        ? _filteredAreas
        : _filteredAreas
            .where((a) => a.name.toLowerCase().contains(areaQuery))
            .toList();

    final areaField = NwFieldShell(
      label: 'Area',
      required: true,
      hint: 'type to search or pick one',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _areaSearchController,
            onChanged: (_) => setState(() {}),
            style:
                AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
            decoration: nwInputDecoration(
              context,
              hintText: 'Search area (e.g. Gota, Bopal, Sanand)',
              prefixIcon: Icon(
                Icons.search_rounded,
                size: 16,
                color: PvTokens.muted(context),
              ),
              suffixIcon: _areaSearchController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16),
                      onPressed: () =>
                          setState(() => _areaSearchController.clear()),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          NwChipSelector<String>(
            options: matchingAreas
                .take(18)
                .map((a) => NwChipOption(value: a.id, label: a.name))
                .toList(),
            selectedValue: _filteredAreas.any((a) => a.id == _selectedArea)
                ? _selectedArea
                : null,
            onSelected: (v) {
              setState(() => _selectedArea = v);
              final matched = _filteredAreas.firstWhere(
                (a) => a.id == v,
                orElse: () =>
                    AreaLookup(id: '', name: '', cityId: '', pincode: ''),
              );
              if (matched.name.isNotEmpty) {
                _pinAreaOnMap(matched.name);
              }
            },
            onAddTap: (_isAdminOrSuperAdmin && _selectedCity != null) ? () => _showAddAreaDialog() : null,
            onDeleteTap: _isSuperAdmin
                ? (id) {
                    final item = _filteredAreas.firstWhere(
                      (a) => a.id == id,
                      orElse: () => AreaLookup(id: id, name: id, cityId: '', pincode: ''),
                    );
                    _confirmDeleteMaster('area', id, item.name);
                  }
                : null,
            addLabel: '+ Add area',
            emptyLabel: _selectedCity == null
                ? 'Select a city first'
                : 'No matching areas',
          ),
        ],
      ),
    );

    final selectedTypeItem = widget.metadata.types.firstWhere(
      (t) => t.id == _selectedType,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final propertyTypeName = selectedTypeItem.name.trim().toLowerCase();
    final isLandOrIndustrial = categoryName.contains('land') ||
        categoryName.contains('plot') ||
        categoryName.contains('industrial');
    final isBungalow = !isLandOrIndustrial &&
        (propertyTypeName.contains('bungalow') ||
            propertyTypeName.contains('villa') ||
            propertyTypeName.contains('rowhouse') ||
            propertyTypeName.contains('house') ||
            propertyTypeName.contains('tenament'));

    final blockWingField = _wrapHighlight(
      'block_wing',
      NwFieldShell(
        label: 'Block / Wing',
        hint: 'optional',
        child: TextFormField(
          controller: _blockWingController,
          style:
              AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
          decoration: nwInputDecoration(context, hintText: 'e.g. Tower B'),
        ),
      ),
    );

    final flatNoField = _wrapHighlight(
      'flat_no',
      NwFieldShell(
        label: flatNoLabel,
        hint: 'optional',
        child: TextFormField(
          controller: _flatNoController,
          style:
              AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
          decoration: nwInputDecoration(context, hintText: 'e.g. 402'),
        ),
      ),
    );

    final street1Field = NwFieldShell(
      label: 'Address Street 1',
      required: true,
      child: TextFormField(
        controller: _street1Controller,
        style:
            AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        maxLines: 2,
        decoration: nwInputDecoration(
          context,
          hintText: 'Plot / unit no., society, street',
          multiline: true,
        ),
        validator: (v) {
          if (_street1Controller.text.trim().isEmpty &&
              _street2Controller.text.trim().isEmpty) {
            return 'At least one of Address Street 1 or Street 2 is required';
          }
          return null;
        },
      ),
    );

    final street2Field = NwFieldShell(
      label: 'Address Street 2',
      hint: 'optional',
      child: TextFormField(
        controller: _street2Controller,
        style:
            AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        maxLines: 2,
        decoration: nwInputDecoration(
          context,
          hintText: 'Road / area landmark / street 2',
          multiline: true,
        ),
      ),
    );

    final landmarkField = NwFieldShell(
      label: 'Landmark / building name',
      hint: 'optional',
      child: TextFormField(
        controller: _landmarkController,
        style:
            AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        decoration:
            nwInputDecoration(context, hintText: 'e.g. near Science City Circle'),
      ),
    );

    return NwCard(
      title: 'Location',
      subtitle: 'City, area, address and directions',
      padding: _stepCardPadding(isMobile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _twoCol(isMobile, cityField, sectionField),
          const SizedBox(height: 16),
          areaField,
          if (!isLandOrIndustrial) ...[
            const SizedBox(height: 16),
            if (isBungalow)
              blockWingField
            else
              _twoCol(isMobile, blockWingField, flatNoField),
          ],
          const SizedBox(height: 16),
          _twoCol(isMobile, street1Field, street2Field),
          const SizedBox(height: 16),
          landmarkField,
          const SizedBox(height: 16),
          NwMapPinCard(
            latitude: _latitude,
            longitude: _longitude,
            mapController: _mapController,
            onPinPicked: (pt) {
              setState(() {
                _latitude = pt.latitude;
                _longitude = pt.longitude;
              });
            },
            onOpenExternalMaps: _openInGoogleMaps,
          ),
        ],
      ),
    );
  }

  Widget _buildCustomTextField({
    required String label,
    required String key,
    bool isNumeric = false,
    bool isRequired = false,
    String? hint,
  }) {
    if (!_customControllers.containsKey(key)) {
      _customControllers[key] =
          TextEditingController(text: _additionalDetails[key]?.toString() ?? '');
    }
    final controller = _customControllers[key]!;
    return NwFieldShell(
      label: label,
      required: isRequired,
      hint: hint,
      child: TextFormField(
        controller: controller,
        style:
            AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
        decoration: nwInputDecoration(context),
        validator: (v) {
          if (isRequired && (v == null || v.trim().isEmpty)) {
            return '$label is required';
          }
          return null;
        },
        onChanged: (val) {
          setState(() {
            _additionalDetails[key] = isNumeric ? (double.tryParse(val) ?? val) : val;
          });
        },
      ),
    );
  }

  Widget _buildCustomBooleanField({
    required String label,
    required String key,
    bool isRequired = false,
  }) {
    final bool value = _additionalDetails[key] == true;
    return NwTickButton(
      label: label,
      checked: value,
      onTap: () {
        setState(() {
          _additionalDetails[key] = !value;
        });
      },
    );
  }

  Widget _buildCustomDropdownField({
    required String label,
    required String key,
    required List<String> options,
    bool isRequired = false,
  }) {
    final value = _additionalDetails[key]?.toString();
    final selectedValue = options.contains(value) ? value : null;
    return NwFieldShell(
      label: label,
      required: isRequired,
      child: NwDropdownField<String?>(
        value: selectedValue,
        hintText: 'Select',
        options: [
          const NwDropdownOption<String?>(value: null, label: 'None'),
          ...options.map((opt) => NwDropdownOption<String?>(value: opt, label: opt)),
        ],
        validator: (v) {
          if (isRequired && (v == null || v.isEmpty)) {
            return '$label is required';
          }
          return null;
        },
        onChanged: (val) {
          setState(() {
            _additionalDetails[key] = val;
          });
        },
      ),
    );
  }

  Widget _buildLandDetailsSection(bool isMobile, bool isLand, bool isIndustrial) {
    if (!isLand && !isIndustrial) return const SizedBox.shrink();

    final pLen = double.tryParse(_customControllers['plot_length']?.text.trim() ?? '') ??
        num.tryParse(_additionalDetails['plot_length']?.toString() ?? '')?.toDouble() ??
        0;
    final pWid = double.tryParse(_customControllers['plot_width']?.text.trim() ?? '') ??
        num.tryParse(_additionalDetails['plot_width']?.toString() ?? '')?.toDouble() ??
        0;
    final lxwText = (pLen > 0 && pWid > 0)
        ? '${pLen.toStringAsFixed(0)} × ${pWid.toStringAsFixed(0)} ft = ${CRMCurrencyFormatter.format(pLen * pWid)} sq.ft'
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NwSectionHeader(
          icon: Icons.straighten_rounded,
          title: 'Land details',
          subtitle: 'Plot dimensions and features',
          iconColor: Color(0xFFB45309),
          iconBg: Color(0xFFFFFBEB),
        ),
        _twoCol(
          isMobile,
          _buildCustomTextField(label: 'Plot length', hint: 'ft', key: 'plot_length', isNumeric: true),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCustomTextField(label: 'Plot width', hint: 'ft', key: 'plot_width', isNumeric: true),
              if (lxwText != null) ...[
                const SizedBox(height: 5),
                Text(
                  lxwText,
                  style: AppShellTokens.inter(fontSize: 11.5, color: PvTokens.muted(context)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _twoCol(
          isMobile,
          _buildCustomTextField(label: 'Frontage', hint: 'ft', key: 'frontage', isNumeric: true),
          _buildCustomTextField(label: 'Road width', hint: 'ft', key: 'road_width', isNumeric: true),
        ),
        if (isLand) ...[
          const SizedBox(height: 14),
          NwFieldShell(
            label: 'Plot shape',
            child: NwChipSelector<String>(
              options: const ['Square', 'Rectangle', 'Corner', 'Irregular', 'Other']
                  .map((s) => NwChipOption(value: s, label: s))
                  .toList(),
              selectedValue: _additionalDetails['plot_shape']?.toString(),
              onSelected: (val) => setState(() {
                _additionalDetails['plot_shape'] =
                    _additionalDetails['plot_shape'] == val ? null : val;
              }),
            ),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCustomBooleanField(label: 'Corner plot', key: 'corner_plot'),
            _buildCustomBooleanField(label: 'Boundary wall', key: 'boundary_wall'),
            _buildCustomBooleanField(label: 'Gate', key: 'gate'),
          ],
        ),
      ],
    );
  }

  Widget _buildLegalDetailsSection(bool isMobile, bool isLand, bool isIndustrial) {
    final isRent = widget.metadata.listingTypes
        .firstWhere((l) => l.id == _selectedListingType, orElse: () => LookupItem(id: '', name: 'Rent'))
        .name
        .toLowerCase()
        .contains('rent');
    if (!isLand && !isIndustrial && isRent) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NwSectionHeader(
          icon: Icons.description_outlined,
          title: 'Legal details',
          subtitle: 'Survey, scheme and approvals',
          iconColor: Color(0xFF2563EB),
          iconBg: Color(0xFFEFF6FF),
        ),
        _twoCol(
          isMobile,
          _buildCustomTextField(label: 'Survey number', key: 'survey_number'),
          isLand
              ? _buildCustomTextField(label: 'TP scheme', key: 'tp_scheme')
              : _buildCustomTextField(label: 'Zone', key: 'zone', isRequired: !isLand && !isIndustrial),
        ),
        if (isLand) ...[
          const SizedBox(height: 14),
          _twoCol(
            isMobile,
            _buildCustomTextField(label: 'Final plot number', key: 'final_plot_number'),
            _buildCustomDropdownField(
              label: 'NA status',
              key: 'na_status',
              options: const ['NA (Non-Agricultural)', 'NOC Pending', 'Agricultural', 'Commercial NA', 'Residential NA', 'Other'],
            ),
          ),
          const SizedBox(height: 14),
          _twoCol(
            isMobile,
            _buildCustomTextField(label: 'Zone', key: 'zone'),
            _buildCustomTextField(label: 'RERA number', key: 'rera'),
          ),
        ] else ...[
          const SizedBox(height: 14),
          _buildCustomTextField(label: 'RERA number', key: 'rera'),
        ],
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCustomBooleanField(label: 'Title clear', key: 'title_clear'),
            if (isIndustrial) ...[
              _buildCustomBooleanField(label: 'Occupancy Certificate (OC)', key: 'occupancy_certificate'),
              _buildCustomBooleanField(label: 'Fire NOC', key: 'fire_noc'),
              _buildCustomBooleanField(label: 'Pollution Clearance', key: 'pollution_clearance'),
              _buildCustomBooleanField(label: 'Factory License', key: 'factory_license'),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildUtilitiesSection(bool isMobile, bool isLand, bool isIndustrial) {
    if (!isLand && !isIndustrial) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NwSectionHeader(
          icon: Icons.water_drop_outlined,
          title: 'Utilities',
          subtitle: "What's connected on site",
          iconColor: Color(0xFF0891B2),
          iconBg: Color(0xFFECFEFF),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCustomBooleanField(label: 'Electricity', key: 'electricity'),
            _buildCustomBooleanField(label: 'Water supply', key: 'water_supply'),
            _buildCustomBooleanField(label: 'Borewell', key: 'borewell'),
            _buildCustomBooleanField(label: 'Sewer connection', key: 'sewer_connection'),
            _buildCustomBooleanField(label: 'Drainage', key: 'drainage'),
            if (isIndustrial) ...[
              _buildCustomBooleanField(label: 'Power Backup', key: 'power_backup'),
              _buildCustomBooleanField(label: 'Transformer', key: 'transformer'),
              _buildCustomBooleanField(label: 'Gas Pipeline', key: 'gas_pipeline'),
              _buildCustomBooleanField(label: 'Internet Connection', key: 'internet'),
              _buildCustomBooleanField(label: 'Fire Fighting System', key: 'fire_fighting_system'),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildParkingLogisticsSection(bool isMobile, bool isIndustrial) {
    if (!isIndustrial) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NwSectionHeader(
          icon: Icons.local_shipping_outlined,
          title: 'Parking & logistics',
          subtitle: 'Access, loading and crane capacity',
          iconColor: Color(0xFF047857),
          iconBg: Color(0xFFECFDF5),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCustomBooleanField(label: 'Truck Parking', key: 'truck_parking'),
            _buildCustomBooleanField(label: 'Container Access', key: 'container_access'),
            _buildCustomBooleanField(label: 'Loading Dock', key: 'loading_dock'),
            _buildCustomBooleanField(label: 'Loading Bay', key: 'loading_bay'),
            _buildCustomBooleanField(label: 'Crane Available', key: 'crane_available'),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: isMobile ? double.infinity : 280,
          child: _buildCustomTextField(label: 'Crane Capacity (Tons)', key: 'crane_capacity', isNumeric: true),
        ),
      ],
    );
  }

  Widget _buildIndustrialRoomsSection(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const NwSectionHeader(
          icon: Icons.factory_outlined,
          title: 'Rooms & building space',
          subtitle: 'Industrial office, shed and cabins',
          iconColor: Color(0xFF475569),
          iconBg: Color(0xFFF1F5F9),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildCustomBooleanField(label: 'Office Space Available', key: 'office_space'),
            _buildCustomBooleanField(label: 'Mezzanine Floor Available', key: 'mezzanine_floor'),
            _buildCustomBooleanField(label: 'Shed Area Available', key: 'shed_area'),
            _buildCustomBooleanField(label: 'Pantry', key: 'pantry'),
            _buildCustomBooleanField(label: 'Reception Area', key: 'reception'),
          ],
        ),
        const SizedBox(height: 14),
        _twoCol(
          isMobile,
          _buildCustomTextField(label: 'Number of Cabins', key: 'cabins', isNumeric: true),
          _buildCustomTextField(label: 'Number of Meeting Rooms', key: 'meeting_rooms', isNumeric: true),
        ),
      ],
    );
  }

  Widget _buildPricingStep(bool isMobile) {
    final selectedCategoryItem = widget.metadata.categories.firstWhere(
      (c) => c.id == _selectedCategory,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final categoryName = selectedCategoryItem.name.trim().toLowerCase();
    final isIndustrial = categoryName.contains('industrial') || selectedCategoryItem.id == 'industrial';
    final isCommercial = categoryName.contains('commercial') || selectedCategoryItem.id == 'commercial';
    final isLand = categoryName.contains('land') || categoryName.contains('plot');

    final selectedTypeItem = widget.metadata.types.firstWhere(
      (t) => t.id == _selectedType,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final propertyTypeName = selectedTypeItem.name.trim().toLowerCase();
    final isLandOrIndustrial = categoryName.contains('land') ||
        categoryName.contains('plot') ||
        categoryName.contains('industrial');
    final isBungalow = !isLandOrIndustrial &&
        (propertyTypeName.contains('bungalow') ||
            propertyTypeName.contains('villa') ||
            propertyTypeName.contains('rowhouse') ||
            propertyTypeName.contains('house') ||
            propertyTypeName.contains('tenament'));

    final showResidentialRooms = !isIndustrial && !isCommercial;
    final showFloors = !isIndustrial;

    final selectedListingTypeItem = widget.metadata.listingTypes.firstWhere(
      (l) => l.id == _selectedListingType,
      orElse: () => LookupItem(id: '', name: ''),
    );
    final listingName = selectedListingTypeItem.name.trim();
    final isRent = listingName.toLowerCase() == 'rent' || selectedListingTypeItem.id == 'rent';

    final String priceLabel;
    if (listingName.isNotEmpty) {
      if (listingName.toLowerCase() == 'rent') {
        priceLabel = 'Rent price';
      } else if (listingName.toLowerCase() == 're-sale' || listingName.toLowerCase() == 'resale') {
        priceLabel = 'Re-sale price';
      } else {
        priceLabel = '$listingName price';
      }
    } else {
      priceLabel = 'Rent / sale price';
    }

    final parsedPrice = CRMCurrencyFormatter.parse(_priceController.text);
    final wordsHint = parsedPrice > 0
        ? '${_formatIndianWords(parsedPrice)}${isRent ? ' per month' : ''}'
        : null;

    final activeAreaText = isLand ? _plotController.text : _superBuiltupController.text;
    final parsedArea = double.tryParse(activeAreaText.trim()) ?? 0;
    final unitName = (_additionalDetails['area_unit']?.toString() ?? 'sq.ft').toLowerCase();
    final perUnitHint = (parsedPrice > 0 && parsedArea > 0)
        ? '≈ ${CRMCurrencyFormatter.format((parsedPrice / parsedArea).roundToDouble())} per $unitName${isRent ? ' / month' : ''}'
        : null;

    final priceField = NwFieldShell(
      label: priceLabel,
      required: true,
      helperText: wordsHint,
      child: TextFormField(
        controller: _priceController,
        style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        keyboardType: TextInputType.number,
        inputFormatters: [IndianCurrencyFormatter()],
        decoration: nwInputDecoration(context, prefixText: '₹ ', hintText: 'e.g. 50,000'),
        validator: (v) => (v == null || CRMCurrencyFormatter.parse(v) <= 0) ? '$priceLabel is required' : null,
      ),
    );

    final negotiableWidget = Padding(
      padding: EdgeInsets.only(top: isMobile ? 0 : 24),
      child: _buildCustomBooleanField(
        label: 'Price negotiable',
        key: 'negotiable',
      ),
    );

    final depositMonthsField = NwFieldShell(
      label: 'Deposit months',
      required: isRent,
      child: Row(
        children: [
          Expanded(
            child: NwDropdownField<String?>(
              value: _depositMonthOptions.contains(_selectedDepositMonth) ? _selectedDepositMonth : null,
              hintText: 'Select',
              options: [
                const NwDropdownOption<String?>(value: null, label: 'None'),
                ..._depositMonthOptions.map((m) => NwDropdownOption<String?>(value: m, label: m)),
              ],
              validator: (v) => isRent && (v == null || v.isEmpty) ? 'Deposit months required' : null,
              onChanged: (v) {
                setState(() {
                  _selectedDepositMonth = v;
                  _calculateDeposit();
                });
              },
            ),
          ),
          if (_isSuperAdmin) ...[
            const SizedBox(width: 4),
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF047857), size: 20),
              onPressed: _showAddCustomMonthsDialog,
              tooltip: 'Add Custom Months',
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            ),
          ],
          if (_isSuperAdmin && _selectedDepositMonth != null) ...[
            IconButton(
              icon: const Icon(Icons.cancel_outlined, color: Color(0xFFEF4444), size: 18),
              onPressed: () {
                final toRemove = _selectedDepositMonth!;
                setState(() {
                  _depositMonthOptions.remove(toRemove);
                  _selectedDepositMonth = null;
                  _calculateDeposit();
                });
              },
              tooltip: 'Remove Selected Month',
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
            ),
          ],
        ],
      ),
    );

    final depositField = NwFieldShell(
      label: 'Deposit amount',
      hint: 'auto',
      child: TextFormField(
        controller: _depositController,
        enabled: false,
        style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.muted(context)),
        decoration: nwInputDecoration(context, prefixText: '₹ ', enabled: false),
      ),
    );

    final superBuiltupField = NwFieldShell(
      label: 'Built-up area',
      required: !isLand,
      hint: 'Sq.ft',
      helperText: !isLand ? perUnitHint : null,
      child: TextFormField(
        controller: _superBuiltupController,
        style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        keyboardType: TextInputType.number,
        decoration: nwInputDecoration(context, hintText: '1,250'),
        validator: (v) {
          if (isLand) return null;
          return (v == null || v.trim().isEmpty) ? 'Area required' : null;
        },
        onChanged: (_) => setState(() {}),
      ),
    );

    final carpetField = _wrapHighlight(
      'carpet_area',
      NwFieldShell(
        label: 'Carpet area',
        hint: 'optional · Sq.ft',
        child: TextFormField(
          controller: _carpetController,
          style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
          keyboardType: TextInputType.number,
          decoration: nwInputDecoration(context, hintText: '950'),
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (v) {
            if (v != null && v.trim().isNotEmpty) {
              final carpetVal = double.tryParse(v.trim());
              if (carpetVal == null) return 'Invalid number';
              final superVal = double.tryParse(_superBuiltupController.text.trim());
              if (superVal != null && carpetVal > superVal) {
                return 'Cannot exceed Built-up Area (${_superBuiltupController.text.trim()})';
              }
            }
            return null;
          },
        ),
      ),
    );

    final plotSizeField = _wrapHighlight(
      'plot_area',
      NwFieldShell(
        label: 'Plot area size',
        required: isLand,
        hint: 'Sq.ft',
        helperText: isLand ? perUnitHint : null,
        child: TextFormField(
          controller: _plotController,
          style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
          keyboardType: TextInputType.number,
          decoration: nwInputDecoration(context, hintText: '1,800'),
          validator: (v) {
            if (isLand && (v == null || v.trim().isEmpty)) {
              return 'Plot Area Size is required';
            }
            return null;
          },
        ),
      ),
    );

    final bedroomValue = _bedroomsController.text.isNotEmpty && int.tryParse(_bedroomsController.text) != null
        ? _bedroomsController.text
        : '1';
    final bedroomsField = NwFieldShell(
      label: 'Bedrooms',
      child: NwChipSelector<String>(
        options: const ['1', '2', '3', '4', '5']
            .map((v) => NwChipOption(value: v, label: v == '5' ? '5+' : '$v BHK'))
            .toList(),
        selectedValue: bedroomValue,
        onSelected: (val) => setState(() => _bedroomsController.text = val),
      ),
    );

    final bathroomValue = _bathroomsController.text.isNotEmpty ? _bathroomsController.text : '1';
    final bathroomOptions = ['1', '2', '3', '4', '5', '6'];
    final bathroomItems = bathroomOptions.contains(bathroomValue) ? bathroomOptions : [...bathroomOptions, bathroomValue];
    final bathroomsField = NwFieldShell(
      label: 'Bathrooms',
      hint: 'optional',
      child: NwDropdownField<String>(
        value: bathroomValue,
        hintText: 'Select',
        options: bathroomItems
            .map((val) => NwDropdownOption<String>(value: val, label: val))
            .toList(),
        onChanged: (val) {
          if (val != null) setState(() => _bathroomsController.text = val);
        },
      ),
    );

    final balconyValue = _balconiesController.text.isNotEmpty ? _balconiesController.text : '0';
    final balconyOptions = ['0', '1', '2', '3'];
    final balconyItems = balconyOptions.contains(balconyValue) ? balconyOptions : [...balconyOptions, balconyValue];
    final balconiesField = NwFieldShell(
      label: 'Balconies',
      hint: 'optional',
      child: NwDropdownField<String>(
        value: balconyValue,
        hintText: 'Select',
        options: balconyItems
            .map((val) => NwDropdownOption<String>(value: val, label: val))
            .toList(),
        onChanged: (val) {
          if (val != null) setState(() => _balconiesController.text = val);
        },
      ),
    );

    final parkingTypeField = NwFieldShell(
      label: 'Parking',
      hint: 'optional',
      child: NwDropdownField<String>(
        value: ['Allocated', 'Open'].contains(_selectedParkingType) ? _selectedParkingType : 'Open',
        hintText: 'Select',
        options: const [
          NwDropdownOption<String>(value: 'Allocated', label: 'Allocated'),
          NwDropdownOption<String>(value: 'Open', label: 'Open'),
        ],
        onChanged: (val) {
          if (val != null) {
            setState(() {
              _selectedParkingType = val;
              if (val == 'Open') {
                _selectedParkingOption = null;
                _selectedParkingSlot = null;
              } else {
                _selectedParkingOption ??= 'Basement 1';
                _selectedParkingSlot ??= '1';
              }
              _updateParkingController();
            });
          }
        },
      ),
    );

    final parkingBasementField = NwFieldShell(
      label: 'Basement',
      hint: 'optional',
      child: NwDropdownField<String>(
        value: ['Basement 1', 'Basement 2', 'Ground Floor'].contains(_selectedParkingOption)
            ? _selectedParkingOption
            : 'Basement 1',
        hintText: 'Level',
        options: const [
          NwDropdownOption<String>(value: 'Basement 1', label: 'Basement 1'),
          NwDropdownOption<String>(value: 'Basement 2', label: 'Basement 2'),
          NwDropdownOption<String>(value: 'Ground Floor', label: 'Ground Floor'),
        ],
        onChanged: (val) {
          if (val != null) {
            setState(() {
              _selectedParkingOption = val;
              _updateParkingController();
            });
          }
        },
      ),
    );

    final parkingSlotField = NwFieldShell(
      label: 'Slot',
      hint: 'optional',
      child: NwDropdownField<String>(
        value: ['1', '2', '3', '4', '5'].contains(_selectedParkingSlot) ? _selectedParkingSlot : '1',
        hintText: 'Slot',
        options: const ['1', '2', '3', '4', '5']
            .map((s) => NwDropdownOption<String>(value: s, label: 'Slot $s'))
            .toList(),
        onChanged: (val) {
          if (val != null) {
            setState(() {
              _selectedParkingSlot = val;
              _updateParkingController();
            });
          }
        },
      ),
    );

    final parkingField = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        parkingTypeField,
        if (_selectedParkingType == 'Allocated') ...[
          const SizedBox(height: 8),
          _twoCol(isMobile, parkingBasementField, parkingSlotField),
        ],
      ],
    );

    final unitNoField = NwFieldShell(
      label: 'Unit number',
      hint: 'optional',
      child: TextFormField(
        controller: _flatNoController,
        style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        decoration: nwInputDecoration(context, hintText: 'e.g. A-12'),
      ),
    );

    final currentFloor = _floorNoController.text.trim();
    final standardFloorOptions = ['0', ...List.generate(50, (index) => (index + 1).toString())];
    final floorOptionValues = (currentFloor.isNotEmpty && !standardFloorOptions.contains(currentFloor))
        ? [...standardFloorOptions, currentFloor]
        : standardFloorOptions;
    final floorNoField = NwFieldShell(
      label: 'Floor',
      hint: 'optional',
      child: NwDropdownField<String?>(
        value: floorOptionValues.contains(currentFloor) ? currentFloor : null,
        hintText: 'Select',
        options: [
          const NwDropdownOption<String?>(value: null, label: 'None'),
          ...floorOptionValues.map(
            (v) => NwDropdownOption<String?>(
              value: v,
              label: v == '0' ? 'Ground (0)' : v,
            ),
          ),
        ],
        onChanged: (v) => setState(() => _floorNoController.text = v ?? ''),
      ),
    );

    final currentTotalFloor = _totalFloorController.text.trim();
    final totalFloorOptions = List.generate(50, (index) => (index + 1).toString());
    final totalFloorValues = (currentTotalFloor.isNotEmpty && !totalFloorOptions.contains(currentTotalFloor))
        ? [...totalFloorOptions, currentTotalFloor]
        : totalFloorOptions;
    final totalFloorField = NwFieldShell(
      label: 'Total floor',
      hint: 'optional',
      child: NwDropdownField<String?>(
        value: totalFloorValues.contains(currentTotalFloor) ? currentTotalFloor : null,
        hintText: 'Select',
        options: [
          const NwDropdownOption<String?>(value: null, label: 'None'),
          ...totalFloorValues.map((val) => NwDropdownOption<String?>(value: val, label: val)),
        ],
        onChanged: (v) => setState(() => _totalFloorController.text = v ?? ''),
      ),
    );

    final ageField = _wrapHighlight(
      'property_age',
      NwFieldShell(
        label: 'Property age',
        hint: 'optional',
        child: NwDropdownField<String?>(
          value: _ageController.text.isEmpty
              ? null
              : () {
                  final ageVal = int.tryParse(_ageController.text);
                  if (ageVal == null) return null;
                  if (ageVal <= 1) return '0 to 1 years';
                  if (ageVal <= 5) return '1 to 5 years';
                  if (ageVal <= 10) return '5 to 10 years';
                  if (ageVal <= 14) return '10+ years';
                  if (ageVal <= 19) return '15+ years';
                  return '20+ years';
                }(),
          hintText: 'Select',
          options: const [
            NwDropdownOption<String?>(value: null, label: 'None'),
            NwDropdownOption<String?>(value: '0 to 1 years', label: '0 to 1 years'),
            NwDropdownOption<String?>(value: '1 to 5 years', label: '1 to 5 years'),
            NwDropdownOption<String?>(value: '5 to 10 years', label: '5 to 10 years'),
            NwDropdownOption<String?>(value: '10+ years', label: '10+ years'),
            NwDropdownOption<String?>(value: '15+ years', label: '15+ years'),
            NwDropdownOption<String?>(value: '20+ years', label: '20+ years'),
          ],
          onChanged: (v) {
            setState(() {
              if (v == null) {
                _ageController.text = '';
              } else if (v == '0 to 1 years') {
                _ageController.text = '1';
              } else if (v == '1 to 5 years') {
                _ageController.text = '3';
              } else if (v == '5 to 10 years') {
                _ageController.text = '7';
              } else if (v == '10+ years') {
                _ageController.text = '12';
              } else if (v == '15+ years') {
                _ageController.text = '17';
              } else if (v == '20+ years') {
                _ageController.text = '22';
              }
            });
          },
        ),
      ),
    );

    final furnishingField = NwFieldShell(
      label: 'Furnishing',
      child: NwChipSelector<String?>(
        options: widget.metadata.furnishings
            .map((f) => NwChipOption<String?>(value: f.id, label: f.name))
            .toList(),
        selectedValue: widget.metadata.furnishings.any((f) => f.id == _selectedFurnishing)
            ? _selectedFurnishing
            : null,
        onSelected: (v) => setState(() {
          _selectedFurnishing = _selectedFurnishing == v ? null : v;
        }),
      ),
    );

    final facingOptions = widget.metadata.facings.map((f) => f.name).toList();
    final currentFacing = _facingController.text.trim();
    final facingChipOptions = [
      ...facingOptions.map((name) => NwChipOption(value: name, label: name)),
      if (currentFacing.isNotEmpty &&
          !facingOptions.any((f) => f.toLowerCase() == currentFacing.toLowerCase()))
        NwChipOption(value: currentFacing, label: currentFacing),
    ];

    final facingField = _wrapHighlight(
      'facing',
      NwFieldShell(
        label: 'Facing',
        child: facingChipOptions.isNotEmpty
            ? NwChipSelector<String>(
                options: facingChipOptions,
                selectedValue: currentFacing.isEmpty ? null : currentFacing,
                onSelected: (selection) {
                  setState(() {
                    if (_facingController.text.trim().toLowerCase() ==
                        selection.toLowerCase()) {
                      _facingController.clear();
                      _selectedFacing = null;
                    } else {
                      _facingController.text = selection;
                      final match = widget.metadata.facings.firstWhere(
                        (f) => f.name.toLowerCase() == selection.toLowerCase(),
                        orElse: () => LookupItem(id: '', name: ''),
                      );
                      _selectedFacing = match.id.isNotEmpty ? match.id : null;
                    }
                  });
                },
              )
            : TextFormField(
                controller: _facingController,
                style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
                decoration: nwInputDecoration(context, hintText: 'e.g. East, North-East'),
                onChanged: (_) => setState(() => _selectedFacing = null),
              ),
      ),
    );

    final brokerageField = _wrapHighlight(
      'brokerage_type',
      NwFieldShell(
        label: 'Brokerage confirmation',
        child: Row(
          children: [
            Expanded(
              child: NwDropdownField<String?>(
                value: widget.metadata.brokerages.any((b) => b.id == _selectedBrokerage)
                    ? _selectedBrokerage
                    : null,
                hintText: 'Select option',
                options: [
                  const NwDropdownOption<String?>(value: null, label: 'None'),
                  ...widget.metadata.brokerages
                      .map((b) => NwDropdownOption<String?>(value: b.id, label: b.name)),
                ],
                onChanged: (v) => setState(() => _selectedBrokerage = v),
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded, color: Color(0xFF047857)),
              onPressed: _showAddBrokerageDialog,
              tooltip: 'Add Brokerage Option',
            ),
          ],
        ),
      ),
    );

    final priceSub = isLand
        ? 'Budget, plot size, land, legal and utility details'
        : (showResidentialRooms
            ? 'Price, built-up area and home details'
            : 'Price, area and property details');

    return NwCard(
      title: 'Pricing & sizing',
      subtitle: priceSub,
      padding: _stepCardPadding(isMobile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _twoCol(isMobile, priceField, negotiableWidget),
          const SizedBox(height: 16),

          if (isLand) ...[
            _threeCol(isMobile, [
              plotSizeField,
              _buildCustomTextField(label: 'Open area size', hint: 'optional', key: 'open_area', isNumeric: true),
              _buildCustomDropdownField(
                label: 'Area unit',
                key: 'area_unit',
                options: const ['Sq.ft', 'Sq.Yard', 'Acre', 'Gunda', 'Bigha', 'Hectare'],
                isRequired: true,
              ),
            ]),
          ] else ...[
            _threeCol(isMobile, [
              superBuiltupField,
              carpetField,
              plotSizeField,
            ]),
            if (isIndustrial) ...[
              const SizedBox(height: 14),
              _threeCol(isMobile, [
                _buildCustomTextField(label: 'Ceiling height (ft)', key: 'ceiling_height', isNumeric: true, isRequired: true),
                _buildCustomTextField(label: 'Floor load (tons/sq.m)', key: 'floor_load_capacity', isNumeric: true, isRequired: true),
                _buildCustomDropdownField(
                  label: 'Area unit',
                  key: 'area_unit',
                  options: const ['Sq.ft', 'Sq.Yard', 'Acre', 'Gunda', 'Bigha', 'Hectare'],
                  isRequired: true,
                ),
              ]),
              const SizedBox(height: 14),
              _twoCol(
                isMobile,
                _buildCustomTextField(label: 'Open area size (sq.ft)', key: 'open_area', isNumeric: true, isRequired: true),
                _buildCustomTextField(label: 'Extra built-up area (sq.ft)', key: 'super_built_up_area_custom', isNumeric: true),
              ),
            ],
          ],

          if (isRent && !isLand) ...[
            const NwSectionHeader(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Rent terms',
              subtitle: 'Deposit, maintenance and brokerage',
              iconColor: Color(0xFF047857),
              iconBg: Color(0xFFECFDF5),
            ),
            _fourCol(
              isMobile,
              [
                depositMonthsField,
                depositField,
                _wrapHighlight(
                  'maintenance',
                  NwFieldShell(
                    label: 'Maintenance / month',
                    hint: 'optional',
                    child: TextFormField(
                      controller: _maintenanceController,
                      style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
                      keyboardType: TextInputType.number,
                      decoration: nwInputDecoration(context, prefixText: '₹ ', hintText: '2,500'),
                    ),
                  ),
                ),
                _wrapHighlight(
                  'brokerage',
                  NwFieldShell(
                    label: 'Brokerage amount',
                    hint: 'auto',
                    child: TextFormField(
                      controller: _brokerageController,
                      style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
                      keyboardType: TextInputType.number,
                      inputFormatters: [IndianCurrencyFormatter()],
                      decoration: nwInputDecoration(context, prefixText: '₹ '),
                    ),
                  ),
                ),
              ],
              flexes: const [12, 9, 10, 10],
            ),
            if (isIndustrial) ...[
              const SizedBox(height: 14),
              _twoCol(
                isMobile,
                _buildCustomTextField(label: 'Lock-in period (months)', key: 'lock_in_period', isNumeric: true, isRequired: true),
                _buildCustomTextField(label: 'Lease duration (years)', key: 'lease_duration', isNumeric: true, isRequired: true),
              ),
            ],
          ],

          _buildLandDetailsSection(isMobile, isLand, isIndustrial),

          if (!isLand) ...[
            NwSectionHeader(
              icon: showResidentialRooms ? Icons.home_outlined : Icons.business_outlined,
              title: showResidentialRooms ? 'Home details' : (isIndustrial ? 'Floor & bathrooms' : 'Space details'),
              subtitle: showResidentialRooms ? 'Bedrooms, furnishing and floor' : 'Configuration, floor and parking',
              iconColor: const Color(0xFF047857),
              iconBg: const Color(0xFFECFDF5),
            ),
            if (isIndustrial) ...[
              _twoCol(isMobile, bathroomsField, parkingField),
              _buildIndustrialRoomsSection(isMobile),
            ] else if (showResidentialRooms) ...[
              bedroomsField,
              const SizedBox(height: 14),
              if (isBungalow) ...[
                _twoCol(isMobile, furnishingField, unitNoField),
                const SizedBox(height: 14),
                _twoCol(isMobile, bathroomsField, balconiesField),
                const SizedBox(height: 14),
                _selectedParkingType == 'Allocated'
                    ? _fourCol(
                        isMobile,
                        [parkingTypeField, parkingBasementField, parkingSlotField, ageField],
                        flexes: const [10, 11, 8, 11],
                      )
                    : _twoCol(isMobile, parkingTypeField, ageField),
              ] else ...[
                furnishingField,
                const SizedBox(height: 14),
                _fourCol(
                  isMobile,
                  [
                    floorNoField,
                    if (showFloors) totalFloorField else const SizedBox.shrink(),
                    bathroomsField,
                    balconiesField,
                  ],
                ),
                const SizedBox(height: 14),
                _selectedParkingType == 'Allocated'
                    ? _fourCol(
                        isMobile,
                        [parkingTypeField, parkingBasementField, parkingSlotField, ageField],
                        flexes: const [10, 11, 8, 11],
                      )
                    : _twoCol(isMobile, parkingTypeField, ageField),
              ],
            ] else ...[
              _twoCol(isMobile, furnishingField, floorNoField),
              const SizedBox(height: 14),
              _threeCol(isMobile, [parkingField, totalFloorField, ageField]),
            ],
          ],

          _buildLegalDetailsSection(isMobile, isLand, isIndustrial),
          _buildUtilitiesSection(isMobile, isLand, isIndustrial),
          _buildParkingLogisticsSection(isMobile, isIndustrial),

          if (!isLand && !isIndustrial) ...[
            _wrapHighlight(
              'amenities',
              NwSectionHeader(
                icon: Icons.auto_awesome_outlined,
                title: 'Amenities',
                subtitle: 'What the society or building offers',
                iconColor: const Color(0xFFDB2777),
                iconBg: const Color(0xFFFDF2F8),
                trailing: TextButton.icon(
                  onPressed: _showAddAmenityDialog,
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 16),
                  label: const Text('Add custom'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF047857),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _localAmenities.map((amenity) {
                final isSelected = _selectedAmenities.contains(amenity.id);
                return NwTickButton(
                  label: amenity.name,
                  checked: isSelected,
                  onTap: () {
                    setState(() {
                      if (isSelected) {
                        _selectedAmenities.remove(amenity.id);
                      } else {
                        _selectedAmenities.add(amenity.id);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          ],

          const NwSectionHeader(
            icon: Icons.explore_outlined,
            title: 'Property attributes',
            subtitle: 'Facing and brokerage',
            iconColor: Color(0xFF7C3AED),
            iconBg: Color(0xFFF5F3FF),
          ),
          facingField,
          const SizedBox(height: 14),
          SizedBox(
            width: isMobile ? double.infinity : 420,
            child: brokerageField,
          ),
        ],
      ),
    );
  }

  Future<void> _showAddAmenityDialog() async {
    final controller = TextEditingController();
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: CRMColors.cardBgOf(context),
        title: Text('Add Custom Amenity', style: TextStyle(color: CRMColors.textOf(context))),
        content: TextField(
          controller: controller,
          style: TextStyle(color: CRMColors.textOf(context)),
          decoration: const InputDecoration(
            hintText: 'Enter amenity name (e.g. Solar Panels)',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                try {
                  final newAmenity = await PropertiesRepository().createAmenity(name);
                  setState(() {
                    _localAmenities.add(newAmenity);
                    _selectedAmenities.add(newAmenity.id);
                  });
                  if (context.mounted) Navigator.pop(context);
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to add amenity: $e'), backgroundColor: CRMColors.danger),
                    );
                  }
                }
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _showSearchPropertyDialog() {
    final propertiesBloc = context.read<PropertiesBloc>();
    final state = propertiesBloc.state;
    List<PropertyModel> allProperties = [];
    if (state is PropertiesLoaded) {
      allProperties = state.properties;
    }

    showDialog(
      context: context,
      builder: (dialogContext) {
        final queryController = TextEditingController();
        List<PropertyModel> filteredProperties = allProperties;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              backgroundColor: CRMColors.cardBgOf(context),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.dialog)),
              child: Container(
                width: MediaQuery.of(context).size.width * 0.9,
                constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
                padding: const EdgeInsets.all(CRMSpacing.m),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Search Properties',
                          style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(context)),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(dialogContext),
                          constraints: const BoxConstraints(),
                          padding: EdgeInsets.zero,
                        ),
                      ],
                    ),
                    const SizedBox(height: CRMSpacing.m),
                    TextField(
                      controller: queryController,
                      style: CRMTypography.body.copyWith(color: CRMColors.textOf(context)),
                      decoration: InputDecoration(
                        hintText: 'Type to search properties...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: queryController.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  queryController.clear();
                                  setDialogState(() {
                                    filteredProperties = allProperties;
                                  });
                                },
                              )
                            : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.s)),
                      ),
                      onChanged: (value) {
                        setDialogState(() {
                          filteredProperties = allProperties
                              .where((p) => p.title.toLowerCase().contains(value.toLowerCase()) ||
                                            p.propertyCode.toLowerCase().contains(value.toLowerCase()) ||
                                            p.areaName.toLowerCase().contains(value.toLowerCase()))
                              .toList();
                        });
                      },
                    ),
                    const SizedBox(height: CRMSpacing.m),
                    Expanded(
                      child: filteredProperties.isEmpty
                          ? Center(
                              child: Text(
                                'No matching properties found',
                                style: CRMTypography.body.copyWith(color: CRMColors.textSecondaryOf(context)),
                              ),
                            )
                          : ListView.separated(
                              itemCount: filteredProperties.length,
                              separatorBuilder: (context, index) => Divider(color: CRMColors.borderOf(context)),
                              itemBuilder: (context, index) {
                                final property = filteredProperties[index];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: CRMSpacing.s, vertical: CRMSpacing.xxs),
                                  title: Text(
                                    property.title,
                                    style: CRMTypography.bodyMedium.copyWith(color: CRMColors.textOf(context)),
                                  ),
                                  subtitle: Text(
                                    '${property.propertyCode} • ${property.areaName}, ${property.cityName}',
                                    style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
                                  ),
                                  onTap: () {
                                    setState(() {
                                      _titleController.text = property.title;
                                      _selectedCity = property.cityId;
                                      _updateAreasForCity(property.cityId);
                                      _selectedArea = property.areaId;
                                    });
                                    Navigator.pop(dialogContext);
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildContactsStep(bool isMobile) {
    final contactNameField = NwFieldShell(
      label: 'Contact name',
      required: true,
      child: TextFormField(
        controller: _ownerNameController,
        style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        decoration: nwInputDecoration(
          context,
          hintText: 'Full name',
          prefixIcon: Icon(Icons.person_outline_rounded, size: 17, color: PvTokens.muted(context)),
        ),
        validator: (v) => (v == null || v.trim().isEmpty) ? 'Contact name required' : null,
      ),
    );

    final contactMobileField = NwFieldShell(
      label: 'Contact mobile',
      required: true,
      child: TextFormField(
        controller: _ownerMobileController,
        style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
        keyboardType: TextInputType.phone,
        decoration: nwInputDecoration(context, prefixText: '+91 ', hintText: '98765 43210'),
        validator: (v) {
          final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
          if (digits.length < 10) return 'Enter a valid 10-digit mobile number';
          return null;
        },
      ),
    );

    final emailField = _wrapHighlight(
      'owner_email',
      NwFieldShell(
        label: 'Email',
        hint: 'optional',
        child: TextFormField(
          controller: _ownerEmailController,
          style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
          keyboardType: TextInputType.emailAddress,
          decoration: nwInputDecoration(context, hintText: 'owner@email.com'),
          validator: (v) {
            final email = (v ?? '').trim();
            if (email.isEmpty) return null;
            final emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
            if (!emailRe.hasMatch(email)) return 'Enter a valid email address';
            return null;
          },
          onChanged: (v) => _additionalDetails['owner_email'] = v.trim(),
        ),
      ),
    );

    const keysWithOptions = [
      'Owner',
      'Our office',
      'Security / society office',
      'Neighbour',
      'Broker',
    ];
    final keysWithField = _wrapHighlight(
      'keys_with',
      NwFieldShell(
        label: 'Keys with',
        hint: 'optional',
        child: NwDropdownField<String?>(
          value: keysWithOptions.contains(_selectedKeysWith) ? _selectedKeysWith : null,
          hintText: 'Select',
          options: [
            const NwDropdownOption<String?>(value: null, label: 'None'),
            ...keysWithOptions.map((opt) => NwDropdownOption<String?>(value: opt, label: opt)),
          ],
          onChanged: (val) {
            setState(() {
              _selectedKeysWith = val;
              _additionalDetails['keys_with'] = val;
            });
          },
        ),
      ),
    );

    final referrerField = _wrapHighlight(
      'broker_name',
      NwFieldShell(
        label: 'Referrer name / key collect',
        hint: 'optional',
        child: TextFormField(
          controller: _brokerNameController,
          style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
          decoration: nwInputDecoration(
            context,
            hintText: 'Who referred it, or who holds the keys',
            prefixIcon: Icon(Icons.vpn_key_outlined, size: 17, color: PvTokens.muted(context)),
          ),
        ),
      ),
    );

    final wordCount = _getWordCount(_remarksController.text);

    return NwCard(
      title: 'Contact info & visibility',
      subtitle: 'Who to call, plus notes for your team',
      padding: _stepCardPadding(isMobile),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _twoCol(isMobile, contactNameField, contactMobileField),
          const SizedBox(height: 16),
          _twoCol(isMobile, emailField, const SizedBox.shrink()),
          const SizedBox(height: 16),
          _twoCol(isMobile, referrerField, keysWithField),
          const SizedBox(height: 16),
          _wrapHighlight(
            'remarks',
            NwFieldShell(
              label: 'Internal remarks',
              hint: '$wordCount / 250 words',
              hintColor: wordCount > 250 ? const Color(0xFFDC2626) : null,
              child: TextFormField(
                controller: _remarksController,
                style: AppShellTokens.inter(fontSize: 13.5, color: PvTokens.ink(context)),
                maxLines: 3,
                decoration: nwInputDecoration(
                  context,
                  hintText: 'Only your team sees this — viewing times, owner preferences…',
                  multiline: true,
                ),
                validator: (val) {
                  if (val != null && val.trim().isNotEmpty) {
                    final words = val.trim().split(RegExp(r'\s+'));
                    if (words.length > 250) {
                      return 'Limit exceeded: ${words.length}/250 words';
                    }
                  }
                  return null;
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool get _isAddMode => widget.property == null;

  String? _requiredForAdd(String label, String? value) =>
      _isAddMode && (value == null || value.trim().isEmpty) ? '$label is required' : null;

  /// Fields marked with * on [step] that are still empty (Add Property only).
  List<String> _missingRequiredFields(int step) {
    if (!_isAddMode) return const [];
    bool isEmpty(String? v) => v == null || v.trim().isEmpty;
    final categoryName = widget.metadata.categories
        .firstWhere((c) => c.id == _selectedCategory, orElse: () => LookupItem(id: '', name: ''))
        .name
        .trim()
        .toLowerCase();
    final listingItem = widget.metadata.listingTypes
        .firstWhere((l) => l.id == _selectedListingType, orElse: () => LookupItem(id: '', name: ''));
    final isLand = categoryName.contains('land') || categoryName.contains('plot');
    final isRent = listingItem.name.trim().toLowerCase() == 'rent' || listingItem.id == 'rent';

    final missing = <String>[];
    switch (step) {
      case 0:
        if (isEmpty(_titleController.text)) missing.add('Location / Property Name');
        if (isEmpty(_selectedCategory)) missing.add('Category');
        if (isEmpty(_selectedListingType)) missing.add('Listing Type');
        if (isEmpty(_selectedType)) missing.add('Property Type');
        if (isEmpty(_selectedStatus)) missing.add('Property Status');
        break;
      case 1:
        if (isEmpty(_selectedCity)) missing.add('City');
        if (isEmpty(_selectedArea)) missing.add('Area');
        if (isEmpty(_street1Controller.text) && isEmpty(_street2Controller.text)) missing.add('Address Street 1 or Street 2');
        break;
      case 2:
        if (isEmpty(_priceController.text)) missing.add('Price');
        if (!isLand && isEmpty(_superBuiltupController.text)) missing.add('Super Builtup Area');
        if (isLand && isEmpty(_plotController.text)) missing.add('Plot Area Size');
        if (isRent && isEmpty(_selectedDepositMonth)) missing.add('Deposit Months');
        break;
      case 3:
        if (isEmpty(_ownerNameController.text)) missing.add('Contact Name');
        if (isEmpty(_ownerMobileController.text)) missing.add('Contact Mobile');
        break;
    }
    return missing;
  }

  void _showRequiredFieldsWarning(List<String> missing) {
    AppStatusSnackBar.show(
      context,
      message: missing.isEmpty
          ? 'Please fill all required fields marked with *.'
          : 'Please fill required fields: ${missing.join(', ')}',
      isSuccess: false,
      icon: Icons.warning_amber_rounded,
    );
  }

  void _onNextPressed() {
    if (!_isAddMode) {
      if (_formKey.currentState!.validate()) {
        setState(() => _currentStep++);
      }
      return;
    }
    final missing = _missingRequiredFields(_currentStep);
    final formValid = CRMFormUtils.validateAndScroll(_formKey, context);
    if (!formValid || missing.isNotEmpty) {
      _showRequiredFieldsWarning(missing);
      return;
    }
    setState(() => _currentStep++);
  }

  void _onSavePressed() {
    if (_isAddMode) {
      for (var step = 0; step < 4; step++) {
        final missing = _missingRequiredFields(step);
        if (missing.isNotEmpty) {
          if (step != _currentStep) setState(() => _currentStep = step);
          _showRequiredFieldsWarning(missing);
          return;
        }
      }
      if (!CRMFormUtils.validateAndScroll(_formKey, context)) {
        _showRequiredFieldsWarning(const []);
        return;
      }
    }
    _submitForm();
  }

  Widget _buildWizardActions(bool isEdit, {double? sidePadding}) {
    return NwBottomBar(
      currentStep: _currentStep,
      isEdit: isEdit,
      isSubmitting: _isSubmitting,
      draftJustSaved: _draftJustSaved,
      onCancel: () => Navigator.pop(context),
      onBack: () => setState(() => _currentStep--),
      onSaveDraft: isEdit ? null : _triggerDraftSaveFlash,
      onNextOrSubmit: _currentStep < 3 ? _onNextPressed : _onSavePressed,
      onSaveChangesNow: isEdit && _currentStep < 3 ? _submitForm : null,
    );
  }

  int _getWordCount(String text) {
    if (text.trim().isEmpty) return 0;
    return text.trim().split(RegExp(r'\s+')).length;
  }
}

/// Area picker for the property location step. Same outlined field as before,
/// with typing that filters the area list.
class _AreaSearchDropdown extends StatefulWidget {
  final List<AreaLookup> areas;
  final String? selectedId;
  final ValueChanged<String?> onChanged;
  final String? Function(String?) validator;

  const _AreaSearchDropdown({
    required this.areas,
    required this.selectedId,
    required this.onChanged,
    required this.validator,
  });

  @override
  State<_AreaSearchDropdown> createState() => _AreaSearchDropdownState();
}

class _AreaSearchDropdownState extends State<_AreaSearchDropdown> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(covariant _AreaSearchDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectionChanged = oldWidget.selectedId != widget.selectedId;
    if (_focusNode.hasFocus && !selectionChanged) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_focusNode.hasFocus && !selectionChanged) return;
      _syncText();
    });
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocus);
    _focusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  String _selectedName() {
    for (final area in widget.areas) {
      if (area.id == widget.selectedId) return area.name;
    }
    return '';
  }

  void _syncText() {
    final label = _selectedName();
    if (_textController.text == label) return;
    _textController.value = TextEditingValue(
      text: label,
      selection: TextSelection.collapsed(offset: label.length),
    );
  }

  void _onFocus() {
    if (!mounted) return;
    if (_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_focusNode.hasFocus) return;
        final text = _textController.text;
        if (text.isEmpty) return;
        _textController.selection = TextSelection(baseOffset: 0, extentOffset: text.length);
      });
      return;
    }
    _syncText();
  }

  List<DropdownMenuEntry<String>> _entries() {
    return widget.areas
        .map((area) => DropdownMenuEntry<String>(value: area.id, label: area.name))
        .toList();
  }

  List<DropdownMenuEntry<String>> _filterEntries(List<DropdownMenuEntry<String>> _, String filter) {
    final all = _entries();
    final query = filter.trim().toLowerCase();
    final selectedName = _selectedName().toLowerCase();
    if (query.isEmpty || query == selectedName) return all;
    final matches = all.where((entry) => entry.label.toLowerCase().contains(query)).toList();
    if (matches.isEmpty) {
      return const [
        DropdownMenuEntry<String>(value: '', label: 'No matching areas', enabled: false),
      ];
    }
    return matches;
  }

  @override
  Widget build(BuildContext context) {
    final selectedId = widget.areas.any((area) => area.id == widget.selectedId) ? widget.selectedId : null;
    return FormField<String>(
      initialValue: selectedId,
      validator: (_) => widget.validator(widget.selectedId),
      builder: (field) {
        return DropdownMenu<String>(
          controller: _textController,
          focusNode: _focusNode,
          expandedInsets: EdgeInsets.zero,
          enableFilter: true,
          enableSearch: true,
          requestFocusOnTap: true,
          initialSelection: selectedId,
          menuHeight: 320,
          dropdownMenuEntries: _entries(),
          filterCallback: _filterEntries,
          onSelected: (value) {
            if (value == null || value.isEmpty) return;
            field.didChange(value);
            widget.onChanged(value);
          },
          decorationBuilder: (context, menuController) {
            return InputDecoration(
              labelText: 'Area *',
              hintText: 'Search area',
              errorText: field.errorText,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.s)),
              suffixIcon: IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: Icon(menuController.isOpen ? Icons.arrow_drop_up : Icons.arrow_drop_down),
                onPressed: () {
                  if (menuController.isOpen) {
                    menuController.close();
                    return;
                  }
                  _focusNode.requestFocus();
                  menuController.open();
                },
              ),
              suffixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            );
          },
        );
      },
    );
  }
}
