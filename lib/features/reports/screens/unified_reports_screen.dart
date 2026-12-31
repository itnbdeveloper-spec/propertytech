import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/api/dio_client.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/utils/file_downloader.dart';

class UnifiedReportsScreen extends StatefulWidget {
  final String initialDomain; // 'leads' | 'properties'
  final String initialTab; // 'ov' | 'sales' | 'tele' | 'src' | 'prop'

  const UnifiedReportsScreen({
    super.key,
    this.initialDomain = 'leads',
    this.initialTab = 'ov',
  });

  @override
  State<UnifiedReportsScreen> createState() => _UnifiedReportsScreenState();
}

class _UnifiedReportsScreenState extends State<UnifiedReportsScreen> {
  late String _domain;
  late String _activeTab;
  String _period = 'month'; // 'week' | 'month' | 'quarter' | 'year' | 'all'
  String _leadBiz = 'both'; // 'rent' | 'resale' | 'both'
  String _propBiz = 'rent'; // 'rent' | 'resale' | 'sale' | 'all'

  bool _isLoading = true;
  String? _error;
  Map<String, dynamic> _data = const {};

  @override
  void initState() {
    super.initState();
    _domain = widget.initialDomain;
    _activeTab = widget.initialTab;
    _fetchUnifiedReport();
  }

  @override
  void didUpdateWidget(UnifiedReportsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialDomain != widget.initialDomain ||
        oldWidget.initialTab != widget.initialTab) {
      setState(() {
        _domain = widget.initialDomain;
        _activeTab = widget.initialTab;
      });
      _fetchUnifiedReport();
    }
  }

  String get _currentBiz => _domain == 'properties' ? _propBiz : _leadBiz;

  Future<void> _fetchUnifiedReport() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final res = await DioClient.dio.get(
        '/reports/unified',
        queryParameters: {
          'period': _period,
          'businessType': _currentBiz,
        },
      );
      final body = res.data;
      if (!mounted) return;
      if (body is Map && body['data'] is Map) {
        setState(() {
          _data = Map<String, dynamic>.from(body['data'] as Map);
          _isLoading = false;
        });
      } else {
        setState(() {
          _data = const {};
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Failed to load reports from database. Please try again.';
        _isLoading = false;
      });
    }
  }

  void _exportCsv() {
    final rows = <List<String>>[];
    if (_activeTab == 'sales') {
      rows.add(['Salesperson', 'Leads', 'Contacted', 'Site visits', 'Deals won', 'Conversion %', 'Overdue']);
      final list = List<Map<String, dynamic>>.from((_data['sales']?['leaderboard'] as List?) ?? const []);
      for (final s in list) {
        rows.add([
          '${s['name'] ?? ''}',
          '${s['leads'] ?? 0}',
          '${s['contacted'] ?? 0}',
          '${s['site_visits'] ?? 0}',
          '${s['deals_won'] ?? 0}',
          '${s['conversion_rate'] ?? 0}%',
          '${s['overdue'] ?? 0}',
        ]);
      }
    } else if (_activeTab == 'tele') {
      rows.add(['Telecaller', 'Calls', 'Connected', 'Interested', 'Could not reach', 'Passed to sales', 'Interest rate %']);
      final list = List<Map<String, dynamic>>.from((_data['telecallers']?['team'] as List?) ?? const []);
      for (final t in list) {
        rows.add([
          '${t['name'] ?? ''}',
          '${t['calls'] ?? 0}',
          '${t['connected'] ?? 0}',
          '${t['interested'] ?? 0}',
          '${t['cnr'] ?? 0}',
          '${t['passed_to_sales'] ?? 0}',
          '${t['interest_rate'] ?? 0}%',
        ]);
      }
    } else if (_activeTab == 'src') {
      rows.add(['Source', 'Leads', 'Contacted', 'Site visits', 'Won', 'Conversion %', 'Genuine %']);
      final list = List<Map<String, dynamic>>.from((_data['sources']?['comparison'] as List?) ?? const []);
      for (final s in list) {
        rows.add([
          '${s['source'] ?? ''}',
          '${s['leads'] ?? 0}',
          '${s['contacted'] ?? 0}',
          '${s['site_visits'] ?? 0}',
          '${s['won'] ?? 0}',
          '${s['conversion_rate'] ?? 0}%',
          '${s['genuine_pct'] ?? 0}%',
        ]);
      }
    } else if (_activeTab == 'prop') {
      rows.add(['Status', 'Count']);
      final list = List<Map<String, dynamic>>.from((_data['properties']?['by_status'] as List?) ?? const []);
      for (final s in list) {
        rows.add(['${s['status_name'] ?? ''}', '${s['cnt'] ?? 0}']);
      }
    } else {
      rows.add(['Stage', 'Count']);
      final list = List<Map<String, dynamic>>.from((_data['overview']?['funnel'] as List?) ?? const []);
      for (final f in list) {
        rows.add(['${f['label'] ?? ''}', '${f['count'] ?? 0}']);
      }
    }
    final csv = rows.map((r) => r.map((c) => '"${c.replaceAll('"', '""')}"').join(',')).join('\n');
    FileDownloader.download(
      utf8.encode(csv),
      'propkart_reports_${_activeTab}_${_period}_$_currentBiz.csv',
    );
  }

  String _formatInrCompact(num val) {
    if (val >= 10000000) return '₹${(val / 10000000).toStringAsFixed(2)}Cr';
    if (val >= 100000) return '₹${(val / 100000).toStringAsFixed(2)}L';
    if (val >= 1000) return '₹${(val / 1000).toStringAsFixed(0)}K';
    return '₹${val.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompact = MediaQuery.sizeOf(context).width < 1050;

    return Scaffold(
      backgroundColor: CRMColors.backgroundOf(context),
      body: RefreshIndicator(
        onRefresh: _fetchUnifiedReport,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            isCompact ? 16 : 24,
            isCompact ? 14 : 20,
            isCompact ? 16 : 24,
            32,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeader(context, isDark, isCompact),
              const SizedBox(height: 16),
              _buildSubTabsBar(context, isDark),
              const SizedBox(height: 16),
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _buildErrorBanner(context, isDark)
              else ...[
                if (_domain == 'properties' || _activeTab == 'prop')
                  _buildPropertiesTab(context, isDark)
                else if (_activeTab == 'sales')
                  _buildSalesTab(context, isDark)
                else if (_activeTab == 'tele')
                  _buildTelecallersTab(context, isDark)
                else if (_activeTab == 'src')
                  _buildSourcesTab(context, isDark)
                else
                  _buildOverviewTab(context, isDark),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark, bool isCompact) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Reports',
          style: AppShellTokens.inter(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppShellTokens.textPrimary(isDark),
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'How your business is doing — in plain numbers. Every chart says what it means.',
          style: AppShellTokens.inter(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
      ],
    );

    final periodSeg = _buildSegmented(
      isDark: isDark,
      value: _period,
      options: const [
        ('week', 'This week'),
        ('month', 'This month'),
        ('quarter', 'Last 3 months'),
        ('year', 'This year'),
        ('all', 'All time'),
      ],
      onChanged: (v) {
        setState(() => _period = v);
        _fetchUnifiedReport();
      },
    );

    final bizSeg = _domain == 'properties'
        ? _buildSegmented(
            isDark: isDark,
            value: _propBiz,
            options: const [
              ('rent', 'Rent'),
              ('resale', 'Re-sale'),
              ('sale', 'Sale'),
              ('all', 'All'),
            ],
            onChanged: (v) {
              setState(() => _propBiz = v);
              _fetchUnifiedReport();
            },
          )
        : _buildSegmented(
            isDark: isDark,
            value: _leadBiz,
            options: const [
              ('rent', 'Rent'),
              ('resale', 'Re-sale'),
              ('both', 'Both'),
            ],
            onChanged: (v) {
              setState(() => _leadBiz = v);
              _fetchUnifiedReport();
            },
          );

    final exportBtn = InkWell(
      onTap: _exportCsv,
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppShellTokens.surface(isDark),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: AppShellTokens.border(isDark)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.download_rounded, size: 15, color: AppShellTokens.textPrimary(isDark)),
            const SizedBox(width: 6),
            Text(
              'Export',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
          ],
        ),
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [periodSeg, bizSeg, exportBtn],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 12),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [periodSeg, bizSeg, exportBtn],
        ),
      ],
    );
  }

  Widget _buildSegmented({
    required bool isDark,
    required String value,
    required List<(String, String)> options,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: options.map((opt) {
          final selected = opt.$1 == value;
          return InkWell(
            onTap: () => onChanged(opt.$1),
            borderRadius: BorderRadius.circular(7),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? AppShellTokens.surface(isDark) : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        ),
                      ]
                    : null,
              ),
              child: Text(
                opt.$2,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  color: selected
                      ? AppShellTokens.textPrimary(isDark)
                      : AppShellTokens.textMuted(isDark),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSubTabsBar(BuildContext context, bool isDark) {
    final primary = AppShellTokens.emerald;
    final propTabs = Map<String, dynamic>.from((_data['properties']?['tabs'] as Map?) ?? const {});

    final tabs = _domain == 'properties'
        ? [
            ('rent', 'Rent (${propTabs['rent'] ?? 0})'),
            ('resale', 'Re-sale (${propTabs['resale'] ?? 0})'),
            ('sale', 'Sale (${propTabs['sale'] ?? 0})'),
            ('all', 'All (${propTabs['all'] ?? 0})'),
          ]
        : const [
            ('ov', 'Overview'),
            ('sales', 'Sales team'),
            ('tele', 'Telecallers'),
            ('src', 'Lead sources'),
          ];

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppShellTokens.border(isDark))),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: tabs.map((t) {
            final isOn = _domain == 'properties' ? _propBiz == t.$1 : _activeTab == t.$1;
            return InkWell(
              onTap: () {
                if (_domain == 'properties') {
                  setState(() => _propBiz = t.$1);
                  _fetchUnifiedReport();
                } else {
                  setState(() => _activeTab = t.$1);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: isOn ? primary : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  t.$2,
                  style: AppShellTokens.inter(
                    fontSize: 13.5,
                    fontWeight: isOn ? FontWeight.w600 : FontWeight.w500,
                    color: isOn ? primary : AppShellTokens.textMuted(isDark),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3A1E2A) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFCA5A5)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFDC2626)),
          const SizedBox(width: 10),
          Expanded(child: Text(_error!, style: const TextStyle(fontSize: 13))),
          TextButton(onPressed: _fetchUnifiedReport, child: const Text('Retry')),
        ],
      ),
    );
  }

  Widget _buildKpiGrid(bool isDark, List<({String label, String value, String delta, bool up, String desc})> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 1000 ? items.length.clamp(1, 6) : (w >= 650 ? 3 : 2);
        const gap = 12.0;
        final cardW = (w - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: items.map((k) {
            return SizedBox(
              width: cardW,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppShellTokens.surface(isDark),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppShellTokens.border(isDark)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      k.label,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      k.value,
                      style: AppShellTokens.inter(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: AppShellTokens.textPrimary(isDark),
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${k.up ? '▲' : '▼'} ${k.delta}',
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: k.up ? const Color(0xFF16A34A) : const Color(0xFFDC2626),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      k.desc,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildCard({
    required bool isDark,
    required String title,
    String? subtitle,
    Widget? right,
    required Widget body,
    String? helpText,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppShellTokens.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (right != null) right,
              ],
            ),
          ),
          body,
          if (helpText != null)
            Container(
              margin: const EdgeInsets.fromLTRB(18, 4, 18, 14),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F1629) : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '💡 $helpText',
                style: AppShellTokens.inter(
                  fontSize: 11.5,
                  color: isDark ? AppShellTokens.darkInk : const Color(0xFF374151),
                  height: 1.5,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── TAB 1: OVERVIEW (#ov) ───────────────────────────────────────────
  Widget _buildOverviewTab(BuildContext context, bool isDark) {
    final ov = Map<String, dynamic>.from((_data['overview'] as Map?) ?? const {});
    final kpis = Map<String, dynamic>.from((ov['kpis'] as Map?) ?? const {});
    final funnel = List<Map<String, dynamic>>.from((ov['funnel'] as List?) ?? const []);
    final attention = Map<String, dynamic>.from((ov['attention'] as Map?) ?? const {});
    final weekly = List<Map<String, dynamic>>.from((ov['weekly'] as List?) ?? const []);
    final sourcesList = List<Map<String, dynamic>>.from((_data['sources']?['comparison'] as List?) ?? const []);

    final newLeads = (kpis['new_leads'] ?? 0) as num;
    final newDelta = (kpis['new_leads_delta'] ?? 0) as num;
    final followups = (kpis['followups'] ?? 0) as num;
    final followupsDelta = (kpis['followups_delta'] ?? 0) as num;
    final interested = (kpis['interested'] ?? 0) as num;
    final interestedDelta = (kpis['interested_delta'] ?? 0) as num;
    final visits = (kpis['site_visit_done'] ?? 0) as num;
    final visitsDelta = (kpis['site_visits_delta'] ?? 0) as num;
    final won = (kpis['won'] ?? 0) as num;
    final wonDelta = (kpis['won_delta'] ?? 0) as num;
    final rejected = (kpis['rejected'] ?? 0) as num;
    final rejectedDelta = (kpis['rejected_delta'] ?? 0) as num;

    final maxFunnel = funnel.isNotEmpty ? ((funnel.first['count'] ?? 1) as num).clamp(1, 1 << 30) : 1;

    final overdueCount = (attention['overdue_followups'] ?? 0) as num;
    final topOwners = List<Map<String, dynamic>>.from((attention['overdue_top_owners'] as List?) ?? const []);
    final unmappedAreas = (attention['unmapped_areas'] ?? 0) as num;
    final bestSource = sourcesList.isNotEmpty
        ? (sourcesList.reduce((a, b) => ((a['conversion_rate'] ?? 0) as num) >= ((b['conversion_rate'] ?? 0) as num) ? a : b))
        : null;

    final ownersSummary = topOwners.isEmpty
        ? 'Check follow-up queue'
        : topOwners.map((o) => '${o['owner_name']} (${o['cnt']})').join(' and ');

    final attentionItems = [
      (
        icon: '🔴',
        title: '$overdueCount follow-ups are overdue',
        sub: ownersSummary,
        link: 'Open follow-ups →',
        onTap: () => context.go('/requirements?tab=followups&subTab=due'),
      ),
      (
        icon: '🟠',
        title: '$unmappedAreas leads have no mapped area',
        sub: 'They can’t be matched to properties until the area is fixed',
        link: 'Fix areas →',
        onTap: () => context.go('/settings'),
      ),
      (
        icon: '🟢',
        title: bestSource != null
            ? '${bestSource['source']} leads convert best (${bestSource['conversion_rate']}%)'
            : 'Lead source breakdown ready',
        sub: 'Compare conversion across Meta, Housing, Webhook & Manual',
        link: 'See sources →',
        onTap: () => setState(() => _activeTab = 'src'),
      ),
    ];

    final isWide = MediaQuery.sizeOf(context).width >= 980;

    final funnelCard = _buildCard(
      isDark: isDark,
      title: 'Lead funnel',
      subtitle: 'Where leads stop moving forward',
      helpText: 'How to read: each bar is how many leads reached that step. The red % shows where most leads drop out — that is where your team should focus.',
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
        child: Column(
          children: List.generate(funnel.length, (i) {
            final row = funnel[i];
            final cnt = (row['count'] ?? 0) as num;
            final prevCnt = i > 0 ? ((funnel[i - 1]['count'] ?? 0) as num) : cnt;
            final drop = (i > 0 && prevCnt > 0) ? ((1 - (cnt / prevCnt)) * 100).round().clamp(0, 100) : 0;
            final pct = (cnt / maxFunnel).clamp(0.0, 1.0);
            final opacity = (1.0 - i * 0.1).clamp(0.45, 1.0);

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  SizedBox(
                    width: 140,
                    child: Text(
                      '${row['label'] ?? ''}',
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 30,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF18213B) : const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          FractionallySizedBox(
                            widthFactor: pct > 0 ? pct.clamp(0.06, 1.0) : 0.0,
                            child: Container(
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppShellTokens.emerald2.withValues(alpha: opacity),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              '$cnt',
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: pct > 0.06 ? Colors.white : AppShellTokens.textPrimary(isDark),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 90,
                    child: Text(
                      i == 0 ? 'start' : '$drop% dropped',
                      textAlign: TextAlign.right,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        fontWeight: drop > 45 ? FontWeight.w600 : FontWeight.w400,
                        color: drop > 45 ? const Color(0xFFDC2626) : AppShellTokens.textMuted(isDark),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ),
    );

    final attentionCard = _buildCard(
      isDark: isDark,
      title: 'What needs attention',
      subtitle: 'Picked from current numbers',
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
        child: Column(
          children: attentionItems.map((a) {
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppShellTokens.border(isDark)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.icon, style: const TextStyle(fontSize: 15)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.title,
                          style: AppShellTokens.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppShellTokens.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          a.sub,
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: a.onTap,
                    child: Text(
                      a.link,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppShellTokens.emerald,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );

    final maxWeekTotal = weekly.fold<num>(1, (mx, w) {
      final t = (w['reached_sales'] ?? 0) + (w['interested'] ?? 0) + (w['contacted_only'] ?? 0);
      return t > mx ? t : mx;
    });

    final weeklyCard = _buildCard(
      isDark: isDark,
      title: 'Leads week by week',
      subtitle: 'New leads split by what happened to them',
      right: Wrap(
        spacing: 12,
        children: [
          _legendDot('Reached sales', const Color(0xFF047857), isDark),
          _legendDot('Interested', const Color(0xFF34D399), isDark),
          _legendDot('Contacted only', const Color(0xFFA7F3D0), isDark),
        ],
      ),
      helpText: 'How to read: the full bar is all new leads in that week. Dark green reached sales, light green were interested, pale green were only contacted.',
      body: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
        child: weekly.isEmpty
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text('No weekly activity in this window.', style: TextStyle(color: AppShellTokens.textMuted(isDark))),
                ),
              )
            : SizedBox(
                height: 170,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: weekly.map((w) {
                    final s1 = (w['reached_sales'] ?? 0) as num;
                    final s2 = (w['interested'] ?? 0) as num;
                    final s3 = (w['contacted_only'] ?? 0) as num;
                    final total = s1 + s2 + s3;
                    final barH = total > 0 ? (total / maxWeekTotal * 120).clamp(12.0, 120.0) : 4.0;
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            '$total',
                            style: AppShellTokens.inter(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                            child: SizedBox(
                              width: 42,
                              height: barH,
                              child: total == 0
                                  ? Container(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE5E7EB))
                                  : Column(
                                      children: [
                                        if (s3 > 0)
                                          Expanded(
                                            flex: s3.toInt().clamp(1, 9999),
                                            child: Container(color: const Color(0xFFA7F3D0)),
                                          ),
                                        if (s2 > 0)
                                          Expanded(
                                            flex: s2.toInt().clamp(1, 9999),
                                            child: Container(color: const Color(0xFF34D399)),
                                          ),
                                        if (s1 > 0)
                                          Expanded(
                                            flex: s1.toInt().clamp(1, 9999),
                                            child: Container(color: const Color(0xFF047857)),
                                          ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${w['label'] ?? ''}',
                            style: AppShellTokens.inter(fontSize: 11, color: AppShellTokens.textMuted(isDark)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKpiGrid(isDark, [
          (
            label: 'New leads',
            value: '$newLeads',
            delta: '${newDelta >= 0 ? '+' : ''}$newDelta% vs last period',
            up: newDelta >= 0,
            desc: 'Total incoming leads',
          ),
          (
            label: 'Follow ups',
            value: '$followups',
            delta: '${followupsDelta >= 0 ? '+' : ''}$followupsDelta% vs last period',
            up: followupsDelta >= 0,
            desc: 'Scheduled & pending follow-ups',
          ),
          (
            label: 'Interested',
            value: '$interested',
            delta: '${interestedDelta >= 0 ? '+' : ''}$interestedDelta% vs last period',
            up: interestedDelta >= 0,
            desc: 'Qualified interested leads',
          ),
          (
            label: 'Site visit done',
            value: '$visits',
            delta: '${visitsDelta >= 0 ? '+' : ''}$visitsDelta% vs last period',
            up: visitsDelta >= 0,
            desc: 'Clients who saw a property',
          ),
          (
            label: 'Won',
            value: '$won',
            delta: '${wonDelta >= 0 ? '+' : ''}$wonDelta% vs last period',
            up: wonDelta >= 0,
            desc: 'Deals closed',
          ),
          (
            label: 'Rejected',
            value: '$rejected',
            delta: '${rejectedDelta >= 0 ? '+' : ''}$rejectedDelta% vs last period',
            up: rejectedDelta <= 0,
            desc: 'Rejected or closed lost',
          ),
        ]),
        const SizedBox(height: 16),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 14, child: funnelCard),
              const SizedBox(width: 16),
              Expanded(flex: 10, child: attentionCard),
            ],
          )
        else ...[
          funnelCard,
          const SizedBox(height: 16),
          attentionCard,
        ],
        const SizedBox(height: 16),
        weeklyCard,
      ],
    );
  }

  Widget _legendDot(String label, Color color, bool isDark) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 5),
        Text(label, style: AppShellTokens.inter(fontSize: 11.5, color: AppShellTokens.textMuted(isDark))),
      ],
    );
  }

  // ── TAB 2: SALES TEAM (#sales) ──────────────────────────────────────
  Widget _buildSalesTab(BuildContext context, bool isDark) {
    final leaderboard = List<Map<String, dynamic>>.from((_data['sales']?['leaderboard'] as List?) ?? const []);
    final totalLeads = leaderboard.fold<num>(0, (s, r) => s + (r['leads'] ?? 0));
    final totalVisits = leaderboard.fold<num>(0, (s, r) => s + (r['site_visits'] ?? 0));
    final totalWon = leaderboard.fold<num>(0, (s, r) => s + (r['deals_won'] ?? 0));
    final totalOverdue = leaderboard.fold<num>(0, (s, r) => s + (r['overdue'] ?? 0));
    final conv = totalLeads > 0 ? ((totalWon / totalLeads) * 100).toStringAsFixed(1) : '0.0';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKpiGrid(isDark, [
          (label: 'Leads with sales', value: '$totalLeads', delta: '${leaderboard.length} active', up: true, desc: 'Assigned to salespeople'),
          (label: 'Site visits', value: '$totalVisits', delta: 'Completed', up: true, desc: 'Done by the sales team'),
          (label: 'Deals won', value: '$totalWon', delta: '$conv% conv.', up: true, desc: 'Closed this period'),
          (label: 'Conversion rate', value: '$conv%', delta: 'Lead → deal', up: true, desc: 'Team average conversion'),
          (label: 'Overdue follow-ups', value: '$totalOverdue', delta: totalOverdue > 0 ? 'Needs attention' : 'On track', up: totalOverdue == 0, desc: 'Calls or visits not done on time'),
        ]),
        const SizedBox(height: 16),
        _buildCard(
          isDark: isDark,
          title: 'Salesperson leaderboard',
          subtitle: 'Ranked by conversion (lead → deal)',
          helpText: 'How to read: conversion = deals won ÷ leads. Many overdue follow-ups usually means too many leads for one person — rebalance in Lead Allocation.',
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(isDark ? const Color(0xFF0F1629) : const Color(0xFFF9FAFB)),
              columns: const [
                DataColumn(label: Text('#')),
                DataColumn(label: Text('SALESPERSON')),
                DataColumn(label: Text('LEADS'), numeric: true),
                DataColumn(label: Text('CONTACTED'), numeric: true),
                DataColumn(label: Text('SITE VISITS'), numeric: true),
                DataColumn(label: Text('DEALS WON'), numeric: true),
                DataColumn(label: Text('CONVERSION'), numeric: true),
                DataColumn(label: Text('OVERDUE'), numeric: true),
              ],
              rows: List.generate(leaderboard.length, (i) {
                final s = leaderboard[i];
                final name = '${s['name'] ?? 'Sales'}';
                final cv = (s['conversion_rate'] ?? 0) as num;
                final overdue = (s['overdue'] ?? 0) as num;
                return DataRow(cells: [
                  DataCell(Text('#${i + 1}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppShellTokens.textMuted(isDark)))),
                  DataCell(Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: AppShellTokens.emeraldBg,
                        child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'S', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppShellTokens.emerald)),
                      ),
                      const SizedBox(width: 8),
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ],
                  )),
                  DataCell(Text('${s['leads'] ?? 0}')),
                  DataCell(Text('${s['contacted'] ?? 0}')),
                  DataCell(Text('${s['site_visits'] ?? 0}')),
                  DataCell(Text('${s['deals_won'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 6,
                        decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE5E7EB), borderRadius: BorderRadius.circular(999)),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: (cv / 25).clamp(0.0, 1.0),
                          child: Container(decoration: BoxDecoration(color: AppShellTokens.emerald2, borderRadius: BorderRadius.circular(999))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$cv%', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  )),
                  DataCell(Text(
                    '$overdue',
                    style: TextStyle(fontWeight: FontWeight.w600, color: overdue > 5 ? const Color(0xFFDC2626) : null),
                  )),
                ]);
              }),
            ),
          ),
        ),
      ],
    );
  }

  // ── TAB 3: TELECALLERS (#tele) ──────────────────────────────────────
  Widget _buildTelecallersTab(BuildContext context, bool isDark) {
    final team = List<Map<String, dynamic>>.from((_data['telecallers']?['team'] as List?) ?? const []);
    final calls = team.fold<num>(0, (s, r) => s + (r['calls'] ?? 0));
    final connected = team.fold<num>(0, (s, r) => s + (r['connected'] ?? 0));
    final interested = team.fold<num>(0, (s, r) => s + (r['interested'] ?? 0));
    final cnr = team.fold<num>(0, (s, r) => s + (r['cnr'] ?? 0));
    final passed = team.fold<num>(0, (s, r) => s + (r['passed_to_sales'] ?? 0));
    final cb = team.fold<num>(0, (s, r) => s + (r['callback'] ?? 0));
    final ni = team.fold<num>(0, (s, r) => s + (r['not_interested'] ?? 0));
    final totalOut = (interested + ni + cb + cnr).clamp(1, 1 << 30);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKpiGrid(isDark, [
          (label: 'Calls made', value: '$calls', delta: '${team.length} telecallers', up: true, desc: 'Handled by telecallers'),
          (label: 'Connected', value: '$connected', delta: '${calls > 0 ? ((connected / calls) * 100).round() : 0}% pick-up', up: true, desc: 'Client picked up'),
          (label: 'Interested', value: '$interested', delta: 'Qualified leads', up: true, desc: 'Wanted to see properties'),
          (label: 'Could not reach', value: '$cnr', delta: 'CNR leads', up: cnr == 0, desc: 'No answer after tries'),
          (label: 'Passed to sales', value: '$passed', delta: 'Handed over', up: true, desc: 'Sent on to a salesperson'),
        ]),
        const SizedBox(height: 16),
        _buildCard(
          isDark: isDark,
          title: 'Telecaller performance',
          subtitle: 'What happened on each call',
          helpText: 'How to read: interest rate = interested ÷ connected calls. If “Could not reach” is high, try calling at a different time or send a WhatsApp first.',
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(isDark ? const Color(0xFF0F1629) : const Color(0xFFF9FAFB)),
              columns: const [
                DataColumn(label: Text('TELECALLER')),
                DataColumn(label: Text('CALLS'), numeric: true),
                DataColumn(label: Text('CONNECTED'), numeric: true),
                DataColumn(label: Text('INTERESTED'), numeric: true),
                DataColumn(label: Text('COULD NOT REACH'), numeric: true),
                DataColumn(label: Text('PASSED TO SALES'), numeric: true),
                DataColumn(label: Text('INTEREST RATE'), numeric: true),
              ],
              rows: team.map((t) {
                final name = '${t['name'] ?? 'Telecaller'}';
                return DataRow(cells: [
                  DataCell(Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: const Color(0xFFF5F3FF),
                        child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'T', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF6D28D9))),
                      ),
                      const SizedBox(width: 8),
                      Text(name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ],
                  )),
                  DataCell(Text('${t['calls'] ?? 0}')),
                  DataCell(Text('${t['connected'] ?? 0}')),
                  DataCell(Text('${t['interested'] ?? 0}', style: const TextStyle(color: Color(0xFF16A34A), fontWeight: FontWeight.w700))),
                  DataCell(Text('${t['cnr'] ?? 0}', style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w700))),
                  DataCell(Text('${t['passed_to_sales'] ?? 0}')),
                  DataCell(Text('${t['interest_rate'] ?? 0}% of connected', style: const TextStyle(fontWeight: FontWeight.w700))),
                ]);
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildCard(
          isDark: isDark,
          title: 'Call outcomes',
          subtitle: 'Share of every call outcome recorded',
          body: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
            child: Column(
              children: [
                ('Interested', interested, const Color(0xFF16A34A)),
                ('Not interested', ni, const Color(0xFF94A3B8)),
                ('Callback later', cb, const Color(0xFFF59E0B)),
                ('Could not reach', cnr, const Color(0xFFEF4444)),
              ].map((o) {
                final pct = ((o.$2 / totalOut) * 100).round();
                return _horizontalBarRow(
                  isDark: isDark,
                  label: o.$1,
                  ratio: (o.$2 / totalOut).clamp(0.0, 1.0),
                  color: o.$3,
                  trailing: '${o.$2} calls · $pct%',
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  // ── TAB 4: LEAD SOURCES (#src) ──────────────────────────────────────
  Widget _buildSourcesTab(BuildContext context, bool isDark) {
    final sources = List<Map<String, dynamic>>.from((_data['sources']?['comparison'] as List?) ?? const []);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildCard(
          isDark: isDark,
          title: 'Lead sources compared',
          subtitle: 'Which source brings leads that actually close',
          helpText: 'How to read: compare lead volume against actual conversion rate to invest in the highest-converting sources.',
          body: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(isDark ? const Color(0xFF0F1629) : const Color(0xFFF9FAFB)),
              columns: const [
                DataColumn(label: Text('SOURCE')),
                DataColumn(label: Text('LEADS'), numeric: true),
                DataColumn(label: Text('CONTACTED'), numeric: true),
                DataColumn(label: Text('SITE VISITS'), numeric: true),
                DataColumn(label: Text('WON'), numeric: true),
                DataColumn(label: Text('CONVERSION'), numeric: true),
                DataColumn(label: Text('GENUINE'), numeric: true),
              ],
              rows: sources.map((s) {
                final srcName = '${s['source'] ?? 'Manual'}';
                final cv = (s['conversion_rate'] ?? 0) as num;
                return DataRow(cells: [
                  DataCell(
                    InkWell(
                      onTap: () {
                        final lower = srcName.toLowerCase();
                        if (lower == 'meta') context.go('/campaign/meta');
                        else if (lower == 'housing') context.go('/campaign/housing');
                        else context.go('/campaign/sources');
                      },
                      child: Text(srcName, style: TextStyle(fontWeight: FontWeight.w700, color: AppShellTokens.emerald)),
                    ),
                  ),
                  DataCell(Text('${s['leads'] ?? 0}')),
                  DataCell(Text('${s['contacted'] ?? 0}')),
                  DataCell(Text('${s['site_visits'] ?? 0}')),
                  DataCell(Text('${s['won'] ?? 0}', style: const TextStyle(fontWeight: FontWeight.w700))),
                  DataCell(Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 56,
                        height: 6,
                        decoration: BoxDecoration(color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE5E7EB), borderRadius: BorderRadius.circular(999)),
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: (cv / 20).clamp(0.0, 1.0),
                          child: Container(decoration: BoxDecoration(color: AppShellTokens.emerald2, borderRadius: BorderRadius.circular(999))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('$cv%', style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  )),
                  DataCell(Text('${s['genuine_pct'] ?? 0}%')),
                ]);
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 16),
        _buildCard(
          isDark: isDark,
          title: 'Lead quality by source',
          subtitle: 'Share of leads that were genuine and reachable',
          body: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
            child: Column(
              children: sources.map((s) {
                final g = (s['genuine_pct'] ?? 0) as num;
                return _horizontalBarRow(
                  isDark: isDark,
                  label: '${s['source'] ?? ''}',
                  ratio: (g / 100).clamp(0.0, 1.0),
                  color: const Color(0xFF10B981),
                  trailing: '$g% genuine',
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  // ── TAB 5: PROPERTIES (#prop) ───────────────────────────────────────
  Widget _buildPropertiesTab(BuildContext context, bool isDark) {
    final prop = Map<String, dynamic>.from((_data['properties'] as Map?) ?? const {});
    final kpis = Map<String, dynamic>.from((prop['kpis'] as Map?) ?? const {});
    final supplyDemand = List<Map<String, dynamic>>.from((prop['supply_vs_demand'] as List?) ?? const []);
    final byStatus = List<Map<String, dynamic>>.from((prop['by_status'] as List?) ?? const []);

    final avail = kpis['available_now'] ?? 0;
    final added = kpis['added_in_period'] ?? 0;
    final closed = kpis['closed_out'] ?? 0;
    final avgDays = kpis['avg_days_to_close'] ?? 0;
    final noPhotos = kpis['without_photos'] ?? 0;

    final maxSd = supplyDemand.fold<num>(1, (mx, r) {
      final a = (r['available_properties'] ?? 0) as num;
      final d = (r['leads_asking'] ?? 0) as num;
      final m = a > d ? a : d;
      return m > mx ? m : mx;
    });
    final totalStatus = byStatus.fold<num>(1, (s, r) => s + ((r['cnt'] ?? 0) as num));

    final isSaleType = _propBiz == 'sale' || _propBiz == 'resale';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildKpiGrid(isDark, [
          (label: 'Available now', value: '$avail', delta: 'Ready to show', up: true, desc: 'Ready to show to clients'),
          (label: 'Added', value: '$added', delta: 'In selected period', up: true, desc: 'New listings this period'),
          (label: isSaleType ? 'Sold out' : 'Rented / Closed', value: '$closed', delta: 'Closed deals', up: true, desc: 'Closed through PropKart'),
          (label: isSaleType ? 'Avg days to close' : 'Avg days to rent', value: '$avgDays days', delta: 'Listing → deal', up: true, desc: 'From listing to deal'),
          (label: 'Without photos', value: '$noPhotos', delta: noPhotos == 0 ? 'All ready' : 'Needs photos', up: noPhotos == 0, desc: 'Listings that need photos'),
        ]),
        const SizedBox(height: 16),
        _buildCard(
          isDark: isDark,
          title: 'Supply vs demand by area',
          subtitle: 'Available properties against leads asking for that area',
          helpText: 'How to read: when the orange bar is longer than the green one, more clients want that area than you have homes for — list more properties there.',
          body: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
            child: supplyDemand.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text('No area-level supply/demand data yet.', style: TextStyle(color: AppShellTokens.textMuted(isDark))),
                  )
                : Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const SizedBox(width: 120),
                            Expanded(child: Text('Properties available', style: AppShellTokens.inter(fontSize: 11, color: AppShellTokens.textMuted(isDark)))),
                            const SizedBox(width: 10),
                            Expanded(child: Text('Leads asking', style: AppShellTokens.inter(fontSize: 11, color: AppShellTokens.textMuted(isDark)))),
                          ],
                        ),
                      ),
                      ...supplyDemand.map((r) {
                        final pCnt = (r['available_properties'] ?? 0) as num;
                        final dCnt = (r['leads_asking'] ?? 0) as num;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 120,
                                child: Text(
                                  '${r['area_name'] ?? ''}',
                                  style: AppShellTokens.inter(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppShellTokens.textPrimary(isDark)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Expanded(child: _barWithCount(isDark, pCnt / maxSd, const Color(0xFF047857), '$pCnt')),
                              const SizedBox(width: 10),
                              Expanded(child: _barWithCount(isDark, dCnt / maxSd, const Color(0xFFF59E0B), '$dCnt')),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        _buildCard(
          isDark: isDark,
          title: 'Inventory by status',
          subtitle: '${_propBiz == 'all' ? 'All' : _propBiz.toUpperCase()} listings',
          body: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
            child: byStatus.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text('No properties in this category.', style: TextStyle(color: AppShellTokens.textMuted(isDark))),
                  )
                : Column(
                    children: byStatus.map((s) {
                      final name = '${s['status_name'] ?? 'Available'}';
                      final cnt = (s['cnt'] ?? 0) as num;
                      final lower = name.toLowerCase();
                      final color = lower.contains('available') && !lower.contains('to be')
                          ? const Color(0xFF16A34A)
                          : (lower.contains('to be')
                              ? const Color(0xFF2563EB)
                              : (lower.contains('hold') ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8)));
                      final pct = ((cnt / totalStatus) * 100).round();
                      return _horizontalBarRow(
                        isDark: isDark,
                        label: name,
                        ratio: (cnt / totalStatus).clamp(0.0, 1.0),
                        color: color,
                        trailing: '$cnt · $pct%',
                      );
                    }).toList(),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _barWithCount(bool isDark, double ratio, Color color, String count) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 10,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF18213B) : const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio.clamp(0.0, 1.0),
              child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999))),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Text(count, style: AppShellTokens.inter(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppShellTokens.textMuted(isDark))),
      ],
    );
  }

  Widget _horizontalBarRow({
    required bool isDark,
    required String label,
    required double ratio,
    required Color color,
    required String trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppShellTokens.textPrimary(isDark),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Expanded(
            child: Container(
              height: 10,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF18213B) : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(999),
              ),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio.clamp(0.0, 1.0),
                child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999))),
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 120,
            child: Text(
              trailing,
              textAlign: TextAlign.right,
              style: AppShellTokens.inter(fontSize: 12, color: AppShellTokens.textMuted(isDark)),
            ),
          ),
        ],
      ),
    );
  }
}
