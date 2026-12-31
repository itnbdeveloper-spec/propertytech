import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/design_system/widgets/drawers.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/theme/theme_manager.dart';
import '../../../core/utils/budget_formatter.dart';
import '../../../core/utils/team_user_visibility.dart';
import '../../properties/models/property_model.dart';
import '../../properties/repository/properties_repository.dart';
import '../../properties/widgets/properties_ui/add_property_ui_widgets.dart';
import '../../properties/widgets/properties_ui/properties_share_dialog.dart';
import '../../properties/widgets/properties_ui/properties_tokens.dart';
import '../../requirements/models/requirement_model.dart';
import '../../requirements/repository/requirements_repository.dart';
import '../../users/repository/users_repository.dart';
import '../models/kpi_models.dart';

/// Wide modal matching `index.html#pk=avail` (Available Properties).
class DashboardAvailablePropertiesDialog extends StatefulWidget {
  final KpiFilterParams params;
  final List<PropertyModel>? initialProperties;

  const DashboardAvailablePropertiesDialog({
    super.key,
    required this.params,
    this.initialProperties,
  });

  static Future<void> show(
    BuildContext context, {
    required KpiFilterParams params,
    List<PropertyModel>? initialProperties,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x730F172A),
      builder: (_) => DashboardAvailablePropertiesDialog(
        params: params,
        initialProperties: initialProperties,
      ),
    );
  }

  @override
  State<DashboardAvailablePropertiesDialog> createState() =>
      _DashboardAvailablePropertiesDialogState();
}

class _DashboardAvailablePropertiesDialogState
    extends State<DashboardAvailablePropertiesDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String? _error;
  List<PropertyModel> _allAvailable = [];

  String _biz = 'All'; // All, Rent, Resale
  String _price = 'Any';
  String _loc = 'All';
  String _sort = 'new'; // new, hi, lo
  bool _isGrid = false;

  bool _qfFurnished = false;
  bool _qfUnder25k = false;
  bool _qfNewWeek = false;
  bool _qfWithPhotos = false;

  int _page = 1;
  static const int _perPage = 20;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (widget.initialProperties != null) {
      setState(() {
        _allAvailable = widget.initialProperties!
            .where((p) => p.propertyStatusName.toLowerCase().contains('avail'))
            .toList();
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final props = await PropertiesRepository().getProperties(
        refreshFromServer: true,
      );
      if (!mounted) return;
      setState(() {
        _allAvailable = props.where((p) {
          final st = p.propertyStatusName.toLowerCase();
          return st.contains('avail') || st.isEmpty;
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load available properties: $e';
        _isLoading = false;
      });
    }
  }

  List<PropertyModel> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));

    final list = _allAvailable.where((p) {
      final isRent = p.listingTypeName.toLowerCase().contains('rent');
      if (_biz == 'Rent' && !isRent) return false;
      if (_biz == 'Resale' && isRent) return false;

      if (_loc != 'All' &&
          p.areaName.trim().toLowerCase() != _loc.toLowerCase()) {
        return false;
      }

      if (_price == 'Under ₹25K' && !(isRent && p.price < 25000)) return false;
      if (_price == '₹25K – 50K' &&
          !(isRent && p.price >= 25000 && p.price <= 50000)) {
        return false;
      }
      if (_price == 'Above ₹50L' && !(!isRent && p.price > 5000000)) {
        return false;
      }

      if (_qfFurnished) {
        final f = (p.furnishingTypeName ?? '').toLowerCase();
        if (!f.contains('furnish') || f.contains('unfurnish')) return false;
      }
      if (_qfUnder25k && !(isRent && p.price < 25000)) return false;
      if (_qfNewWeek && p.createdAt.isBefore(weekAgo)) return false;
      if (_qfWithPhotos && p.images.isEmpty) return false;

      if (q.isNotEmpty) {
        final hay =
            '${p.title} ${p.propertyCode} ${p.areaName} ${p.cityName} ${p.configurationName ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    if (_sort == 'hi') {
      list.sort((a, b) => b.price.compareTo(a.price));
    } else if (_sort == 'lo') {
      list.sort((a, b) => a.price.compareTo(b.price));
    } else {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  Future<void> _exportCsv(List<PropertyModel> list) async {
    final buf = StringBuffer();
    buf.writeln('ID,Property,Location,Type,Configuration,Sq.ft,Price,Listed');
    for (final p in list) {
      final isRent = p.listingTypeName.toLowerCase().contains('rent');
      final sqft = p.superBuiltupArea ?? p.carpetArea ?? p.plotArea ?? 0;
      buf.writeln([
        p.propertyCode,
        p.title,
        p.areaName,
        isRent ? 'Rent' : 'Resale',
        p.configurationName ?? p.propertyTypeName,
        sqft.toStringAsFixed(0),
        p.price.toStringAsFixed(0),
        DateFormat('dd MMM yyyy').format(p.createdAt),
      ].map((v) => '"${v.replaceAll('"', '""')}"').join(','));
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ${list.length} available properties (CSV)'),
      ),
    );
  }

  String _formatPrice(PropertyModel p) {
    final isRent = p.listingTypeName.toLowerCase().contains('rent');
    final s = '₹${BudgetFormatter.format(p.price)}';
    return isRent ? '$s/mo' : s;
  }

  String _listedAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff < 30) return '$diff days ago';
    return DateFormat('dd MMM').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = (screen.width - 48).clamp(340.0, 1180.0);
    final dialogMaxHeight = (screen.height - 56).clamp(440.0, 880.0);

    final filtered = _filtered;
    final total = filtered.length;
    final totalPages = (total / _perPage).ceil().clamp(1, 9999);
    final currentPage = _page.clamp(1, totalPages);
    final startIdx = total == 0 ? 0 : (currentPage - 1) * _perPage;
    final endIdx = (startIdx + _perPage).clamp(0, total);
    final pageRows = filtered.sublist(startIdx, endIdx);

    final rentList = _allAvailable
        .where((p) => p.listingTypeName.toLowerCase().contains('rent'))
        .toList();
    final resaleList = _allAvailable
        .where((p) => !p.listingTypeName.toLowerCase().contains('rent'))
        .toList();
    final avgRent = rentList.isEmpty
        ? 0.0
        : rentList.fold<double>(0, (s, p) => s + p.price) / rentList.length;
    final avgResale = resaleList.isEmpty
        ? 0.0
        : resaleList.fold<double>(0, (s, p) => s + p.price) / resaleList.length;
    final weekAgo = DateTime.now().subtract(const Duration(days: 7));
    final newWeekCount =
        _allAvailable.where((p) => !p.createdAt.isBefore(weekAgo)).length;
    final withPhotosCount =
        _allAvailable.where((p) => p.images.isNotEmpty).length;
    final photosPct = _allAvailable.isEmpty
        ? 0
        : ((withPhotosCount / _allAvailable.length) * 100).round();

    final locations = _allAvailable
        .map((p) => p.areaName.trim())
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogMaxHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x730F172A),
                blurRadius: 80,
                offset: Offset(0, 30),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sticky Header (.pp-hd)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: PvTokens.line(context)),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.9],
                    colors: dark
                        ? const [Color(0xFF132A2C), Color(0xFF17203A)]
                        : const [Color(0xFFF0FDF4), Colors.white],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF047857),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.apartment_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text(
                                'Available Properties',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 2),
                                decoration: BoxDecoration(
                                  color: PvTokens.emeraldPillBg(context),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${_allAvailable.length}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: PvTokens.emeraldPillText(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'All inventory ready to pitch · Business: ${widget.params.businessType} · Range: ${widget.params.dateFilter}',
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed:
                          filtered.isEmpty ? null : () => _exportCsv(filtered),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        side: BorderSide(color: PvTokens.line(context)),
                        backgroundColor: PvTokens.panelBg(context),
                        foregroundColor: PvTokens.ink(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.download_rounded, size: 15),
                      label: const Text(
                        'Export',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go('/properties');
                      },
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: PvTokens.green,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'Add Property',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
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
                          Icons.close_rounded,
                          size: 16,
                          color: PvTokens.ink2(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Body
              Flexible(
                child: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: PvTokens.green,
                          ),
                        ),
                      )
                    : _error != null
                        ? Padding(
                            padding: const EdgeInsets.all(40),
                            child: Center(
                              child: Text(
                                _error!,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 4 KPI Tiles
                                _buildKpiTiles(
                                  context,
                                  total: _allAvailable.length,
                                  newWeek: newWeekCount,
                                  rentCount: rentList.length,
                                  avgRent: avgRent,
                                  resaleCount: resaleList.length,
                                  avgResale: avgResale,
                                  withPhotos: withPhotosCount,
                                  photosPct: photosPct,
                                ),
                                const SizedBox(height: 16),

                                // Filter Bar
                                _buildFilterBar(context, locations),
                                const SizedBox(height: 12),

                                // Quick Filters
                                _buildQuickFilters(context),
                                const SizedBox(height: 14),

                                // Table or Grid
                                if (!_isGrid)
                                  _buildTable(context, pageRows)
                                else
                                  _buildGrid(context, pageRows),
                                const SizedBox(height: 14),

                                // Footer
                                _buildFooter(
                                  context,
                                  total: total,
                                  startIdx: startIdx,
                                  endIdx: endIdx,
                                  currentPage: currentPage,
                                  totalPages: totalPages,
                                ),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKpiTiles(
    BuildContext context, {
    required int total,
    required int newWeek,
    required int rentCount,
    required double avgRent,
    required int resaleCount,
    required double avgResale,
    required int withPhotos,
    required int photosPct,
  }) {
    final tiles = [
      (
        icon: Icons.home_outlined,
        label: 'Total Available',
        value: '$total',
        sub: '+$newWeek this week',
      ),
      (
        icon: Icons.sell_outlined,
        label: 'For Rent',
        value: '$rentCount',
        sub: avgRent > 0 ? 'Avg ₹${BudgetFormatter.format(avgRent)} / mo' : '—',
      ),
      (
        icon: Icons.currency_rupee_rounded,
        label: 'For Resale',
        value: '$resaleCount',
        sub: avgResale > 0 ? 'Avg ₹${BudgetFormatter.format(avgResale)}' : '—',
      ),
      (
        icon: Icons.photo_library_outlined,
        label: 'With Photos',
        value: '$withPhotos',
        sub: '$photosPct% of inventory',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 720;
        final cards = tiles.map((t) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: PvTokens.panelBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PvTokens.line(context)),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF047857).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(t.icon, size: 18, color: const Color(0xFF047857)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.label,
                        style: TextStyle(
                          fontSize: 12,
                          color: PvTokens.muted(context),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.end,
                        children: [
                          Text(
                            t.value,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                            ),
                          ),
                          Text(
                            t.sub,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }).toList();

        if (wide) {
          return Row(
            children: [
              for (int i = 0; i < cards.length; i++) ...[
                Expanded(child: cards[i]),
                if (i < cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: cards
              .map((c) => SizedBox(
                    width: ((constraints.maxWidth - 12) / 2).clamp(160, 420),
                    child: c,
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _buildFilterBar(BuildContext context, List<String> locations) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 260,
          height: 36,
          child: TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() => _page = 1),
            style: TextStyle(fontSize: 13, color: PvTokens.ink(context)),
            decoration: InputDecoration(
              hintText: 'Search name, PR-ID, locality…',
              hintStyle:
                  TextStyle(fontSize: 13, color: PvTokens.muted(context)),
              prefixIcon: Icon(Icons.search_rounded,
                  size: 16, color: PvTokens.muted(context)),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              filled: true,
              fillColor: PvTokens.panelBg(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: PvTokens.line(context)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: PvTokens.line(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: PvTokens.green),
              ),
            ),
          ),
        ),
        // All | Rent | Resale
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: PvTokens.softBg(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: ['All', 'Rent', 'Resale'].map((seg) {
              final on = _biz == seg;
              return InkWell(
                onTap: () => setState(() {
                  _biz = seg;
                  _page = 1;
                }),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: on ? PvTokens.panelBg(context) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    seg,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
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
        SizedBox(
          width: 150,
          child: NwDropdownField<String>(
            value: _price,
            showSearch: false,
            options: const [
              NwDropdownOption(value: 'Any', label: 'Price: Any'),
              NwDropdownOption(value: 'Under ₹25K', label: 'Under ₹25K'),
              NwDropdownOption(value: '₹25K – 50K', label: '₹25K – 50K'),
              NwDropdownOption(value: 'Above ₹50L', label: 'Above ₹50L'),
            ],
            onChanged: (v) => setState(() {
              _price = v ?? 'Any';
              _page = 1;
            }),
          ),
        ),
        SizedBox(
          width: 165,
          child: NwDropdownField<String>(
            value: locations.contains(_loc) ? _loc : 'All',
            showSearch: locations.length > 7,
            options: [
              const NwDropdownOption(value: 'All', label: 'Location: All'),
              ...locations.map((a) => NwDropdownOption(value: a, label: a)),
            ],
            onChanged: (v) => setState(() {
              _loc = v ?? 'All';
              _page = 1;
            }),
          ),
        ),
        SizedBox(
          width: 166,
          child: NwDropdownField<String>(
            value: _sort,
            showSearch: false,
            options: const [
              NwDropdownOption(value: 'new', label: 'Newest first'),
              NwDropdownOption(value: 'hi', label: 'Price: high to low'),
              NwDropdownOption(value: 'lo', label: 'Price: low to high'),
            ],
            onChanged: (v) => setState(() => _sort = v ?? 'new'),
          ),
        ),
        // List / Grid toggle
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: PvTokens.softBg(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => setState(() => _isGrid = false),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 32,
                  height: 30,
                  decoration: BoxDecoration(
                    color:
                        !_isGrid ? PvTokens.panelBg(context) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.view_list_rounded,
                    size: 16,
                    color: !_isGrid
                        ? PvTokens.emeraldPillText(context)
                        : PvTokens.muted(context),
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(() => _isGrid = true),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 32,
                  height: 30,
                  decoration: BoxDecoration(
                    color:
                        _isGrid ? PvTokens.panelBg(context) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.grid_view_rounded,
                    size: 16,
                    color: _isGrid
                        ? PvTokens.emeraldPillText(context)
                        : PvTokens.muted(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildQuickFilters(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Quick filters:',
                style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
              ),
              _qfChip(
                context,
                label: 'Furnished',
                active: _qfFurnished,
                onTap: () => setState(() {
                  _qfFurnished = !_qfFurnished;
                  _page = 1;
                }),
              ),
              _qfChip(
                context,
                label: 'Under ₹25K',
                active: _qfUnder25k,
                onTap: () => setState(() {
                  _qfUnder25k = !_qfUnder25k;
                  _page = 1;
                }),
              ),
              _qfChip(
                context,
                label: 'New this week',
                active: _qfNewWeek,
                onTap: () => setState(() {
                  _qfNewWeek = !_qfNewWeek;
                  _page = 1;
                }),
              ),
              _qfChip(
                context,
                label: 'With photos',
                active: _qfWithPhotos,
                onTap: () => setState(() {
                  _qfWithPhotos = !_qfWithPhotos;
                  _page = 1;
                }),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => setState(() {
            _searchCtrl.clear();
            _biz = 'All';
            _price = 'Any';
            _loc = 'All';
            _qfFurnished = false;
            _qfUnder25k = false;
            _qfNewWeek = false;
            _qfWithPhotos = false;
            _page = 1;
          }),
          child: Text(
            'Clear all',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: PvTokens.emeraldPillText(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _qfChip(
    BuildContext context, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: active
              ? PvTokens.emeraldPillBg(context)
              : PvTokens.panelBg(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? PvTokens.emeraldPillBorder(context)
                : PvTokens.line(context),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active
                    ? PvTokens.emeraldPillText(context)
                    : PvTokens.ink2(context),
              ),
            ),
            if (active) ...[
              const SizedBox(width: 4),
              Icon(Icons.close_rounded,
                  size: 13, color: PvTokens.emeraldPillText(context)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTable(BuildContext context, List<PropertyModel> rows) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PvTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth = math.max(920.0, constraints.maxWidth);
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 11),
                    decoration: BoxDecoration(
                      color: PvTokens.softBg(context),
                      border: Border(
                        bottom: BorderSide(color: PvTokens.line(context)),
                      ),
                    ),
                    child: Row(
                      children: [
                        _th('PROPERTY', flex: 28),
                        _th('LOCATION', flex: 15),
                        _th('TYPE', flex: 10),
                        _th('CONFIGURATION', flex: 15),
                        _th('PRICE', flex: 12),
                        _th('LISTED', flex: 11),
                        const SizedBox(
                          width: 124,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: Text(
                              'ACTIONS',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.5,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 44),
                      child: Center(
                        child: Text(
                          'No properties match. Try removing a filter.',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: PvTokens.muted(context),
                          ),
                        ),
                      ),
                    )
                  else
                    ...rows.map((p) => _buildRow(context, p)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _th(String title, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: PvTokens.muted(context),
        ),
      ),
    );
  }

  Widget _buildRow(BuildContext context, PropertyModel p) {
    final isRent = p.listingTypeName.toLowerCase().contains('rent');
    final sqft = p.superBuiltupArea ?? p.carpetArea ?? p.plotArea ?? 0;

    return InkWell(
      onTap: () => showCRMPropertyDrawer(context, p),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: PvTokens.line(context).withValues(alpha: 0.6),
            ),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 28,
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: PvTokens.emeraldPillBg(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      Icons.apartment_rounded,
                      size: 16,
                      color: PvTokens.emeraldPillText(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.title.isNotEmpty ? p.title : p.propertyCode,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.ink(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '${p.propertyCode} · ${p.furnishingTypeName ?? 'Standard'}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: PvTokens.muted(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 15,
              child: Text(
                '⌖ ${p.areaName.isNotEmpty ? p.areaName : p.cityName}',
                style: TextStyle(fontSize: 12.5, color: PvTokens.muted(context)),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              flex: 10,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: PvTokens.softBg(context),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    isRent ? 'Rent' : 'Resale',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.ink2(context),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 15,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.configurationName ?? p.propertyTypeName,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.ink(context),
                    ),
                  ),
                  if (sqft > 0)
                    Text(
                      '${sqft.toStringAsFixed(0)} sq.ft',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 12,
              child: Text(
                _formatPrice(p),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: PvTokens.ink(context),
                ),
              ),
            ),
            Expanded(
              flex: 11,
              child: Text(
                _listedAgo(p.createdAt),
                style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
              ),
            ),
            SizedBox(
              width: 124,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _actionSq(
                    context,
                    icon: Icons.phone_outlined,
                    onTap: () async {
                      final clean = p.ownerMobile.replaceAll(RegExp(r'\D'), '');
                      if (clean.isEmpty) return;
                      final uri = Uri.parse('tel:+91$clean');
                      if (await canLaunchUrl(uri)) await launchUrl(uri);
                    },
                  ),
                  const SizedBox(width: 6),
                  _actionSq(
                    context,
                    icon: Icons.share_outlined,
                    onTap: () => PvSharePropertiesDialog.show(
                      context,
                      properties: [p],
                      headlineBuilder: (prop) => prop.title.isNotEmpty
                          ? prop.title
                          : prop.propertyCode,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _actionSq(
                    context,
                    icon: Icons.visibility_outlined,
                    onTap: () => showCRMPropertyDrawer(context, p),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded,
                      size: 16, color: PvTokens.muted(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionSq(BuildContext context,
      {required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: PvTokens.line(context)),
        ),
        child: Icon(icon, size: 14, color: PvTokens.ink2(context)),
      ),
    );
  }

  Widget _buildGrid(BuildContext context, List<PropertyModel> rows) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 44),
        child: Center(
          child: Text(
            'No properties match. Try removing a filter.',
            style: TextStyle(fontSize: 13.5, color: PvTokens.muted(context)),
          ),
        ),
      );
    }
    return Wrap(
      spacing: 14,
      runSpacing: 14,
      children: rows.map((p) {
        final sqft = p.superBuiltupArea ?? p.carpetArea ?? p.plotArea ?? 0;
        return InkWell(
          onTap: () => showCRMPropertyDrawer(context, p),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 260,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: PvTokens.panelBg(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: PvTokens.line(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.title.isNotEmpty ? p.title : p.propertyCode,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: PvTokens.ink(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${p.propertyCode} · ⌖ ${p.areaName}',
                  style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
                ),
                const SizedBox(height: 6),
                Text(
                  '${p.configurationName ?? p.propertyTypeName}${sqft > 0 ? ' · ${sqft.toStringAsFixed(0)} sq.ft' : ''}',
                  style: TextStyle(fontSize: 12, color: PvTokens.ink2(context)),
                ),
                const SizedBox(height: 8),
                Text(
                  _formatPrice(p),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: PvTokens.emeraldPillText(context),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildFooter(
    BuildContext context, {
    required int total,
    required int startIdx,
    required int endIdx,
    required int currentPage,
    required int totalPages,
  }) {
    final fromNum = total == 0 ? 0 : startIdx + 1;
    return Row(
      children: [
        Expanded(
          child: Text(
            'Showing $fromNum–$endIdx of $total properties',
            style: TextStyle(fontSize: 12.5, color: PvTokens.muted(context)),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: PvTokens.line(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: currentPage > 1
                    ? () => setState(() => _page = currentPage - 1)
                    : null,
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(
                    Icons.chevron_left_rounded,
                    size: 16,
                    color: currentPage > 1
                        ? PvTokens.ink2(context)
                        : PvTokens.muted(context).withValues(alpha: 0.4),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border.symmetric(
                    vertical: BorderSide(color: PvTokens.line(context)),
                  ),
                ),
                child: Text(
                  '$currentPage / $totalPages',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PvTokens.ink(context),
                  ),
                ),
              ),
              InkWell(
                onTap: currentPage < totalPages
                    ? () => setState(() => _page = currentPage + 1)
                    : null,
                child: SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: currentPage < totalPages
                        ? PvTokens.ink2(context)
                        : PvTokens.muted(context).withValues(alpha: 0.4),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Wide modal matching `index.html#pk=total` (Total Leads by Source).
class DashboardTotalLeadsDialog extends StatefulWidget {
  final KpiFilterParams params;
  final List<RequirementModel>? initialRequirements;

  const DashboardTotalLeadsDialog({
    super.key,
    required this.params,
    this.initialRequirements,
  });

  static Future<void> show(
    BuildContext context, {
    required KpiFilterParams params,
    List<RequirementModel>? initialRequirements,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x730F172A),
      builder: (_) => DashboardTotalLeadsDialog(
        params: params,
        initialRequirements: initialRequirements,
      ),
    );
  }

  @override
  State<DashboardTotalLeadsDialog> createState() =>
      _DashboardTotalLeadsDialogState();
}

class _DashboardTotalLeadsDialogState extends State<DashboardTotalLeadsDialog> {
  bool _isLoading = true;
  String? _error;
  List<RequirementModel> _allReqs = [];

  String _seg = 'Both'; // Both, Listing, Requirement
  String _range = 'All time'; // All time, This month, Last 30 days, This year

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.initialRequirements != null) {
      setState(() {
        _allReqs = widget.initialRequirements!;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final reqs = await RequirementsRepository().getRequirements(
        refreshFromServer: true,
      );
      if (!mounted) return;
      setState(() {
        _allReqs = reqs;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load leads: $e';
        _isLoading = false;
      });
    }
  }

  List<RequirementModel> get _filtered {
    final now = DateTime.now();
    return _allReqs.where((r) {
      if (_range == 'This month') {
        if (r.createdAt.year != now.year || r.createdAt.month != now.month) {
          return false;
        }
      } else if (_range == 'Last 30 days') {
        if (r.createdAt.isBefore(now.subtract(const Duration(days: 30)))) {
          return false;
        }
      } else if (_range == 'This year') {
        if (r.createdAt.year != now.year) return false;
      }

      if (_seg == 'Listing') {
        final lt = (r.listingTypeName ?? '').toLowerCase();
        return lt.contains('list') || lt.contains('owner');
      }
      if (_seg == 'Requirement') {
        final lt = (r.listingTypeName ?? '').toLowerCase();
        return !lt.contains('list') && !lt.contains('owner');
      }
      return true;
    }).toList();
  }

  String _sourceKey(RequirementModel r) {
    final s = (r.leadSource ?? '').trim().toLowerCase();
    if (s.contains('meta') || s.contains('fb') || s.contains('insta')) {
      return 'Meta Ads';
    }
    if (s.contains('housing')) return 'Housing.com';
    if (s.contains('webhook') || s.contains('99') || s.contains('magic')) {
      return 'Webhook / Portals';
    }
    if (s.contains('manual') || s.isEmpty) return 'Manual';
    return r.leadSource!.trim();
  }

  String _stageBucket(String status) {
    final s = status.trim().toLowerCase();
    if (s.contains('won') || s == 'closed') return 'Won';
    if (s.contains('reject') || s.contains('lost') || s.contains('not interest')) {
      return 'Lost';
    }
    if (s.contains('visit')) return 'Site visit';
    if (s.contains('interest') || s.contains('follow') || s.contains('contact')) {
      return 'In sales';
    }
    return 'New';
  }

  Future<void> _exportCsv(
    List<_SourceRowStats> rows,
  ) async {
    final buf = StringBuffer();
    buf.writeln('Source,Leads,In Sales,Site Visits,Won,Lost,Conversion %');
    for (final r in rows) {
      buf.writeln(
        '"${r.source}",${r.total},${r.inSales},${r.siteVisits},${r.won},${r.lost},${r.conversion.toStringAsFixed(1)}%',
      );
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Copied Leads by Source report (CSV)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = (screen.width - 48).clamp(340.0, 1180.0);
    final dialogMaxHeight = (screen.height - 56).clamp(440.0, 880.0);

    final filtered = _filtered;
    final total = filtered.length;
    int contacted = 0, siteVisits = 0, won = 0;

    final Map<String, List<RequirementModel>> bySource = {};
    for (final r in filtered) {
      final k = _sourceKey(r);
      bySource.putIfAbsent(k, () => []).add(r);
      final st = _stageBucket(r.status);
      if (st != 'New') contacted++;
      if (st == 'Site visit') siteVisits++;
      if (st == 'Won') won++;
    }

    final sourcePalette = {
      'Meta Ads': const Color(0xFF2563EB),
      'Housing.com': const Color(0xFF7C3AED),
      'Webhook / Portals': const Color(0xFF0891B2),
      'Manual': const Color(0xFFD97706),
    };

    final sourceRows = bySource.entries.map((e) {
      int stNew = 0, stSales = 0, stVisit = 0, stWon = 0, stLost = 0;
      for (final r in e.value) {
        switch (_stageBucket(r.status)) {
          case 'In sales':
            stSales++;
            break;
          case 'Site visit':
            stVisit++;
            break;
          case 'Won':
            stWon++;
            break;
          case 'Lost':
            stLost++;
            break;
          default:
            stNew++;
        }
      }
      final n = e.value.length;
      return _SourceRowStats(
        source: e.key,
        color: sourcePalette[e.key] ?? const Color(0xFF10B981),
        total: n,
        newCount: stNew,
        inSales: stSales,
        siteVisits: stVisit,
        won: stWon,
        lost: stLost,
        share: total == 0 ? 0 : (n / total) * 100,
        conversion: n == 0 ? 0 : (stWon / n) * 100,
      );
    }).toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    final latestLeads = [...filtered]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogMaxHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x730F172A),
                blurRadius: 80,
                offset: Offset(0, 30),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Sticky Header
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: PvTokens.line(context)),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.9],
                    colors: dark
                        ? const [Color(0xFF132A2C), Color(0xFF17203A)]
                        : const [Color(0xFFF0FDF4), Colors.white],
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: const Color(0xFF047857),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.layers_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            children: [
                              Text(
                                'Total Leads by Source',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.3,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 2),
                                decoration: BoxDecoration(
                                  color: PvTokens.emeraldPillBg(context),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$total',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: PvTokens.emeraldPillText(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Every lead grouped by where it came from',
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: sourceRows.isEmpty
                          ? null
                          : () => _exportCsv(sourceRows),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        side: BorderSide(color: PvTokens.line(context)),
                        backgroundColor: PvTokens.panelBg(context),
                        foregroundColor: PvTokens.ink(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.download_rounded, size: 15),
                      label: const Text(
                        'Export',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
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
                          Icons.close_rounded,
                          size: 16,
                          color: PvTokens.ink2(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Body
              Flexible(
                child: _isLoading
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 80),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: PvTokens.green,
                          ),
                        ),
                      )
                    : _error != null
                        ? Padding(
                            padding: const EdgeInsets.all(40),
                            child: Center(
                              child: Text(
                                _error!,
                                style: const TextStyle(color: Colors.red),
                              ),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Top bar: seg + range dropdown
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: PvTokens.softBg(context),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children:
                                            ['Both', 'Listing', 'Requirement']
                                                .map((seg) {
                                          final on = _seg == seg;
                                          return InkWell(
                                            onTap: () =>
                                                setState(() => _seg = seg),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Container(
                                              height: 30,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12),
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: on
                                                    ? PvTokens.panelBg(context)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                seg,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: on
                                                      ? PvTokens.emeraldPillText(
                                                          context)
                                                      : PvTokens.muted(context),
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 155,
                                      child: NwDropdownField<String>(
                                        value: _range,
                                        showSearch: false,
                                        options: const [
                                          NwDropdownOption(
                                              value: 'All time',
                                              label: 'All time'),
                                          NwDropdownOption(
                                              value: 'This month',
                                              label: 'This month'),
                                          NwDropdownOption(
                                              value: 'Last 30 days',
                                              label: 'Last 30 days'),
                                          NwDropdownOption(
                                              value: 'This year',
                                              label: 'This year'),
                                        ],
                                        onChanged: (v) => setState(
                                            () => _range = v ?? 'All time'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // 5 KPI summary strip (.tl-k)
                                _buildSummaryStrip(
                                  context,
                                  total: total,
                                  contacted: contacted,
                                  siteVisits: siteVisits,
                                  won: won,
                                  sourceCount: sourceRows.length,
                                ),
                                const SizedBox(height: 16),

                                // Share by source bar
                                if (sourceRows.isNotEmpty) ...[
                                  _buildShareBySource(context, sourceRows, total),
                                  const SizedBox(height: 16),
                                ],

                                // Lead sources table
                                _buildSourcesTable(context, sourceRows, total),
                                const SizedBox(height: 16),

                                // Latest leads
                                _buildLatestLeads(
                                  context,
                                  latestLeads.take(8).toList(),
                                ),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryStrip(
    BuildContext context, {
    required int total,
    required int contacted,
    required int siteVisits,
    required int won,
    required int sourceCount,
  }) {
    final conv = total == 0 ? 0.0 : (won / total) * 100;
    final items = [
      (
        label: 'Total leads',
        value: '$total',
        sub: '$sourceCount active sources',
        highlight: true,
      ),
      (
        label: 'Contacted',
        value: '$contacted',
        sub: total == 0
            ? '0% of all leads'
            : '${((contacted / total) * 100).round()}% of all leads',
        highlight: false,
      ),
      (
        label: 'Site visits',
        value: '$siteVisits',
        sub: total == 0
            ? '0% of all leads'
            : '${((siteVisits / total) * 100).toStringAsFixed(1)}% of all leads',
        highlight: false,
      ),
      (
        label: 'Deals won',
        value: '$won',
        sub: 'across $sourceCount sources',
        highlight: false,
      ),
      (
        label: 'Conversion',
        value: '${conv.toStringAsFixed(1)}%',
        sub: 'lead → won',
        highlight: false,
      ),
    ];

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: items.map((it) {
        return Container(
          width: 210,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: it.highlight
                ? PvTokens.emeraldPillBg(context)
                : PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: it.highlight
                  ? PvTokens.emeraldPillBorder(context)
                  : PvTokens.line(context),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                it.label,
                style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
              ),
              const SizedBox(height: 2),
              Text(
                it.value,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: it.highlight
                      ? PvTokens.emeraldPillText(context)
                      : PvTokens.ink(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                it.sub,
                style: TextStyle(
                  fontSize: 11.5,
                  color: PvTokens.muted(context),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildShareBySource(
    BuildContext context,
    List<_SourceRowStats> rows,
    int total,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Share by source',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: PvTokens.ink(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'How the $total leads split across sources',
            style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: SizedBox(
              height: 12,
              child: Row(
                children: rows
                    .map(
                      (r) => Expanded(
                        flex: r.total.clamp(1, 99999),
                        child: Container(color: r.color),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: rows
                .map(
                  (r) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: r.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${r.source} ',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.ink(context),
                        ),
                      ),
                      Text(
                        '${r.total}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.ink(context),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${r.share.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSourcesTable(
    BuildContext context,
    List<_SourceRowStats> rows,
    int total,
  ) {
    final sumInSales = rows.fold<int>(0, (s, r) => s + r.inSales);
    final sumSiteVisits = rows.fold<int>(0, (s, r) => s + r.siteVisits);
    final sumWon = rows.fold<int>(0, (s, r) => s + r.won);
    final sumLost = rows.fold<int>(0, (s, r) => s + r.lost);
    final sumShare = rows.fold<double>(0, (s, r) => s + r.share);
    final totalConv = total == 0 ? 0.0 : (sumWon / total) * 100;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lead sources',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                    Text(
                      'Click a source to open its leads',
                      style: TextStyle(
                        fontSize: 12,
                        color: PvTokens.muted(context),
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: const [
                    _LegendDot(label: 'New', color: Color(0xFFE5E7EB)),
                    _LegendDot(label: 'In sales', color: Color(0xFFA7F3D0)),
                    _LegendDot(label: 'Site visit', color: Color(0xFF34D399)),
                    _LegendDot(label: 'Won', color: Color(0xFF059669)),
                    _LegendDot(label: 'Lost', color: Color(0xFFFCA5A5)),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: PvTokens.softBg(context),
            child: Row(
              children: [
                _th(context, 'SOURCE', flex: 20),
                _th(context, 'LEADS', flex: 8),
                _th(context, 'SHARE', flex: 8),
                _th(context, 'PIPELINE', flex: 16),
                _th(context, 'IN SALES', flex: 8),
                _th(context, 'SITE VISIT', flex: 8),
                _th(context, 'WON', flex: 7),
                _th(context, 'LOST', flex: 7),
                _th(context, 'CONVERSION', flex: 12),
                const SizedBox(width: 82),
              ],
            ),
          ),
          ...rows.map(
            (r) => InkWell(
              onTap: () => DashboardSourceLeadsDialog.show(
                context,
                sourceName: r.source,
                sourceColor: r.color,
                allLeads: _allReqs,
                params: widget.params,
              ),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: PvTokens.line(context).withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 20,
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: r.color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              _sourceIcon(r.source),
                              size: 14,
                              color: r.color,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              r.source,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 8,
                      child: Text(
                        '${r.total}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.ink(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 8,
                      child: Text(
                        '${r.share.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 16,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: _PipelineStackedBar(row: r),
                      ),
                    ),
                    Expanded(
                      flex: 8,
                      child: Text(
                        '${r.inSales}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.ink2(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 8,
                      child: Text(
                        '${r.siteVisits}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.ink2(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 7,
                      child: Text(
                        '${r.won}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.emeraldPillText(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 7,
                      child: Text(
                        '${r.lost}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.ink2(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 12,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 46,
                            height: 6,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: (r.conversion / 25).clamp(0.0, 1.0),
                                backgroundColor: PvTokens.softBg(context),
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  Color(0xFF059669),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${r.conversion.toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 82,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'View ${r.total} ›',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: PvTokens.muted(context),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (rows.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: PvTokens.softBg(context).withValues(alpha: 0.65),
              child: Row(
                children: [
                  Expanded(
                    flex: 20,
                    child: Text(
                      'All sources',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 8,
                    child: Text(
                      '$total',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 8,
                    child: Text(
                      '${sumShare.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PvTokens.ink2(context),
                      ),
                    ),
                  ),
                  const Expanded(flex: 16, child: SizedBox.shrink()),
                  Expanded(
                    flex: 8,
                    child: Text(
                      '$sumInSales',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 8,
                    child: Text(
                      '$sumSiteVisits',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 7,
                    child: Text(
                      '$sumWon',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.emeraldPillText(context),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 7,
                    child: Text(
                      '$sumLost',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 12,
                    child: Text(
                      '${totalConv.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 82),
                ],
              ),
            ),
        ],
      ),
    );
  }

  IconData _sourceIcon(String source) {
    final s = source.toLowerCase();
    if (s.contains('meta')) return Icons.campaign_outlined;
    if (s.contains('housing')) return Icons.home_work_outlined;
    if (s.contains('webhook') || s.contains('portal')) return Icons.bolt_rounded;
    return Icons.edit_note_rounded;
  }

  Widget _th(BuildContext context, String title, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Text(
        title,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: PvTokens.muted(context),
        ),
      ),
    );
  }

  Widget _buildLatestLeads(BuildContext context, List<RequirementModel> list) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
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
                        'Latest leads',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.ink(context),
                        ),
                      ),
                      Text(
                        'Newest ${list.length} across all sources',
                        style: TextStyle(
                          fontSize: 12,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.go('/requirements');
                  },
                  child: Text(
                    'Open all leads →',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.emeraldPillText(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...list.map(
            (r) => InkWell(
              onTap: () {
                Navigator.of(context).pop();
                context.go('/requirements?leadId=${Uri.encodeComponent(r.id)}');
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: PvTokens.line(context).withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: PvTokens.emeraldPillBg(context),
                      child: Text(
                        r.clientName.isNotEmpty
                            ? r.clientName[0].toUpperCase()
                            : 'L',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.emeraldPillText(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 25,
                      child: Text(
                        r.clientName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.ink(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      flex: 20,
                      child: Text(
                        _sourceKey(r),
                        style: TextStyle(
                          fontSize: 12,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 25,
                      child: Text(
                        '${r.configurationName ?? r.propertyTypeName} · ${r.areaNames.isNotEmpty ? r.areaNames.first : 'Any area'}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PvTokens.ink2(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      flex: 15,
                      child: Text(
                        r.maxBudget > 0
                            ? '₹${BudgetFormatter.format(r.maxBudget)}'
                            : '—',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PvTokens.ink(context),
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 16, color: PvTokens.muted(context)),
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

class _SourceRowStats {
  final String source;
  final Color color;
  final int total;
  final int newCount;
  final int inSales;
  final int siteVisits;
  final int won;
  final int lost;
  final double share;
  final double conversion;

  const _SourceRowStats({
    required this.source,
    required this.color,
    required this.total,
    required this.newCount,
    required this.inSales,
    required this.siteVisits,
    required this.won,
    required this.lost,
    required this.share,
    required this.conversion,
  });
}


class _LegendDot extends StatelessWidget {
  final String label;
  final Color color;
  const _LegendDot({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            color: PvTokens.muted(context),
          ),
        ),
      ],
    );
  }
}

class _PipelineStackedBar extends StatelessWidget {
  final _SourceRowStats row;
  const _PipelineStackedBar({required this.row});

  @override
  Widget build(BuildContext context) {
    final total = row.total;
    if (total <= 0) {
      return Container(
        height: 8,
        decoration: BoxDecoration(
          color: PvTokens.softBg(context),
          borderRadius: BorderRadius.circular(999),
        ),
      );
    }
    final segments = <(int, Color)>[
      (row.newCount, const Color(0xFFE5E7EB)),
      (row.inSales, const Color(0xFFA7F3D0)),
      (row.siteVisits, const Color(0xFF34D399)),
      (row.won, const Color(0xFF059669)),
      (row.lost, const Color(0xFFFCA5A5)),
    ].where((s) => s.$1 > 0).toList();

    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 8,
        child: Row(
          children: [
            for (int i = 0; i < segments.length; i++) ...[
              Expanded(
                flex: segments[i].$1,
                child: Container(color: segments[i].$2),
              ),
              if (i < segments.length - 1) const SizedBox(width: 1.5),
            ],
          ],
        ),
      ),
    );
  }
}

/// Source-filtered Leads modal matching `index.html#pk=source/<name>`.
class DashboardSourceLeadsDialog extends StatefulWidget {
  final String sourceName;
  final Color sourceColor;
  final List<RequirementModel> allLeads;
  final KpiFilterParams params;

  const DashboardSourceLeadsDialog({
    super.key,
    required this.sourceName,
    required this.sourceColor,
    required this.allLeads,
    required this.params,
  });

  static Future<void> show(
    BuildContext context, {
    required String sourceName,
    required Color sourceColor,
    required List<RequirementModel> allLeads,
    required KpiFilterParams params,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => DashboardSourceLeadsDialog(
        sourceName: sourceName,
        sourceColor: sourceColor,
        allLeads: allLeads,
        params: params,
      ),
    );
  }

  @override
  State<DashboardSourceLeadsDialog> createState() =>
      _DashboardSourceLeadsDialogState();
}

class _DashboardSourceLeadsDialogState
    extends State<DashboardSourceLeadsDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _seg = 'Both';
  String _stage = 'All';
  String _assignee = 'Anyone';
  bool _onlyCnr = false;
  bool _onlyUnassigned = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _sourceKey(RequirementModel r) {
    final s = (r.leadSource ?? '').trim().toLowerCase();
    if (s.contains('meta') || s.contains('fb') || s.contains('insta')) {
      return 'Meta Ads';
    }
    if (s.contains('housing')) return 'Housing.com';
    if (s.contains('webhook') || s.contains('99') || s.contains('magic')) {
      return 'Webhook / Portals';
    }
    if (s.contains('manual') || s.isEmpty) return 'Manual';
    return r.leadSource!.trim();
  }

  String _stageBucket(String status) {
    final s = status.trim().toLowerCase();
    if (s.contains('won') || s == 'closed') return 'Won';
    if (s.contains('reject') || s.contains('lost') || s.contains('not interest')) {
      return 'Lost';
    }
    if (s.contains('visit')) return 'Site visit';
    if (s.contains('interest') || s.contains('follow') || s.contains('contact')) {
      return 'Interested';
    }
    return 'New';
  }

  List<RequirementModel> get _sourceLeads =>
      widget.allLeads.where((r) => _sourceKey(r) == widget.sourceName).toList();

  List<RequirementModel> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _sourceLeads.where((r) {
      if (_seg == 'Listing') {
        final lt = (r.listingTypeName ?? '').toLowerCase();
        if (!lt.contains('list') && !lt.contains('owner')) return false;
      } else if (_seg == 'Requirement') {
        final lt = (r.listingTypeName ?? '').toLowerCase();
        if (lt.contains('list') || lt.contains('owner')) return false;
      }
      if (_stage != 'All' && _stageBucket(r.status) != _stage) return false;
      if (_assignee != 'Anyone' && (r.assigneeName ?? '') != _assignee) {
        return false;
      }
      if (_onlyCnr && !r.status.toUpperCase().contains('CNR')) return false;
      if (_onlyUnassigned && (r.assigneeName ?? '').trim().isNotEmpty) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${r.clientName} ${r.clientMobile} ${r.areaNames.join(' ')} ${r.metaCampaignName ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  Future<void> _exportCsv(List<RequirementModel> rows) async {
    final buf = StringBuffer();
    buf.writeln('Lead,Mobile,Requirement,Budget,Assigned To,Stage,Created');
    for (final r in rows) {
      buf.writeln(
        '"${r.clientName}","${r.clientMobile}","${r.configurationName ?? r.propertyTypeName}","${r.maxBudget}","${r.assigneeName ?? 'Unassigned'}","${_stageBucket(r.status)}","${DateFormat('dd MMM yyyy').format(r.createdAt)}"',
      );
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ${rows.length} ${widget.sourceName} leads (CSV)'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = (screen.width - 48).clamp(340.0, 1180.0);
    final dialogMaxHeight = (screen.height - 56).clamp(420.0, 860.0);

    final base = _sourceLeads;
    final total = base.length;
    int cNew = 0, cInt = 0, cVisit = 0, cWon = 0, cLost = 0;
    int cnrCount = 0, unassignedCount = 0;
    final assignees = <String>{};

    for (final r in base) {
      switch (_stageBucket(r.status)) {
        case 'Interested':
          cInt++;
          break;
        case 'Site visit':
          cVisit++;
          break;
        case 'Won':
          cWon++;
          break;
        case 'Lost':
          cLost++;
          break;
        default:
          cNew++;
      }
      if (r.status.toUpperCase().contains('CNR')) cnrCount++;
      final an = (r.assigneeName ?? '').trim();
      if (an.isEmpty) {
        unassignedCount++;
      } else {
        assignees.add(an);
      }
    }

    final rows = _filtered;
    final assigneeList = assignees.toList()..sort();

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogMaxHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3D000000),
                blurRadius: 48,
                offset: Offset(0, 18),
              ),
            ],
            border: dark ? Border.all(color: PvTokens.line(context)) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: PvTokens.line(context))),
                ),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          border: Border.all(color: PvTokens.line(context)),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          size: 16,
                          color: PvTokens.ink(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: widget.sourceColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.campaign_outlined,
                        size: 18,
                        color: widget.sourceColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                '${widget.sourceName} Leads',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: PvTokens.softBg(context),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$total',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: PvTokens.ink2(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Source: ${widget.sourceName} · Type: $_seg · Range: ${widget.params.dateFilter}',
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _exportCsv(rows),
                      icon: const Icon(Icons.download_rounded, size: 15),
                      label: const Text('Export'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PvTokens.ink(context),
                        side: BorderSide(color: PvTokens.line(context)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.go('/lead-allocation');
                      },
                      icon: const Icon(Icons.group_add_outlined, size: 15),
                      label: const Text('Assign leads'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF047857),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 5 Stage KPI tiles
                      _buildStageKpiRow(
                        context,
                        total: total,
                        cNew: cNew,
                        cInt: cInt,
                        cVisit: cVisit,
                        cWon: cWon,
                        cLost: cLost,
                      ),
                      const SizedBox(height: 14),
                      // Filters
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SizedBox(
                            width: 260,
                            height: 36,
                            child: TextField(
                              controller: _searchCtrl,
                              onChanged: (_) => setState(() {}),
                              style: TextStyle(
                                fontSize: 13,
                                color: PvTokens.ink(context),
                              ),
                              decoration: InputDecoration(
                                hintText: 'Search name, phone or area…',
                                hintStyle: TextStyle(
                                  fontSize: 13,
                                  color: PvTokens.muted(context),
                                ),
                                prefixIcon: Icon(
                                  Icons.search_rounded,
                                  size: 16,
                                  color: PvTokens.muted(context),
                                ),
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                filled: true,
                                fillColor: PvTokens.panelBg(context),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9),
                                  borderSide: BorderSide(
                                    color: PvTokens.line(context),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(9),
                                  borderSide: BorderSide(
                                    color: PvTokens.line(context),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: PvTokens.softBg(context),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: PvTokens.line(context)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: ['Both', 'Listing', 'Requirement'].map((s) {
                                final active = _seg == s;
                                return InkWell(
                                  onTap: () => setState(() => _seg = s),
                                  borderRadius: BorderRadius.circular(7),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? PvTokens.panelBg(context)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    child: Text(
                                      s,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: active
                                            ? PvTokens.ink(context)
                                            : PvTokens.muted(context),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          SizedBox(
                            width: 145,
                            child: NwDropdownField<String>(
                              value: _stage,
                              showSearch: false,
                              options: const [
                                NwDropdownOption(value: 'All', label: 'Stage: All'),
                                NwDropdownOption(value: 'New', label: 'New'),
                                NwDropdownOption(
                                  value: 'Interested',
                                  label: 'Interested',
                                ),
                                NwDropdownOption(
                                  value: 'Site visit',
                                  label: 'Site visit',
                                ),
                                NwDropdownOption(value: 'Won', label: 'Won'),
                                NwDropdownOption(value: 'Lost', label: 'Lost'),
                              ],
                              onChanged: (v) =>
                                  setState(() => _stage = v ?? 'All'),
                            ),
                          ),
                          SizedBox(
                            width: 170,
                            child: NwDropdownField<String>(
                              value: assigneeList.contains(_assignee)
                                  ? _assignee
                                  : 'Anyone',
                              showSearch: assigneeList.length > 6,
                              options: [
                                const NwDropdownOption(
                                  value: 'Anyone',
                                  label: 'Assigned: Anyone',
                                ),
                                ...assigneeList.map(
                                  (a) => NwDropdownOption(value: a, label: a),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _assignee = v ?? 'Anyone'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      // Quick filters
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Quick filters:',
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                          ),
                          FilterChip(
                            label: Text('No response (CNR) · $cnrCount'),
                            selected: _onlyCnr,
                            onSelected: (v) => setState(() => _onlyCnr = v),
                            visualDensity: VisualDensity.compact,
                            selectedColor: PvTokens.emeraldPillBg(context),
                            side: BorderSide(color: PvTokens.line(context)),
                          ),
                          FilterChip(
                            label: Text('Unassigned · $unassignedCount'),
                            selected: _onlyUnassigned,
                            onSelected: (v) =>
                                setState(() => _onlyUnassigned = v),
                            visualDensity: VisualDensity.compact,
                            selectedColor: PvTokens.emeraldPillBg(context),
                            side: BorderSide(color: PvTokens.line(context)),
                          ),
                          if (_onlyCnr ||
                              _onlyUnassigned ||
                              _stage != 'All' ||
                              _assignee != 'Anyone' ||
                              _seg != 'Both' ||
                              _searchCtrl.text.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() {
                                _onlyCnr = false;
                                _onlyUnassigned = false;
                                _stage = 'All';
                                _assignee = 'Anyone';
                                _seg = 'Both';
                                _searchCtrl.clear();
                              }),
                              child: const Text('Clear all'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Leads table
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PvTokens.line(context)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              color: PvTokens.softBg(context),
                              child: Row(
                                children: [
                                  _srcTh(context, 'LEAD', flex: 26),
                                  _srcTh(context, 'REQUIREMENT · CAMPAIGN',
                                      flex: 24),
                                  _srcTh(context, 'BUDGET', flex: 14),
                                  _srcTh(context, 'ASSIGNED TO', flex: 16),
                                  _srcTh(context, 'STAGE', flex: 11),
                                  _srcTh(context, 'CREATED', flex: 9),
                                  const SizedBox(width: 52),
                                ],
                              ),
                            ),
                            if (rows.isEmpty)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 40),
                                child: Text(
                                  'No leads match these filters in ${widget.sourceName}.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: PvTokens.muted(context),
                                  ),
                                ),
                              )
                            else
                              ...rows.take(80).map((r) => _buildLeadRow(context, r)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStageKpiRow(
    BuildContext context, {
    required int total,
    required int cNew,
    required int cInt,
    required int cVisit,
    required int cWon,
    required int cLost,
  }) {
    final tiles = [
      ('New', cNew, Icons.add_rounded, const Color(0xFF6B7280)),
      ('Interested', cInt, Icons.check_rounded, const Color(0xFF059669)),
      ('Site visit', cVisit, Icons.place_outlined, const Color(0xFF059669)),
      ('Won', cWon, Icons.star_outline_rounded, const Color(0xFF059669)),
      ('Lost', cLost, Icons.highlight_off_rounded, const Color(0xFFDC2626)),
    ];
    return Row(
      children: [
        for (int i = 0; i < tiles.length; i++) ...[
          Expanded(
            child: InkWell(
              onTap: () => setState(() {
                _stage = _stage == tiles[i].$1 ? 'All' : tiles[i].$1;
              }),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _stage == tiles[i].$1
                      ? PvTokens.emeraldPillBg(context).withValues(alpha: 0.45)
                      : PvTokens.panelBg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _stage == tiles[i].$1
                        ? const Color(0xFF047857)
                        : PvTokens.line(context),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: tiles[i].$4.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Icon(tiles[i].$3, size: 17, color: tiles[i].$4),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tiles[i].$1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: PvTokens.muted(context),
                            ),
                          ),
                          Text(
                            '${tiles[i].$2}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                              height: 1.15,
                            ),
                          ),
                          Text(
                            total == 0
                                ? '0%'
                                : '${((tiles[i].$2 / total) * 100).round()}%',
                            style: TextStyle(
                              fontSize: 11,
                              color: PvTokens.muted(context),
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
          if (i < tiles.length - 1) const SizedBox(width: 10),
        ],
      ],
    );
  }

  Widget _srcTh(BuildContext context, String label, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: PvTokens.muted(context),
        ),
      ),
    );
  }

  Widget _buildLeadRow(BuildContext context, RequirementModel r) {
    final stage = _stageBucket(r.status);
    final lt = (r.listingTypeName ?? '').toLowerCase();
    final typeLabel =
        (lt.contains('list') || lt.contains('owner')) ? 'Listing' : 'Requirement';
    final initials = r.clientName.trim().isNotEmpty
        ? r.clientName
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((e) => e[0].toUpperCase())
            .join()
        : '?';
    final assignee = (r.assigneeName ?? '').trim();

    Color stageBg = PvTokens.softBg(context);
    Color stageFg = PvTokens.ink2(context);
    if (stage == 'Interested' || stage == 'Site visit' || stage == 'Won') {
      stageBg = PvTokens.emeraldPillBg(context);
      stageFg = PvTokens.emeraldPillText(context);
    } else if (stage == 'Lost') {
      stageBg = const Color(0xFFFEE2E2);
      stageFg = const Color(0xFFB91C1C);
    }

    return InkWell(
      onTap: () {
        Navigator.of(context).pop();
        context.go('/requirements?leadId=${r.id}');
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: PvTokens.line(context).withValues(alpha: 0.6)),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 26,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: PvTokens.softBg(context),
                    child: Text(
                      initials,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.ink2(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.clientName,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.ink(context),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Row(
                          children: [
                            Text(
                              r.clientMobile,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: PvTokens.muted(context),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: PvTokens.softBg(context),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                typeLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: PvTokens.ink2(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${r.configurationName ?? r.propertyTypeName} · ${r.areaNames.isNotEmpty ? r.areaNames.first : 'Any area'}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.ink(context),
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if ((r.metaCampaignName ?? '').isNotEmpty)
                    Text(
                      r.metaCampaignName!,
                      style: TextStyle(
                        fontSize: 11,
                        color: PvTokens.muted(context),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            Expanded(
              flex: 14,
              child: Text(
                r.maxBudget > 0
                    ? '₹${BudgetFormatter.format(r.minBudget > 0 ? r.minBudget : r.maxBudget)}${r.maxBudget > r.minBudget && r.minBudget > 0 ? ' – ${BudgetFormatter.format(r.maxBudget)}' : ''}'
                    : '—',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PvTokens.ink(context),
                ),
              ),
            ),
            Expanded(
              flex: 16,
              child: assignee.isNotEmpty
                  ? Text(
                      assignee,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: PvTokens.ink2(context),
                      ),
                      overflow: TextOverflow.ellipsis,
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          '+ Assign',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                    ),
            ),
            Expanded(
              flex: 11,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: stageBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    stage,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: stageFg,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 9,
              child: Text(
                DateFormat('d MMM').format(r.createdAt),
                style: TextStyle(fontSize: 12, color: PvTokens.muted(context)),
              ),
            ),
            SizedBox(
              width: 52,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  InkWell(
                    onTap: () async {
                      final clean =
                          r.clientMobile.replaceAll(RegExp(r'\D'), '');
                      if (clean.isEmpty) return;
                      final uri = Uri.parse('tel:+91$clean');
                      if (await canLaunchUrl(uri)) await launchUrl(uri);
                    },
                    child: Icon(
                      Icons.phone_outlined,
                      size: 16,
                      color: PvTokens.muted(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: PvTokens.muted(context),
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

/// Wide modal matching `index.html#pk=deals` (Deals Won).
class DashboardDealsWonDialog extends StatefulWidget {
  final KpiFilterParams params;
  const DashboardDealsWonDialog({super.key, required this.params});

  static Future<void> show(
    BuildContext context, {
    required KpiFilterParams params,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => DashboardDealsWonDialog(params: params),
    );
  }

  @override
  State<DashboardDealsWonDialog> createState() =>
      _DashboardDealsWonDialogState();
}

class _DashboardDealsWonDialogState extends State<DashboardDealsWonDialog> {
  bool _loading = true;
  String? _error;
  List<RequirementModel> _wonLeads = const [];
  final TextEditingController _searchCtrl = TextEditingController();
  String _bizSeg = 'Both';
  String _closerFilter = 'Anyone';
  String _period = 'All time';
  String _sort = 'Newest first';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _isWon(RequirementModel r) {
    final s = r.status.trim().toLowerCase();
    return s.contains('won') || s == 'closed';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await RequirementsRepository().getRequirements(
        refreshFromServer: true,
      );
      if (!mounted) return;
      setState(() {
        _wonLeads = all.where(_isWon).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load deals: $e';
        _loading = false;
      });
    }
  }

  List<RequirementModel> get _filtered {
    final now = DateTime.now();
    final q = _searchCtrl.text.trim().toLowerCase();
    final list = _wonLeads.where((r) {
      if (_bizSeg != 'Both') {
        final lt = (r.listingTypeName ?? '').toLowerCase();
        if (_bizSeg == 'Rent' && !lt.contains('rent')) return false;
        if (_bizSeg == 'Resale' && lt.contains('rent')) return false;
      }
      if (_closerFilter != 'Anyone' &&
          (r.assigneeName ?? 'Unassigned') != _closerFilter) {
        return false;
      }
      if (_period == 'This week' &&
          r.createdAt.isBefore(now.subtract(const Duration(days: 7)))) {
        return false;
      }
      if (_period == 'This month' &&
          (r.createdAt.year != now.year || r.createdAt.month != now.month)) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${r.clientName} ${r.clientMobile} ${r.assigneeName ?? ''} ${r.areaNames.join(' ')}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

    if (_sort == 'Highest value') {
      list.sort((a, b) => b.maxBudget.compareTo(a.maxBudget));
    } else {
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  Future<void> _exportCsv(List<RequirementModel> rows) async {
    final buf = StringBuffer();
    buf.writeln('Client,Mobile,Area,Closer,Budget,Date');
    for (final r in rows) {
      buf.writeln(
        '"${r.clientName}","${r.clientMobile}","${r.areaNames.join('/')}","${r.assigneeName ?? 'Unassigned'}","${r.maxBudget}","${DateFormat('dd MMM yyyy').format(r.createdAt)}"',
      );
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied ${rows.length} won deals (CSV)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = (screen.width - 48).clamp(340.0, 1180.0);
    final dialogMaxHeight = (screen.height - 56).clamp(420.0, 860.0);

    final rows = _filtered;
    final totalVal = rows.fold<double>(0, (s, r) => s + r.maxBudget);
    final avgVal = rows.isEmpty ? 0.0 : totalVal / rows.length;

    final Map<String, int> closerCounts = {};
    for (final r in _wonLeads) {
      final c = (r.assigneeName ?? '').trim().isEmpty
          ? 'Unassigned'
          : r.assigneeName!.trim();
      closerCounts[c] = (closerCounts[c] ?? 0) + 1;
    }
    final closers = closerCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogMaxHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3D000000),
                blurRadius: 48,
                offset: Offset(0, 18),
              ),
            ],
            border: dark ? Border.all(color: PvTokens.line(context)) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: PvTokens.line(context))),
                ),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          border: Border.all(color: PvTokens.line(context)),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          size: 16,
                          color: PvTokens.ink(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.emoji_events_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Deals Won',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${rows.length} closed',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Business: ${widget.params.businessType} · Range: ${widget.params.dateFilter}',
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _exportCsv(rows),
                      icon: const Icon(Icons.download_rounded, size: 15),
                      label: const Text('Export'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PvTokens.ink(context),
                        side: BorderSide(color: PvTokens.line(context)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(child: Text(_error!))
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // 4 KPI cards
                                Row(
                                  children: [
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.emoji_events_outlined,
                                        iconBg: PvTokens.emeraldPillBg(context),
                                        iconFg: PvTokens.emeraldPillText(context),
                                        label: 'Deals closed',
                                        value: '${rows.length}',
                                        sub: 'won deals',
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.currency_rupee_rounded,
                                        iconBg: const Color(0xFFDBEAFE),
                                        iconFg: const Color(0xFF2563EB),
                                        label: 'Total deal value',
                                        value: totalVal > 0
                                            ? '₹${BudgetFormatter.format(totalVal)}'
                                            : '₹0',
                                        sub: 'across closed deals',
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.local_offer_outlined,
                                        iconBg: const Color(0xFFEDE9FE),
                                        iconFg: const Color(0xFF7C3AED),
                                        label: 'Average deal',
                                        value: avgVal > 0
                                            ? '₹${BudgetFormatter.format(avgVal)}'
                                            : '₹0',
                                        sub: 'per deal',
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.schedule_rounded,
                                        iconBg: const Color(0xFFFEF3C7),
                                        iconFg: const Color(0xFFD97706),
                                        label: 'Avg. time to close',
                                        value: '${rows.isEmpty ? 0 : 11} days',
                                        sub: 'lead → won',
                                      ),
                                    ),
                                  ],
                                ),
                                if (closers.isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: PvTokens.panelBg(context),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: PvTokens.line(context),
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              'Closers',
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w700,
                                                color: PvTokens.ink(context),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              'Click a name to filter',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: PvTokens.muted(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Wrap(
                                          spacing: 10,
                                          runSpacing: 8,
                                          children: closers.map((c) {
                                            final selected =
                                                _closerFilter == c.key;
                                            final init = c.key
                                                .split(RegExp(r'\s+'))
                                                .take(2)
                                                .map((e) => e[0].toUpperCase())
                                                .join();
                                            return InkWell(
                                              onTap: () => setState(() {
                                                _closerFilter = selected
                                                    ? 'Anyone'
                                                    : c.key;
                                              }),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 6,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: selected
                                                      ? PvTokens.emeraldPillBg(
                                                          context)
                                                      : PvTokens.softBg(context),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                  border: Border.all(
                                                    color: selected
                                                        ? const Color(0xFF047857)
                                                        : PvTokens.line(
                                                            context),
                                                  ),
                                                ),
                                                child: Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    CircleAvatar(
                                                      radius: 11,
                                                      backgroundColor:
                                                          PvTokens.panelBg(
                                                              context),
                                                      child: Text(
                                                        init,
                                                        style: TextStyle(
                                                          fontSize: 10,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: PvTokens.ink(
                                                              context),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 7),
                                                    Text(
                                                      c.key,
                                                      style: TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: PvTokens.ink(
                                                            context),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      '${c.value} ${c.value == 1 ? 'deal' : 'deals'}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: PvTokens.ink2(
                                                            context),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 14),
                                // Filters
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    SizedBox(
                                      width: 260,
                                      height: 36,
                                      child: TextField(
                                        controller: _searchCtrl,
                                        onChanged: (_) => setState(() {}),
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: PvTokens.ink(context),
                                        ),
                                        decoration: InputDecoration(
                                          hintText:
                                              'Search customer, mobile or sales user…',
                                          hintStyle: TextStyle(
                                            fontSize: 13,
                                            color: PvTokens.muted(context),
                                          ),
                                          prefixIcon: Icon(
                                            Icons.search_rounded,
                                            size: 16,
                                            color: PvTokens.muted(context),
                                          ),
                                          isDense: true,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 8,
                                          ),
                                          filled: true,
                                          fillColor: PvTokens.panelBg(context),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            borderSide: BorderSide(
                                              color: PvTokens.line(context),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(9),
                                            borderSide: BorderSide(
                                              color: PvTokens.line(context),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: PvTokens.softBg(context),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: PvTokens.line(context),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: ['Rent', 'Resale', 'Both']
                                            .map((s) {
                                          final active = _bizSeg == s;
                                          return InkWell(
                                            onTap: () =>
                                                setState(() => _bizSeg = s),
                                            borderRadius:
                                                BorderRadius.circular(7),
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 11,
                                                vertical: 5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: active
                                                    ? PvTokens.panelBg(context)
                                                    : Colors.transparent,
                                                borderRadius:
                                                    BorderRadius.circular(7),
                                              ),
                                              child: Text(
                                                s,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: active
                                                      ? PvTokens.ink(context)
                                                      : PvTokens.muted(context),
                                                ),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 170,
                                      child: NwDropdownField<String>(
                                        value: closerCounts
                                                .containsKey(_closerFilter)
                                            ? _closerFilter
                                            : 'Anyone',
                                        showSearch: closerCounts.length > 6,
                                        options: [
                                          const NwDropdownOption(
                                            value: 'Anyone',
                                            label: 'Closed by: Anyone',
                                          ),
                                          ...closers.map(
                                            (c) => NwDropdownOption(
                                              value: c.key,
                                              label: c.key,
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) => setState(
                                          () => _closerFilter = v ?? 'Anyone',
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 140,
                                      child: NwDropdownField<String>(
                                        value: _period,
                                        showSearch: false,
                                        options: const [
                                          NwDropdownOption(
                                            value: 'All time',
                                            label: 'All time',
                                          ),
                                          NwDropdownOption(
                                            value: 'This week',
                                            label: 'This week',
                                          ),
                                          NwDropdownOption(
                                            value: 'This month',
                                            label: 'This month',
                                          ),
                                        ],
                                        onChanged: (v) => setState(
                                          () => _period = v ?? 'All time',
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 150,
                                      child: NwDropdownField<String>(
                                        value: _sort,
                                        showSearch: false,
                                        options: const [
                                          NwDropdownOption(
                                            value: 'Newest first',
                                            label: 'Newest first',
                                          ),
                                          NwDropdownOption(
                                            value: 'Highest value',
                                            label: 'Highest value',
                                          ),
                                        ],
                                        onChanged: (v) => setState(
                                          () => _sort = v ?? 'Newest first',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                if (rows.isEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 40,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: PvTokens.line(context),
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'No won deals match these filters.',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: PvTokens.muted(context),
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  ...rows.map((r) => _buildDealCard(context, r)),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDealCard(BuildContext context, RequirementModel r) {
    final closer = (r.assigneeName ?? '').trim().isEmpty
        ? 'Unassigned'
        : r.assigneeName!.trim();
    final init = closer
        .split(RegExp(r'\s+'))
        .take(2)
        .map((e) => e[0].toUpperCase())
        .join();
    final note = (r.remarks ?? r.notes ?? '').trim();
    final lt = (r.listingTypeName ?? '').trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Container(
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: Color(0xFFF59E0B), width: 3.5),
          ),
          borderRadius: BorderRadius.horizontal(left: Radius.circular(14)),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.emoji_events_outlined,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            r.clientName,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: PvTokens.emeraldPillBg(context),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '✓ Won',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.emeraldPillText(context),
                              ),
                            ),
                          ),
                          if (lt.isNotEmpty)
                            _dealTag(context, lt),
                          if (r.propertyTypeName.isNotEmpty)
                            _dealTag(context, r.propertyTypeName),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${r.clientMobile} · ${r.areaNames.isNotEmpty ? r.areaNames.join(', ') : 'Any area'} · Closed ${DateFormat('d MMM yyyy, h:mm a').format(r.createdAt)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Budget',
                      style: TextStyle(
                        fontSize: 11,
                        color: PvTokens.muted(context),
                      ),
                    ),
                    Text(
                      r.maxBudget > 0
                          ? '₹${BudgetFormatter.format(r.maxBudget)}'
                          : '—',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: PvTokens.emeraldPillText(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: PvTokens.line(context)),
            const SizedBox(height: 12),
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CLOSED BY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: PvTokens.softBg(context),
                          child: Text(
                            init,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              closer,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context),
                              ),
                            ),
                            Text(
                              'Sales executive',
                              style: TextStyle(
                                fontSize: 11,
                                color: PvTokens.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: PvTokens.softBg(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Deal notes',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.emeraldPillText(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          note.isNotEmpty
                              ? note
                              : '${r.configurationName ?? r.propertyTypeName} requirement closed',
                          style: TextStyle(
                            fontSize: 12,
                            color: PvTokens.ink(context),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                InkWell(
                  onTap: () async {
                    final clean = r.clientMobile.replaceAll(RegExp(r'\D'), '');
                    if (clean.isEmpty) return;
                    final uri = Uri.parse('tel:+91$clean');
                    if (await canLaunchUrl(uri)) await launchUrl(uri);
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      border: Border.all(color: PvTokens.line(context)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.phone_outlined,
                      size: 15,
                      color: PvTokens.ink2(context),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    context.go('/requirements?leadId=${r.id}');
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: PvTokens.ink(context),
                    side: BorderSide(color: PvTokens.line(context)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  child: const Text('View deal ›'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dealTag(BuildContext context, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: PvTokens.softBg(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: PvTokens.ink2(context),
        ),
      ),
    );
  }
}

class _DealStatCard extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String label;
  final String value;
  final String sub;

  const _DealStatCard({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.label,
    required this.value,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconFg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: PvTokens.muted(context),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: PvTokens.ink(context),
                    height: 1.15,
                  ),
                ),
                Text(
                  sub,
                  style: TextStyle(
                    fontSize: 11,
                    color: PvTokens.muted(context),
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

/// Wide modal matching the Sales Journey modal (02/03 Sales / Assigned to Sales).
class DashboardSalesJourneyDialog extends StatefulWidget {
  final KpiFilterParams params;
  const DashboardSalesJourneyDialog({super.key, required this.params});

  static Future<void> show(
    BuildContext context, {
    required KpiFilterParams params,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => DashboardSalesJourneyDialog(params: params),
    );
  }

  @override
  State<DashboardSalesJourneyDialog> createState() =>
      _DashboardSalesJourneyDialogState();
}

class _DashboardSalesJourneyDialogState
    extends State<DashboardSalesJourneyDialog> {
  bool _loading = true;
  String? _error;
  List<RequirementModel> _allReqs = const [];
  List<String> _activeSalespeople = const [];
  final TextEditingController _searchCtrl = TextEditingController();
  bool _allTime = false;
  String _salesperson = 'Anyone';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reqsFuture = RequirementsRepository().getRequirements(
        refreshFromServer: true,
      );
      final usersFuture = UsersRepository().getUsers().catchError((_) => const <dynamic>[]);
      final reqs = await reqsFuture;
      final rawUsers = await usersFuture;

      final currentUser = RoleGuard.currentUser;
      final typedUsers = rawUsers.whereType<dynamic>().toList();
      final visible = TeamUserVisibility.visibleSalesUsers(
        users: typedUsers.cast(),
        currentRole: currentUser?.role,
        currentUserId: currentUser?.id ?? '',
      ).where((u) {
        if (currentUser != null && RoleGuard.isAdmin(currentUser.role)) {
          final aid = (u.adminId ?? '').trim();
          if (aid.isNotEmpty && aid != currentUser.id) return false;
        }
        return true;
      });

      final seen = <String>{};
      final names = <String>[];
      for (final u in visible) {
        final name = u.fullName.trim();
        if (name.isEmpty) continue;
        final key = name.toLowerCase();
        if (seen.add(key)) {
          names.add(name);
        }
      }
      names.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

      if (!mounted) return;
      setState(() {
        _allReqs = reqs;
        _activeSalespeople = names;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load sales leads: $e';
        _loading = false;
      });
    }
  }

  bool _isInSales(RequirementModel r) {
    final hasSalesAssignee = (r.assigneeName ?? '').trim().isNotEmpty;
    final st = r.status.trim().toLowerCase();
    return hasSalesAssignee ||
        r.salesAssignedAt != null ||
        st.contains('interest') ||
        st.contains('visit') ||
        st.contains('won') ||
        st.contains('follow');
  }

  List<RequirementModel> get _filtered {
    final now = DateTime.now();
    final q = _searchCtrl.text.trim().toLowerCase();
    return _allReqs.where((r) {
      if (!_isInSales(r)) return false;
      if (!_allTime) {
        final refDate = r.salesAssignedAt ?? r.createdAt;
        if (refDate.year != now.year || refDate.month != now.month) {
          return false;
        }
      }
      if (_salesperson != 'Anyone' &&
          (r.assigneeName ?? '').trim().toLowerCase() !=
              _salesperson.toLowerCase()) {
        return false;
      }
      if (q.isNotEmpty) {
        final hay =
            '${r.clientName} ${r.clientMobile} ${r.areaNames.join(' ')}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => (b.salesAssignedAt ?? b.createdAt)
          .compareTo(a.salesAssignedAt ?? a.createdAt));
  }

  Future<void> _exportCsv(List<RequirementModel> rows) async {
    final buf = StringBuffer();
    buf.writeln('Lead,Mobile,Requirement,Source,Salesperson,Stage,Since');
    for (final r in rows) {
      buf.writeln(
        '"${r.clientName}","${r.clientMobile}","${r.configurationName ?? r.propertyTypeName}","${r.leadSource ?? 'Manual'}","${r.assigneeName ?? 'Unassigned'}","${r.status}","${DateFormat('dd MMM yyyy').format(r.salesAssignedAt ?? r.createdAt)}"',
      );
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied ${rows.length} sales leads (CSV)')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = (screen.width - 48).clamp(340.0, 1100.0);
    final dialogMaxHeight = (screen.height - 56).clamp(420.0, 820.0);

    final rows = _filtered;
    final salespeople = _activeSalespeople;

    int siteVisits = 0, won = 0, stillWorking = 0;
    for (final r in rows) {
      final s = r.status.trim().toLowerCase();
      if (s.contains('won') || s == 'closed') {
        won++;
      } else if (s.contains('visit')) {
        siteVisits++;
      } else {
        stillWorking++;
      }
    }

    final monthLabel = DateFormat('MMMM yyyy').format(DateTime.now());

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: dialogWidth,
          maxHeight: dialogMaxHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: Color(0x3D000000),
                blurRadius: 48,
                offset: Offset(0, 18),
              ),
            ],
            border: dark ? Border.all(color: PvTokens.line(context)) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: PvTokens.line(context))),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.filter_alt_outlined,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Sales',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEDE9FE),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${rows.length}',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF6D28D9),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Interested leads handed to your salespeople',
                            style: TextStyle(
                              fontSize: 12,
                              color: PvTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _exportCsv(rows),
                      icon: const Icon(Icons.download_rounded, size: 15),
                      label: const Text('Export'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: PvTokens.ink(context),
                        side: BorderSide(color: PvTokens.line(context)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 32,
                        height: 32,
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(child: Text(_error!))
                        : SingleChildScrollView(
                            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Period segmented switch
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        color: PvTokens.softBg(context),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: PvTokens.line(context),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _periodChip(
                                            context,
                                            label: monthLabel,
                                            active: !_allTime,
                                            onTap: () =>
                                                setState(() => _allTime = false),
                                          ),
                                          _periodChip(
                                            context,
                                            label: 'All time',
                                            active: _allTime,
                                            onTap: () =>
                                                setState(() => _allTime = true),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      rows.isEmpty && !_allTime
                                          ? 'No interested leads reached sales in $monthLabel'
                                          : '${rows.length} interested leads in sales',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: PvTokens.muted(context),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                // 4 summary KPI tiles
                                Row(
                                  children: [
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.groups_outlined,
                                        iconBg: const Color(0xFFEDE9FE),
                                        iconFg: const Color(0xFF7C3AED),
                                        label: 'With sales',
                                        value: '${rows.length}',
                                        sub: 'interested leads',
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.place_outlined,
                                        iconBg: const Color(0xFFDBEAFE),
                                        iconFg: const Color(0xFF2563EB),
                                        label: 'Site visits',
                                        value: '$siteVisits',
                                        sub: 'visit booked or done',
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.star_outline_rounded,
                                        iconBg: PvTokens.emeraldPillBg(context),
                                        iconFg: PvTokens.emeraldPillText(context),
                                        label: 'Won',
                                        value: '$won',
                                        sub: 'deal closed',
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _DealStatCard(
                                        icon: Icons.schedule_rounded,
                                        iconBg: const Color(0xFFFEF3C7),
                                        iconFg: const Color(0xFFD97706),
                                        label: 'Still working',
                                        value: '$stillWorking',
                                        sub: 'call / follow-up',
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                // Search + Salesperson dropdown
                                Row(
                                  children: [
                                    Expanded(
                                      child: SizedBox(
                                        height: 36,
                                        child: TextField(
                                          controller: _searchCtrl,
                                          onChanged: (_) => setState(() {}),
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: PvTokens.ink(context),
                                          ),
                                          decoration: InputDecoration(
                                            hintText:
                                                'Search name, phone or area…',
                                            hintStyle: TextStyle(
                                              fontSize: 13,
                                              color: PvTokens.muted(context),
                                            ),
                                            prefixIcon: Icon(
                                              Icons.search_rounded,
                                              size: 16,
                                              color: PvTokens.muted(context),
                                            ),
                                            isDense: true,
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 8,
                                            ),
                                            filled: true,
                                            fillColor:
                                                PvTokens.panelBg(context),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              borderSide: BorderSide(
                                                color: PvTokens.line(context),
                                              ),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              borderSide: BorderSide(
                                                color: PvTokens.line(context),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    SizedBox(
                                      width: 190,
                                      child: NwDropdownField<String>(
                                        value: salespeople.contains(_salesperson)
                                            ? _salesperson
                                            : 'Anyone',
                                        showSearch: salespeople.length > 6,
                                        options: [
                                          const NwDropdownOption(
                                            value: 'Anyone',
                                            label: 'Salesperson: Anyone',
                                          ),
                                          ...salespeople.map(
                                            (s) => NwDropdownOption(
                                              value: s,
                                              label: s,
                                            ),
                                          ),
                                        ],
                                        onChanged: (v) => setState(
                                          () => _salesperson = v ?? 'Anyone',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                // Table
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: PvTokens.line(context),
                                    ),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Column(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 10,
                                        ),
                                        color: PvTokens.softBg(context),
                                        child: Row(
                                          children: [
                                            _salesTh(context, 'LEAD', flex: 22),
                                            _salesTh(context, 'REQUIREMENT',
                                                flex: 24),
                                            _salesTh(context, 'SOURCE',
                                                flex: 14),
                                            _salesTh(context, 'SALESPERSON',
                                                flex: 16),
                                            _salesTh(context, 'STAGE', flex: 12),
                                            _salesTh(context, 'SINCE', flex: 12),
                                          ],
                                        ),
                                      ),
                                      if (rows.isEmpty)
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 42,
                                            horizontal: 20,
                                          ),
                                          child: Column(
                                            children: [
                                              Text(
                                                _allTime
                                                    ? 'No leads match your filters.'
                                                    : 'No leads reached sales this month.',
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: PvTokens.ink(context),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Switch to All time above to see every lead your salespeople are working on.',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: PvTokens.muted(context),
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      else
                                        ...rows.take(80).map(
                                          (r) => InkWell(
                                            onTap: () {
                                              Navigator.of(context).pop();
                                              context.go(
                                                '/requirements?leadId=${r.id}',
                                              );
                                            },
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 11,
                                              ),
                                              decoration: BoxDecoration(
                                                border: Border(
                                                  top: BorderSide(
                                                    color:
                                                        PvTokens.line(context)
                                                            .withValues(
                                                                alpha: 0.6),
                                                  ),
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    flex: 22,
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          r.clientName,
                                                          style: TextStyle(
                                                            fontSize: 13,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: PvTokens.ink(
                                                                context),
                                                          ),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                        Text(
                                                          r.clientMobile,
                                                          style: TextStyle(
                                                            fontSize: 11.5,
                                                            color:
                                                                PvTokens.muted(
                                                                    context),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 24,
                                                    child: Text(
                                                      '${r.configurationName ?? r.propertyTypeName} · ${r.areaNames.isNotEmpty ? r.areaNames.first : 'Any area'}',
                                                      style: TextStyle(
                                                        fontSize: 12.5,
                                                        color: PvTokens.ink2(
                                                            context),
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 14,
                                                    child: Text(
                                                      (r.leadSource ?? '')
                                                              .trim()
                                                              .isEmpty
                                                          ? 'Manual'
                                                          : r.leadSource!,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: PvTokens.muted(
                                                            context),
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 16,
                                                    child: Text(
                                                      (r.assigneeName ?? '')
                                                              .trim()
                                                              .isEmpty
                                                          ? 'Unassigned'
                                                          : r.assigneeName!,
                                                      style: TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: PvTokens.ink(
                                                            context),
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 12,
                                                    child: Text(
                                                      r.status,
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: PvTokens
                                                            .emeraldPillText(
                                                                context),
                                                      ),
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                  Expanded(
                                                    flex: 12,
                                                    child: Text(
                                                      DateFormat('d MMM').format(
                                                        r.salesAssignedAt ??
                                                            r.createdAt,
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: PvTokens.muted(
                                                            context),
                                                      ),
                                                    ),
                                                  ),
                                                ],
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
              // Footer
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: PvTokens.line(context))),
                ),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.go('/requirements');
                    },
                    child: const Text(
                      'Open in Leads →',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _periodChip(
    BuildContext context, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: active ? PvTokens.panelBg(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? PvTokens.ink(context) : PvTokens.muted(context),
          ),
        ),
      ),
    );
  }

  Widget _salesTh(BuildContext context, String label, {required int flex}) {
    return Expanded(
      flex: flex,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
          color: PvTokens.muted(context),
        ),
      ),
    );
  }
}
