import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/storage/repository_coordinator.dart';
import '../../dashboard/widgets/welcome_header.dart';
import '../../../core/security/role_guard.dart';
import '../../dashboard/widgets/stat_card.dart';
import '../../properties/repository/properties_repository.dart';
import '../../../core/design_system/widgets/drawers.dart';
import '../../../core/theme/theme_manager.dart';
import 'package:propkart/core/design_system/tokens/app_breakpoints.dart';
import '../../../core/design_system/mobile/mobile.dart';
import '../bloc/sales_dashboard_bloc.dart';
import '../../dashboard/models/kpi_models.dart';
import '../../dashboard/widgets/sales_campaign_kpis.dart';
// --- SCREEN ENTRY ---
class SalesDashboardScreen extends StatelessWidget {
  final SalesDashboardBloc? bloc;
  const SalesDashboardScreen({super.key, this.bloc});

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider<SalesDashboardBloc>.value(
        value: bloc!,
        child: const _SalesDashboardView(),
      );
    }
    return BlocProvider(
      create: (_) => SalesDashboardBloc()..add(SalesDashboardRequested()),
      child: const _SalesDashboardView(),
    );
  }
}

// --- MAIN VIEW WIDGET ---
class _SalesDashboardView extends StatefulWidget {
  const _SalesDashboardView();

  @override
  State<_SalesDashboardView> createState() => _SalesDashboardViewState();
}

class _SalesDashboardViewState extends State<_SalesDashboardView> {
  bool _isRentMode = true;
  String _mainScheduledTab = 'Follow-ups';
  String _subScheduledTab = 'Due';

  // Pagination states matching Telecaller UI
  int _followupsPage = 1;
  static const int _followupsPerPage = 5;

  int _transferredPage = 1;
  static const int _transferredPerPage = 10;

  int _propertiesPage = 1;
  static const int _propertiesPerPage = 8;
  String _propertyPriceSort = 'none';
  final Set<String> _selectedPropertyAreas = <String>{};

  int _notesPage = 1;
  static const int _notesPerPage = 5;

  int _activityPage = 1;
  static const int _activityPerPage = 8;

  final TextEditingController _noteController = TextEditingController();

  // Campaign Leads KPI state
  SalesCampaignKpiData? _campaignKpiData;
  StreamSubscription<void>? _requirementsStreamSub;
  StreamSubscription<void>? _dashboardStreamSub;

  Future<void> _loadCampaignKpis() async {
    if (!mounted) return;
    try {
      final filters = KpiFilterParams(
        businessType: _isRentMode ? 'rent' : 'resale',
        dateFilter: 'all',
      );
      final data = await SalesCampaignKpiService.fetch(filters);
      if (!mounted) return;
      setState(() {
        _campaignKpiData = data;
      });
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _isRentMode = ThemeManager().isRentMode;
    _loadCampaignKpis();
    _requirementsStreamSub = RepositoryCoordinator().requirementsStream.listen((_) {
      _loadCampaignKpis();
    });
    _dashboardStreamSub = RepositoryCoordinator().dashboardStream.listen((_) {
      _loadCampaignKpis();
      if (mounted) {
        context.read<SalesDashboardBloc>().add(SalesDashboardRequested());
      }
    });
  }

  @override
  void dispose() {
    _requirementsStreamSub?.cancel();
    _dashboardStreamSub?.cancel();
    _noteController.dispose();
    super.dispose();
  }

  bool _matchesMode(dynamic item) {
    if (item is! Map) return true;
    final req = item['requirement'] as Map? ?? {};
    final listingType = req['listing_type'] ??
        item['listing_type'] ??
        item['listingType'] ??
        item['listing_type_name'] ??
        req['listing_type_name'];
    final name = (listingType is Map ? listingType['name'] : listingType?.toString()) ?? '';
    if (name.isEmpty) return true;
    final lower = name.toLowerCase();
    return _isRentMode
        ? lower.contains('rent')
        : (lower.contains('sale') || lower.contains('resale') || lower.contains('buy'));
  }

  void _launchPhoneCall(String? mobile) async {
    if (mobile == null || mobile.trim().isEmpty) return;
    final Uri uri = Uri.parse('tel:${mobile.trim()}');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  void _launchWhatsAppMessage(String? mobile) async {
    if (mobile == null || mobile.trim().isEmpty) return;
    final cleanMobile = mobile.replaceAll(RegExp(r'\D'), '');
    final Uri uri = Uri.parse('https://wa.me/$cleanMobile');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final userName = RoleGuard.currentUser?.fullName ?? 'Sales Agent';
    final isWide = MediaQuery.of(context).size.width >= 1050;

    return BlocBuilder<SalesDashboardBloc, SalesDashboardState>(
      builder: (context, state) {
        final viewport = MediaQuery.sizeOf(context).width;
        if (MobileLayout.isMobileShell(viewport)) {
          return _buildMobileSalesDashboardView(context, state, userName);
        }

        final d = state.data;
        if (state.loading && d.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        // Metrics filtered by Rent vs Re-Sale Mode
        final availableCount = _isRentMode
            ? (d['rentalAvailableProperties'] ?? d['availableProperties'] ?? 0)
            : (d['resaleAvailableProperties'] ?? d['availableProperties'] ?? 0);

        final siteVisitsDoneCount = _isRentMode
            ? (d['rentalSiteVisitsDone'] ?? d['siteVisitsDone'] ?? 0)
            : (d['resaleSiteVisitsDone'] ?? d['siteVisitsDone'] ?? 0);

        final activeLeadsCount = _isRentMode
            ? (d['rentalActiveLeads'] ?? d['activeLeads'] ?? 0)
            : (d['resaleActiveLeads'] ?? d['activeLeads'] ?? 0);

        final dealsWonCount = _isRentMode
            ? (d['rentalDealsWon'] ?? d['dealsWon'] ?? 0)
            : (d['resaleDealsWon'] ?? d['dealsWon'] ?? 0);

        final assignedLeadsCount = _isRentMode
            ? (d['rentalAssignedLeads'] ?? d['assignedLeads'] ?? d['leadsAssignedToMe'] ?? 0)
            : (d['resaleAssignedLeads'] ?? d['assignedLeads'] ?? d['leadsAssignedToMe'] ?? 0);

        final newLeadsCount = _isRentMode
            ? (d['rentalNewLeads'] ?? d['newLeads'] ?? 0)
            : (d['resaleNewLeads'] ?? d['newLeads'] ?? 0);

        List<dynamic> safeList(dynamic raw) {
          if (raw is List) return List<dynamic>.from(raw);
          return <dynamic>[];
        }

        final rawFollowups = d['followups'];
        final rawSiteVisits = d['siteVisits'];
        final allFollowups = (rawFollowups is List) ? List<dynamic>.from(rawFollowups) : safeList(d['followupsList']);
        final allSiteVisits = (rawSiteVisits is List) ? List<dynamic>.from(rawSiteVisits) : [];

        final followupsCatMap = (d['followupsCategorized'] is Map) ? Map<String, dynamic>.from(d['followupsCategorized']) : <String, dynamic>{};
        final siteVisitsCatMap = (d['siteVisitsCategorized'] is Map) ? Map<String, dynamic>.from(d['siteVisitsCategorized']) : <String, dynamic>{};

        final modeFollowupsForCount = allFollowups.where(_matchesMode).toList();
        final modeFollowupsCatForCount = _categorizeItems(modeFollowupsForCount, 'followup_date');

        final activeFollowupsCount = _isRentMode
            ? (d['rentalActiveFollowups'] ?? ((modeFollowupsCatForCount['today']?.length ?? 0) + (modeFollowupsCatForCount['future']?.length ?? 0)))
            : (d['resaleActiveFollowups'] ?? ((modeFollowupsCatForCount['today']?.length ?? 0) + (modeFollowupsCatForCount['future']?.length ?? 0)));

        final dueFollowupsCount = _isRentMode
            ? (d['rentalDueFollowups'] ?? (modeFollowupsCatForCount['due'] ?? []).length)
            : (d['resaleDueFollowups'] ?? (modeFollowupsCatForCount['due'] ?? []).length);

        // Lists
        final recentLeads = safeList(d['recentLeads']);
        final notes = safeList(d['notes']);
        final activityLogs = safeList(d['activityLogs']);

        return RefreshIndicator(
          onRefresh: () async {
            setState(() {
              _followupsPage = 1;
              _transferredPage = 1;
              _notesPage = 1;
              _activityPage = 1;
            });
            _loadCampaignKpis();
            context.read<SalesDashboardBloc>().add(SalesDashboardRequested());
          },
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            children: [
              WelcomeHeader(
                userName: RoleGuard.currentUser?.fullName.isNotEmpty == true
                    ? RoleGuard.currentUser!.fullName
                    : userName,
                trailing: _buildRentResaleToggle(),
              ),
              if (state.error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(state.error!, style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 16),

              // KPI Cards Grid (matching SALES/index.html .sd-kpis)
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final cols = w >= 960
                      ? 6
                      : w >= 680
                          ? 3
                          : 2;
                  const gap = 12.0;
                  final itemWidth = (w - (gap * (cols - 1))) / cols;
                  final kpiItems = <Widget>[
                    _clickableKpi(
                      context,
                      'Available Inventory',
                      '$availableCount',
                      Icons.home_work_outlined,
                      '/properties',
                      accentColor: const Color(0xFF2563EB),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'Site Visit Done',
                      '$siteVisitsDoneCount',
                      Icons.location_on_outlined,
                      '/requirements?tab=Leads&group=all&status=Site%20Visit%20Done&mode=${_isRentMode ? 'rent' : 'resale'}',
                      accentColor: const Color(0xFF16A34A),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'Active Leads',
                      '$activeLeadsCount',
                      Icons.groups_outlined,
                      '/requirements?tab=leads&group=all&status=All&mode=${_isRentMode ? 'rent' : 'resale'}',
                      accentColor: const Color(0xFF7C3AED),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'Deals Won',
                      '$dealsWonCount',
                      Icons.emoji_events_outlined,
                      '/requirements?tab=won&status=All&mode=${_isRentMode ? 'rent' : 'resale'}',
                      accentColor: const Color(0xFFD97706),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'Assigned Leads',
                      '$assignedLeadsCount',
                      Icons.person_outline_rounded,
                      '/requirements?tab=leads&group=assigned&status=All&mode=${_isRentMode ? 'rent' : 'resale'}',
                      accentColor: const Color(0xFF0891B2),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'New Leads',
                      '$newLeadsCount',
                      Icons.auto_awesome_outlined,
                      '/requirements?tab=leads&group=all&status=New&mode=${_isRentMode ? 'rent' : 'resale'}',
                      accentColor: const Color(0xFFDB2777),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'Follow-ups Due',
                      '$dueFollowupsCount',
                      Icons.calendar_today_outlined,
                      '/requirements?tab=follow-ups&section=Follow%20ups&subTab=Due&mode=${_isRentMode ? 'rent' : 'resale'}',
                      accentColor: const Color(0xFFDC2626),
                      cardWidth: itemWidth,
                    ),
                    _clickableKpi(
                      context,
                      'Active Follow-ups',
                      '$activeFollowupsCount',
                      Icons.schedule_rounded,
                      '/requirements?tab=follow-ups&section=Follow%20ups&subTab=Today&mode=${_isRentMode ? 'rent' : 'resale'}',
                      subLabel: '(Today + Future)',
                      accentColor: const Color(0xFF4F46E5),
                      cardWidth: itemWidth,
                    ),
                    _campaignKpiCard(
                      context,
                      title: 'Auto Allocate Leads',
                      value: '${_campaignKpiData?.allocatedTotal ?? 0}',
                      subtitle: '${_campaignKpiData?.allocatedListing ?? 0} Listing · ${_campaignKpiData?.allocatedRequirement ?? 0} Req',
                      icon: Icons.autorenew_rounded,
                      accentColor: const Color(0xFF0D9488),
                      cardWidth: itemWidth,
                      onTap: () {
                        final filters = KpiFilterParams(
                          businessType: _isRentMode ? 'rent' : 'resale',
                          dateFilter: 'all',
                        );
                        SalesCampaignLeadsDialog.showAllocated(
                          context,
                          filters: filters,
                          initialData: _campaignKpiData,
                        );
                      },
                    ),
                    _campaignKpiCard(
                      context,
                      title: 'Interested',
                      value: '${_campaignKpiData?.interested ?? 0}',
                      subtitle: '${_campaignKpiData?.interestedListing ?? 0} Listing · ${_campaignKpiData?.interestedRequirement ?? 0} Req',
                      icon: Icons.thumb_up_alt_outlined,
                      accentColor: const Color(0xFF16A34A),
                      cardWidth: itemWidth,
                      onTap: () {
                        final filters = KpiFilterParams(
                          businessType: _isRentMode ? 'rent' : 'resale',
                          dateFilter: 'all',
                        );
                        SalesCampaignLeadsDialog.showInterested(
                          context,
                          filters: filters,
                          initialData: _campaignKpiData,
                        );
                      },
                    ),
                    _campaignKpiCard(
                      context,
                      title: 'Rejected',
                      value: '${_campaignKpiData?.rejected ?? 0}',
                      subtitle: '${_campaignKpiData?.rejectedListing ?? 0} Listing · ${_campaignKpiData?.rejectedRequirement ?? 0} Req',
                      icon: Icons.cancel_outlined,
                      accentColor: const Color(0xFFDC2626),
                      cardWidth: itemWidth,
                      onTap: () {
                        final filters = KpiFilterParams(
                          businessType: _isRentMode ? 'rent' : 'resale',
                          dateFilter: 'all',
                        );
                        SalesCampaignLeadsDialog.showRejected(
                          context,
                          filters: filters,
                          initialData: _campaignKpiData,
                        );
                      },
                    ),
                  ];
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: kpiItems,
                  );
                },
              ),
              const SizedBox(height: 18),

              if (isWide) ...[
                // Row 1 (sd-row): My Scheduled (1.55) on Left, Personal Notes & Tasks (1.0) on Right
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 155,
                      child: _buildScheduledCard(context, allFollowups, allSiteVisits, followupsCatMap, siteVisitsCatMap),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 100,
                      child: _buildPersonalNotesCard(context, notes),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Row 2 (sd-row2): Recent Properties Listed (1.0) on Left, Recent Leads Assigned (1.15) on Right
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 100,
                      child: _buildRecentPropertiesCard(context, safeList(d['recentProperties'])),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 115,
                      child: _buildRecentLeadsCard(context, recentLeads),
                    ),
                  ],
                ),
              ] else ...[
                _buildScheduledCard(context, allFollowups, allSiteVisits, followupsCatMap, siteVisitsCatMap),
                const SizedBox(height: 24),
                _buildRecentPropertiesCard(context, safeList(d['recentProperties'])),
                const SizedBox(height: 24),
                _buildPersonalNotesCard(context, notes),
                const SizedBox(height: 24),
                _buildRecentLeadsCard(context, recentLeads),
              ],
              const SizedBox(height: 40),
            ],
          ),
        );
      },
    );
  }

  // --- MOBILE SALES DASHBOARD VIEW (< 768px) ---
  Widget _buildMobileSalesDashboardView(
    BuildContext context,
    SalesDashboardState state,
    String userName,
  ) {
    final d = state.data;
    if (state.loading && d.isEmpty) {
      return const MobileScreenScaffold(
        scrollable: false,
        body: MobileLoadingState(),
      );
    }

    if (state.error != null && d.isEmpty) {
      return MobileScreenScaffold(
        scrollable: false,
        body: MobileErrorState(
          title: 'Failed to load dashboard',
          message: 'Unable to fetch sales summary. Please check your connection.',
          onRetry: () => context.read<SalesDashboardBloc>().add(SalesDashboardRequested()),
        ),
      );
    }

    // Metrics filtered by Rent vs Re-Sale Mode
    final availableCount = _isRentMode
        ? (d['rentalAvailableProperties'] ?? d['availableProperties'] ?? 0)
        : (d['resaleAvailableProperties'] ?? d['availableProperties'] ?? 0);

    final siteVisitsDoneCount = _isRentMode
        ? (d['rentalSiteVisitsDone'] ?? d['siteVisitsDone'] ?? 0)
        : (d['resaleSiteVisitsDone'] ?? d['siteVisitsDone'] ?? 0);

    final activeLeadsCount = _isRentMode
        ? (d['rentalActiveLeads'] ?? d['activeLeads'] ?? 0)
        : (d['resaleActiveLeads'] ?? d['activeLeads'] ?? 0);

    final dealsWonCount = _isRentMode
        ? (d['rentalDealsWon'] ?? d['dealsWon'] ?? 0)
        : (d['resaleDealsWon'] ?? d['dealsWon'] ?? 0);

    final assignedLeadsCount = _isRentMode
        ? (d['rentalAssignedLeads'] ?? d['assignedLeads'] ?? d['leadsAssignedToMe'] ?? 0)
        : (d['resaleAssignedLeads'] ?? d['assignedLeads'] ?? d['leadsAssignedToMe'] ?? 0);

    final newLeadsCount = _isRentMode
        ? (d['rentalNewLeads'] ?? d['newLeads'] ?? 0)
        : (d['resaleNewLeads'] ?? d['newLeads'] ?? 0);

    List<dynamic> safeList(dynamic raw) {
      if (raw is List) return List<dynamic>.from(raw);
      return <dynamic>[];
    }

    final rawFollowups = d['followups'];
    final rawSiteVisits = d['siteVisits'];
    final allFollowups = (rawFollowups is List) ? List<dynamic>.from(rawFollowups) : safeList(d['followupsList']);
    final allSiteVisits = (rawSiteVisits is List) ? List<dynamic>.from(rawSiteVisits) : [];

    final followupsCatMap = (d['followupsCategorized'] is Map) ? Map<String, dynamic>.from(d['followupsCategorized']) : <String, dynamic>{};
    final siteVisitsCatMap = (d['siteVisitsCategorized'] is Map) ? Map<String, dynamic>.from(d['siteVisitsCategorized']) : <String, dynamic>{};

    final modeFollowupsForCount = allFollowups.where(_matchesMode).toList();
    final modeFollowupsCatForCount = _categorizeItems(modeFollowupsForCount, 'followup_date');

    final activeFollowupsCount = _isRentMode
        ? (d['rentalActiveFollowups'] ?? ((modeFollowupsCatForCount['today']?.length ?? 0) + (modeFollowupsCatForCount['future']?.length ?? 0)))
        : (d['resaleActiveFollowups'] ?? ((modeFollowupsCatForCount['today']?.length ?? 0) + (modeFollowupsCatForCount['future']?.length ?? 0)));

    final dueFollowupsCount = _isRentMode
        ? (d['rentalDueFollowups'] ?? (modeFollowupsCatForCount['due'] ?? []).length)
        : (d['resaleDueFollowups'] ?? (modeFollowupsCatForCount['due'] ?? []).length);

    final recentLeads = safeList(d['recentLeads']);
    final notes = safeList(d['notes']);
    final activityLogs = safeList(d['activityLogs']);
    final viewport = MediaQuery.sizeOf(context).width;

    return MobileScreenScaffold(
      scrollable: true,
      onRefresh: () async {
        setState(() {
          _followupsPage = 1;
          _transferredPage = 1;
          _notesPage = 1;
          _activityPage = 1;
        });
        _loadCampaignKpis();
        context.read<SalesDashboardBloc>().add(SalesDashboardRequested());
      },
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WelcomeHeader(
            userName: RoleGuard.currentUser?.fullName.isNotEmpty == true
                ? RoleGuard.currentUser!.fullName
                : userName,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: _buildRentResaleToggle(),
          ),
          const SizedBox(height: 16),

          // 2-Column Responsive KPI Cards Grid
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: viewport < 360 ? 1.15 : 1.3,
            children: [
              _buildMobileKpiCard(
                title: 'Available Inventory',
                value: '$availableCount',
                icon: Icons.home_work_outlined,
                route: '/properties',
                color: const Color(0xFF2563EB),
              ),
              _buildMobileKpiCard(
                title: 'Site Visit Done',
                value: '$siteVisitsDoneCount',
                icon: Icons.location_on_outlined,
                route: '/requirements?tab=follow-ups&subTab=site-visits',
                color: const Color(0xFF059669),
              ),
              _buildMobileKpiCard(
                title: 'Active Leads',
                value: '$activeLeadsCount',
                icon: Icons.assignment_outlined,
                route: '/requirements?tab=leads&group=all&status=All&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFF8B5CF6),
              ),
              _buildMobileKpiCard(
                title: 'Deals Won',
                value: '$dealsWonCount',
                icon: Icons.emoji_events_outlined,
                route: '/requirements?tab=won&status=All&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFFF59E0B),
              ),
              _buildMobileKpiCard(
                title: 'Assigned Leads',
                value: '$assignedLeadsCount',
                icon: Icons.assignment_ind_rounded,
                route: '/requirements?tab=leads&group=assigned&status=All&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFF06B6D4),
              ),
              _buildMobileKpiCard(
                title: 'New Leads',
                value: '$newLeadsCount',
                icon: Icons.fiber_new_rounded,
                route: '/requirements?tab=leads&group=all&status=New&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFFEC4899),
              ),
              _buildMobileKpiCard(
                title: 'Follow-ups Due',
                value: '$dueFollowupsCount',
                icon: Icons.event_busy_rounded,
                route: '/requirements?tab=follow-ups&section=Follow%20ups&subTab=Due&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFFEF4444),
              ),
              _buildMobileKpiCard(
                title: 'Active Follow-ups',
                value: '$activeFollowupsCount',
                icon: Icons.event_note_rounded,
                route: '/requirements?tab=follow-ups&section=Follow%20ups&subTab=Today&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFF6366F1),
              ),
              _buildMobileKpiCard(
                title: 'Auto Allocate Leads',
                value: '${_campaignKpiData?.allocatedTotal ?? 0}',
                icon: Icons.assignment_ind_outlined,
                route: '/requirements?tab=leads&group=campaign&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFF0D9488),
                onTapOverride: () {
                  final filters = KpiFilterParams(
                    businessType: _isRentMode ? 'rent' : 'resale',
                    dateFilter: 'all',
                  );
                  SalesCampaignLeadsDialog.showAllocated(
                    context,
                    filters: filters,
                    initialData: _campaignKpiData,
                  );
                },
              ),
              _buildMobileKpiCard(
                title: 'Interested',
                value: '${_campaignKpiData?.interested ?? 0}',
                icon: Icons.thumb_up_alt_outlined,
                route: '/requirements?tab=leads&group=campaign&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFF10B981),
                onTapOverride: () {
                  final filters = KpiFilterParams(
                    businessType: _isRentMode ? 'rent' : 'resale',
                    dateFilter: 'all',
                  );
                  SalesCampaignLeadsDialog.showInterested(
                    context,
                    filters: filters,
                    initialData: _campaignKpiData,
                  );
                },
              ),
              _buildMobileKpiCard(
                title: 'Rejected',
                value: '${_campaignKpiData?.rejected ?? 0}',
                icon: Icons.cancel_outlined,
                route: '/requirements?tab=rejected&mode=${_isRentMode ? 'rent' : 'resale'}',
                color: const Color(0xFFEF4444),
                onTapOverride: () {
                  final filters = KpiFilterParams(
                    businessType: _isRentMode ? 'rent' : 'resale',
                    dateFilter: 'all',
                  );
                  SalesCampaignLeadsDialog.showRejected(
                    context,
                    filters: filters,
                    initialData: _campaignKpiData,
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Section 1: My Scheduled
          _buildScheduledCard(context, allFollowups, allSiteVisits, followupsCatMap, siteVisitsCatMap),
          const SizedBox(height: 16),

          // Section 2: Recent Leads
          _buildRecentLeadsCard(context, recentLeads),
          const SizedBox(height: 16),

          // Section 3: Recent Properties Listed
          _buildRecentPropertiesCard(context, safeList(d['recentProperties'])),
          const SizedBox(height: 16),

          // Section 4: Personal Notes
          _buildPersonalNotesCard(context, notes),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildMobileKpiCard({
    required String title,
    required String value,
    required IconData icon,
    required String route,
    required Color color,
    VoidCallback? onTapOverride,
  }) {
    return Semantics(
      button: true,
      label: '$title: $value',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTapOverride ?? () {
            ThemeManager().setRentMode(_isRentMode);
            context.go(route);
          },
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: CRMColors.cardBgOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: CRMColors.borderOf(context).withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 16, color: color),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: CRMColors.textMutedOf(context),
                    ),
                  ],
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    color: CRMColors.textSecondaryOf(context),
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileRecentLeadsCard(
    BuildContext context,
    List<dynamic> filteredLeads,
    int currentPage,
    int safeTotalPages,
    int startIndex,
    List<dynamic> pagedLeads,
  ) {
    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.handshake_outlined, color: Color(0xFF059669), size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Recent Leads Assigned',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(12)),
                  child: Text('${filteredLeads.length}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF059669))),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  onPressed: () => context.read<SalesDashboardBloc>().add(SalesDashboardRequested()),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const Divider(height: 24),
          if (filteredLeads.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  _isRentMode ? 'No assigned rental leads yet.' : 'No assigned re-sale leads yet.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ),
            )
          else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: pagedLeads.length,
              separatorBuilder: (_, _) => const Divider(height: 16),
              itemBuilder: (context, i) {
                final lead = pagedLeads[i] as Map;
                final clientName = (lead['customer_name'] ?? 'Lead').toString();
                final phone = (lead['mobile'] ?? '').toString();
                final leadType = (lead['listing_type_name'] ?? 'Requirement').toString();
                final status = (lead['status'] ?? 'New').toString();
                final isUncontacted = lead['is_uncontacted'] == true;

                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  clientName,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isUncontacted) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                  decoration: BoxDecoration(color: const Color(0xFFFEE2E2), borderRadius: BorderRadius.circular(4)),
                                  child: const Text('⚠️ 24h', style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFFDC2626))),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: leadType.toLowerCase().contains('rent') ? const Color(0xFFFEF3C7) : const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(leadType, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: leadType.toLowerCase().contains('rent') ? const Color(0xFFD97706) : const Color(0xFF2563EB))),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: const Color(0xFFECFDF5), borderRadius: BorderRadius.circular(4)),
                                child: Text(status, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: Color(0xFF059669))),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (phone.isNotEmpty) ...[
                      IconButton(
                        icon: const Icon(Icons.phone_forwarded, size: 20, color: Color(0xFF059669)),
                        tooltip: 'Call client',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => _launchPhoneCall(phone),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chat_outlined, size: 20, color: Color(0xFF25D366)),
                        tooltip: 'WhatsApp',
                        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                        onPressed: () => _launchWhatsAppMessage(phone),
                      ),
                    ],
                  ],
                );
              },
            ),
            if (filteredLeads.length > _transferredPerPage) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Showing ${startIndex + 1}–${min(startIndex + _transferredPerPage, filteredLeads.length)} of ${filteredLeads.length}',
                    style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                  ),
                  Row(
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: const Size(0, 32),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        onPressed: currentPage > 1 ? () => setState(() => _transferredPage = currentPage - 1) : null,
                        child: const Icon(Icons.chevron_left, size: 16),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text('$currentPage / $safeTotalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: const Size(0, 32),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                        ),
                        onPressed: currentPage < safeTotalPages ? () => setState(() => _transferredPage = currentPage + 1) : null,
                        child: const Icon(Icons.chevron_right, size: 16),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    ),
  );
}

  Widget _buildMobileRecentPropertiesCard(
    BuildContext context,
    List<dynamic> filteredProps,
    int currentPage,
    int safeTotalPages,
    int startIndex,
    List<dynamic> pagedProps,
  ) {
    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.home_work_outlined, color: Color(0xFF2563EB), size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Recent Properties',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 6),
                TextButton.icon(
                  onPressed: () => context.go('/properties'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: const Text('View All', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const Divider(height: 24),
          if (filteredProps.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  _isRentMode ? 'No rental properties listed yet.' : 'No re-sale properties listed yet.',
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                ),
              ),
            )
          else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: pagedProps.length,
              separatorBuilder: (_, _) => const Divider(height: 16),
              itemBuilder: (context, i) {
                final prop = pagedProps[i] as Map;
                final title = (prop['title'] ?? prop['name'] ?? prop['property_code'] ?? 'Property').toString();
                final code = (prop['property_code'] ?? '').toString();
                final area = (prop['area_name'] ?? prop['area'] ?? prop['address'] ?? '').toString();
                final price = _formatPropPrice(prop['price'] ?? prop['rent_amount'] ?? prop['expected_price'], isRent: _isRentMode);
                final id = (prop['id'] ?? '').toString();

                return InkWell(
                  onTap: id.isNotEmpty ? () => _openPropertyDetails(context, id) : null,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: const Color(0xFFEFF6FF),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.home_work_outlined, color: Color(0xFF2563EB), size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                area.isNotEmpty ? (code.isNotEmpty ? '$code • $area' : area) : code,
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              price,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF059669)),
                            ),
                            const Icon(Icons.chevron_right_rounded, size: 16, color: Colors.grey),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    ),
  );
}

  // --- Rent / Re-Sale Mode Toggle Switch ---
  Widget _buildRentResaleToggle() {
    return Container(
      height: 38,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFCBD5E1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _togglePill('Rent', _isRentMode, () {
            setState(() {
              _isRentMode = true;
              _subScheduledTab = 'Due';
              _propertiesPage = 1;
              _followupsPage = 1;
              _transferredPage = 1;
              _propertyPriceSort = 'none';
              _selectedPropertyAreas.clear();
            });
            ThemeManager().setRentMode(true);
            _loadCampaignKpis();
          }),
          _togglePill('Re-Sale', !_isRentMode, () {
            setState(() {
              _isRentMode = false;
              _subScheduledTab = 'Due';
              _propertiesPage = 1;
              _followupsPage = 1;
              _transferredPage = 1;
              _propertyPriceSort = 'none';
              _selectedPropertyAreas.clear();
            });
            ThemeManager().setRentMode(false);
            _loadCampaignKpis();
          }),
        ],
      ),
    );
  }

  Widget _togglePill(String title, bool isSelected, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF047857) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFF047857).withValues(alpha: 0.45),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                      spreadRadius: -4,
                    ),
                  ]
                : null,
          ),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : const Color(0xFF64748B),
            ),
          ),
        ),
      ),
    );
  }

  // --- WIDGET 1: MY SCHEDULED CARD WITH (My Follow-ups / My Site Visit Sched.) AND (Today's / Due / Future) ---
  Widget _buildScheduledCard(
    BuildContext context,
    List<dynamic> rawFollowups,
    List<dynamic> rawSiteVisits,
    Map<String, dynamic> followupsCatMap,
    Map<String, dynamic> siteVisitsCatMap,
  ) {
    final modeFollowups = rawFollowups.where(_matchesMode).toList();
    final modeSiteVisits = rawSiteVisits.where(_matchesMode).toList();

    final followupsCat = _categorizeItems(modeFollowups, 'followup_date');
    final siteVisitsCat = _categorizeItems(modeSiteVisits, 'visit_date');

    final isFollowups = _mainScheduledTab == 'Follow-ups';
    final activeCat = isFollowups ? followupsCat : siteVisitsCat;

    final currentSubKey = _subScheduledTab.toLowerCase();
    final currentItems = activeCat[currentSubKey] ?? [];

    final totalCount = isFollowups ? modeFollowups.length : modeSiteVisits.length;
    final totalPages = currentItems.isEmpty ? 1 : (currentItems.length / _followupsPerPage).ceil();
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final currentPage = _followupsPage.clamp(1, safeTotalPages);
    final startIndex = (currentPage - 1) * _followupsPerPage;
    final pagedItems = currentItems.skip(startIndex).take(_followupsPerPage).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header (.sd-ch)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.schedule_rounded, color: Color(0xFFB45309), size: 16),
                ),
                const SizedBox(width: 10),
                const Text(
                  'My Scheduled',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$totalCount pending',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569)),
                  ),
                ),
                const Spacer(),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => context.go('/requirements?tab=follow-ups'),
                    child: const Text(
                      'View all →',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),

          // Main Tabs Row (.sd-tabs): full-width 50/50 split
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            child: Row(
              children: [
                Expanded(
                  child: _mainTabPill('My Follow-ups', isFollowups, () {
                    setState(() {
                      _mainScheduledTab = 'Follow-ups';
                      _followupsPage = 1;
                    });
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _mainTabPill('My Site Visit Sched.', !isFollowups, () {
                    setState(() {
                      _mainScheduledTab = 'Site Visits';
                      _followupsPage = 1;
                    });
                  }),
                ),
              ],
            ),
          ),

          // Sub-Tabs Row (.sd-sub)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: _subTabPill("Today's", _subScheduledTab == 'Today', () {
                    setState(() {
                      _subScheduledTab = 'Today';
                      _followupsPage = 1;
                    });
                  }, count: (activeCat['today'] ?? []).length),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _subTabPill('Due', _subScheduledTab == 'Due', () {
                    setState(() {
                      _subScheduledTab = 'Due';
                      _followupsPage = 1;
                    });
                  }, count: (activeCat['due'] ?? []).length, isDue: true),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _subTabPill('Future', _subScheduledTab == 'Future', () {
                    setState(() {
                      _subScheduledTab = 'Future';
                      _followupsPage = 1;
                    });
                  }, count: (activeCat['future'] ?? []).length),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),

          if (pagedItems.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
              child: Center(
                child: Text(
                  'No ${_subScheduledTab.toLowerCase()} ${isFollowups ? 'follow-ups' : 'site visits'} found.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              ),
            )
          else ...[
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: pagedItems.length,
              separatorBuilder: (context, index) => const Divider(height: 1, color: Color(0xFFF1F5F9)),
              itemBuilder: (context, i) {
                final item = pagedItems[i] as Map;
                final req = item['requirement'] as Map? ?? {};
                final prop = item['property'] as Map? ?? {};
                final customerName = req['customer_name']?.toString() ?? 'Customer';
                final mobile = req['mobile']?.toString() ?? '';
                final propertyTitle = prop['title']?.toString() ?? prop['property_code']?.toString() ?? 'Property';

                final dateStr = item['followup_date'] ?? item['visit_date'] ?? item['created_at'] ?? '';
                DateTime? parsedDate;
                if (dateStr.isNotEmpty) parsedDate = DateTime.tryParse(dateStr);

                final remarks = item['remarks']?.toString() ?? item['notes']?.toString() ?? '';

                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: _subScheduledTab == 'Due'
                              ? const Color(0xFFFEF2F2)
                              : (_subScheduledTab == 'Today' ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          isFollowups ? Icons.access_time_rounded : Icons.location_on_outlined,
                          color: _subScheduledTab == 'Due'
                              ? const Color(0xFFDC2626)
                              : (_subScheduledTab == 'Today' ? const Color(0xFFB45309) : const Color(0xFF047857)),
                          size: 17,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  customerName,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF0F172A)),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: _subScheduledTab == 'Due'
                                        ? const Color(0xFFFEF2F2)
                                        : (_subScheduledTab == 'Today' ? const Color(0xFFFFFBEB) : const Color(0xFFECFDF5)),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    _subScheduledTab.toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.3,
                                      color: _subScheduledTab == 'Due'
                                          ? const Color(0xFFDC2626)
                                          : (_subScheduledTab == 'Today' ? const Color(0xFFB45309) : const Color(0xFF047857)),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(5)),
                                  child: Text(
                                    _isRentMode ? 'Rent' : 'Re-Sale',
                                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF1D4ED8)),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${parsedDate != null ? DateFormat('EEE, d MMM • h:mm a').format(parsedDate) : 'Today'} · $propertyTitle',
                              style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (remarks.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                remarks,
                                style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569), fontStyle: FontStyle.italic),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (mobile.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              mobile,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF475569),
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _schedIconBtn(
                              icon: Icons.phone_outlined,
                              tooltip: 'Call client',
                              onTap: () => _launchPhoneCall(mobile),
                            ),
                            const SizedBox(width: 6),
                            _schedIconBtn(
                              icon: Icons.chat_bubble_outline_rounded,
                              tooltip: 'WhatsApp',
                              onTap: () => _launchWhatsAppMessage(mobile),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
              if (currentItems.length > _followupsPerPage) ...[
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isNarrow = constraints.maxWidth < 440;
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            'Showing ${startIndex + 1}–${min(startIndex + _followupsPerPage, currentItems.length)} of ${currentItems.length} items',
                            style: TextStyle(fontSize: isNarrow ? 11.5 : 12, color: Colors.grey),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (isNarrow)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: const Size(0, 30),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                ),
                                onPressed: currentPage > 1 ? () => setState(() => _followupsPage = currentPage - 1) : null,
                                child: const Icon(Icons.chevron_left, size: 16),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                child: Text('$currentPage / $safeTotalPages', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                              ),
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  minimumSize: const Size(0, 30),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                ),
                                onPressed: currentPage < safeTotalPages ? () => setState(() => _followupsPage = currentPage + 1) : null,
                                child: const Icon(Icons.chevron_right, size: 16),
                              ),
                            ],
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: currentPage > 1 ? () => setState(() => _followupsPage = currentPage - 1) : null,
                                icon: const Icon(Icons.chevron_left, size: 16),
                                label: const Text('Previous', style: TextStyle(fontSize: 12)),
                              ),
                              const SizedBox(width: 8),
                              Text('Page $currentPage of $safeTotalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: currentPage < safeTotalPages ? () => setState(() => _followupsPage = currentPage + 1) : null,
                                icon: const Icon(Icons.chevron_right, size: 16),
                                label: const Text('Next', style: TextStyle(fontSize: 12)),
                              ),
                            ],
                          ),
                      ],
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      );
  }

  Widget _schedIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE5E7EB)),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 15, color: const Color(0xFF16A34A)),
          ),
        ),
      ),
    );
  }

  Widget _mainTabPill(String label, bool isSelected, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF047857) : Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: isSelected ? const Color(0xFF047857) : const Color(0xFFE5E7EB),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  Widget _subTabPill(
    String label,
    bool isSelected,
    VoidCallback onTap, {
    int? count,
    bool isDue = false,
  }) {
    final activeBg = isDue ? const Color(0xFFFEF2F2) : const Color(0xFFECFDF5);
    final activeFg = isDue ? const Color(0xFFB91C1C) : const Color(0xFF047857);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? activeFg : const Color(0xFF64748B),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Map<String, List<dynamic>> _categorizeItems(List<dynamic> items, String dateField) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    final todayList = <dynamic>[];
    final dueList = <dynamic>[];
    final futureList = <dynamic>[];

    for (final item in items) {
      if (item is! Map) continue;
      final dateStr = item[dateField] ?? item['created_at'] ?? '';
      if (dateStr == null || dateStr.toString().isEmpty) continue;
      final parsed = DateTime.tryParse(dateStr.toString());
      if (parsed == null) continue;

      final st = (item['status'] ?? '').toString().toLowerCase();
      final isDone = st == 'completed' || st == 'done' || st == 'closed' || st == 'resolved' || st == 'cancelled';

      if (parsed.isBefore(todayStart)) {
        if (!isDone) dueList.add(item);
      } else if (parsed.isAfter(todayEnd)) {
        futureList.add(item);
      } else {
        todayList.add(item);
      }
    }

    dueList.sort((a, b) {
      final aDate = DateTime.tryParse((a[dateField] ?? a['created_at'] ?? '').toString()) ?? DateTime(1970);
      final bDate = DateTime.tryParse((b[dateField] ?? b['created_at'] ?? '').toString()) ?? DateTime(1970);
      return bDate.compareTo(aDate);
    });

    todayList.sort((a, b) {
      final aDate = DateTime.tryParse((a[dateField] ?? a['created_at'] ?? '').toString()) ?? DateTime(1970);
      final bDate = DateTime.tryParse((b[dateField] ?? b['created_at'] ?? '').toString()) ?? DateTime(1970);
      return aDate.compareTo(bDate);
    });

    futureList.sort((a, b) {
      final aDate = DateTime.tryParse((a[dateField] ?? a['created_at'] ?? '').toString()) ?? DateTime(1970);
      final bDate = DateTime.tryParse((b[dateField] ?? b['created_at'] ?? '').toString()) ?? DateTime(1970);
      return aDate.compareTo(bDate);
    });

    return {
      'today': todayList,
      'due': dueList,
      'future': futureList,
    };
  }

  // --- WIDGET 2: RECENT ASSIGNED LEADS TABLE (Same as Telecaller Transferred Table Image 3) ---
  Widget _buildRecentLeadsCard(BuildContext context, List<dynamic> recentLeads) {
    final filteredLeads = recentLeads.where(_matchesMode).toList();
    final totalItems = filteredLeads.length;
    final totalPages = totalItems <= 0 ? 1 : (totalItems / _transferredPerPage).ceil();
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final currentPage = _transferredPage.clamp(1, safeTotalPages);
    final startIndex = (currentPage - 1) * _transferredPerPage;
    final pagedLeads = filteredLeads.skip(startIndex).take(_transferredPerPage).toList();

    if (MobileLayout.isMobileShell(MediaQuery.sizeOf(context).width)) {
      return _buildMobileRecentLeadsCard(context, filteredLeads, currentPage, safeTotalPages, startIndex, pagedLeads);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F3FF),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.person_add_alt_1_outlined, color: Color(0xFF7C3AED), size: 16),
                ),
                const SizedBox(width: 10),
                const Text('Recent Leads Assigned', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(999)),
                  child: Text('$totalItems', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                ),
                const Spacer(),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => context.go('/requirements'),
                    child: const Text(
                      'View all leads →',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          if (filteredLeads.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
              child: Center(
                child: Text(
                  _isRentMode ? 'No assigned rental leads yet.' : 'No assigned re-sale leads yet.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              ),
            )
          else ...[
            Table(
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.0),
                2: FlexColumnWidth(1.5),
                3: FlexColumnWidth(1.6),
                4: FlexColumnWidth(1.2),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                  ),
                  children: [
                    for (final h in const ['#', 'CLIENT', 'PHONE', 'STATUS', 'CREATED'])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        child: Text(
                          h,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                  ],
                ),
                ...pagedLeads.asMap().entries.map((entry) {
                  final index = (currentPage - 1) * _transferredPerPage + entry.key + 1;
                  final lead = entry.value as Map;
                  final leadId = (lead['id'] ?? lead['requirement_id'] ?? '').toString().trim();
                  final clientName = (lead['customer_name'] ?? 'Lead').toString();
                  final phone = (lead['mobile'] ?? '').toString();
                  final status = (lead['status'] ?? 'New').toString();
                  final stLow = status.toLowerCase();
                  final String targetTab = (stLow.contains('won') || stLow == 'closed')
                      ? 'won'
                      : (stLow.contains('reject') || stLow.contains('not interested'))
                          ? 'rejected'
                          : stLow.contains('follow')
                              ? 'follow-ups'
                              : 'leads';
                  final modeStr = _isRentMode ? 'rent' : 'resale';
                  final leadRoute = leadId.isNotEmpty
                      ? '/requirements?tab=$targetTab&mode=$modeStr&leadId=${Uri.encodeComponent(leadId)}'
                      : '/requirements?tab=$targetTab&mode=$modeStr';
                  void onRowTap() {
                    ThemeManager().setRentMode(_isRentMode);
                    context.go(leadRoute);
                  }
                  final Color stBg;
                  final Color stFg;
                  if (stLow.contains('reject') || stLow.contains('not interested')) {
                    stBg = const Color(0xFFFEF2F2);
                    stFg = const Color(0xFFB91C1C);
                  } else if (stLow.contains('follow')) {
                    stBg = const Color(0xFFFFFBEB);
                    stFg = const Color(0xFFB45309);
                  } else if (stLow.contains('interest') || stLow.contains('won')) {
                    stBg = const Color(0xFFECFDF5);
                    stFg = const Color(0xFF047857);
                  } else {
                    stBg = const Color(0xFFEFF6FF);
                    stFg = const Color(0xFF1D4ED8);
                  }

                  String dateLine = '-';
                  String timeLine = '';
                  if (lead['created_at'] != null) {
                    final dt = DateTime.tryParse(lead['created_at'].toString());
                    if (dt != null) {
                      final local = dt.toLocal();
                      dateLine = DateFormat('d MMM').format(local);
                      timeLine = DateFormat('h:mm a').format(local);
                    }
                  }

                  return TableRow(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    children: [
                      _rowCell(onRowTap, Text('$index', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                      _rowCell(
                        onRowTap,
                        Text(
                          clientName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                        ),
                      ),
                      _rowCell(
                        onRowTap,
                        Text(
                          phone,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF0F172A),
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      _rowCell(
                        onRowTap,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: stBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              status,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: stFg),
                            ),
                          ),
                        ),
                      ),
                      _rowCell(
                        onRowTap,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(dateLine, style: const TextStyle(fontSize: 12, color: Color(0xFF64748B))),
                            if (timeLine.isNotEmpty)
                              Text(timeLine, style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B))),
                          ],
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            if (totalItems > _transferredPerPage) ...[
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Showing ${totalItems == 0 ? 0 : (currentPage - 1) * _transferredPerPage + 1}–${min(currentPage * _transferredPerPage, totalItems)} of $totalItems leads',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                          ),
                          onPressed: currentPage > 1 ? () => setState(() => _transferredPage = currentPage - 1) : null,
                          icon: const Icon(Icons.chevron_left, size: 16),
                          label: const Text('Previous', style: TextStyle(fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        Text('Page $currentPage of $safeTotalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                          ),
                          onPressed: currentPage < safeTotalPages ? () => setState(() => _transferredPage = currentPage + 1) : null,
                          icon: const Icon(Icons.chevron_right, size: 16),
                          label: const Text('Next', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  // --- WIDGET 3: PERSONAL NOTES & TASKS CHECKLIST (Same as Telecaller UI Image 2 & 3) ---
  Widget _buildPersonalNotesCard(BuildContext context, List<dynamic> notes) {
    final activeCount = notes.where((n) => n['is_completed'] != true).length;
    final totalItems = notes.length;
    final totalPages = totalItems <= 0 ? 1 : (totalItems / _notesPerPage).ceil();
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final currentPage = _notesPage.clamp(1, safeTotalPages);
    final startIndex = (currentPage - 1) * _notesPerPage;
    final pagedNotes = notes.skip(startIndex).take(_notesPerPage).toList();

    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFF3E8FF), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.checklist_rtl_rounded, color: Color(0xFF8B5CF6), size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Personal Notes & Tasks',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFF3E8FF), borderRadius: BorderRadius.circular(12)),
                  child: Text('$activeCount active', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF8B5CF6))),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _noteController,
                    onSubmitted: (_) {
                      final text = _noteController.text.trim();
                      if (text.isNotEmpty) {
                        context.read<SalesDashboardBloc>().add(AddNoteRequested(text));
                        _noteController.clear();
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Add a personal note or reminder...',
                      hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade400),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    final text = _noteController.text.trim();
                    if (text.isNotEmpty) {
                      context.read<SalesDashboardBloc>().add(AddNoteRequested(text));
                      _noteController.clear();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF8B5CF6),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                  child: const Text('Add', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ),
              ],
            ),
            const Divider(height: 24),
            if (notes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Center(
                  child: Text('No notes yet. Add your personal reminders above.', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500)),
                ),
              )
            else ...[
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: pagedNotes.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final note = pagedNotes[i] as Map;
                  final id = (note['id'] ?? '').toString();
                  final isDone = note['is_completed'] == true;

                  DateTime? dt;
                  if (note['created_at'] != null) {
                    dt = DateTime.tryParse(note['created_at'].toString());
                  }
                  String timeSubtitle = '';
                  if (dt != null) {
                    timeSubtitle = DateFormat('EEE, d MMM • h:mm a').format(dt.toLocal());
                  }

                  return InkWell(
                    onTap: () {
                      context.read<SalesDashboardBloc>().add(ToggleNoteRequested(id, !isDone));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: Checkbox(
                              value: isDone,
                              activeColor: const Color(0xFF8B5CF6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                              onChanged: (_) {
                                context.read<SalesDashboardBloc>().add(ToggleNoteRequested(id, !isDone));
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (note['content'] ?? '').toString(),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: isDone ? Colors.grey.shade400 : const Color(0xFF1E293B),
                                    decoration: isDone ? TextDecoration.lineThrough : null,
                                    decorationColor: Colors.grey.shade400,
                                    decorationThickness: 2,
                                    fontWeight: isDone ? FontWeight.normal : FontWeight.w500,
                                  ),
                                ),
                                if (timeSubtitle.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    timeSubtitle,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: isDone ? Colors.grey.shade400 : const Color(0xFF64748B),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 16, color: Colors.grey.shade400),
                            onPressed: () {
                              context.read<SalesDashboardBloc>().add(DeleteNoteRequested(id));
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (totalItems > _notesPerPage) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Showing ${startIndex + 1}–${min(startIndex + _notesPerPage, totalItems)} of $totalItems notes',
                      style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                    ),
                    Row(
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: const Size(0, 28),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                          onPressed: currentPage > 1 ? () => setState(() => _notesPage = currentPage - 1) : null,
                          child: const Icon(Icons.chevron_left, size: 16),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text('$currentPage / $safeTotalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: const Size(0, 28),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                          onPressed: currentPage < safeTotalPages ? () => setState(() => _notesPage = currentPage + 1) : null,
                          child: const Icon(Icons.chevron_right, size: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  // --- WIDGET 4: RECENT ACTIVITY & LOG FEED (Same as Telecaller Image 3) ---
  Widget _buildRecentActivityCard(BuildContext context, List<dynamic> activityLogs) {
    final totalItems = activityLogs.length;
    final totalPages = totalItems <= 0 ? 1 : (totalItems / _activityPerPage).ceil();
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final currentPage = _activityPage.clamp(1, safeTotalPages);
    final startIndex = (currentPage - 1) * _activityPerPage;
    final pagedLogs = activityLogs.skip(startIndex).take(_activityPerPage).toList();

    return Card(
      elevation: 0.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.history_rounded, color: Color(0xFF2563EB), size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Recent Activity & Call Log',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'Today: $totalItems',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF64748B)),
                ),
              ],
            ),
            const Divider(height: 24),
            if (activityLogs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.history_toggle_off_rounded, size: 36, color: Colors.grey.shade400),
                      const SizedBox(height: 8),
                      Text('No activity logged today.', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                    ],
                  ),
                ),
              )
            else ...[
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: pagedLogs.length,
                separatorBuilder: (context, index) => const Divider(height: 16),
                itemBuilder: (context, i) {
                  final log = Map<String, dynamic>.from(pagedLogs[i] as Map);
                  final action = (log['action'] ?? 'Activity').toString();
                  final description = (log['description'] ?? '').toString();
                  final user = (log['user_name'] ?? 'System').toString();

                  String timeStr = '-';
                  if (log['created_at'] != null) {
                    final dt = DateTime.tryParse(log['created_at'].toString());
                    if (dt != null) timeStr = DateFormat('h:mm a').format(dt.toLocal());
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(timeStr, style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: Colors.grey)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              user,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: Color(0xFF1E293B)),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(6)),
                        child: Text(action, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          '“$description”',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700, fontStyle: FontStyle.italic),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  );
                },
              ),
              if (totalItems > _activityPerPage) ...[
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Showing ${startIndex + 1}–${min(startIndex + _activityPerPage, totalItems)} of $totalItems activities',
                      style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                    ),
                    Row(
                      children: [
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: const Size(0, 28),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                          onPressed: currentPage > 1 ? () => setState(() => _activityPage = currentPage - 1) : null,
                          child: const Icon(Icons.chevron_left, size: 16),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text('$currentPage / $safeTotalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: const Size(0, 28),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                          onPressed: currentPage < safeTotalPages ? () => setState(() => _activityPage = currentPage + 1) : null,
                          child: const Icon(Icons.chevron_right, size: 16),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _clickableKpi(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    String route, {
    String? subLabel,
    Color? accentColor,
    double? cardWidth,
  }) {
    return _SalesRefKpiTile(
      title: title,
      value: value,
      subLabel: subLabel,
      icon: icon,
      accentColor: accentColor ?? CRMColors.primary,
      width: cardWidth ?? 220,
      onTap: () {
        ThemeManager().setRentMode(_isRentMode);
        context.go(route);
      },
    );
  }

  // --- NEW WIDGET: RECENT PROPERTIES LISTED (Exact bottom side of KPI cards grid) ---
  Widget _buildRecentPropertiesCard(BuildContext context, List<dynamic> properties) {
    final modeProps = properties.where(_matchesMode).toList();

    // Extract all distinct areas available in current mode properties for filter dialog
    final allDistinctAreas = modeProps
        .map((p) => (p is Map ? (p['area_name'] ?? p['area'] ?? p['address'] ?? '') : '').toString().trim())
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    // Filter by Area (Multi-select)
    var filteredProps = modeProps;
    if (_selectedPropertyAreas.isNotEmpty) {
      filteredProps = filteredProps.where((p) {
        if (p is! Map) return false;
        final a = (p['area_name'] ?? p['area'] ?? p['address'] ?? '').toString().trim().toLowerCase();
        return _selectedPropertyAreas.any((sel) => a.contains(sel.toLowerCase()));
      }).toList();
    }

    // Price Sorting (Radio buttons: Default/Newest First, High to Low, Low to High)
    if (_propertyPriceSort == 'high_to_low') {
      filteredProps.sort((a, b) {
        final aPrice = num.tryParse((a['price'] ?? 0).toString()) ?? 0;
        final bPrice = num.tryParse((b['price'] ?? 0).toString()) ?? 0;
        return bPrice.compareTo(aPrice);
      });
    } else if (_propertyPriceSort == 'low_to_high') {
      filteredProps.sort((a, b) {
        final aPrice = num.tryParse((a['price'] ?? 0).toString()) ?? 0;
        final bPrice = num.tryParse((b['price'] ?? 0).toString()) ?? 0;
        return aPrice.compareTo(bPrice);
      });
    } else {
      // Default Order — Newest First
      filteredProps.sort((a, b) {
        final aDate = DateTime.tryParse((a['created_at'] ?? a['createdAt'] ?? '').toString()) ?? DateTime(1970);
        final bDate = DateTime.tryParse((b['created_at'] ?? b['createdAt'] ?? '').toString()) ?? DateTime(1970);
        return bDate.compareTo(aDate);
      });
    }

    final hasActiveFilters = _selectedPropertyAreas.isNotEmpty || _propertyPriceSort != 'none';
    final activeFilterCount = _selectedPropertyAreas.length + (_propertyPriceSort != 'none' ? 1 : 0);

    final totalItems = filteredProps.length;
    final totalPages = totalItems <= 0 ? 1 : (totalItems / _propertiesPerPage).ceil();
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final currentPage = _propertiesPage.clamp(1, safeTotalPages);
    final startIndex = (currentPage - 1) * _propertiesPerPage;
    final pagedProps = filteredProps.skip(startIndex).take(_propertiesPerPage).toList();

    if (MobileLayout.isMobileShell(MediaQuery.sizeOf(context).width)) {
      return _buildMobileRecentPropertiesCard(context, filteredProps, currentPage, safeTotalPages, startIndex, pagedProps);
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: const Icon(Icons.domain_rounded, color: Color(0xFF1D4ED8), size: 16),
                ),
                const SizedBox(width: 10),
                const Text('Recent Properties Listed', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(999)),
                  child: Text('$totalItems', style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF475569))),
                ),
                const Spacer(),
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => context.go('/properties'),
                    child: const Text(
                      'View all inventory →',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF047857)),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: Color(0xFFE5E7EB)),
          if (filteredProps.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34, horizontal: 18),
              child: Center(
                child: Text(
                  _isRentMode
                      ? 'No rental properties listed in inventory yet.'
                      : 'No re-sale properties listed in inventory yet.',
                  style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
              ),
            )
          else ...[
            Table(
              columnWidths: const {
                0: FixedColumnWidth(32),
                1: FlexColumnWidth(2.9),
                2: FlexColumnWidth(1.2),
                3: FlexColumnWidth(0.95),
                4: FlexColumnWidth(1.15),
              },
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FAFC),
                    border: Border(bottom: BorderSide(color: Color(0xFFE5E7EB))),
                  ),
                  children: [
                    for (final h in const ['#', 'PROPERTY', 'PRICE', 'TYPE', 'AREA'])
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        child: Text(
                          h,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                  ],
                ),
                ...pagedProps.asMap().entries.map((entry) {
                  final index = (currentPage - 1) * _propertiesPerPage + entry.key + 1;
                  final prop = entry.value as Map;
                  final propId = (prop['id'] ?? '').toString();
                  final code = (prop['property_code'] ?? prop['code'] ?? 'PROP').toString();
                  final title = (prop['title'] ?? code).toString();
                  final listingType = (prop['listing_type'] ?? prop['listingType'] ?? 'Sale').toString();
                  final isRent = _isRentMode ? !listingType.toLowerCase().contains('sale') : listingType.toLowerCase().contains('rent');
                  final priceVal = prop['price'];
                  final priceStr = _formatPropPrice(priceVal, isRent: isRent);

                  final images = prop['images'] as List? ?? [];
                  final coverImg = images.isNotEmpty ? images.first.toString() : null;

                  String timeStr = '-';
                  String timeAgo = '';
                  final dateStr = prop['created_at'] ?? prop['createdAt'];
                  if (dateStr != null) {
                    final dt = DateTime.tryParse(dateStr.toString())?.toLocal();
                    if (dt != null) {
                      timeStr = DateFormat('d MMM, h:mm a').format(dt);
                      timeAgo = _formatTimeAgo(dt);
                    }
                  }

                  String areaStr = '';
                  final rawArea = prop['area_name'] ?? prop['area'];
                  if (rawArea is Map) {
                    areaStr = (rawArea['area_name'] ?? rawArea['name'] ?? '').toString();
                  } else if (rawArea != null && rawArea.toString().trim().isNotEmpty) {
                    areaStr = rawArea.toString().trim();
                  }
                  if (areaStr.isEmpty) {
                    areaStr = (prop['address'] ?? prop['location'] ?? '').toString().trim();
                  }
                  if (areaStr.isEmpty) areaStr = '-';

                  final VoidCallback? onPropTap = propId.isNotEmpty
                      ? () => _openPropertyDetails(context, propId)
                      : null;

                  return TableRow(
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: Color(0xFFF1F5F9))),
                    ),
                    children: [
                      _rowCell(onPropTap, Text('$index', style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)))),
                      _rowCell(
                        onPropTap,
                        Row(
                          children: [
                            Container(
                              width: 44,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(7),
                                image: coverImg != null && coverImg.startsWith('http')
                                    ? DecorationImage(image: NetworkImage(coverImg), fit: BoxFit.cover)
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                                  ),
                                  Text(
                                    '$timeStr • $code${timeAgo.isNotEmpty ? ' · $timeAgo' : ''}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      _rowCell(onPropTap, Text(priceStr, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF0F172A)))),
                      _rowCell(
                        onPropTap,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: isRent ? const Color(0xFFEFF6FF) : const Color(0xFFF5F3FF),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              listingType.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: isRent ? const Color(0xFF1D4ED8) : const Color(0xFF7C3AED),
                              ),
                            ),
                          ),
                        ),
                      ),
                      _rowCell(
                        onPropTap,
                        Text(
                          areaStr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12.5, color: Color(0xFF0F172A)),
                        ),
                      ),
                    ],
                  );
                }),
              ],
            ),
            if (totalItems > _propertiesPerPage) ...[
              const Divider(height: 1, color: Color(0xFFE5E7EB)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Showing ${totalItems == 0 ? 0 : (currentPage - 1) * _propertiesPerPage + 1}–${min(currentPage * _propertiesPerPage, totalItems)} of $totalItems properties',
                      style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                    Row(
                      children: [
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                          ),
                          onPressed: currentPage > 1 ? () => setState(() => _propertiesPage = currentPage - 1) : null,
                          icon: const Icon(Icons.chevron_left, size: 16),
                          label: const Text('Previous', style: TextStyle(fontSize: 12)),
                        ),
                        const SizedBox(width: 8),
                        Text('Page $currentPage of $safeTotalPages', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
                          ),
                          onPressed: currentPage < safeTotalPages ? () => setState(() => _propertiesPage = currentPage + 1) : null,
                          icon: const Icon(Icons.chevron_right, size: 16),
                          label: const Text('Next', style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
          ],
        ),
      );
  }

  Widget _rowCell(VoidCallback? onTap, Widget child) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
        child: child,
      ),
    );
  }

  Future<void> _openPropertyDetails(BuildContext context, String propertyId) async {
    try {
      final p = await PropertiesRepository().getPropertyById(propertyId, refreshFromServer: true);
      if (!mounted || !context.mounted) return;
      if (p != null) {
        showCRMPropertyDrawer(context, p);
      } else {
        context.push('/properties/$propertyId');
      }
    } catch (_) {
      if (!mounted || !context.mounted) return;
      context.push('/properties/$propertyId');
    }
  }

  void _showPropertiesFilterDialog(BuildContext context, List<String> availableAreas) {
    String tempPriceSort = _propertyPriceSort;
    final Set<String> tempSelectedAreas = Set<String>.from(_selectedPropertyAreas);
    String areaSearchQuery = '';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final filteredAreas = availableAreas.where((area) {
              if (areaSearchQuery.isEmpty) return true;
              return area.toLowerCase().contains(areaSearchQuery.toLowerCase());
            }).toList();

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
              contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              actionsPadding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(6)),
                    child: const Icon(Icons.tune_rounded, size: 18, color: Color(0xFF2563EB)),
                  ),
                  const SizedBox(width: 10),
                  const Text('Filter Recent Properties', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                ],
              ),
              content: SizedBox(
                width: CRMBreakpoints.adaptiveWidth(context, 420),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Section 1: Price Sorting (Radio buttons)
                      const Text('Price Sorting', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                      const SizedBox(height: 6),
                      RadioListTile<String>(
                        title: const Text('Default Order — Newest First', style: TextStyle(fontSize: 13)),
                        value: 'none',
                        groupValue: tempPriceSort,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF2563EB),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => tempPriceSort = val);
                        },
                      ),
                      RadioListTile<String>(
                        title: const Text('Price: High to Low', style: TextStyle(fontSize: 13)),
                        value: 'high_to_low',
                        groupValue: tempPriceSort,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF2563EB),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => tempPriceSort = val);
                        },
                      ),
                      RadioListTile<String>(
                        title: const Text('Price: Low to High', style: TextStyle(fontSize: 13)),
                        value: 'low_to_high',
                        groupValue: tempPriceSort,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        activeColor: const Color(0xFF2563EB),
                        onChanged: (val) {
                          if (val != null) setDialogState(() => tempPriceSort = val);
                        },
                      ),
                      const Divider(height: 24),

                      // Section 2: Area Filter (Multi-select + Search)
                      Row(
                        children: [
                          const Text('Filter by Area', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF1E293B))),
                          if (tempSelectedAreas.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(10)),
                              child: Text('${tempSelectedAreas.length} selected', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF2563EB))),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search areas...',
                          hintStyle: TextStyle(fontSize: 12.5, color: Colors.grey.shade500),
                          prefixIcon: const Icon(Icons.search, size: 18),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
                          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
                        ),
                        style: const TextStyle(fontSize: 13),
                        onChanged: (val) => setDialogState(() => areaSearchQuery = val.trim()),
                      ),
                      const SizedBox(height: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 180),
                        child: filteredAreas.isEmpty
                            ? Padding(
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                child: Center(
                                  child: Text('No matching areas found.', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade500)),
                                ),
                              )
                            : Scrollbar(
                                thumbVisibility: true,
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  itemCount: filteredAreas.length,
                                  itemBuilder: (context, index) {
                                    final area = filteredAreas[index];
                                    final isChecked = tempSelectedAreas.contains(area);
                                    return CheckboxListTile(
                                      title: Text(area, style: const TextStyle(fontSize: 12.5)),
                                      value: isChecked,
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      activeColor: const Color(0xFF2563EB),
                                      controlAffinity: ListTileControlAffinity.leading,
                                      onChanged: (val) {
                                        setDialogState(() {
                                          if (val == true) {
                                            tempSelectedAreas.add(area);
                                          } else {
                                            tempSelectedAreas.remove(area);
                                          }
                                        });
                                      },
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    setDialogState(() {
                      tempPriceSort = 'none';
                      tempSelectedAreas.clear();
                      areaSearchQuery = '';
                    });
                  },
                  child: const Text('Reset All', style: TextStyle(color: Colors.grey)),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  onPressed: () {
                    setState(() {
                      _propertyPriceSort = tempPriceSort;
                      _selectedPropertyAreas.clear();
                      _selectedPropertyAreas.addAll(tempSelectedAreas);
                      _propertiesPage = 1;
                    });
                    Navigator.pop(ctx);
                  },
                  child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _formatPropPrice(dynamic amount, {bool isRent = false}) {
    if (amount == null) return 'N/A';
    final num val = num.tryParse(amount.toString()) ?? 0;
    if (val <= 0) return 'N/A';
    if (isRent) {
      String formatted;
      if (val >= 10000000) {
        final cr = val / 10000000;
        final crStr = cr % 1 == 0 ? cr.toInt().toString() : cr.toStringAsFixed(cr * 10 % 1 == 0 ? 1 : 2);
        formatted = '₹$crStr Cr';
      } else if (val >= 100000) {
        final l = val / 100000;
        final lStr = l % 1 == 0 ? l.toInt().toString() : l.toStringAsFixed(l * 10 % 1 == 0 ? 1 : 2);
        formatted = '₹$lStr L';
      } else if (val >= 1000) {
        final k = val / 1000;
        final kStr = k % 1 == 0 ? k.toInt().toString() : k.toStringAsFixed(1);
        formatted = '₹$kStr K';
      } else {
        formatted = '₹$val';
      }
      return '$formatted / mo';
    }

    if (val >= 10000000) {
      final cr = val / 10000000;
      return '₹${cr % 1 == 0 ? cr.toInt().toString() : cr.toStringAsFixed(2)} Cr';
    } else if (val >= 100000) {
      final l = val / 100000;
      return '₹${l % 1 == 0 ? l.toInt().toString() : l.toStringAsFixed(2)} L';
    } else {
      return NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0).format(val);
    }
  }

  String _formatTimeAgo(DateTime? dt) {
    if (dt == null) return '';
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.isNegative || diff.inSeconds < 60) {
      return 'Added just now';
    } else if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return 'Added $m ${m == 1 ? 'minute' : 'minutes'} ago';
    } else if (diff.inHours < 24) {
      final h = diff.inHours;
      return 'Added $h ${h == 1 ? 'hour' : 'hours'} ago';
    } else if (diff.inDays < 30) {
      final d = diff.inDays;
      return 'Added $d ${d == 1 ? 'day' : 'days'} ago';
    } else if (diff.inDays < 365) {
      final months = (diff.inDays / 30).floor();
      return 'Added $months ${months == 1 ? 'month' : 'months'} ago';
    } else {
      final years = (diff.inDays / 365).floor();
      return 'Added $years ${years == 1 ? 'year' : 'years'} ago';
    }
  }


  Widget _campaignKpiCard(
    BuildContext context, {
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required VoidCallback onTap,
    double? cardWidth,
  }) {
    return _SalesRefKpiTile(
      title: title,
      value: value,
      subLabel: subtitle,
      icon: icon,
      accentColor: accentColor,
      width: cardWidth ?? 220,
      onTap: onTap,
    );
  }
}

class _SalesRefKpiTile extends StatefulWidget {
  final String title;
  final String value;
  final String? subLabel;
  final IconData icon;
  final Color accentColor;
  final double width;
  final VoidCallback onTap;

  const _SalesRefKpiTile({
    required this.title,
    required this.value,
    this.subLabel,
    required this.icon,
    required this.accentColor,
    required this.width,
    required this.onTap,
  });

  @override
  State<_SalesRefKpiTile> createState() => _SalesRefKpiTileState();
}

class _SalesRefKpiTileState extends State<_SalesRefKpiTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseLine = isDark ? const Color(0xFF24304F) : const Color(0xFFE5E7EB);
    final borderColor = Color.lerp(
      baseLine,
      widget.accentColor,
      _hovered ? 0.60 : 0.30,
    )!;

    return SizedBox(
      width: widget.width,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            constraints: const BoxConstraints(minHeight: 74),
            transform: Matrix4.translationValues(0, _hovered ? -1.0 : 0.0, 0),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131B33) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor, width: 1.5),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: widget.accentColor.withValues(alpha: 0.16),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                        spreadRadius: -6,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 9,
                  bottom: 9,
                  child: Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: widget.accentColor,
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(3),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.value,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w700,
                                height: 1.15,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: isDark
                                    ? Colors.white
                                    : const Color(0xFF0F172A),
                              ),
                            ),
                            if (widget.subLabel != null &&
                                widget.subLabel!.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              Text(
                                widget.subLabel!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isDark
                                      ? const Color(0xFF94A3B8)
                                      : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: widget.accentColor.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          widget.icon,
                          size: 14,
                          color: widget.accentColor,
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
    );
  }
}
