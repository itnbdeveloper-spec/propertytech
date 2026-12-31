import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/api/dio_client.dart';
import '../../../../core/design_system/tokens/app_colors.dart';
import '../../../../core/design_system/tokens/app_spacing.dart';
import '../../../../core/design_system/tokens/app_typography.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/seo_helper.dart';
import '../../properties/models/property_model.dart';
import '../../properties/widgets/properties_ui/properties_tokens.dart';
import 'share_properties_page.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';

/// Shared public detail brand green matching share-view.html.
const Color _kShareGreen = Color(0xFF047857);
const Color _kShareGreenBg = Color(0xFFECFDF5);

enum _ShareKind { residential, commercial, industrial, land }

class PublicPropertyDetailScreen extends StatefulWidget {
  final String sessionId;
  final String propertyId;
  final String? agentName;
  final String? agentMobile;

  const PublicPropertyDetailScreen({
    super.key,
    required this.sessionId,
    required this.propertyId,
    this.agentName,
    this.agentMobile,
  });

  @override
  State<PublicPropertyDetailScreen> createState() => _PublicPropertyDetailScreenState();
}

class _PublicPropertyDetailScreenState extends State<PublicPropertyDetailScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _agent;
  Map<String, dynamic>? _property;
  int _currentImageIndex = 0;
  final PageController _pageController = PageController();
  final ScrollController _thumbScrollController = ScrollController();
  final ScrollController _detailsScrollController = ScrollController();
  bool _pointerInDetails = false;

  @override
  void initState() {
    super.initState();
    _loadPropertyDetails();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _thumbScrollController.dispose();
    _detailsScrollController.dispose();
    super.dispose();
  }

  void _scrollThumbnailsBy(double delta) {
    if (!_thumbScrollController.hasClients) return;
    final pos = _thumbScrollController.position;
    final target = (_thumbScrollController.offset + delta).clamp(0.0, pos.maxScrollExtent);
    _thumbScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _ensureThumbnailVisible(int index) {
    if (!_thumbScrollController.hasClients) return;
    const itemExtent = 96.0; // 88 width + 8 spacing
    final viewport = _thumbScrollController.position.viewportDimension;
    final targetStart = index * itemExtent;
    final targetEnd = targetStart + 88.0;
    final current = _thumbScrollController.offset;
    double? nextOffset;
    if (targetStart < current) {
      nextOffset = targetStart;
    } else if (targetEnd > current + viewport) {
      nextOffset = (targetEnd - viewport).clamp(0.0, _thumbScrollController.position.maxScrollExtent);
    }
    if (nextOffset != null) {
      _thumbScrollController.animateTo(
        nextOffset,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadPropertyDetails() async {
    try {
      final response = await DioClient.dio.get('/share-sessions/public/${widget.sessionId}');
      if (response.data != null && response.data['success'] == true) {
        final data = response.data['data'];
        final agent = data['agent'];
        final List<dynamic> properties = data['properties'] ?? [];

        final prop = properties.firstWhere(
          (p) => p['id'] == widget.propertyId,
          orElse: () => null,
        );

        if (prop != null) {
          setState(() {
            _agent = agent;
            _property = prop;
            _isLoading = false;
          });

          // Dynamic SEO Update
          final propModel = PropertyModel.fromJson(sharePropertyJson(Map<String, dynamic>.from(prop as Map)));
          final config = _publicHeadline(propModel);
          final area = propModel.displayLocation;
          final titleLocation = (area.isNotEmpty && area.toUpperCase() != 'N/A') ? ' in $area' : '';
          final priceStr = propModel.price > 0
              ? CRMCurrencyFormatter.formatWords(propModel.price).replaceAll('₹', '')
              : 'Price on Request';
          final title = '$config$titleLocation | $priceStr - PropKart';
          final description = propModel.description ?? 'Check out this property shortlist shared on PropKart.';
          final firstImage = propModel.images.isNotEmpty ? propModel.images.first : null;

          SeoHelper.updateTags(
            title: title,
            description: description,
            canonicalUrl: 'https://propkart.nbpropertytech.com/share/${widget.sessionId}/property/${widget.propertyId}',
            imageUrl: firstImage ?? 'https://propkart.nbpropertytech.com/assets/logo.png',
          );
        } else {
          setState(() {
            _errorMessage = "Property not found in this shortlist.";
            _isLoading = false;
          });
        }
      } else {
        setState(() {
          _errorMessage = response.data['message'] ?? "Failed to load property details.";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = "Failed to load property details.";
        _isLoading = false;
      });
    }
  }

  Future<void> _logClick(String actionType) async {
    try {
      await DioClient.dio.post(
        '/share-sessions/public/${widget.sessionId}/click',
        data: {
          'propertyId': widget.propertyId,
          'actionType': actionType,
        },
      );
    } catch (e) {
      debugPrint("Failed to log click event: $e");
    }
  }

  Future<void> _launchUrlHelper(String url, String actionType) async {
    await _logClick(actionType);
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  _ShareKind? _kindFromText(String text) {
    final cat = text.toLowerCase();
    if (cat.contains('industrial') || cat.contains('warehouse') || cat.contains('shed') || cat.contains('factory') || cat.contains('godown')) {
      return _ShareKind.industrial;
    }
    if (cat.contains('land') || cat.contains('plot')) return _ShareKind.land;
    if (cat.contains('commercial') || cat.contains('office') || cat.contains('shop') || cat.contains('showroom')) {
      return _ShareKind.commercial;
    }
    if (cat.contains('residential') || cat.contains('apartment') || cat.contains('villa') || cat.contains('bhk') || cat.contains('bedroom')) {
      return _ShareKind.residential;
    }
    return null;
  }

  _ShareKind _detailKind(PropertyModel prop) {
    return _kindFromText('${prop.categoryName} ${prop.propertyTypeName}') ??
        _kindFromText(prop.title) ??
        _ShareKind.residential;
  }

  String? _cleanDetailName(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty || text.toUpperCase() == 'N/A' || text == '-') return null;
    return text;
  }

  bool _isBhkLabel(String? value) {
    final text = (value ?? '').toLowerCase();
    return text.contains('bhk') || text.contains('bedroom');
  }

  String _publicHeadline(PropertyModel prop) {
    final typeName = _cleanDetailName(prop.propertyTypeName);
    final safeType = typeName != null && !_isBhkLabel(typeName) ? typeName : null;
    switch (_detailKind(prop)) {
      case _ShareKind.commercial:
        return safeType ?? 'Commercial';
      case _ShareKind.industrial:
        return safeType ?? 'Industrial';
      case _ShareKind.land:
        return safeType ?? 'Plot';
      case _ShareKind.residential:
        final config = _cleanDetailName(prop.configurationName);
        if (config != null) return config;
        if (prop.bedrooms > 0) return '${prop.bedrooms} BHK';
        return safeType ?? 'Residential';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: CRMColors.backgroundOf(context),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        backgroundColor: CRMColors.backgroundOf(context),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: CRMColors.text),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(CRMSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline_rounded, size: 64, color: CRMColors.danger),
                const SizedBox(height: CRMSpacing.m),
                Text(
                  _errorMessage!,
                  style: CRMTypography.sectionTitle.copyWith(color: CRMColors.text),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final p = _property!;
    final propModel = PropertyModel.fromJson(sharePropertyJson(Map<String, dynamic>.from(p)));
    final agentName = _agent?['full_name'] ?? widget.agentName ?? 'Agent';
    final agentMobile = _agent?['mobile'] ?? widget.agentMobile ?? '';
    final code = propModel.propertyCode;
    final double priceVal = propModel.price;
    final price = priceVal > 0
        ? '${CRMCurrencyFormatter.format(priceVal)} (${CRMCurrencyFormatter.formatWords(priceVal).replaceAll('₹', '')})'
        : 'Price N/A';
    final config = _publicHeadline(propModel);
    final areaName = propModel.displayLocation;
    final headingTitle = (areaName.isNotEmpty && areaName.toUpperCase() != 'N/A') ? '$config in $areaName' : config;
    final kind = _detailKind(propModel);
    final List<String> images = propModel.images;
    final amenities = propModel.amenities;
    final society = p['society'] ?? '';

    Widget buildImageSection() {
      if (images.isEmpty) {
        return AspectRatio(
          aspectRatio: 4 / 3.4,
          child: Container(
            decoration: BoxDecoration(
              color: PvTokens.softBg(context),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: PvTokens.line(context)),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.home_work_outlined, size: 56, color: PvTokens.muted(context)),
                const SizedBox(height: 8),
                Text(
                  'No photos uploaded',
                  style: CRMTypography.caption.copyWith(color: PvTokens.muted(context)),
                ),
              ],
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3.4,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Container(
                color: PvTokens.softBg(context),
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      itemCount: images.length,
                      onPageChanged: (index) {
                        setState(() => _currentImageIndex = index);
                        _ensureThumbnailVisible(index);
                      },
                      itemBuilder: (context, index) {
                        final imageUrl = images[index].toString();
                        return CrmNetworkImage(
                          url: imageUrl,
                          fit: BoxFit.cover,
                          cacheLogicalWidth: 900,
                          error: (_) => Container(
                            color: PvTokens.softBg(context),
                            child: Icon(Icons.image_not_supported_rounded, size: 56, color: PvTokens.muted(context)),
                          ),
                        );
                      },
                    ),
                    if (images.length > 1) ...[
                      if (_currentImageIndex > 0)
                        Positioned(
                          left: 12,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _PublicGalleryArrow(
                              icon: Icons.chevron_left_rounded,
                              onTap: () {
                                _pageController.animateToPage(
                                  _currentImageIndex - 1,
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeOutCubic,
                                );
                              },
                            ),
                          ),
                        ),
                      if (_currentImageIndex < images.length - 1)
                        Positioned(
                          right: 12,
                          top: 0,
                          bottom: 0,
                          child: Center(
                            child: _PublicGalleryArrow(
                              icon: Icons.chevron_right_rounded,
                              onTap: () {
                                _pageController.animateToPage(
                                  _currentImageIndex + 1,
                                  duration: const Duration(milliseconds: 280),
                                  curve: Curves.easeOutCubic,
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                    Positioned(
                      bottom: 12,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.62),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${_currentImageIndex + 1} / ${images.length}',
                            style: CRMTypography.caption.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (images.length > 1) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 66,
              child: Row(
                children: [
                  if (images.length > 5) ...[
                    _PublicThumbArrow(
                      icon: Icons.chevron_left_rounded,
                      onTap: () => _scrollThumbnailsBy(-240),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Expanded(
                    child: ListView.separated(
                      controller: _thumbScrollController,
                      scrollDirection: Axis.horizontal,
                      itemCount: images.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final active = index == _currentImageIndex;
                        return InkWell(
                          onTap: () {
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOutCubic,
                            );
                          },
                          borderRadius: BorderRadius.circular(10),
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 160),
                            opacity: active ? 1.0 : 0.78,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: 88,
                              height: 66,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: active ? _kShareGreen : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CrmNetworkImage(
                                  url: images[index].toString(),
                                  fit: BoxFit.cover,
                                  cacheLogicalWidth: 220,
                                  error: (_) => Container(color: PvTokens.softBg(context)),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  if (images.length > 5) ...[
                    const SizedBox(width: 6),
                    _PublicThumbArrow(
                      icon: Icons.chevron_right_rounded,
                      onTap: () => _scrollThumbnailsBy(240),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    }

    Widget buildDetailsSection() {
      // 1. Basic Details Items
      final List<_DetailItem> basicItems = [];
      
      final listingType = propModel.listingTypeName;
      final isRent = listingType.toLowerCase() == 'rent';
      if (listingType.isNotEmpty && listingType != 'N/A') {
        basicItems.add(_DetailItem('Listing Type', listingType, Icons.sell_outlined));
      }
      
      final category = propModel.categoryName;
      if (category.isNotEmpty && category != 'N/A') {
        basicItems.add(_DetailItem('Category', category, Icons.category_outlined));
      }
      
      final propType = propModel.propertyTypeName;
      if (propType.isNotEmpty && propType != 'N/A') {
        final hideBhk = kind != _ShareKind.residential && _isBhkLabel(propType);
        final shownType = hideBhk
            ? (kind == _ShareKind.commercial
                ? 'Commercial'
                : kind == _ShareKind.industrial
                    ? 'Industrial'
                    : 'Plot')
            : propType;
        basicItems.add(_DetailItem('Property Type', shownType, Icons.home_work_outlined));
      }
      
      final configName = propModel.configurationName ?? '';
      if (kind == _ShareKind.residential && configName.isNotEmpty && configName != 'N/A') {
        basicItems.add(_DetailItem('BHK', configName, Icons.dashboard_outlined));
      }
      
      final status = propModel.propertyStatusName;
      if (status.isNotEmpty && status != 'N/A') {
        basicItems.add(_DetailItem('Status', status, Icons.info_outline));
      }
      
      basicItems.add(_DetailItem('Price', price, Icons.monetization_on_outlined));
      
      final maintenanceVal = propModel.maintenance;
      final maintenanceStr = maintenanceVal > 0 ? CRMCurrencyFormatter.format(maintenanceVal) : "₹0";
      if (isRent) {
        basicItems.add(_DetailItem('Maintenance', '$maintenanceStr/mo', Icons.build_circle_outlined));
      }

      // 2. Specifications & Floor Details Items
      final List<_DetailItem> specsItems = [];
      
      if (kind == _ShareKind.residential && propModel.bedrooms > 0) {
        specsItems.add(_DetailItem('Bedrooms', '${propModel.bedrooms}', Icons.king_bed_outlined));
      }
      
      if (kind == _ShareKind.residential && propModel.bathrooms > 0) {
        specsItems.add(_DetailItem('Bathrooms', '${propModel.bathrooms}', Icons.bathtub_outlined));
      }
      
      if (kind == _ShareKind.residential && propModel.balconies > 0) {
        specsItems.add(_DetailItem('Balconies', '${propModel.balconies}', Icons.balcony_outlined));
      }
      
      final floorNoStr = propModel.floorNo != null ? '${propModel.floorNo}' : '';
      final totalFloorStr = propModel.totalFloor != null ? '${propModel.totalFloor}' : '';
      if (kind != _ShareKind.land && (floorNoStr.isNotEmpty || totalFloorStr.isNotEmpty)) {
        String floorStr = '';
        if (floorNoStr.isNotEmpty && totalFloorStr.isNotEmpty) {
          floorStr = '$floorNoStr / $totalFloorStr';
        } else if (floorNoStr.isNotEmpty) {
          floorStr = floorNoStr;
        } else {
          floorStr = 'Total: $totalFloorStr';
        }
        specsItems.add(_DetailItem('Floor', floorStr, Icons.layers_outlined));
      }
      
      if (kind != _ShareKind.land && propModel.ageOfProperty != null && propModel.ageOfProperty! > 0) {
        final ageVal = propModel.ageOfProperty!;
        String ageDisplay = '';
        if (ageVal <= 1) {
          ageDisplay = '0 to 1 years';
        } else if (ageVal <= 5) {
          ageDisplay = '1 to 5 years';
        } else if (ageVal <= 10) {
          ageDisplay = '5 to 10 years';
        } else if (ageVal <= 14) {
          ageDisplay = '10+ years';
        } else if (ageVal <= 19) {
          ageDisplay = '15+ years';
        } else {
          ageDisplay = '20+ years';
        }
        specsItems.add(_DetailItem('Age (Years)', ageDisplay, Icons.hourglass_empty_rounded));
      }
      
      if (kind != _ShareKind.land && propModel.superBuiltupArea != null && propModel.superBuiltupArea! > 0) {
        specsItems.add(_DetailItem('Super Built-up Area', '${propModel.superBuiltupArea!.toStringAsFixed(0)} Sq. Ft.', Icons.square_foot_outlined));
      }
      
      if ((kind == _ShareKind.residential || kind == _ShareKind.commercial) && propModel.carpetArea != null && propModel.carpetArea! > 0) {
        specsItems.add(_DetailItem('Carpet Area', '${propModel.carpetArea!.toStringAsFixed(0)} Sq. Ft.', Icons.aspect_ratio_rounded));
      }
      
      if ((kind == _ShareKind.land || kind == _ShareKind.industrial) && propModel.plotArea != null && propModel.plotArea! > 0) {
        specsItems.add(_DetailItem('Plot Area', '${propModel.plotArea!.toStringAsFixed(0)} Sq. Yds.', Icons.terrain_outlined));
      }
      
      final furnishing = propModel.furnishingTypeName ?? '';
      if ((kind == _ShareKind.residential || kind == _ShareKind.commercial) && furnishing.isNotEmpty && furnishing != 'N/A') {
        specsItems.add(_DetailItem('Furnishing', furnishing, Icons.chair_outlined));
      }
      
      final facing = propModel.facingTypeName ?? '';
      if (facing.isNotEmpty && facing != 'N/A') {
        specsItems.add(_DetailItem('Facing', facing, Icons.compass_calibration_outlined));
      }
      
      final availFrom = _getAvailableFromFormatted(p);
      if (availFrom != null) {
        specsItems.add(_DetailItem('Available From', availFrom, Icons.event_available_rounded));
      } else {
        specsItems.add(_DetailItem('Available From', 'Not Available', Icons.event_busy_rounded));
      }
      
      if (kind != _ShareKind.land && propModel.parking > 0) {
        specsItems.add(_DetailItem('Parking', _getParkingDisplay(propModel.parking), Icons.local_parking_rounded));
      }

      // 3. Location & Address Items
      final List<_DetailItem> locationItems = [];
      
      final city = propModel.cityName;
      if (city.isNotEmpty && city != 'N/A') {
        locationItems.add(_DetailItem('City', city, Icons.location_city_outlined));
      }
      
      if (areaName.isNotEmpty) {
        locationItems.add(_DetailItem('Area', areaName, Icons.map_outlined));
      }
      
      final pincode = propModel.pincode;
      if (pincode.isNotEmpty && pincode != 'N/A') {
        locationItems.add(_DetailItem('Pincode', pincode, Icons.pin_drop_outlined));
      }
      
      final landmark = propModel.landmark ?? '';
      if (landmark.isNotEmpty) {
        locationItems.add(_DetailItem('Landmark', landmark, Icons.landscape_outlined));
      }
      
      final blockWing = propModel.blockWing ?? '';
      if (kind != _ShareKind.land && blockWing.isNotEmpty) {
        locationItems.add(_DetailItem('Block/Wing', blockWing, Icons.domain_outlined));
      }
      
      final flatNo = propModel.flatNo ?? '';
      if (flatNo.isNotEmpty) {
        locationItems.add(_DetailItem('Flat/Plot No.', flatNo, Icons.tag_rounded));
      }

      final section = propModel.section ?? '';
      if (section.isNotEmpty) {
        locationItems.add(_DetailItem('વિભાગ (Section)', section, Icons.grid_view_rounded));
      }
      
      final address = propModel.address;
      if (address.isNotEmpty) {
        locationItems.add(_DetailItem('Address', address, Icons.home_outlined));
      }

      // 4. Key Details Items
      final List<_DetailItem> contactsItems = [];
      
      final contactName = propModel.ownerName;
      if (contactName.isNotEmpty) {
        contactsItems.add(_DetailItem('Contact Name', contactName, Icons.person_outline));
      }
      
      final ownership = propModel.ownershipTypeName ?? '';
      if (ownership.isNotEmpty && ownership != 'N/A') {
        contactsItems.add(_DetailItem('Ownership', ownership, Icons.badge_outlined));
      }
      
      final brokerageType = propModel.brokerageTypeName ?? '';
      if (brokerageType.isNotEmpty && brokerageType != 'N/A') {
        contactsItems.add(_DetailItem('Brokerage Type', brokerageType, Icons.percent_rounded));
      }

      final depositVal = propModel.deposit;
      final depositStr = depositVal > 0 ? CRMCurrencyFormatter.format(depositVal) : "₹0";

      // Calculate Available From display fallback
      String availableDisplay = 'Immediate';
      if (propModel.possessionDate != null) {
        availableDisplay = DateFormat('dd-MM-yyyy').format(propModel.possessionDate!);
      } else {
        availableDisplay = DateFormat('dd-MM-yyyy').format(propModel.createdAt);
      }

      final rawTitle = (p['title'] ?? '').toString().trim();
      final displayTitle = rawTitle.isNotEmpty
          ? rawTitle
          : (society.isNotEmpty ? society.toString() : headingTitle);
      final displaySubtitle = displayTitle.toLowerCase() != headingTitle.toLowerCase()
          ? headingTitle
          : (society.isNotEmpty && displayTitle != society.toString() ? society.toString() : '');

      final pricePrimary = priceVal > 0 ? CRMCurrencyFormatter.format(priceVal) : 'Price N/A';
      final priceWords = priceVal > 0 ? CRMCurrencyFormatter.formatWords(priceVal).replaceAll('₹', '').trim() : '';
      final priceSuffix = priceVal > 0
          ? ' ($priceWords)${listingType.toLowerCase() == 'rent' ? ' / month' : ''}'
          : '';

      final highlightWidgets = _publicHighlightColumns(propModel, kind, availableDisplay, _kShareGreen);
      final statsChildren = <Widget>[];
      for (int i = 0; i < highlightWidgets.length; i++) {
        if (i > 0) {
          statsChildren.add(VerticalDivider(width: 1, thickness: 1, color: PvTokens.line(context)));
        }
        statsChildren.add(
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: highlightWidgets[i],
            ),
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            displayTitle,
            style: CRMTypography.headline.copyWith(
              color: PvTokens.ink(context),
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1.25,
            ),
          ),
          if (displaySubtitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              displaySubtitle,
              style: CRMTypography.body.copyWith(
                color: PvTokens.muted(context),
                fontSize: 14.5,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: pricePrimary,
                  style: CRMTypography.headline.copyWith(
                    color: _kShareGreen,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
                if (priceSuffix.isNotEmpty)
                  TextSpan(
                    text: priceSuffix,
                    style: CRMTypography.body.copyWith(
                      color: PvTokens.muted(context),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(
              color: PvTokens.panelBg(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PvTokens.line(context)),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: statsChildren,
              ),
            ),
          ),
          const SizedBox(height: 14),

          if (listingType.toLowerCase() == 'rent') ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PvTokens.panelBg(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PvTokens.line(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pricing details',
                    style: CRMTypography.sectionTitle.copyWith(
                      color: _kShareGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildPriceTag('Deposit', depositStr),
                      const SizedBox(width: 12),
                      _buildPriceTag('Maintenance', '$maintenanceStr/mo'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (basicItems.isNotEmpty) ...[
            _buildResponsiveDetailCard('Basic details', basicItems, primaryColor: _kShareGreen),
            const SizedBox(height: 12),
          ],

          if (specsItems.isNotEmpty) ...[
            _buildResponsiveDetailCard('Specifications & floor details', specsItems, primaryColor: _kShareGreen),
            const SizedBox(height: 12),
          ],

          if (locationItems.isNotEmpty) ...[
            _buildResponsiveDetailCard('Location & address', locationItems, primaryColor: _kShareGreen),
            const SizedBox(height: 12),
          ],

          if (contactsItems.isNotEmpty) ...[
            _buildResponsiveDetailCard('Contacts & Key Management', contactsItems, primaryColor: _kShareGreen),
            const SizedBox(height: 12),
          ],

          if (propModel.description != null && propModel.description!.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PvTokens.panelBg(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PvTokens.line(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Description',
                    style: CRMTypography.sectionTitle.copyWith(
                      color: _kShareGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    propModel.description!,
                    style: CRMTypography.body.copyWith(
                      color: PvTokens.ink2(context),
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          if (amenities.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: PvTokens.panelBg(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: PvTokens.line(context)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Amenities',
                    style: CRMTypography.sectionTitle.copyWith(
                      color: _kShareGreen,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: amenities.map((am) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: _kShareGreenBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          am.toString(),
                          style: CRMTypography.captionBold.copyWith(
                            color: _kShareGreen,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          Builder(
            builder: (context) {
              final String agentNameStr = agentName.toString().trim();
              final String agentMobileStr = agentMobile.toString();
              final List<String> parts = agentNameStr
                  .split(RegExp(r'\s+'))
                  .where((String s) => s.isNotEmpty)
                  .toList();
              final initials = parts.isEmpty
                  ? 'PA'
                  : (parts.length == 1
                      ? parts.first[0].toUpperCase()
                      : '${parts[0][0]}${parts[1][0]}'.toUpperCase());
              final digits = agentMobileStr.replaceAll(RegExp(r'\D'), '');
              final waDigits = digits.length == 10 ? '91$digits' : digits;
              final propCode = code.isNotEmpty ? code : propModel.id;
              final details = [
                headingTitle,
                if (society.toString().trim().isNotEmpty) society.toString().trim(),
                if (priceVal > 0) price,
              ].join(' · ');

              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PvTokens.line(context)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NEED HELP?',
                      style: CRMTypography.caption.copyWith(
                        color: PvTokens.muted(context),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: _kShareGreenBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initials,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _kShareGreen,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                agentName,
                                style: CRMTypography.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context),
                                  fontSize: 14.5,
                                ),
                              ),
                              if (agentMobile.isNotEmpty)
                                Text(
                                  agentMobile,
                                  style: CRMTypography.caption.copyWith(
                                    color: PvTokens.muted(context),
                                    fontSize: 12.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              foregroundColor: PvTokens.ink(context),
                              backgroundColor: PvTokens.panelBg(context),
                              side: BorderSide(color: PvTokens.line(context)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.phone_outlined, size: 15),
                            label: const Text(
                              'Call',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            onPressed: agentMobile.trim().isEmpty
                                ? null
                                : () => _launchUrlHelper('tel:$agentMobile', 'Call'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 38),
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              backgroundColor: const Color(0xFF25D366),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                            label: const Text(
                              'WhatsApp',
                              maxLines: 1,
                              softWrap: false,
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                            onPressed: waDigits.isEmpty
                                ? null
                                : () {
                                    final text = Uri.encodeComponent(
                                      'Hi $agentName, I am interested in property $propCode ($details).',
                                    );
                                    _launchUrlHelper('https://wa.me/$waDigits?text=$text', 'WhatsApp');
                                  },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Ask about price, availability or a site visit — we usually reply within a few minutes.',
                      style: CRMTypography.caption.copyWith(
                        color: PvTokens.muted(context),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Shared via PropKart · NB PropertyTech · Prices and availability may change',
              textAlign: TextAlign.center,
              style: CRMTypography.caption.copyWith(
                fontSize: 11.5,
                color: PvTokens.muted(context),
              ),
            ),
          ),
        ],
      );
    }

    final isDesktop = MediaQuery.sizeOf(context).width >= 900;

    return Scaffold(
      backgroundColor: PvTokens.pageBg(context),
      body: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: Stack(
          children: [
            Column(
        children: [
          // Top brand bar (transparent background matching page)
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: isDesktop ? 20 : 14,
              vertical: 14,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/logo.png',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: PvTokens.ink(context),
                          alignment: Alignment.center,
                          child: const Text(
                            'NB',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'PropKart',
                          style: CRMTypography.bodyMedium.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.ink(context),
                            letterSpacing: -0.3,
                          ),
                        ),
                        Text(
                          'NB PropertyTech',
                          style: CRMTypography.caption.copyWith(
                            fontSize: 11.5,
                            color: PvTokens.muted(context),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.verified_user_outlined, size: 14, color: PvTokens.muted(context)),
                        const SizedBox(width: 6),
                        Text(
                          'Shared securely',
                          style: CRMTypography.caption.copyWith(
                            fontSize: 12,
                            color: PvTokens.muted(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Main content: sticky left gallery + scrollable right details on desktop
          if (isDesktop)
            Expanded(
              child: Listener(
                behavior: HitTestBehavior.translucent,
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent &&
                      !_pointerInDetails &&
                      _detailsScrollController.hasClients &&
                      event.scrollDelta.dy != 0) {
                    final pos = _detailsScrollController.position;
                    final target = (pos.pixels + event.scrollDelta.dy).clamp(0.0, pos.maxScrollExtent);
                    if (target != pos.pixels) {
                      _detailsScrollController.jumpTo(target);
                    }
                  }
                },
                child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1180),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Back header (.dh)
                        Row(
                          children: [
                            InkWell(
                              onTap: () => Navigator.pop(context),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(
                                  color: PvTokens.panelBg(context),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: PvTokens.line(context)),
                                ),
                                child: Icon(
                                  Icons.arrow_back_rounded,
                                  size: 18,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              'Property details',
                              style: CRMTypography.sectionTitle.copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context),
                              ),
                            ),
                            if (code.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                                decoration: BoxDecoration(
                                  color: _kShareGreenBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  code,
                                  style: CRMTypography.caption.copyWith(
                                    color: _kShareGreen,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 14),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 11,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.only(bottom: 84),
                                  child: buildImageSection(),
                                ),
                              ),
                              const SizedBox(width: 24),
                              Expanded(
                                flex: 10,
                                child: MouseRegion(
                                  onEnter: (_) => _pointerInDetails = true,
                                  onExit: (_) => _pointerInDetails = false,
                                  child: SingleChildScrollView(
                                    controller: _detailsScrollController,
                                    padding: const EdgeInsets.only(bottom: 88),
                                    child: buildDetailsSection(),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          )
          else
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(14, 4, 14, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () => Navigator.pop(context),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: PvTokens.panelBg(context),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: PvTokens.line(context)),
                            ),
                            child: Icon(
                              Icons.arrow_back_rounded,
                              size: 18,
                              color: PvTokens.ink(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Property details',
                          style: CRMTypography.sectionTitle.copyWith(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.ink(context),
                          ),
                        ),
                        if (code.isNotEmpty) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: _kShareGreenBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              code,
                              style: CRMTypography.caption.copyWith(
                                color: _kShareGreen,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    buildImageSection(),
                    const SizedBox(height: 18),
                    buildDetailsSection(),
                    const SizedBox(height: 76),
                  ],
                ),
              ),
            ),

        ],
      ),
      if (agentMobile.isNotEmpty)
        Positioned(
          left: isDesktop ? 20 : 14,
          right: isDesktop ? 20 : 14,
          bottom: 14,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context),
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(26),
                    bottom: Radius.circular(14),
                  ),
                  border: Border.all(color: PvTokens.line(context)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(25),
                    bottom: Radius.circular(13),
                  ),
                  child: SizedBox(
                    height: 48,
                    child: Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _launchUrlHelper('tel:$agentMobile', 'Call'),
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.phone_outlined,
                                      size: 17,
                                      color: PvTokens.ink(context),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Call agent',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: PvTokens.ink(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 48,
                          color: PvTokens.line(context),
                        ),
                        Expanded(
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                final digits = agentMobile.replaceAll(RegExp(r'\D'), '');
                                final waDigits = digits.length == 10 ? '91$digits' : digits;
                                final propCode = code.isNotEmpty ? code : propModel.id;
                                final details = [
                                  headingTitle,
                                  if (society.toString().trim().isNotEmpty) society.toString().trim(),
                                  if (priceVal > 0) price,
                                ].join(' · ');
                                final text = Uri.encodeComponent(
                                  'Hi $agentName, I would like to schedule a visit for property $propCode ($details).',
                                );
                                _launchUrlHelper('https://wa.me/$waDigits?text=$text', 'Schedule');
                              },
                              child: Center(
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.event_available_outlined,
                                      size: 17,
                                      color: _kShareGreen,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Schedule visit',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: PvTokens.ink(context),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
          ],
        ),
      ),
    );
  }

  List<Widget> _publicHighlightColumns(
    PropertyModel prop,
    _ShareKind kind,
    String availableDisplay,
    Color propPrimary,
  ) {
    String areaValue = '-';
    String areaLabel = 'Area';
    switch (kind) {
      case _ShareKind.residential:
        if (prop.superBuiltupArea != null && prop.superBuiltupArea! > 0) {
          areaValue = '${prop.superBuiltupArea!.toStringAsFixed(0)} sqft';
        } else if (prop.carpetArea != null && prop.carpetArea! > 0) {
          areaValue = '${prop.carpetArea!.toStringAsFixed(0)} sqft';
          areaLabel = 'Carpet';
        }
        return [
          _buildDetailColumn(
            Icons.bed_rounded,
            'BHK',
            _cleanDetailName(prop.configurationName) ?? (prop.bedrooms > 0 ? '${prop.bedrooms} BHK' : '-'),
            primaryColor: propPrimary,
          ),
          _buildDetailColumn(Icons.square_foot_rounded, areaLabel, areaValue, primaryColor: propPrimary),
          _buildDetailColumn(Icons.event_available_rounded, 'Available From', availableDisplay, primaryColor: propPrimary),
        ];
      case _ShareKind.commercial:
        if (prop.carpetArea != null && prop.carpetArea! > 0) {
          areaValue = '${prop.carpetArea!.toStringAsFixed(0)} sqft';
          areaLabel = 'Carpet';
        } else if (prop.superBuiltupArea != null && prop.superBuiltupArea! > 0) {
          areaValue = '${prop.superBuiltupArea!.toStringAsFixed(0)} sqft';
        }
        return [
          _buildDetailColumn(
            Icons.home_work_outlined,
            'Type',
            _isBhkLabel(prop.propertyTypeName) ? 'Commercial' : (_cleanDetailName(prop.propertyTypeName) ?? 'Commercial'),
            primaryColor: propPrimary,
          ),
          _buildDetailColumn(Icons.square_foot_rounded, areaLabel, areaValue, primaryColor: propPrimary),
          _buildDetailColumn(Icons.chair_outlined, 'Furnishing', _cleanDetailName(prop.furnishingTypeName) ?? '-', primaryColor: propPrimary),
        ];
      case _ShareKind.industrial:
        if (prop.superBuiltupArea != null && prop.superBuiltupArea! > 0) {
          areaValue = '${prop.superBuiltupArea!.toStringAsFixed(0)} sqft';
        } else if (prop.plotArea != null && prop.plotArea! > 0) {
          areaValue = '${prop.plotArea!.toStringAsFixed(0)} sq yd';
          areaLabel = 'Plot';
        }
        return [
          _buildDetailColumn(
            Icons.factory_outlined,
            'Type',
            _isBhkLabel(prop.propertyTypeName) ? 'Industrial' : (_cleanDetailName(prop.propertyTypeName) ?? 'Industrial'),
            primaryColor: propPrimary,
          ),
          _buildDetailColumn(Icons.square_foot_rounded, areaLabel, areaValue, primaryColor: propPrimary),
          _buildDetailColumn(Icons.event_available_rounded, 'Available From', availableDisplay, primaryColor: propPrimary),
        ];
      case _ShareKind.land:
        if (prop.plotArea != null && prop.plotArea! > 0) {
          areaValue = '${prop.plotArea!.toStringAsFixed(0)} sq yd';
          areaLabel = 'Plot';
        }
        return [
          _buildDetailColumn(
            Icons.terrain_outlined,
            'Type',
            _isBhkLabel(prop.propertyTypeName) ? 'Plot' : (_cleanDetailName(prop.propertyTypeName) ?? 'Plot'),
            primaryColor: propPrimary,
          ),
          _buildDetailColumn(Icons.square_foot_rounded, areaLabel, areaValue, primaryColor: propPrimary),
          _buildDetailColumn(Icons.explore_outlined, 'Facing', _cleanDetailName(prop.facingTypeName) ?? '-', primaryColor: propPrimary),
        ];
    }
  }

  Widget _buildDetailColumn(IconData icon, String label, String value, {Color? primaryColor}) {
    return Column(
      children: [
        Icon(icon, size: 24, color: primaryColor ?? CRMColors.primary),
        const SizedBox(height: CRMSpacing.xxs),
        Text(label, style: CRMTypography.caption.copyWith(color: CRMColors.textMuted)),
        Text(value, style: CRMTypography.captionBold.copyWith(color: CRMColors.textOf(context))),
      ],
    );
  }

  Widget _buildPriceTag(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(CRMSpacing.s),
        decoration: BoxDecoration(
          color: CRMColors.backgroundOf(context),
          borderRadius: BorderRadius.circular(CRMBorderRadius.s),
          border: Border.all(color: CRMColors.borderOf(context)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: CRMTypography.caption.copyWith(color: CRMColors.textMuted)),
            const SizedBox(height: 2),
            Text(value, style: CRMTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold, color: CRMColors.textOf(context))),
          ],
        ),
      ),
    );
  }

  String _getParkingDisplay(int parkingVal) {
    if (parkingVal >= 11) {
      final optIndex = parkingVal ~/ 10;
      final slotVal = parkingVal % 10;
      String option = 'Basement 1';
      if (optIndex == 1) {
        option = 'Basement 1';
      } else if (optIndex == 2) {
        option = 'Basement 2';
      } else if (optIndex == 3) {
        option = 'Ground Floor';
      }
      return 'Allocated - $option (Slot $slotVal)';
    } else if (parkingVal == 1) {
      return 'Allocated - Basement 1';
    } else if (parkingVal == 2) {
      return 'Allocated - Ground Floor';
    } else if (parkingVal == 3) {
      return 'Allocated';
    } else {
      return 'Open';
    }
  }

  Widget _buildResponsiveDetailCard(String title, List<_DetailItem> items, {Color? primaryColor}) {
    if (items.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final double maxW = constraints.maxWidth;
        final int cols = maxW > 420 ? 3 : (maxW > 260 ? 2 : 1);
        final double availableW = maxW - 32.0;
        const double tileSpacing = 12.0;
        final double tileWidth = ((availableW - (cols - 1) * tileSpacing - 2.0) / cols).floorToDouble();

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: PvTokens.line(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: CRMTypography.sectionTitle.copyWith(
                  color: primaryColor ?? _kShareGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: tileSpacing,
                runSpacing: 12,
                children: items.map((item) {
                  return SizedBox(
                    width: tileWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.label,
                          style: CRMTypography.caption.copyWith(
                            color: PvTokens.muted(context),
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(item.icon, size: 13.5, color: primaryColor ?? _kShareGreen),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Tooltip(
                                message: item.value,
                                child: Text(
                                  item.value,
                                  style: CRMTypography.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: PvTokens.ink(context),
                                    fontSize: 13,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }



  String? _getAvailableFromFormatted(Map<String, dynamic> p) {
    final statusNameRaw = (p['property_status_name'] ?? '').toString().toLowerCase();
    final statusId = (p['property_status_id'] ?? '').toString();
    final possessionDateStr = p['possession_date']?.toString();
    DateTime? possessionDate;
    if (possessionDateStr != null && possessionDateStr.isNotEmpty) {
      possessionDate = DateTime.tryParse(possessionDateStr);
    }
    
    // Calculate statusDisplayName
    String statusDisplayName = statusNameRaw;
    if (statusNameRaw.contains('to be available') || statusId == 'to_be_available') {
      if (possessionDate != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final avail = DateTime(possessionDate.year, possessionDate.month, possessionDate.day);
        if (today.isAfter(avail) || today.isAtSameMomentAs(avail)) {
          statusDisplayName = 'available';
        } else {
          final df = DateFormat('dd-MM-yyyy');
          statusDisplayName = 'to be available (${df.format(possessionDate)})';
        }
      } else {
        statusDisplayName = 'to be available';
      }
    }
    
    final isAvailableStatus = statusDisplayName.contains('available') || 
                              statusId == 'available' || 
                              statusId == 'to_be_available';
                              
    if (!isAvailableStatus) {
      return null;
    }
    
    if (possessionDate != null) {
      return DateFormat('MMMM d, yyyy').format(possessionDate);
    }
    
    return 'Immediate';
  }
}

class _DetailItem {
  final String label;
  final String value;
  final IconData icon;
  _DetailItem(this.label, this.value, this.icon);
}

class _PublicGalleryArrow extends StatelessWidget {
  const _PublicGalleryArrow({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.94),
      shape: const CircleBorder(),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 22, color: PvTokens.ink(context)),
        ),
      ),
    );
  }
}

class _PublicThumbArrow extends StatelessWidget {
  const _PublicThumbArrow({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: PvTokens.panelBg(context),
          shape: BoxShape.circle,
          border: Border.all(color: PvTokens.line(context)),
        ),
        child: Icon(icon, size: 18, color: PvTokens.ink(context)),
      ),
    );
  }
}
