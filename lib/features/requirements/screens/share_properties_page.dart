import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/api/dio_client.dart';
import '../../../../core/design_system/tokens/app_colors.dart';
import '../../../../core/design_system/tokens/app_spacing.dart';
import '../../../../core/design_system/tokens/app_typography.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import '../../../../core/utils/budget_formatter.dart';
import '../../../../core/utils/currency.dart';
import '../../../../core/utils/seo_helper.dart';
import '../../properties/models/property_model.dart';
import '../../properties/widgets/properties_ui/properties_tokens.dart';

/// WhatsApp brand green — kept as a distinct constant for brand recognition.
const Color _kWhatsAppGreen = Color(0xFF25D366);
const Color _kShareGreen = Color(0xFF047857);
const Color _kShareGreenBg = Color(0xFFECFDF5);

enum _ShareKind { residential, commercial, industrial, land }

/// Public share payloads send flat `category_name` fields. Nest them so
/// [PropertyModel.fromJson] keeps the real category instead of falling back to BHK.
Map<String, dynamic> sharePropertyJson(Map<String, dynamic> raw) {
  final json = Map<String, dynamic>.from(raw);
  void nest(String objectKey, String nameKey) {
    final existing = json[objectKey];
    if (existing is Map && (existing['name']?.toString().trim().isNotEmpty ?? false)) return;
    final flat = json[nameKey]?.toString().trim() ?? '';
    if (flat.isEmpty || flat.toUpperCase() == 'N/A') return;
    json[objectKey] = {'name': flat};
  }

  nest('category', 'category_name');
  nest('property_type', 'property_type_name');
  nest('configuration', 'configuration_name');
  nest('listing_type', 'listing_type_name');
  nest('furnishing_type', 'furnishing_type_name');
  nest('facing_type', 'facing_type_name');
  nest('property_status', 'property_status_name');
  return json;
}

class SharePropertiesPage extends StatefulWidget {
  final String sessionId;
  final String? agentName;
  final String? agentMobile;

  const SharePropertiesPage({
    super.key,
    required this.sessionId,
    this.agentName,
    this.agentMobile,
  });

  @override
  State<SharePropertiesPage> createState() => _SharePropertiesPageState();
}

class _SharePropertiesPageState extends State<SharePropertiesPage> {
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _agent;
  List<dynamic> _properties = [];
  final Map<String, int> _photoIndices = {};

  @override
  void initState() {
    super.initState();
    _loadShareSession();
  }

  Future<void> _loadShareSession() async {
    try {
      final response = await DioClient.dio.get('/share-sessions/public/${widget.sessionId}');
      if (response.data != null && response.data['success'] == true) {
        final data = response.data['data'];
        setState(() {
          _agent = data['agent'];
          _properties = data['properties'] ?? [];
          _isLoading = false;
        });

        // Dynamic SEO Update
        final agentName = _agent?['full_name'] ?? 'Agent';
        String? firstImage;
        if (_properties.isNotEmpty) {
          try {
            final prop = PropertyModel.fromJson(sharePropertyJson(Map<String, dynamic>.from(_properties.first as Map)));
            if (prop.images.isNotEmpty) {
              firstImage = prop.images.first;
            }
          } catch (e) {
            debugPrint("Error parsing first property for SEO: $e");
          }
        }
        SeoHelper.updateTags(
          title: 'Shortlisted Properties for You | Shared by $agentName - PropKart',
          description: 'Explore this curated list of shortlisted properties handpicked for your requirements by agent $agentName on PropKart.',
          canonicalUrl: 'https://propkart.nbpropertytech.com/share/${widget.sessionId}',
          imageUrl: firstImage ?? 'https://propkart.nbpropertytech.com/assets/logo.png',
        );
      } else {
        setState(() {
          _errorMessage = response.data['message'] ?? "Failed to load collection details.";
          _isLoading = false;
        });
      }
    } catch (e) {
      String msg = "Failed to load collection details.";
      if (e.toString().contains("404")) {
        msg = "This share link is no longer available.";
      } else if (e.toString().contains("410")) {
        msg = "This property collection has expired or has been revoked.";
      }
      setState(() {
        _errorMessage = msg;
        _isLoading = false;
      });
    }
  }

  Future<void> _logClick(String propertyId, String actionType) async {
    try {
      await DioClient.dio.post(
        '/share-sessions/public/${widget.sessionId}/click',
        data: {
          'propertyId': propertyId,
          'actionType': actionType,
        },
      );
    } catch (e) {
      debugPrint("Failed to log click event: $e");
    }
  }

  Future<void> _launchUrlHelper(String url, String propertyId, String actionType) async {
    await _logClick(propertyId, actionType);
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

  _ShareKind _shareKind(PropertyModel prop) {
    return _kindFromText('${prop.categoryName} ${prop.propertyTypeName}') ??
        _kindFromText(prop.title) ??
        _ShareKind.residential;
  }

  String? _cleanShareName(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty || text.toUpperCase() == 'N/A' || text == '-') return null;
    return text;
  }

  String? _shareAreaLabel(double? value, String unit) {
    if (value == null || value <= 0) return null;
    final shown = value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1);
    return '$shown $unit';
  }

  bool _isBhkLabel(String? value) {
    final text = (value ?? '').toLowerCase();
    return text.contains('bhk') || text.contains('bedroom');
  }

  String _shareHeadline(PropertyModel prop) {
    final typeName = _cleanShareName(prop.propertyTypeName);
    final safeType = typeName != null && !_isBhkLabel(typeName) ? typeName : null;
    switch (_shareKind(prop)) {
      case _ShareKind.commercial:
        return safeType ?? 'Commercial';
      case _ShareKind.industrial:
        return safeType ?? 'Industrial';
      case _ShareKind.land:
        return safeType ?? 'Plot';
      case _ShareKind.residential:
        final config = _cleanShareName(prop.configurationName);
        if (config != null) return config;
        if (prop.bedrooms > 0) return '${prop.bedrooms} BHK';
        return safeType ?? 'Residential';
    }
  }

  List<({IconData icon, String label})> _shareSpecChips(PropertyModel prop) {
    final chips = <({IconData icon, String label})>[];
    void add(IconData icon, String? label) {
      if (label == null || label.trim().isEmpty) return;
      chips.add((icon: icon, label: label.trim()));
    }

    switch (_shareKind(prop)) {
      case _ShareKind.residential:
        final config = _cleanShareName(prop.configurationName);
        if (prop.bedrooms > 0) {
          add(Icons.bed_rounded, '${prop.bedrooms}');
        } else if (config != null) {
          add(Icons.bed_rounded, config);
        }
        add(Icons.square_foot_rounded, _shareAreaLabel(prop.superBuiltupArea, 'sqft') ?? _shareAreaLabel(prop.carpetArea, 'sqft'));
      case _ShareKind.commercial:
        add(Icons.home_work_outlined, _isBhkLabel(prop.propertyTypeName) ? 'Commercial' : _cleanShareName(prop.propertyTypeName));
        add(Icons.square_foot_rounded, _shareAreaLabel(prop.carpetArea, 'sqft') ?? _shareAreaLabel(prop.superBuiltupArea, 'sqft'));
        add(Icons.chair_outlined, _cleanShareName(prop.furnishingTypeName));
      case _ShareKind.industrial:
        add(Icons.factory_outlined, _cleanShareName(prop.propertyTypeName));
        add(Icons.square_foot_rounded, _shareAreaLabel(prop.superBuiltupArea, 'sqft') ?? _shareAreaLabel(prop.plotArea, 'sq yd'));
      case _ShareKind.land:
        add(Icons.terrain_outlined, _cleanShareName(prop.propertyTypeName));
        add(Icons.square_foot_rounded, _shareAreaLabel(prop.plotArea, 'sq yd') ?? _shareAreaLabel(prop.superBuiltupArea, 'sqft'));
        add(Icons.explore_outlined, _cleanShareName(prop.facingTypeName));
    }
    return chips;
  }

  String _shareLocationLabel(PropertyModel prop, Map<String, dynamic> raw) {
    final nestedArea = raw['area'];
    final nestedCity = raw['city'];
    final candidates = <String>[
      prop.areaName,
      if (nestedArea is Map) ...[
        '${nestedArea['area_name'] ?? ''}',
        '${nestedArea['name'] ?? ''}',
        '${nestedArea['locality'] ?? ''}',
        '${nestedArea['location'] ?? ''}',
      ],
      '${raw['area_name'] ?? ''}',
      '${raw['areaName'] ?? ''}',
      '${raw['locality'] ?? ''}',
      '${raw['location'] ?? ''}',
      '${raw['sub_location'] ?? ''}',
      '${raw['sub_locality'] ?? ''}',
      '${raw['society'] ?? ''}',
      if (nestedArea is String) nestedArea,
      prop.cityName,
      if (nestedCity is Map) ...[
        '${nestedCity['city_name'] ?? ''}',
        '${nestedCity['name'] ?? ''}',
      ],
      '${raw['city_name'] ?? ''}',
      '${raw['cityName'] ?? ''}',
      if (nestedCity is String) nestedCity,
      prop.landmark ?? '',
      '${raw['landmark'] ?? ''}',
      prop.address,
      '${raw['address'] ?? ''}',
    ];
    for (final candidate in candidates) {
      final value = candidate.trim();
      if (value.isEmpty || value.toUpperCase() == 'N/A') continue;
      if (RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(value)) continue;
      return value;
    }
    return '';
  }

  bool _isRentProperty(Map<String, dynamic> p) {
    try {
      final prop = PropertyModel.fromJson(sharePropertyJson(Map<String, dynamic>.from(p)));
      final typeName = prop.listingTypeName.toLowerCase();
      if (typeName.contains('resale') || typeName.contains('re-sale') || typeName.contains('sale')) {
        return false;
      }
      if (typeName.contains('rent') || typeName.contains('rental')) {
        return true;
      }
    } catch (_) {}

    final listingType = p['listing_type'];
    String name = '';
    if (listingType is Map) {
      name = (listingType['name'] ?? '').toString().toLowerCase();
    } else if (listingType != null) {
      name = listingType.toString().toLowerCase();
    }
    if (name.contains('resale') || name.contains('re-sale') || name.contains('sale')) {
      return false;
    }
    return true;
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
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(CRMSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.link_off_rounded, size: 64, color: CRMColors.danger),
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

    if (_properties.isEmpty) {
      return Scaffold(
        backgroundColor: CRMColors.backgroundOf(context),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(CRMSpacing.xl),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.inventory_2_outlined, size: 64, color: CRMColors.textMuted),
                const SizedBox(height: CRMSpacing.m),
                Text(
                  "No properties are available in this share.",
                  style: CRMTypography.sectionTitle.copyWith(color: CRMColors.text),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      );
    }

    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final agentName = (_agent?['full_name'] ?? widget.agentName ?? 'Propkart Admin').toString();
    final agentMobile = (_agent?['mobile'] ?? widget.agentMobile ?? '').toString();
    final agentParts = agentName.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    final agentInitials = agentParts.length >= 2
        ? '${agentParts[0][0]}${agentParts[1][0]}'.toUpperCase()
        : (agentName.length >= 2 ? agentName.substring(0, 2).toUpperCase() : 'PA');
    final propCountLabel = '${_properties.length} ${_properties.length == 1 ? 'property' : 'properties'}';
    final dark = PvTokens.isDark(context);

    final topBrandBar = Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(9),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'assets/logo.png',
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Center(
              child: Text(
                'NB',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PropKart',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: PvTokens.ink(context),
              ),
            ),
            Text(
              'NB PropertyTech',
              style: TextStyle(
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
            Icon(Icons.shield_outlined, size: 15, color: PvTokens.muted(context)),
            const SizedBox(width: 6),
            Text(
              'Shared securely',
              style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
            ),
          ],
        ),
      ],
    );

    final headerBlock = Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF047857), Color(0xFF0F9F75), Color(0xFF10B981)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -60,
            top: -60,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Properties selected for you',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isDesktop ? 24 : 20,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Text(
                    'Based on your requirement, we shortlisted these properties. Swipe through the photos and contact us if you like any.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontSize: 13.5,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ShareHeroMetaPill(
                      icon: Icons.home_outlined,
                      label: propCountLabel,
                    ),
                    _ShareHeroMetaPill(
                      label: 'Shared by $agentName',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final agentContactCard = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NEED HELP?',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: PvTokens.muted(context),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: dark ? PvTokens.greenBadgeDark : _kShareGreenBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Text(
                  agentInitials,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: PvTokens.emeraldPillText(context),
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
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (agentMobile.isNotEmpty)
                      Text(
                        agentMobile,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.muted(context),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (agentMobile.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      side: BorderSide(color: PvTokens.line(context)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      foregroundColor: PvTokens.ink(context),
                    ),
                    icon: const Icon(Icons.phone_outlined, size: 15),
                    label: const Text(
                      'Call',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      softWrap: false,
                    ),
                    onPressed: () =>
                        _launchUrlHelper('tel:$agentMobile', 'session', 'Call'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kWhatsAppGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 15),
                    label: const Text(
                      'WhatsApp',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      softWrap: false,
                    ),
                    onPressed: () {
                      final text = Uri.encodeComponent(
                          'Hi, I was looking at the property shortlist you shared with me.');
                      _launchUrlHelper(
                          'https://wa.me/$agentMobile?text=$text',
                          'session',
                          'WhatsApp');
                    },
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Ask about price, availability or a site visit — we usually reply within a few minutes.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: PvTokens.muted(context),
            ),
          ),
        ],
      ),
    );

    final propertiesList = Column(
      children: [
        for (int i = 0; i < _properties.length; i += (isDesktop ? 2 : 1)) ...[
          if (isDesktop) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildPropertyItem(
                      context, _properties[i], agentName, agentMobile),
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: (i + 1 < _properties.length)
                      ? _buildPropertyItem(
                          context, _properties[i + 1], agentName, agentMobile)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 18),
          ] else ...[
            _buildPropertyItem(context, _properties[i], agentName, agentMobile),
            const SizedBox(height: 18),
          ],
        ],
      ],
    );

    return Scaffold(
      backgroundColor:
          dark ? PvTokens.pageBg(context) : const Color(0xFFF6F8F7),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 48),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                topBrandBar,
                const SizedBox(height: 16),
                headerBlock,
                const SizedBox(height: 20),
                if (isDesktop)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: propertiesList),
                      const SizedBox(width: 20),
                      SizedBox(width: 300, child: agentContactCard),
                    ],
                  )
                else ...[
                  propertiesList,
                  const SizedBox(height: 4),
                  agentContactCard,
                ],
                const SizedBox(height: 28),
                Text(
                  'Shared via PropKart · NB PropertyTech · Prices and availability may change',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: PvTokens.muted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _launchScheduleVisitWhatsApp(
    PropertyModel prop,
    String title,
    String addressLine,
    String priceText,
    String agentName,
    String agentMobile,
  ) {
    final digits = agentMobile.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return;
    final waDigits = digits.length == 10 ? '91$digits' : digits;
    final code = prop.propertyCode.isNotEmpty ? prop.propertyCode : prop.id;
    final details = [
      title,
      if (addressLine.isNotEmpty) addressLine,
      if (priceText.isNotEmpty) priceText,
    ].join(' · ');
    final msg = Uri.encodeComponent(
      'Hi $agentName, I would like to schedule a visit for property $code ($details).',
    );
    _launchUrlHelper('https://wa.me/$waDigits?text=$msg', prop.id, 'Schedule');
  }

  Widget _buildPropertyItem(
    BuildContext context,
    Map<String, dynamic> p,
    String agentName,
    String agentMobile,
  ) {
    final prop = PropertyModel.fromJson(
        sharePropertyJson(Map<String, dynamic>.from(p)));
    final isRentProp = _isRentProperty(p);
    final double priceVal = prop.price;
    final shortPrice = BudgetFormatter.format(priceVal).replaceAll(' ', '');
    final formattedPrice =
        priceVal > 0 ? CRMCurrencyFormatter.format(priceVal) : 'Price N/A';

    final area = _shareLocationLabel(prop, p);
    final headline = _shareHeadline(prop);
    final title =
        (area.isNotEmpty && area.toUpperCase() != 'N/A') ? '$headline in $area' : headline;
    final societyLine = [
      if ((p['society'] ?? '').toString().trim().isNotEmpty)
        p['society'].toString().trim()
      else if (prop.title.trim().isNotEmpty)
        prop.title.trim(),
      if (area.isNotEmpty) area,
    ].join(', ');

    final imageUrls = prop.images;
    final hasImage = imageUrls.isNotEmpty;
    final currentPhotoIdx =
        hasImage ? (_photoIndices[prop.id] ?? 0) % imageUrls.length : 0;
    final specChips = _shareSpecChips(prop);
    final dark = PvTokens.isDark(context);

    return Container(
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Photo carousel matching .ph in share-view.html
          AspectRatio(
            aspectRatio: 16 / 10,
            child: GestureDetector(
              onTap: () => context
                  .push('/share/${widget.sessionId}/property/${prop.id}'),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (hasImage)
                    CrmNetworkImage(
                      url: imageUrls[currentPhotoIdx].toString(),
                      fit: BoxFit.cover,
                      cacheLogicalWidth: 800,
                      error: (_) => Container(
                        color: const Color(0xFFE2E8F0),
                        child: Icon(Icons.image_not_supported_rounded,
                            size: 40, color: PvTokens.muted(context)),
                      ),
                    )
                  else
                    Container(
                      color: dark
                          ? PvTokens.softBg(context)
                          : const Color(0xFFE2E8F0),
                      child: Icon(Icons.home_work_outlined,
                          size: 44, color: PvTokens.muted(context)),
                    ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: _kShareGreen,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        isRentProp ? 'FOR RENT' : 'FOR SALE',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (hasImage && imageUrls.length > 1) ...[
                    Positioned(
                      left: 10,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _ShareCarouselArrow(
                          icon: Icons.chevron_left_rounded,
                          onTap: () => setState(() {
                            _photoIndices[prop.id] =
                                (currentPhotoIdx - 1 + imageUrls.length) %
                                    imageUrls.length;
                          }),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: _ShareCarouselArrow(
                          icon: Icons.chevron_right_rounded,
                          onTap: () => setState(() {
                            _photoIndices[prop.id] =
                                (currentPhotoIdx + 1) % imageUrls.length;
                          }),
                        ),
                      ),
                    ),
                  ],
                  if (hasImage)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A).withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${currentPhotoIdx + 1}/${imageUrls.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: PvTokens.ink(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (societyLine.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined,
                          size: 14, color: PvTokens.emeraldPillText(context)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          societyLine,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: PvTokens.muted(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: formattedPrice,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: PvTokens.emeraldPillText(context),
                        ),
                      ),
                      if (priceVal > 0)
                        TextSpan(
                          text:
                              ' ($shortPrice)${isRentProp ? ' / month' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: PvTokens.muted(context),
                          ),
                        ),
                    ],
                  ),
                ),
                if (specChips.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final chip in specChips)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 9, vertical: 4),
                          decoration: BoxDecoration(
                            color: dark
                                ? PvTokens.softBg(context)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(chip.icon,
                                  size: 14,
                                  color: PvTokens.emeraldPillText(context)),
                              const SizedBox(width: 5),
                              Text(
                                chip.label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: PvTokens.ink2(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Divider(color: PvTokens.line(context), height: 1),
                const SizedBox(height: 12),

                // 2x2 Action Buttons Grid matching .acts in share-view.html
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _kShareGreen,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 15),
                        label: const Text(
                          'View details',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: () => context.push(
                            '/share/${widget.sessionId}/property/${prop.id}'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          side: BorderSide(color: PvTokens.line(context)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          foregroundColor: PvTokens.ink(context),
                        ),
                        icon: const Icon(Icons.phone_outlined, size: 15),
                        label: const Text(
                          'Call agent',
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onPressed: agentMobile.isEmpty
                            ? null
                            : () => _launchUrlHelper(
                                'tel:$agentMobile', prop.id, 'Call'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      side: BorderSide(color: PvTokens.line(context)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      foregroundColor: PvTokens.ink(context),
                    ),
                    icon: const Icon(Icons.calendar_today_outlined, size: 14),
                    label: const Text(
                      'Schedule visit',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onPressed: agentMobile.trim().isEmpty
                        ? null
                        : () => _launchScheduleVisitWhatsApp(
                              prop,
                              title,
                              societyLine,
                              priceVal > 0
                                  ? '$formattedPrice ($shortPrice)${isRentProp ? ' / month' : ''}'
                                  : '',
                              agentName,
                              agentMobile,
                            ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareHeroMetaPill extends StatelessWidget {
  final IconData? icon;
  final String label;

  const _ShareHeroMetaPill({this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: Colors.white),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareCarouselArrow extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ShareCarouselArrow({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.92),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 8,
            ),
          ],
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF0F172A)),
      ),
    );
  }
}
