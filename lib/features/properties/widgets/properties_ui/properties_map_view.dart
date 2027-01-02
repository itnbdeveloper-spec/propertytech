import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import '../../../../core/utils/currency.dart';
import '../../models/property_model.dart';
import 'properties_tokens.dart';
import 'properties_widgets.dart';

/// Interactive split-screen Map View matching `#pvMap` in `properties.html`.
class PvPropertiesMapView extends StatefulWidget {
  final List<PropertyModel> properties;
  final ValueChanged<PropertyModel> onOpenDetails;
  final ValueChanged<PropertyModel>? onShare;
  final ValueChanged<PropertyModel>? onCallOwner;

  const PvPropertiesMapView({
    super.key,
    required this.properties,
    required this.onOpenDetails,
    this.onShare,
    this.onCallOwner,
  });

  @override
  State<PvPropertiesMapView> createState() => _PvPropertiesMapViewState();
}

class _PvPropertiesMapViewState extends State<PvPropertiesMapView> {
  static const int _pageSize = 7;

  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _listScrollController = ScrollController();
  int _selectedBhk = 0; // 0=Any, 2=2BHK, 3=3BHK, 4=4+BHK
  String _sortMode = 'Newest';
  String? _selectedId;
  int _pinEpoch = 0;
  int _currentPage = 0;

  static const LatLng _defaultPlaceholderLatLng = LatLng(23.0225, 72.5714);

  static const _areaCenters = <String, LatLng>{
    'south bopal': LatLng(23.0180, 72.4680),
    'science city': LatLng(23.0790, 72.4930),
    'prahlad nagar': LatLng(23.0120, 72.5070),
    'andheri west': LatLng(19.1363, 72.8277),
    'bandra west': LatLng(19.0596, 72.8295),
    'vaishnodevi': LatLng(23.1360, 72.5420),
    'chandkheda': LatLng(23.1120, 72.5830),
    'navrangpura': LatLng(23.0370, 72.5610),
    'anandnagar': LatLng(23.0160, 72.5280),
    'ahmedabad': LatLng(23.0550, 72.5250),
    'ghatlodia': LatLng(23.0690, 72.5360),
    'naranpura': LatLng(23.0580, 72.5560),
    'satellite': LatLng(23.0280, 72.5180),
    'vastrapur': LatLng(23.0350, 72.5290),
    'bodakdev': LatLng(23.0390, 72.5050),
    'jagatpur': LatLng(23.1160, 72.5430),
    'thaltej': LatLng(23.0500, 72.5080),
    'gurukul': LatLng(23.0480, 72.5300),
    'memnagar': LatLng(23.0490, 72.5430),
    'makarba': LatLng(22.9990, 72.5020),
    'bhadaj': LatLng(23.0900, 72.4960),
    'tragad': LatLng(23.1330, 72.5590),
    'motera': LatLng(23.1050, 72.6020),
    'vastral': LatLng(22.9980, 72.6680),
    'bopal': LatLng(23.0330, 72.4660),
    'ambli': LatLng(23.0280, 72.4990),
    'shela': LatLng(23.0010, 72.4660),
    'ranip': LatLng(23.0790, 72.5670),
    'paldi': LatLng(23.0130, 72.5620),
    'nikol': LatLng(23.0440, 72.6620),
    'powai': LatLng(19.1176, 72.9060),
    'gota': LatLng(23.1010, 72.5410),
    'sola': LatLng(23.0750, 72.5170),
    'vesu': LatLng(21.1418, 72.7709),
  };

  @override
  void dispose() {
    _searchController.dispose();
    _listScrollController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool _hasCustomCoords(PropertyModel p) {
    final lat = p.latitude;
    final lng = p.longitude;
    if (lat == null || lng == null || lat == 0 || lng == 0) return false;
    final isDefaultPlaceholder =
        (lat - _defaultPlaceholderLatLng.latitude).abs() < 0.0005 &&
            (lng - _defaultPlaceholderLatLng.longitude).abs() < 0.0005;
    return !isDefaultPlaceholder;
  }

  LatLng _areaBaseCenter(String areaName) {
    final norm = areaName.trim().toLowerCase();
    if (norm.isNotEmpty) {
      for (final entry in _areaCenters.entries) {
        if (norm == entry.key || norm.contains(entry.key) || entry.key.contains(norm)) {
          return entry.value;
        }
      }
      // Deterministic spread across West Ahmedabad for unknown custom locality names
      final h = norm.codeUnits.fold<int>(7, (a, b) => (a * 37 + b) & 0xFFFF);
      final latOff = ((h % 13) - 6) * 0.009;
      final lngOff = (((h ~/ 13) % 13) - 6) * 0.009;
      return LatLng(23.0600 + latOff, 72.5250 + lngOff);
    }
    return const LatLng(23.0600, 72.5250);
  }

  LatLng _coordsFor(PropertyModel p, {int collisionIndex = 0}) {
    late final LatLng base;
    final custom = _hasCustomCoords(p);
    if (custom) {
      base = LatLng(p.latitude!, p.longitude!);
      if (collisionIndex == 0) return base;
    } else {
      base = _areaBaseCenter(p.areaName);
    }
    // Deterministic micro-offset so multiple pins in the same area/building stay clickable
    final hash = p.id.codeUnits.fold<int>(
      collisionIndex * 97,
      (a, b) => (a * 31 + b) & 0xFFFF,
    );
    final angle = (hash % 360) * math.pi / 180.0;
    final ring = custom ? (0.00045 + (collisionIndex % 4) * 0.00035) : (0.0012 + (hash % 7) * 0.00085);
    return LatLng(
      base.latitude + math.sin(angle) * ring * 0.85,
      base.longitude + math.cos(angle) * ring,
    );
  }

  String _shortPrice(double price) {
    if (price >= 10000000) {
      return '₹${(price / 10000000).toStringAsFixed(1).replaceAll('.0', '')}Cr';
    }
    if (price >= 100000) {
      return '₹${(price / 100000).toStringAsFixed(1).replaceAll('.0', '')}L';
    }
    if (price >= 1000) {
      return '₹${(price / 1000).round()}k';
    }
    return '₹${price.round()}';
  }

  String _titleFor(PropertyModel p) {
    final catLower = p.categoryName.toLowerCase();
    final isCommercialOrLand = catLower.contains('commercial') ||
        catLower.contains('industrial') ||
        catLower.contains('land') ||
        catLower.contains('plot');
    final bhkText = isCommercialOrLand
        ? ((p.propertyTypeName.isNotEmpty && p.propertyTypeName != 'N/A')
            ? p.propertyTypeName
            : p.categoryName)
        : (p.configurationName ?? '${p.bedrooms} BHK');
    return '$bhkText in ${p.areaName}';
  }

  List<PropertyModel> get _filtered {
    final rawQ = _searchController.text.trim().toLowerCase();
    final bhkMatch = RegExp(r'(\d+)\s*bhk').firstMatch(rawQ);
    final bhkFromQ = bhkMatch != null ? int.tryParse(bhkMatch.group(1)!) : null;
    final underMatch =
        RegExp(r'under\s*₹?\s*(\d+)\s*(k|l)?').firstMatch(rawQ);
    double? maxPriceFromQ;
    if (underMatch != null) {
      final base = double.tryParse(underMatch.group(1)!) ?? 0;
      final unit = underMatch.group(2);
      maxPriceFromQ = base * (unit == 'l' ? 100000 : 1000);
    }
    final cleanQ = rawQ
        .replaceAll(RegExp(r'(\d+)\s*bhk|under\s*₹?\s*\d+\s*(k|l)?'), '')
        .trim();

    final list = widget.properties.where((p) {
      if (_selectedBhk == 2 && p.bedrooms != 2) return false;
      if (_selectedBhk == 3 && p.bedrooms != 3) return false;
      if (_selectedBhk == 4 && p.bedrooms < 4) return false;
      if (bhkFromQ != null && p.bedrooms != bhkFromQ) return false;
      if (maxPriceFromQ != null && p.price > maxPriceFromQ) return false;
      if (cleanQ.isNotEmpty) {
        final hay =
            '${p.propertyCode} ${p.title} ${p.areaName} ${p.ownerName} ${p.cityName}'
                .toLowerCase();
        if (!hay.contains(cleanQ)) return false;
      }
      return true;
    }).toList();

    if (_sortMode == 'Price: low to high') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else if (_sortMode == 'Price: high to low') {
      list.sort((a, b) => b.price.compareTo(a.price));
    } else {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  void _selectProperty(
    PropertyModel p, {
    bool pan = true,
    LatLng? target,
    List<PropertyModel>? items,
  }) {
    int? targetPage;
    int? rowInPage;
    if (items != null) {
      final idx = items.indexWhere((e) => e.id == p.id);
      if (idx >= 0) {
        targetPage = idx ~/ _pageSize;
        rowInPage = idx % _pageSize;
      }
    }
    setState(() {
      _selectedId = p.id;
      if (targetPage != null) {
        _currentPage = targetPage;
      }
    });
    if (rowInPage != null) {
      final rIdx = rowInPage;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_listScrollController.hasClients) return;
        final offset = (rIdx * 66.0).clamp(
          0.0,
          _listScrollController.position.maxScrollExtent,
        );
        _listScrollController.animateTo(
          offset,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      });
    }
    if (pan && !AppShellTokens.isTestEnvironment) {
      try {
        _mapController.move(target ?? _coordsFor(p), 13.5);
      } catch (_) {}
    }
  }

  void _fitAll(List<LatLng> pts) {
    if (pts.isEmpty || AppShellTokens.isTestEnvironment) return;
    if (pts.length == 1) {
      try {
        _mapController.move(pts.first, 13.5);
      } catch (_) {}
      return;
    }
    try {
      final bounds = LatLngBounds.fromPoints(pts);
      _mapController.fitCamera(
        CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(48)),
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final items = _filtered;
    PropertyModel? selected;
    if (_selectedId != null) {
      for (final p in items) {
        if (p.id == _selectedId) {
          selected = p;
          break;
        }
      }
    }

    // Compute collision-aware coordinates per property so pins don't stack invisibly
    final resolvedCoords = <String, LatLng>{};
    final coordBuckets = <String, int>{};
    for (final p in items) {
      final raw = _hasCustomCoords(p)
          ? LatLng(p.latitude!, p.longitude!)
          : _areaBaseCenter(p.areaName);
      final bucketKey =
          '${raw.latitude.toStringAsFixed(4)},${raw.longitude.toStringAsFixed(4)}';
      final idx = coordBuckets[bucketKey] ?? 0;
      coordBuckets[bucketKey] = idx + 1;
      resolvedCoords[p.id] = _coordsFor(p, collisionIndex: idx);
    }

    LatLng initialCenter = const LatLng(23.065, 72.520);
    if (items.isNotEmpty) {
      double sumLat = 0;
      double sumLng = 0;
      for (final p in items) {
        final pt = resolvedCoords[p.id]!;
        sumLat += pt.latitude;
        sumLng += pt.longitude;
      }
      initialCenter = LatLng(sumLat / items.length, sumLng / items.length);
    }

    // Aggregate area counts for bottom "Browse by area" strip & area halos
    final areaCounts = <String, int>{};
    final areaSampleCoords = <String, LatLng>{};
    for (final p in widget.properties) {
      if (p.areaName.trim().isEmpty) continue;
      areaCounts[p.areaName] = (areaCounts[p.areaName] ?? 0) + 1;
      areaSampleCoords.putIfAbsent(
        p.areaName,
        () => _hasCustomCoords(p)
            ? LatLng(p.latitude!, p.longitude!)
            : _areaBaseCenter(p.areaName),
      );
    }
    final sortedAreas = areaCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final totalPages = items.isEmpty ? 1 : (items.length / _pageSize).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final startIdx = safePage * _pageSize;
    final endIdx = math.min(startIdx + _pageSize, items.length);
    final pagedItems =
        items.isEmpty ? const <PropertyModel>[] : items.sublist(startIdx, endIdx);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Top Map Toolbar (.pm-bar)
        LayoutBuilder(
          builder: (context, barConstraints) {
            final searchField = SizedBox(
              height: 40,
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() => _currentPage = 0),
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: PvTokens.ink(context),
                ),
                decoration: InputDecoration(
                  hintText: 'Search area, society or ID — try “3 BHK under 40k”',
                  hintStyle: AppShellTokens.inter(
                    fontSize: 12.5,
                    color: PvTokens.muted(context),
                  ),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 17,
                    color: PvTokens.muted(context),
                  ),
                  filled: true,
                  fillColor: PvTokens.panelBg(context),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                    borderSide: BorderSide(color: PvTokens.line(context)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                    borderSide: BorderSide(color: PvTokens.line(context)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(11),
                    borderSide: BorderSide(
                      color: AppShellTokens.emerald,
                      width: 1.4,
                    ),
                  ),
                ),
              ),
            );

            final bhkPills = Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final bhk in const [
                  (0, 'Any'),
                  (2, '2 BHK'),
                  (3, '3 BHK'),
                  (4, '4+ BHK'),
                ]) ...[
                  PvCategoryPill(
                    label: bhk.$2,
                    selected: _selectedBhk == bhk.$1,
                    onTap: () => setState(() {
                      _selectedBhk = bhk.$1;
                      _currentPage = 0;
                    }),
                  ),
                  if (bhk.$1 != 4) const SizedBox(width: 6),
                ],
              ],
            );

            final sortSelect = PvFilterSelect<String>(
              value: _sortMode,
              width: 158,
              height: 36,
              compact: true,
              accentWhenNonNull: false,
              options: const [
                PvSelectOption(value: 'Newest', label: 'Newest first'),
                PvSelectOption(
                    value: 'Price: low to high', label: 'Price: low to high'),
                PvSelectOption(
                    value: 'Price: high to low', label: 'Price: high to low'),
              ],
              onChanged: (v) => setState(() {
                _sortMode = v;
                _currentPage = 0;
              }),
            );

            if (barConstraints.maxWidth >= 780) {
              return Row(
                children: [
                  Expanded(child: searchField),
                  const SizedBox(width: 12),
                  bhkPills,
                  const SizedBox(width: 10),
                  sortSelect,
                ],
              );
            }

            return Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: math.min(barConstraints.maxWidth, 380),
                  child: searchField,
                ),
                bhkPills,
                sortSelect,
              ],
            );
          },
        ),
        const SizedBox(height: 12),

        // Main Split Map Card (.pm-main)
        Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PvTokens.line(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isStacked = constraints.maxWidth < 900;

              final listPane = Container(
                width: isStacked ? double.infinity : 360,
                height: isStacked ? 420 : 590,
                decoration: BoxDecoration(
                  border: isStacked
                      ? Border(
                          bottom: BorderSide(color: PvTokens.line(context)),
                        )
                      : Border(
                          right: BorderSide(color: PvTokens.line(context)),
                        ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          RichText(
                            text: TextSpan(
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                color: PvTokens.muted(context),
                              ),
                              children: [
                                TextSpan(
                                  text: '${items.length} ',
                                  style: AppShellTokens.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: PvTokens.ink(context),
                                  ),
                                ),
                                const TextSpan(text: 'listings'),
                              ],
                            ),
                          ),
                          Text(
                            _sortMode,
                            style: AppShellTokens.inter(
                              fontSize: 11.5,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: pagedItems.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'No listings match this filter.',
                                  style: AppShellTokens.inter(
                                    fontSize: 13,
                                    color: PvTokens.muted(context),
                                  ),
                                ),
                              ),
                            )
                          : ListView.separated(
                              controller: _listScrollController,
                              padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                              itemCount: pagedItems.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 3),
                              itemBuilder: (context, idx) {
                                final p = pagedItems[idx];
                                final isOn = p.id == _selectedId;
                                final isRent = p.listingTypeName
                                    .toLowerCase()
                                    .contains('rent');
                                final sq = p.superBuiltupArea ??
                                    p.carpetArea ??
                                    p.plotArea;
                                return _MapListRow(
                                  property: p,
                                  title: _titleFor(p),
                                  shortPrice: _shortPrice(p.price),
                                  isRent: isRent,
                                  areaSq: sq != null && sq > 0
                                      ? '${sq.toStringAsFixed(0)} sq.ft'
                                      : p.areaName,
                                  listedAgo:
                                      DateFormat('d MMM').format(p.createdAt),
                                  selected: isOn,
                                  onTap: () => _selectProperty(
                                    p,
                                    pan: true,
                                    target: resolvedCoords[p.id],
                                    items: items,
                                  ),
                                );
                              },
                            ),
                    ),
                    if (items.isNotEmpty)
                      _buildSidebarPagination(
                        context,
                        totalItems: items.length,
                        safePage: safePage,
                        totalPages: totalPages,
                        startIdx: startIdx,
                        endIdx: endIdx,
                      ),
                  ],
                ),
              );

              final mapPane = SizedBox(
                height: isStacked ? 440 : 590,
                child: Stack(
                  children: [
                    Container(
                      color: dark
                          ? const Color(0xFF0F172A)
                          : const Color(0xFFEEF2F1),
                      child: FlutterMap(
                        key: ValueKey('pv_map_$_pinEpoch'),
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: initialCenter,
                          initialZoom: 11.6,
                          minZoom: 4,
                          maxZoom: 18,
                          onTap: (_, _) {
                            if (_selectedId != null) {
                              setState(() => _selectedId = null);
                            }
                          },
                        ),
                        children: [
                          if (!AppShellTokens.isTestEnvironment)
                            TileLayer(
                              urlTemplate:
                                  'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
                              maxNativeZoom: 18,
                              userAgentPackageName: 'com.propkart.crm',
                              tileBuilder: dark ? darkModeTileBuilder : null,
                            ),
                          CircleLayer(
                            circles: [
                              for (final entry in sortedAreas.take(6))
                                CircleMarker(
                                  point: areaSampleCoords[entry.key]!,
                                  radius: (28 + entry.value * 4).clamp(28, 70).toDouble(),
                                  useRadiusInMeter: false,
                                  color: PvTokens.greenBright
                                      .withValues(alpha: 0.08),
                                  borderColor: PvTokens.greenBright
                                      .withValues(alpha: 0.45),
                                  borderStrokeWidth: 1,
                                ),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              for (final p in items)
                                Marker(
                                  point: resolvedCoords[p.id] ?? _coordsFor(p),
                                  width: 82,
                                  height: 38,
                                  alignment: Alignment.topCenter,
                                  child: _PricePinMarker(
                                    label: _shortPrice(p.price),
                                    selected: p.id == _selectedId,
                                    onTap: () => _selectProperty(
                                      p,
                                      pan: false,
                                      target: resolvedCoords[p.id],
                                      items: items,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Top-left Map Controls (.pm-maptools)
                    Positioned(
                      left: 14,
                      top: 14,
                      child: Row(
                        children: [
                          _MapToolButton(
                            icon: Icons.refresh_rounded,
                            label: 'Refresh pins',
                            onTap: () => setState(() => _pinEpoch++),
                          ),
                          const SizedBox(width: 8),
                          _MapToolButton(
                            icon: Icons.fit_screen_rounded,
                            label: 'Fit all',
                            onTap: () =>
                                _fitAll(resolvedCoords.values.toList()),
                          ),
                        ],
                      ),
                    ),
                    // Bottom-left Counter Pill (.pm-count)
                    Positioned(
                      left: 14,
                      bottom: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: PvTokens.panelBg(context)
                              .withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: PvTokens.line(context)),
                        ),
                        child: RichText(
                          text: TextSpan(
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              color: PvTokens.ink2(context),
                            ),
                            children: [
                              TextSpan(
                                text: '${items.length} ',
                                style: AppShellTokens.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              const TextSpan(text: 'on map'),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Right Slide-over Property Detail Card (.pm-det) or Attribution
                    if (selected == null)
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: PvTokens.panelBg(context)
                                .withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: PvTokens.line(context)),
                          ),
                          child: Text(
                            '© Esri · OpenStreetMap contributors',
                            style: AppShellTokens.inter(
                              fontSize: 10,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ),
                      ),
                    if (selected != null)
                      Positioned(
                        right: 14,
                        top: 14,
                        bottom: 14,
                        width: math.min(330.0, constraints.maxWidth - 28),
                        child: _MapDetailDrawer(
                          key: ValueKey('map_det_${selected.id}'),
                          property: selected,
                          title: _titleFor(selected),
                          onClose: () => setState(() => _selectedId = null),
                          onOpenDetails: () => widget.onOpenDetails(selected!),
                          onFindMatchingLeads: () =>
                              GoRouter.maybeOf(context)?.go('/requirements'),
                          onShare: widget.onShare != null
                              ? () => widget.onShare!(selected!)
                              : null,
                          onCall: widget.onCallOwner != null
                              ? () => widget.onCallOwner!(selected!)
                              : null,
                        ),
                      ),
                  ],
                ),
              );

              if (isStacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    listPane,
                    mapPane,
                  ],
                );
              }

              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  listPane,
                  Expanded(child: mapPane),
                ],
              );
            },
          ),
        ),

        if (sortedAreas.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Browse by area',
                style: AppShellTokens.inter(
                  fontSize: 12,
                  color: PvTokens.muted(context),
                ),
              ),
              for (final entry in sortedAreas.take(10))
                _AreaBrowseChip(
                  areaName: entry.key,
                  count: entry.value,
                  onTap: () {
                    final pt = areaSampleCoords[entry.key];
                    if (pt != null && !AppShellTokens.isTestEnvironment) {
                      try {
                        _mapController.move(pt, 14);
                      } catch (_) {}
                    }
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildSidebarPagination(
    BuildContext context, {
    required int totalItems,
    required int safePage,
    required int totalPages,
    required int startIdx,
    required int endIdx,
  }) {
    final dark = PvTokens.isDark(context);
    final activeBg = dark ? AppShellTokens.emerald : const Color(0xFF111827);
    final windowStart = math.max(0, math.min(safePage - 1, totalPages - 3));
    final windowEnd = math.min(totalPages, windowStart + 3);

    Widget pageBtn({
      required Widget child,
      bool active = false,
      bool enabled = true,
      VoidCallback? onTap,
    }) {
      return MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: enabled ? onTap : null,
          child: Container(
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? activeBg : PvTokens.panelBg(context),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: active ? activeBg : PvTokens.line(context),
              ),
            ),
            child: child,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        border: Border(top: BorderSide(color: PvTokens.line(context))),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '${startIdx + 1}-$endIdx of $totalItems',
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: PvTokens.muted(context),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              pageBtn(
                enabled: safePage > 0,
                onTap: () => setState(() => _currentPage = safePage - 1),
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 16,
                  color: safePage > 0
                      ? PvTokens.ink(context)
                      : PvTokens.muted(context).withValues(alpha: 0.4),
                ),
              ),
              const SizedBox(width: 4),
              for (int p = windowStart; p < windowEnd; p++) ...[
                pageBtn(
                  active: p == safePage,
                  onTap: () => setState(() => _currentPage = p),
                  child: Text(
                    '${p + 1}',
                    style: AppShellTokens.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p == safePage ? Colors.white : PvTokens.ink(context),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],
              pageBtn(
                enabled: safePage < totalPages - 1,
                onTap: () => setState(() => _currentPage = safePage + 1),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: safePage < totalPages - 1
                      ? PvTokens.ink(context)
                      : PvTokens.muted(context).withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MapListRow extends StatefulWidget {
  final PropertyModel property;
  final String title;
  final String shortPrice;
  final bool isRent;
  final String areaSq;
  final String listedAgo;
  final bool selected;
  final VoidCallback onTap;

  const _MapListRow({
    required this.property,
    required this.title,
    required this.shortPrice,
    required this.isRent,
    required this.areaSq,
    required this.listedAgo,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_MapListRow> createState() => _MapListRowState();
}

class _MapListRowState extends State<_MapListRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = widget.selected
        ? PvTokens.greenBright.withValues(alpha: dark ? 0.16 : 0.10)
        : (_hovered ? PvTokens.softBg(context) : Colors.transparent);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(11),
            border: widget.selected
                ? Border.all(
                    color: PvTokens.greenBright.withValues(alpha: 0.75),
                    width: 1.4,
                  )
                : Border.all(color: Colors.transparent, width: 1.4),
          ),
          child: Row(
            children: [
              if (widget.selected)
                Container(
                  width: 3.5,
                  height: 36,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: PvTokens.greenBright,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              Container(
                width: 60,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFF334155),
                  borderRadius: BorderRadius.circular(8),
                ),
                clipBehavior: Clip.antiAlias,
                child: widget.property.images.isNotEmpty
                    ? CrmNetworkImage(
                        url: widget.property.images.first,
                        variant: CrmImageVariant.thumbnail,
                        fit: BoxFit.cover,
                        cacheLogicalWidth: 120,
                        cacheLogicalHeight: 96,
                        error: (_) => const Icon(
                          Icons.home_work_outlined,
                          color: Colors.white54,
                          size: 20,
                        ),
                      )
                    : Icon(
                        widget.property.videos.isNotEmpty
                            ? Icons.play_arrow_rounded
                            : Icons.home_work_outlined,
                        color: Colors.white70,
                        size: 20,
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PvTokens.ink(context),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '${widget.property.title.isNotEmpty ? "${widget.property.title} · " : ""}${widget.areaSq}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                    Text(
                      '${widget.property.propertyCode} · ${widget.listedAgo}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 11,
                        color: PvTokens.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    widget.shortPrice,
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: PvTokens.ink(context),
                    ),
                  ),
                  if (widget.isRent)
                    Text(
                      '/mo',
                      style: AppShellTokens.inter(
                        fontSize: 10.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PricePinMarker extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PricePinMarker({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = selected ? PvTokens.greenBright : PvTokens.panelBg(context);
    final fg = selected ? Colors.white : PvTokens.ink(context);

    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 27,
            padding: const EdgeInsets.symmetric(horizontal: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? PvTokens.greenBright
                    : Colors.black.withValues(alpha: 0.14),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.22),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Text(
              label,
              maxLines: 1,
              style: AppShellTokens.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white,
                width: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _MapToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: PvTokens.line(context)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: PvTokens.ink2(context)),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppShellTokens.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PvTokens.ink2(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaBrowseChip extends StatelessWidget {
  final String areaName;
  final int count;
  final VoidCallback onTap;

  const _AreaBrowseChip({
    required this.areaName,
    required this.count,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: PvTokens.line(context)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              areaName,
              style: AppShellTokens.inter(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: PvTokens.ink2(context),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count listings',
              style: AppShellTokens.inter(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: PvTokens.emeraldPillText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapDetailDrawer extends StatefulWidget {
  final PropertyModel property;
  final String title;
  final VoidCallback onClose;
  final VoidCallback onOpenDetails;
  final VoidCallback? onFindMatchingLeads;
  final VoidCallback? onShare;
  final VoidCallback? onCall;

  const _MapDetailDrawer({
    super.key,
    required this.property,
    required this.title,
    required this.onClose,
    required this.onOpenDetails,
    this.onFindMatchingLeads,
    this.onShare,
    this.onCall,
  });

  @override
  State<_MapDetailDrawer> createState() => _MapDetailDrawerState();
}

class _MapDetailDrawerState extends State<_MapDetailDrawer> {
  static final NumberFormat _indianNumber = NumberFormat('#,##,##0', 'en_IN');

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'O';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  String _bedroomOrConfig(PropertyModel p) {
    if (p.configurationName != null && p.configurationName!.trim().isNotEmpty) {
      return p.configurationName!.trim();
    }
    if (p.bedrooms > 0) return '${p.bedrooms} BHK';
    return p.propertyTypeName.isNotEmpty && p.propertyTypeName != 'N/A'
        ? p.propertyTypeName
        : p.categoryName;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    final dark = PvTokens.isDark(context);
    final isRent = p.listingTypeName.toLowerCase().contains('rent');
    final priceText = isRent
        ? CRMCurrencyFormatter.format(p.price)
        : CRMCurrencyFormatter.formatShort(p.price);
    final areaSq = p.superBuiltupArea ?? p.carpetArea ?? p.plotArea;
    final statusStyle = PvTokens.statusColors(
      context,
      p.statusDisplayName,
      isAvailable: p.isStatusAvailable,
    );
    final addedMeta = StringBuffer()
      ..write(p.propertyCode)
      ..write(' · Added ${DateFormat('d MMM').format(p.createdAt)}');
    if (p.showsAddedBy && p.createdByName.trim().isNotEmpty) {
      addedMeta.write(' by ${p.createdByName.trim()}');
    }

    final photoSummary = p.images.isNotEmpty
        ? '${p.images.length}'
        : (p.videos.isNotEmpty ? 'Video only' : '0');

    final catLower = p.categoryName.toLowerCase();
    final isLand = catLower.contains('land') || catLower.contains('plot');
    final isCommercialOrIndustrial =
        catLower.contains('commercial') || catLower.contains('industrial');

    final String spec1Label;
    final String spec1Value;
    final String spec2Label;
    final String spec2Value;
    final String spec3Label;
    final String spec3Value;

    if (isLand) {
      final plotSq = p.plotArea ?? areaSq;
      spec1Label = 'Plot area';
      spec1Value = plotSq != null && plotSq > 0
          ? '${_indianNumber.format(plotSq.round())} sq.ft'
          : '—';
      spec2Label = 'Facing';
      spec2Value = (p.facingTypeName != null && p.facingTypeName!.isNotEmpty)
          ? p.facingTypeName!
          : '—';
      spec3Label = 'Property type';
      spec3Value =
          p.propertyTypeName.isNotEmpty && p.propertyTypeName != 'N/A'
              ? p.propertyTypeName
              : p.categoryName;
    } else if (isCommercialOrIndustrial) {
      spec1Label = 'Built-up';
      spec1Value = areaSq != null && areaSq > 0
          ? '${_indianNumber.format(areaSq.round())} sq.ft'
          : '—';
      spec2Label = 'Furnishing';
      spec2Value =
          (p.furnishingTypeName != null && p.furnishingTypeName!.isNotEmpty)
              ? p.furnishingTypeName!
              : '—';
      spec3Label = 'Property type';
      spec3Value =
          p.propertyTypeName.isNotEmpty && p.propertyTypeName != 'N/A'
              ? p.propertyTypeName
              : p.categoryName;
    } else {
      spec1Label = 'Built-up';
      spec1Value = areaSq != null && areaSq > 0
          ? '${_indianNumber.format(areaSq.round())} sq.ft'
          : '—';
      spec2Label = 'Furnishing';
      spec2Value =
          (p.furnishingTypeName != null && p.furnishingTypeName!.isNotEmpty)
              ? p.furnishingTypeName!
              : '—';
      spec3Label = 'Bedrooms';
      spec3Value = _bedroomOrConfig(p);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: AppShellTokens.isTestEnvironment
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Transform.translate(
        offset: Offset((1 - t) * 28, 0),
        child: Opacity(opacity: t, child: child),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: dark
                ? PvTokens.line(context)
                : const Color(0x0F0F172A),
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.36),
              blurRadius: 48,
              spreadRadius: -14,
              offset: const Offset(0, 20),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Image Header (.pm-det .ph, 180px)
            SizedBox(
              height: 180,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: widget.onOpenDetails,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: p.images.isNotEmpty
                          ? CrmNetworkImage(
                              url: p.images.first,
                              variant: CrmImageVariant.preview,
                              fit: BoxFit.cover,
                              cacheLogicalWidth: 480,
                              cacheLogicalHeight: 280,
                              error: (_) => Container(
                                color: const Color(0xFF334155),
                              ),
                            )
                          : Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Color(0xFF475569),
                                    Color(0xFF0F172A),
                                  ],
                                ),
                              ),
                              child: Center(
                                child: Icon(
                                  p.videos.isNotEmpty
                                      ? Icons.play_circle_filled_rounded
                                      : Icons.home_work_outlined,
                                  color: Colors.white54,
                                  size: 40,
                                ),
                              ),
                            ),
                    ),
                  ),
                  // Top-left white status badge (.pm-det .st)
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: dark ? PvTokens.panelBg(context) : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.12),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: statusStyle.dot,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            p.statusDisplayName,
                            style: AppShellTokens.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: statusStyle.fg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Top-right close button (.pm-det .x)
                  Positioned(
                    right: 10,
                    top: 10,
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: widget.onClose,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: dark
                                ? PvTokens.panelBg(context).withValues(alpha: 0.92)
                                : Colors.white.withValues(alpha: 0.92),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: PvTokens.ink(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Body (.pm-det .bd)
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      addedMeta.toString(),
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    GestureDetector(
                      onTap: widget.onOpenDetails,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: Text(
                          widget.title,
                          style: AppShellTokens.inter(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            color: PvTokens.ink(context),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${p.title.isNotEmpty ? "${p.title}, " : ""}${p.areaName}',
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                    const SizedBox(height: 14),
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: priceText,
                            style: AppShellTokens.inter(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                            ),
                          ),
                          if (isRent)
                            TextSpan(
                              text: ' / month',
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: PvTokens.muted(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    // 2x2 Specs Grid (.pm-specs)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        border: Border.symmetric(
                          horizontal: BorderSide(
                            color: dark
                                ? PvTokens.line(context)
                                : const Color(0xFFF3F4F6),
                          ),
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _SpecItem(spec1Label, spec1Value),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _SpecItem(spec2Label, spec2Value),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _SpecItem(spec3Label, spec3Value),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _SpecItem('Photos', photoSummary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    // Owner Avatar Row (.pm-own)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: dark
                                  ? PvTokens.blueBgDark
                                  : const Color(0xFFDBEAFE),
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _initials(p.ownerName),
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: dark
                                    ? const Color(0xFF93C5FD)
                                    : const Color(0xFF1D4ED8),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.ownerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: PvTokens.ink(context),
                                  ),
                                ),
                                Text(
                                  'Owner · ${p.ownerMobile}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    color: PvTokens.muted(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Find matching leads -> + View details link row
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: widget.onFindMatchingLeads,
                              child: Text(
                                'Find matching leads →',
                                style: AppShellTokens.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: PvTokens.emeraldPillText(context),
                                ),
                              ),
                            ),
                          ),
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: widget.onOpenDetails,
                              child: Text(
                                'View details',
                                style: AppShellTokens.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: PvTokens.ink2(context),
                                ),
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
            // Footer Actions (.pm-acts)
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: dark
                        ? PvTokens.line(context)
                        : const Color(0xFFF3F4F6),
                  ),
                ),
              ),
              child: Row(
                children: [
                  if (widget.onShare != null) ...[
                    Expanded(
                      child: PvHeaderButton(
                        label: 'Share',
                        expand: true,
                        onPressed: widget.onShare,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: PvHeaderButton(
                      label: 'Call owner',
                      primary: true,
                      expand: true,
                      onPressed: widget.onCall ?? widget.onOpenDetails,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecItem extends StatelessWidget {
  final String label;
  final String value;

  const _SpecItem(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppShellTokens.inter(
            fontSize: 11,
            color: PvTokens.muted(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppShellTokens.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: PvTokens.ink(context),
          ),
        ),
      ],
    );
  }
}
