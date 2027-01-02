import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/utils/budget_formatter.dart';
import '../../../requirements/domain/canonical_budget_score.dart';
import '../../../requirements/models/requirement_model.dart';
import '../../../requirements/repository/requirements_repository.dart';
import '../../models/property_model.dart';
import 'add_property_ui_widgets.dart';
import 'properties_tokens.dart';

/// A requirement lead that matched a [PropertyModel] along with its score and
/// normalized pipeline stage.
class PropertyMatchedLead {
  final RequirementModel requirement;
  final int score;
  final String budgetBand;
  final bool exactAreaMatch;
  final String stageBucket;

  const PropertyMatchedLead({
    required this.requirement,
    required this.score,
    required this.budgetBand,
    required this.exactAreaMatch,
    required this.stageBucket,
  });
}

/// Evaluates [RequirementModel] leads against a [PropertyModel] using listing
/// type, category, budget, locality/area, configuration, property type, and size.
class PropertyMatchLeadsEvaluator {
  static List<PropertyMatchedLead> evaluate({
    required PropertyModel property,
    required List<RequirementModel> requirements,
  }) {
    final results = <PropertyMatchedLead>[];

    final propListing = property.listingTypeName.trim().toLowerCase();
    final propIsRent = propListing == 'rent' ||
        property.listingTypeId.trim().toLowerCase() == 'rent';
    final propIsSale = propListing.contains('sale') ||
        property.listingTypeId.trim().toLowerCase().contains('sale');

    final propCatId = property.categoryId.trim().toLowerCase();
    final propCatName = property.categoryName.trim().toLowerCase();

    final propAreaId = property.areaId.trim().toLowerCase();
    final propAreaName = property.areaName.trim().toLowerCase();

    final propConfigId = (property.configurationId ?? '').trim().toLowerCase();
    final propConfigName =
        (property.configurationName ?? '').trim().toLowerCase();

    final propTypeId = property.propertyTypeId.trim().toLowerCase();
    final propTypeName = property.propertyTypeName.trim().toLowerCase();

    final propSqft = property.superBuiltupArea ??
        property.carpetArea ??
        property.plotArea ??
        0;

    for (final req in requirements) {
      final stageBucket = _normalizeStage(req.status);
      if (stageBucket == 'Won' || stageBucket == 'Rejected') continue;

      // 1. Listing type check (Rent vs Re-sale)
      final reqListing = (req.listingTypeName ?? '').trim().toLowerCase();
      final reqListingId = (req.listingTypeId ?? '').trim().toLowerCase();
      if (reqListing.isNotEmpty || reqListingId.isNotEmpty) {
        final reqIsRent = reqListing == 'rent' || reqListingId == 'rent';
        final reqIsSale =
            reqListing.contains('sale') || reqListingId.contains('sale');
        if (propIsRent && reqIsSale && !reqIsRent) continue;
        if (propIsSale && reqIsRent && !reqIsSale) continue;
      }

      // 2. Category check
      final reqCatId = req.categoryId.trim().toLowerCase();
      final reqCatName = req.categoryName.trim().toLowerCase();
      if ((propCatId.isNotEmpty || propCatName.isNotEmpty) &&
          (reqCatId.isNotEmpty || reqCatName.isNotEmpty)) {
        final catMatches = (propCatId.isNotEmpty &&
                reqCatId.isNotEmpty &&
                propCatId == reqCatId) ||
            (propCatName.isNotEmpty &&
                reqCatName.isNotEmpty &&
                (propCatName == reqCatName ||
                    propCatName.contains(reqCatName) ||
                    reqCatName.contains(propCatName)));
        if (!catMatches) continue;
      }

      int score = 0;

      // 3. Budget check (CanonicalBudgetScore)
      String budgetBand = 'missing';
      if (req.maxBudget > 0 || req.minBudget > 0) {
        final effectiveMax =
            req.maxBudget > 0 ? req.maxBudget : req.minBudget * 1.15;
        final eval = CanonicalBudgetScore.evaluate(
          price: property.price,
          minBudget: req.minBudget,
          maxBudget: effectiveMax,
          mode: 'balanced',
        );
        if (eval.disqualified || eval.band == 'outside') continue;
        budgetBand = eval.band;
        score += eval.score;
      } else {
        score += 10;
      }

      // 4. Area / Locality check
      bool exactArea = false;
      final reqAreaIds =
          req.areaIds.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toList();
      final reqAreaNames =
          req.areaNames.map((e) => e.trim().toLowerCase()).where((e) => e.isNotEmpty).toList();

      if (reqAreaIds.isNotEmpty || reqAreaNames.isNotEmpty) {
        final idMatch = propAreaId.isNotEmpty && reqAreaIds.contains(propAreaId);
        final nameMatch = propAreaName.isNotEmpty &&
            reqAreaNames.any((a) =>
                a == propAreaName ||
                a.contains(propAreaName) ||
                propAreaName.contains(a));
        if (!idMatch && !nameMatch) continue;
        exactArea = true;
        score += 30;
      } else {
        score += 10;
      }

      // 5. Configuration (BHK) check
      final reqConfigIds = <String>{
        if ((req.configurationId ?? '').trim().isNotEmpty)
          req.configurationId!.trim().toLowerCase(),
        ...req.configurationIds
            .map((e) => e.trim().toLowerCase())
            .where((e) => e.isNotEmpty),
      };
      final reqConfigName = (req.configurationName ?? '').trim().toLowerCase();
      if (reqConfigIds.isNotEmpty ||
          (reqConfigName.isNotEmpty && !reqConfigName.contains('any'))) {
        bool configMatches = false;
        if (propConfigId.isNotEmpty && reqConfigIds.contains(propConfigId)) {
          configMatches = true;
        } else if (propConfigName.isNotEmpty &&
            reqConfigName.isNotEmpty &&
            (propConfigName == reqConfigName ||
                reqConfigName.contains(propConfigName) ||
                propConfigName.contains(reqConfigName))) {
          configMatches = true;
        } else if (property.bedrooms > 0 && reqConfigName.isNotEmpty) {
          final bhkMatch = RegExp(r'(\d+)').firstMatch(reqConfigName);
          if (bhkMatch != null &&
              int.tryParse(bhkMatch.group(1)!) == property.bedrooms) {
            configMatches = true;
          }
        }
        if (!configMatches) continue;
        score += 20;
      } else {
        score += 10;
      }

      // 6. Property Type check
      final reqTypeIds = <String>{
        if (req.propertyTypeId.trim().isNotEmpty)
          req.propertyTypeId.trim().toLowerCase(),
        ...req.propertyTypeIds
            .map((e) => e.trim().toLowerCase())
            .where((e) => e.isNotEmpty),
      };
      final reqTypeName = req.propertyTypeName.trim().toLowerCase();
      if (reqTypeIds.isNotEmpty ||
          (reqTypeName.isNotEmpty && !reqTypeName.contains('any'))) {
        final typeMatches =
            (propTypeId.isNotEmpty && reqTypeIds.contains(propTypeId)) ||
                (propTypeName.isNotEmpty &&
                    reqTypeName.isNotEmpty &&
                    (propTypeName == reqTypeName ||
                        reqTypeName.contains(propTypeName) ||
                        propTypeName.contains(reqTypeName)));
        if (!typeMatches) continue;
        score += 10;
      } else {
        score += 5;
      }

      // 7. Area size (sq.ft) check when both specify size
      final reqMinSqft = req.minArea ?? 0;
      final reqMaxSqft = req.maxArea ?? 0;
      if (propSqft > 0 && (reqMinSqft > 0 || reqMaxSqft > 0)) {
        final low = reqMinSqft > 0 ? reqMinSqft * 0.75 : 0;
        final high = reqMaxSqft > 0 ? reqMaxSqft * 1.25 : double.infinity;
        if (propSqft < low || propSqft > high) continue;
        score += 10;
      }

      results.add(PropertyMatchedLead(
        requirement: req,
        score: score.clamp(0, 100),
        budgetBand: budgetBand,
        exactAreaMatch: exactArea,
        stageBucket: stageBucket,
      ));
    }

    results.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return b.requirement.createdAt.compareTo(a.requirement.createdAt);
    });

    return results;
  }

  static String _normalizeStage(String status) {
    final s = status.trim().toLowerCase();
    if (s.contains('won') || s == 'closed' || s.contains('deal won')) {
      return 'Won';
    }
    if (s.contains('reject') ||
        s.contains('lost') ||
        s.contains('not interested') ||
        s.contains('suspend')) {
      return 'Rejected';
    }
    if (s.contains('follow') || s.contains('visit') || s.contains('callback')) {
      return 'Follow-up';
    }
    if (s.contains('interest') || s.contains('contact') || s.contains('picked')) {
      return 'Interested';
    }
    return 'New';
  }
}

/// Wide modal dialog displaying leads matched to a property, styled after
/// `#pk=source/meta` in `property.html`.
class PropertyMatchLeadsDialog extends StatefulWidget {
  final PropertyModel property;
  final List<RequirementModel>? initialRequirements;

  const PropertyMatchLeadsDialog({
    super.key,
    required this.property,
    this.initialRequirements,
  });

  static Future<void> show(
    BuildContext context, {
    required PropertyModel property,
    List<RequirementModel>? initialRequirements,
  }) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x730F172A),
      builder: (_) => PropertyMatchLeadsDialog(
        property: property,
        initialRequirements: initialRequirements,
      ),
    );
  }

  @override
  State<PropertyMatchLeadsDialog> createState() =>
      _PropertyMatchLeadsDialogState();
}

class _PropertyMatchLeadsDialogState extends State<PropertyMatchLeadsDialog> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isLoading = true;
  String? _error;
  List<PropertyMatchedLead> _allMatched = [];

  String _segment = 'All'; // All, Exact Budget, Area Match
  String _stageFilter = 'All';
  String _sourceFilter = 'All';
  String _assigneeFilter = 'Anyone';
  bool _qfExactBudget = false;
  bool _qfAreaMatch = false;
  bool _qfUnassigned = false;

  int _page = 1;
  int _perPage = 20;

  static const _stages = ['New', 'Interested', 'Follow-up'];

  @override
  void initState() {
    super.initState();
    _loadLeads();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLeads() async {
    if (widget.initialRequirements != null) {
      setState(() {
        _allMatched = PropertyMatchLeadsEvaluator.evaluate(
          property: widget.property,
          requirements: widget.initialRequirements!,
        );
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
        _allMatched = PropertyMatchLeadsEvaluator.evaluate(
          property: widget.property,
          requirements: reqs,
        );
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load matching leads: $e';
        _isLoading = false;
      });
    }
  }

  List<PropertyMatchedLead> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return _allMatched.where((m) {
      final req = m.requirement;
      if (_segment == 'Exact Budget' && m.budgetBand != 'exact') return false;
      if (_segment == 'Area Match' && !m.exactAreaMatch) return false;
      if (_stageFilter != 'All' && m.stageBucket != _stageFilter) return false;

      final src = (req.leadSource ?? '').trim();
      if (_sourceFilter != 'All' && src != _sourceFilter) return false;

      final assignee = (req.assigneeName ?? '').trim();
      if (_assigneeFilter == 'Unassigned' && assignee.isNotEmpty) return false;
      if (_assigneeFilter != 'Anyone' &&
          _assigneeFilter != 'Unassigned' &&
          assignee != _assigneeFilter) {
        return false;
      }

      if (_qfExactBudget && m.budgetBand != 'exact') return false;
      if (_qfAreaMatch && !m.exactAreaMatch) return false;
      if (_qfUnassigned && assignee.isNotEmpty) return false;

      if (q.isNotEmpty) {
        final hay =
            '${req.clientName} ${req.clientMobile} ${req.areaNames.join(' ')} ${req.configurationName ?? ''} ${req.leadSource ?? ''}'
                .toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  void _clearAllFilters() {
    setState(() {
      _searchCtrl.clear();
      _segment = 'All';
      _stageFilter = 'All';
      _sourceFilter = 'All';
      _assigneeFilter = 'Anyone';
      _qfExactBudget = false;
      _qfAreaMatch = false;
      _qfUnassigned = false;
      _page = 1;
    });
  }

  Future<void> _exportCsv(List<PropertyMatchedLead> list) async {
    final buf = StringBuffer();
    buf.writeln('Name,Mobile,Requirement,Area,Budget,Assigned To,Stage,Created');
    for (final m in list) {
      final r = m.requirement;
      final bud = _formatBudgetRange(r.minBudget, r.maxBudget);
      final line = [
        r.clientName,
        r.clientMobile,
        r.configurationName ?? r.propertyTypeName,
        r.areaNames.join(' | '),
        bud,
        r.assigneeName ?? 'Unassigned',
        m.stageBucket,
        DateFormat('dd MMM yyyy').format(r.createdAt),
      ].map((v) => '"${v.replaceAll('"', '""')}"').join(',');
      buf.writeln(line);
    }
    await Clipboard.setData(ClipboardData(text: buf.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Copied ${list.length} matched leads (CSV) to clipboard'),
      ),
    );
  }

  String _formatBudgetRange(double minB, double maxB) {
    if (minB <= 0 && maxB <= 0) return '—';
    if (minB > 0 && maxB > 0 && minB != maxB) {
      return '₹${BudgetFormatter.format(minB)} – ${BudgetFormatter.format(maxB)}';
    }
    final val = maxB > 0 ? maxB : minB;
    return '₹${BudgetFormatter.format(val)}';
  }

  Future<void> _callLead(String mobile) async {
    final clean = mobile.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:+91$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screen = MediaQuery.sizeOf(context);
    final dialogWidth = (screen.width - 48).clamp(340.0, 1180.0);
    final dialogMaxHeight = (screen.height - 56).clamp(420.0, 880.0);

    final filtered = _filtered;
    final total = filtered.length;
    final totalPages = (total / _perPage).ceil().clamp(1, 9999);
    final currentPage = _page.clamp(1, totalPages);
    final startIdx = total == 0 ? 0 : (currentPage - 1) * _perPage;
    final endIdx = (startIdx + _perPage).clamp(0, total);
    final pageRows = filtered.sublist(startIdx, endIdx);

    final sources = _allMatched
        .map((m) => (m.requirement.leadSource ?? '').trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final assignees = _allMatched
        .map((m) => (m.requirement.assigneeName ?? '').trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final p = widget.property;
    final subtitleParts = <String>[
      p.propertyCode.isNotEmpty ? p.propertyCode : 'Property',
      if (p.areaName.isNotEmpty) p.areaName,
      if (p.listingTypeName.isNotEmpty) p.listingTypeName,
      '₹${BudgetFormatter.format(p.price)}',
      if ((p.configurationName ?? '').isNotEmpty) p.configurationName!,
    ];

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
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.people_alt_rounded,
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
                                'Matched Leads',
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
                                  '${_allMatched.length}',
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
                            'Criteria: ${subtitleParts.join(' · ')}',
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

              // Body (.pp-bd)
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
                                // 5 KPI stage tiles (.pp-tiles)
                                _buildStageTiles(context),
                                const SizedBox(height: 16),

                                // Filter Bar (.pp-bar)
                                _buildFilterBar(
                                    context, sources, assignees),
                                const SizedBox(height: 12),

                                // Quick filters (.pp-qf)
                                _buildQuickFilters(context),
                                const SizedBox(height: 14),

                                // Leads Table (.pp-tw + .pp-t)
                                _buildTable(context, pageRows),
                                const SizedBox(height: 14),

                                // Footer Pagination (.pp-foot)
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

  Widget _buildStageTiles(BuildContext context) {
    final total = _allMatched.length;
    final configs = [
      (
        label: 'New',
        icon: Icons.add_rounded,
        color: const Color(0xFF64748B),
      ),
      (
        label: 'Interested',
        icon: Icons.check_rounded,
        color: const Color(0xFF047857),
      ),
      (
        label: 'Follow-up',
        icon: Icons.location_on_outlined,
        color: const Color(0xFF04748B),
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 780;
        final cards = configs.map((cfg) {
          final count =
              _allMatched.where((m) => m.stageBucket == cfg.label).length;
          final pct = total == 0 ? 0 : ((count / total) * 100).round();
          final selected = _stageFilter == cfg.label;

          return InkWell(
            onTap: () => setState(() {
              _stageFilter = selected ? 'All' : cfg.label;
              _page = 1;
            }),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                color: PvTokens.panelBg(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? cfg.color : PvTokens.line(context),
                  width: selected ? 1.5 : 1,
                ),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: cfg.color.withValues(alpha: 0.14),
                          blurRadius: 10,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: cfg.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(cfg.icon, size: 18, color: cfg.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cfg.label,
                          style: TextStyle(
                            fontSize: 12,
                            color: PvTokens.muted(context),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 1),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              '$count',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$pct%',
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
            ),
          );
        }).toList();

        if (isWide) {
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
                    width: ((constraints.maxWidth - 12) / 2).clamp(160, 400),
                    child: c,
                  ))
              .toList(),
        );
      },
    );
  }

  Widget _buildFilterBar(
    BuildContext context,
    List<String> sources,
    List<String> assignees,
  ) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 280,
          height: 36,
          child: TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() => _page = 1),
            style: TextStyle(fontSize: 13, color: PvTokens.ink(context)),
            decoration: InputDecoration(
              hintText: 'Search name, phone or area…',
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
        // Segmented toggle (.pp-seg)
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: PvTokens.isDark(context)
                ? const Color(0xFF1E293B)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: ['All', 'Exact Budget', 'Area Match'].map((seg) {
              final on = _segment == seg;
              return InkWell(
                onTap: () => setState(() {
                  _segment = seg;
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
                    boxShadow: on
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 3,
                              offset: const Offset(0, 1),
                            ),
                          ]
                        : null,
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
        _buildDropdownFilter(
          context,
          value: _stageFilter,
          prefix: 'Stage',
          width: 148,
          items: ['All', ..._stages],
          onChanged: (v) => setState(() {
            _stageFilter = v ?? 'All';
            _page = 1;
          }),
        ),
        _buildDropdownFilter(
          context,
          value: _sourceFilter,
          prefix: 'Source',
          width: 168,
          items: ['All', ...sources],
          onChanged: (v) => setState(() {
            _sourceFilter = v ?? 'All';
            _page = 1;
          }),
        ),
        _buildDropdownFilter(
          context,
          value: _assigneeFilter,
          prefix: 'Assigned',
          width: 190,
          items: ['Anyone', ...assignees, 'Unassigned'],
          onChanged: (v) => setState(() {
            _assigneeFilter = v ?? 'Anyone';
            _page = 1;
          }),
        ),
      ],
    );
  }

  Widget _buildDropdownFilter(
    BuildContext context, {
    required String value,
    required String prefix,
    required double width,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    final safeValue = items.contains(value) ? value : items.first;
    return SizedBox(
      width: width,
      child: NwDropdownField<String>(
        value: safeValue,
        showSearch: items.length > 7,
        options: items
            .map((item) => NwDropdownOption<String>(
                  value: item,
                  label: '$prefix: $item',
                ))
            .toList(),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildQuickFilters(BuildContext context) {
    final exactCount = _allMatched.where((m) => m.budgetBand == 'exact').length;
    final areaCount = _allMatched.where((m) => m.exactAreaMatch).length;
    final unassCount = _allMatched
        .where((m) => (m.requirement.assigneeName ?? '').trim().isEmpty)
        .length;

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
              _buildQuickChip(
                context,
                label: 'Exact Budget · $exactCount',
                active: _qfExactBudget,
                onTap: () => setState(() {
                  _qfExactBudget = !_qfExactBudget;
                  _page = 1;
                }),
              ),
              _buildQuickChip(
                context,
                label: 'Area Match · $areaCount',
                active: _qfAreaMatch,
                onTap: () => setState(() {
                  _qfAreaMatch = !_qfAreaMatch;
                  _page = 1;
                }),
              ),
              _buildQuickChip(
                context,
                label: 'Unassigned · $unassCount',
                active: _qfUnassigned,
                onTap: () => setState(() {
                  _qfUnassigned = !_qfUnassigned;
                  _page = 1;
                }),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: _clearAllFilters,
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

  Widget _buildQuickChip(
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

  Widget _buildTable(BuildContext context, List<PropertyMatchedLead> rows) {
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
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 11),
                    decoration: BoxDecoration(
                      color: PvTokens.isDark(context)
                          ? const Color(0xFF1E293B)
                          : const Color(0xFFF8FAFC),
                      border: Border(
                        bottom: BorderSide(color: PvTokens.line(context)),
                      ),
                    ),
                    child: Row(
                      children: [
                        _th('LEAD', flex: 28),
                        _th('REQUIREMENT · SOURCE', flex: 26),
                        _th('BUDGET', flex: 14),
                        _th('ASSIGNED TO', flex: 16),
                        _th('STAGE', flex: 10),
                        _th('CREATED', flex: 9),
                        const SizedBox(width: 68),
                      ],
                    ),
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 44),
                      child: Center(
                        child: Text(
                          'No leads match this property’s criteria.',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: PvTokens.muted(context),
                          ),
                        ),
                      ),
                    )
                  else
                    ...rows.map((m) => _buildRow(context, m)),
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

  Widget _buildRow(BuildContext context, PropertyMatchedLead m) {
    final r = m.requirement;
    final initials = _initials(r.clientName);
    final assignee = (r.assigneeName ?? '').trim();
    final budText = _formatBudgetRange(r.minBudget, r.maxBudget);
    final stageStyle = _stageColors(m.stageBucket);

    return InkWell(
      onTap: () {
        Navigator.of(context).pop();
        context.go('/requirements?leadId=${Uri.encodeComponent(r.id)}');
      },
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
            // LEAD
            Expanded(
              flex: 28,
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: PvTokens.isDark(context)
                          ? const Color(0xFF312E81)
                          : const Color(0xFFEEF2FF),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      initials,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: PvTokens.isDark(context)
                            ? const Color(0xFFA5B4FC)
                            : const Color(0xFF4338CA),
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
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              r.clientMobile,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: PvTokens.muted(context),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: PvTokens.isDark(context)
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                '${m.score}% match',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: PvTokens.emeraldPillText(context),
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
            // REQUIREMENT · SOURCE
            Expanded(
              flex: 26,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      if ((r.configurationName ?? '').trim().isNotEmpty)
                        _miniChip(context, r.configurationName!.trim()),
                      _miniChip(
                        context,
                        r.areaNames.isNotEmpty
                            ? r.areaNames.first
                            : 'Any area',
                      ),
                    ],
                  ),
                  if ((r.leadSource ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      r.leadSource!.trim(),
                      style: TextStyle(
                        fontSize: 11,
                        color: PvTokens.muted(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            // BUDGET
            Expanded(
              flex: 14,
              child: Text(
                budText,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PvTokens.ink(context),
                ),
              ),
            ),
            // ASSIGNED TO
            Expanded(
              flex: 16,
              child: assignee.isNotEmpty
                  ? Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: PvTokens.isDark(context)
                                ? const Color(0xFF1E293B)
                                : const Color(0xFFF1F5F9),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _initials(assignee),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: PvTokens.ink2(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            assignee,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: PvTokens.ink(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'Unassigned',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFB45309),
                        ),
                      ),
                    ),
            ),
            // STAGE
            Expanded(
              flex: 10,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: stageStyle.bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    m.stageBucket,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: stageStyle.fg,
                    ),
                  ),
                ),
              ),
            ),
            // CREATED
            Expanded(
              flex: 9,
              child: Text(
                DateFormat('dd MMM').format(r.createdAt),
                style: TextStyle(
                  fontSize: 12,
                  color: PvTokens.muted(context),
                ),
              ),
            ),
            // ACTIONS
            SizedBox(
              width: 68,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  InkWell(
                    onTap: () => _callLead(r.clientMobile),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: PvTokens.line(context)),
                      ),
                      child: Icon(Icons.phone_outlined,
                          size: 15, color: PvTokens.ink2(context)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.chevron_right_rounded,
                      size: 18, color: PvTokens.muted(context)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniChip(BuildContext context, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: PvTokens.isDark(context)
            ? const Color(0xFF1E293B)
            : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: PvTokens.ink2(context),
        ),
      ),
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
            'Showing $fromNum–$endIdx of $total leads',
            style: TextStyle(fontSize: 12.5, color: PvTokens.muted(context)),
          ),
        ),
        SizedBox(
          width: 78,
          child: NwDropdownField<int>(
            value: _perPage,
            showSearch: false,
            options: const [20, 50, 100]
                .map((v) => NwDropdownOption<int>(value: v, label: '$v'))
                .toList(),
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  _perPage = v;
                  _page = 1;
                });
              }
            },
          ),
        ),
        const SizedBox(width: 10),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: PvTokens.line(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _pagerBtn(
                context,
                icon: Icons.chevron_left_rounded,
                enabled: currentPage > 1,
                onTap: () => setState(() => _page = currentPage - 1),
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
              _pagerBtn(
                context,
                icon: Icons.chevron_right_rounded,
                enabled: currentPage < totalPages,
                onTap: () => setState(() => _page = currentPage + 1),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pagerBtn(
    BuildContext context, {
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        child: Icon(
          icon,
          size: 16,
          color: enabled
              ? PvTokens.ink2(context)
              : PvTokens.muted(context).withValues(alpha: 0.4),
        ),
      ),
    );
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (name.trim().length >= 2) {
      return name.trim().substring(0, 2).toUpperCase();
    }
    return 'LD';
  }

  ({Color bg, Color fg}) _stageColors(String bucket) {
    switch (bucket) {
      case 'Interested':
        return (bg: const Color(0xFFDCFCE7), fg: const Color(0xFF047857));
      case 'Follow-up':
        return (bg: const Color(0xFFE0F2FE), fg: const Color(0xFF0369A1));
      case 'Won':
        return (bg: const Color(0xFFECFDF5), fg: const Color(0xFF059669));
      case 'Rejected':
        return (bg: const Color(0xFFFEE2E2), fg: const Color(0xFFDC2626));
      default:
        return (bg: const Color(0xFFF1F5F9), fg: const Color(0xFF475569));
    }
  }
}
