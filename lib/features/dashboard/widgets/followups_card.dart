import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/theme_manager.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/security/permission_matrix_service.dart';
import '../../../core/storage/local_repositories.dart';
import '../../../core/storage/model_mappers.dart';
import '../../../core/storage/repository_coordinator.dart';
import '../../requirements/models/requirement_model.dart';
import '../../requirements/repository/requirements_repository.dart';
import '../../requirements/services/followup_sync_engine.dart';
import '../../requirements/services/listing_lead_followups_service.dart';
import '../../users/bloc/users_bloc.dart';
import '../models/dashboard_summary.dart';

class FollowupsCard extends StatefulWidget {
  final List<DashboardFollowup> followups;
  final List<DashboardSiteVisit>? siteVisits;
  final VoidCallback? onViewAll;
  final Function(DashboardFollowup)? onFollowupTap;
  final VoidCallback? onAddFollowup;

  const FollowupsCard({
    super.key,
    required this.followups,
    this.siteVisits,
    this.onViewAll,
    this.onFollowupTap,
    this.onAddFollowup,
  });

  @override
  State<FollowupsCard> createState() => _FollowupsCardState();
}

class _FollowupsCardState extends State<FollowupsCard> {
  String _leadTypeTab = 'Property Listing'; // 'Property Listing' or 'Requirement'
  String _mainSection = 'Follow ups'; // 'Follow ups' or 'Site Visit Scheduled' (for Requirement Leads)
  String _activeTab = 'Today';
  late Future<List<RequirementModel>> _requirementsFuture;
  List<ListingLeadFollowup> _listingFollowups = [];
  List<ListingLeadFollowup> _requirementFollowups = [];
  List<Map<String, dynamic>> _salesPropertyListingLeads = [];
  final Set<String> _directPropertyListingIds = {};
  bool _followupsDataFetching = false;
  StreamSubscription? _requirementsStreamSub;
  StreamSubscription? _dashboardStreamSub;

  @override
  void initState() {
    super.initState();
    _requirementsFuture = RequirementsRepository().getRequirements(refreshFromServer: false);
    _loadLeadsFollowupSources();
    _requirementsStreamSub = RepositoryCoordinator().requirementsStream.listen((_) {
      if (mounted) {
        setState(() {
          _requirementsFuture = RequirementsRepository().getRequirements(refreshFromServer: false);
        });
        _loadLeadsFollowupSources();
      }
    });
    _dashboardStreamSub = RepositoryCoordinator().dashboardStream.listen((_) {
      if (mounted) {
        setState(() {
          _requirementsFuture = RequirementsRepository().getRequirements(refreshFromServer: false);
        });
        _loadLeadsFollowupSources();
      }
    });
  }

  Future<void> _loadLeadsFollowupSources() async {
    if (_followupsDataFetching) return;
    _followupsDataFetching = true;
    try {
      final user = RoleGuard.currentUser;
      final role = (user?.role ?? '').trim().toLowerCase();
      final isSuperAdmin = RoleGuard.isSuperAdmin(user?.role);
      final isAdmin = role == 'admin' || isSuperAdmin;
      final results = await Future.wait([
        ListingLeadFollowupsService.fetch().then<List<ListingLeadFollowup>>((r) => r.items).catchError((_) => <ListingLeadFollowup>[]),
        RequirementLeadFollowupsService.fetch().then<List<ListingLeadFollowup>>((r) => r.items).catchError((_) => <ListingLeadFollowup>[]),
        RequirementsRepository()
            .getSalesPropertyListingLeads(
              userId: user?.id ?? '',
              orgWide: isAdmin,
              allAdmins: isSuperAdmin,
            )
            .catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      final listingItems = results[0] as List<ListingLeadFollowup>;
      final reqItems = results[1] as List<ListingLeadFollowup>;
      final directRes = results[2] as Map<String, dynamic>;
      final mappedListing = <Map<String, dynamic>>[];
      final listingIds = <String>{};
      if (directRes['success'] == true) {
        final rawList = directRes['propertyListingLeads'] as List<dynamic>? ?? [];
        for (final e in rawList) {
          if (e is Map) {
            final m = Map<String, dynamic>.from(e);
            mappedListing.add(m);
            final id = m['id']?.toString() ?? '';
            final legacy = m['legacyRequirementId']?.toString() ?? '';
            if (id.isNotEmpty) listingIds.add(id);
            if (legacy.isNotEmpty) listingIds.add(legacy);
          }
        }
        final apiListingIds = directRes['propertyListingIds'];
        if (apiListingIds is List) {
          for (final id in apiListingIds) {
            final text = id?.toString() ?? '';
            if (text.isNotEmpty) listingIds.add(text);
          }
        }
      }
      setState(() {
        _listingFollowups = listingItems;
        _requirementFollowups = reqItems;
        if (mappedListing.isNotEmpty || listingIds.isNotEmpty) {
          _salesPropertyListingLeads = mappedListing;
          _directPropertyListingIds
            ..clear()
            ..addAll(listingIds);
        }
      });
    } finally {
      _followupsDataFetching = false;
    }
  }

  @override
  void dispose() {
    _requirementsStreamSub?.cancel();
    _dashboardStreamSub?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(FollowupsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.followups != widget.followups || oldWidget.siteVisits != widget.siteVisits) {
      _requirementsFuture = RequirementsRepository().getRequirements(refreshFromServer: false);
      _loadLeadsFollowupSources();
    }
  }

  static String _listingLeadModeLabel(Map<String, dynamic> lead) {
    final mode = lead['listingMode']?.toString().trim().toLowerCase() ?? '';
    return (mode == 're-sale' || mode == 'resale' || mode == 'sale') ? 'Re-Sale' : 'Rent';
  }

  static bool _isFollowupStatusText(String raw) {
    final s = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '');
    return s.contains('followup');
  }

  ({List<DashboardFollowup> today, List<DashboardFollowup> due, List<DashboardFollowup> future, List<DashboardFollowup> all})
      _categorizeListingFollowups(String targetListingType) {
    final activeLeads = <String, Map<String, dynamic>>{};
    for (final l in _salesPropertyListingLeads) {
      final id = l['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      if (_listingLeadModeLabel(l) != targetListingType) continue;
      final st = (l['status'] ?? l['sales_listing_status'] ?? 'None')
          .toString()
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s\-_]'), '');
      if (st == 'rejected' || st == 'interested' || st == 'completed' || st == 'won' || st == 'closed') {
        continue;
      }
      activeLeads[id] = l;
    }

    final byLead = <String, ListingLeadFollowup>{};
    for (final f in _listingFollowups) {
      if (!f.isPending) continue;
      final lead = activeLeads[f.leadId];
      if (lead == null && activeLeads.isNotEmpty) continue;
      if (lead != null) {
        final leadStatus = (lead['status'] ?? lead['sales_listing_status'] ?? '').toString().trim();
        final isInFollowup = leadStatus.isEmpty ||
            leadStatus.toLowerCase() == 'none' ||
            _isFollowupStatusText(leadStatus);
        if (!isInFollowup) continue;
      }
      final current = byLead[f.leadId];
      if (current == null || f.followupDate.isAfter(current.followupDate)) {
        byLead[f.leadId] = f;
      }
    }

    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final todayList = <DashboardFollowup>[];
    final dueList = <DashboardFollowup>[];
    final futureList = <DashboardFollowup>[];

    final sortedEntries = byLead.values.toList()
      ..sort((a, b) => a.followupDate.compareTo(b.followupDate));

    for (final f in sortedEntries) {
      final lead = activeLeads[f.leadId];
      final d = f.followupDate.toLocal();
      final day = DateTime(d.year, d.month, d.day);
      final name = (lead?['clientName']?.toString().trim().isNotEmpty == true)
          ? lead!['clientName'].toString().trim()
          : ((f.customerName?.trim().isNotEmpty == true) ? f.customerName!.trim() : 'Client');
      final phone = (lead?['phone']?.toString().trim().isNotEmpty == true)
          ? lead!['phone'].toString().trim()
          : (f.phone ?? '');
      final item = DashboardFollowup(
        id: f.id,
        clientName: name,
        mobile: phone,
        followupDate: f.followupDate.toUtc().toIso8601String(),
        notes: (f.remarks != null && f.remarks!.trim().isNotEmpty) ? f.remarks! : null,
        status: f.status,
        requirementId: f.leadId,
        requirementCustomerName: name,
        creatorName: f.createdByName,
        salespersonName: (f.salesUserName?.trim().isNotEmpty == true)
            ? f.salesUserName!.trim()
            : lead?['assignedToName']?.toString(),
      );
      if (day == todayDate) {
        todayList.add(item);
      } else if (day.isBefore(todayDate)) {
        dueList.add(item);
      } else {
        futureList.add(item);
      }
    }
    dueList.sort((a, b) => b.followupDate.compareTo(a.followupDate));
    final all = [...todayList, ...dueList, ...futureList];
    return (today: todayList, due: dueList, future: futureList, all: all);
  }

  List<DashboardFollowup> get _requirementDashboardFollowups {
    final sorted = List<ListingLeadFollowup>.from(_requirementFollowups)
      ..sort((a, b) {
        if (a.isPending && !b.isPending) return -1;
        if (!a.isPending && b.isPending) return 1;
        return b.followupDate.compareTo(a.followupDate);
      });
    return [
      for (final f in sorted)
        if (f.status != 'Cancelled' && (f.requirementId?.isNotEmpty == true || f.leadId.isNotEmpty))
          DashboardFollowup(
            id: f.id,
            clientName: f.customerName ?? '',
            mobile: f.phone ?? '',
            followupDate: f.followupDate.toUtc().toIso8601String(),
            notes: (f.remarks != null && f.remarks!.trim().isNotEmpty) ? f.remarks! : null,
            status: f.status,
            requirementId: (f.requirementId?.isNotEmpty == true ? f.requirementId : f.leadId),
            requirementCustomerName: f.customerName,
            creatorName: f.createdByName,
            salespersonName: f.salesUserName,
          ),
    ];
  }

  Widget _buildMainModeButton({
    required String label,
    required IconData icon,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    final primaryColor = ThemeManager().primaryColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor
              : (isDark ? const Color(0xFF243044) : const Color(0xFFF1F4F9)),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? primaryColor
                : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: primaryColor.withValues(alpha: 0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  )
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13,
              color: isSelected
                  ? Colors.white
                  : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569)),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: PermissionMatrixService.instance,
      builder: (context, _) {
        final role = RoleGuard.currentUser?.role ?? 'Admin';
        final permService = PermissionMatrixService.instance;
        // For Admin these toggles only control the "+ Add" button; both sections stay visible.
        final isAdminRole = role.trim().toLowerCase() == 'admin';
        final canViewFollowups = isAdminRole || RoleGuard.isSuperAdmin(role) || permService.hasPermission(role, 'page.dashboard.followups');
        final canViewSiteVisits = isAdminRole || RoleGuard.isSuperAdmin(role) || permService.hasPermission(role, 'page.dashboard.site_visits');

        if (!canViewFollowups && !canViewSiteVisits) {
          return const SizedBox.shrink();
        }

        if (!canViewFollowups && _mainSection == 'Follow ups') {
          _mainSection = 'Site Visit Scheduled';
        } else if (!canViewSiteVisits && _mainSection == 'Site Visit Scheduled') {
          _mainSection = 'Follow ups';
        }

        final isDark = ThemeManager().isDarkMode;

        return FutureBuilder<List<RequirementModel>>(
      future: _requirementsFuture,
      builder: (context, snapshot) {
        final reqsList = (snapshot.data ?? [])
            .where((r) => !_directPropertyListingIds.contains(r.id))
            .toList();

        List<dynamic>? users;
        try {
          final usersState = context.read<UsersBloc>().state;
          if (usersState is UsersLoaded) {
            users = usersState.users;
          }
        } catch (_) {}

        final localFollowups = FollowupLocalRepository.inMemory.values.map((fl) => fl.toModel()).toList();
        final targetListingType = ThemeManager().isRentMode ? 'Rent' : 'Re-Sale';

        // 1. Property Listing Leads follow-ups (matches Leads -> Follow-ups -> Property listing leads)
        final listingSync = _categorizeListingFollowups(targetListingType);

        // 2. Requirement Leads follow-ups & site visits (matches Leads -> Follow-ups -> Requirement leads)
        final existingIds = <String>{};
        final combinedReqServerFollowups = <DashboardFollowup>[];
        for (final f in [..._requirementDashboardFollowups, ...widget.followups]) {
          if (existingIds.add(f.id)) {
            combinedReqServerFollowups.add(f);
          }
        }

        List<DashboardFollowup> excludeListing(List<DashboardFollowup> items, Map<String, RequirementModel> map) {
          return items.where((f) {
            final id = map[f.id]?.id ?? f.requirementId;
            return id == null || !_directPropertyListingIds.contains(id);
          }).toList();
        }

        final reqFollowupSync = FollowupSyncEngine.categorizeFollowups(
          serverFollowups: combinedReqServerFollowups,
          localFollowups: localFollowups,
          reqsList: reqsList,
          siteVisits: widget.siteVisits,
          isSiteVisitSection: false,
          targetListingType: targetListingType,
          currentUser: RoleGuard.currentUser,
          users: users,
          onlyFollowupStatusLeads: true,
        );
        final reqSiteVisitSync = FollowupSyncEngine.categorizeFollowups(
          serverFollowups: combinedReqServerFollowups,
          localFollowups: localFollowups,
          reqsList: reqsList,
          siteVisits: widget.siteVisits,
          isSiteVisitSection: true,
          targetListingType: targetListingType,
          currentUser: RoleGuard.currentUser,
          users: users,
          onlyFollowupStatusLeads: true,
        );

        final reqFollowupCount = excludeListing(reqFollowupSync.allClients, reqFollowupSync.followupToReqMap).length;
        final reqSiteVisitCount = excludeListing(reqSiteVisitSync.allClients, reqSiteVisitSync.followupToReqMap).length;
        final reqTotalCount = reqFollowupCount + reqSiteVisitCount;

        final isListingTab = _leadTypeTab == 'Property Listing';
        final isSiteVisitSection = !isListingTab && _mainSection == 'Site Visit Scheduled';

        final List<DashboardFollowup> todayList;
        final List<DashboardFollowup> dueList;
        final List<DashboardFollowup> futureList;
        if (isListingTab) {
          todayList = listingSync.today;
          dueList = listingSync.due;
          futureList = listingSync.future;
        } else {
          final activeReqSync = isSiteVisitSection ? reqSiteVisitSync : reqFollowupSync;
          todayList = excludeListing(activeReqSync.today, activeReqSync.followupToReqMap);
          dueList = excludeListing(activeReqSync.due, activeReqSync.followupToReqMap);
          futureList = excludeListing(activeReqSync.future, activeReqSync.followupToReqMap);
        }

        List<DashboardFollowup> activeItems;
        if (_activeTab == 'Due') {
          activeItems = dueList;
        } else if (_activeTab == 'Future') {
          activeItems = futureList;
        } else {
          activeItems = todayList;
        }

        final totalPending = listingSync.all.length + reqTotalCount;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.02),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Card Header ──────────────────────────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_available_rounded,
                      size: 18,
                      color: ThemeManager().primaryColor,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Scheduled',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isDark
                            ? const Color(0xFFF8FAFC)
                            : const Color(0xFF14213D),
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ThemeManager().primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '$totalPending Pending',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: ThemeManager().primaryColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    if (canViewSiteVisits)
                      InkWell(
                        onTap: () => context.go(
                          '/requirements?tab=Follow-ups&section=Site%20Visit%20Scheduled',
                        ),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: ThemeManager()
                                .primaryColor
                                .withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Site visits',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: ThemeManager().primaryColor,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 13,
                                color: ThemeManager().primaryColor,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // ── Main Two Tabs: Property listing leads vs Requirement Leads ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMainModeButton(
                        label: 'Property listing leads (${listingSync.all.length})',
                        icon: Icons.home_work_rounded,
                        isSelected: isListingTab,
                        isDark: isDark,
                        onTap: () => setState(() => _leadTypeTab = 'Property Listing'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _buildMainModeButton(
                        label: 'Requirement Leads ($reqTotalCount)',
                        icon: Icons.people_alt_rounded,
                        isSelected: !isListingTab,
                        isDark: isDark,
                        onTap: () => setState(() => _leadTypeTab = 'Requirement'),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Requirement Leads Sub-Tabs: Follow ups vs Site visit Scheduled ──
              if (!isListingTab && canViewFollowups && canViewSiteVisits) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildMainModeButton(
                          label: 'Follow ups ($reqFollowupCount)',
                          icon: Icons.phone_callback_rounded,
                          isSelected: _mainSection == 'Follow ups',
                          isDark: isDark,
                          onTap: () => setState(() => _mainSection = 'Follow ups'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _buildMainModeButton(
                          label: 'Site visit Scheduled ($reqSiteVisitCount)',
                          icon: Icons.directions_car_rounded,
                          isSelected: _mainSection == 'Site Visit Scheduled',
                          isDark: isDark,
                          onTap: () => setState(() => _mainSection = 'Site Visit Scheduled'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 10),

              // ── Segment Sub-Tabs: Today's, Due, Future ────────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF243044)
                        : const Color(0xFFF1F4F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      _buildTab('Today', "Today's (${todayList.length})", isDark),
                      _buildTab('Due', 'Due (${dueList.length})', isDark),
                      _buildTab('Future', 'Future (${futureList.length})', isDark),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),
              Divider(
                height: 1,
                color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
              ),

              // ── Items List ───────────────────────────────────────
              if (activeItems.isNotEmpty)
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activeItems.length.clamp(0, 4),
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color:
                        isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
                  ),
                  itemBuilder: (context, index) {
                    final item = activeItems[index];
                    return _buildFollowupRow(item, isDark);
                  },
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.done_all_rounded,
                          size: 36,
                          color: ThemeManager().primaryColor.withValues(alpha: 0.35),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isSiteVisitSection ? 'No $_activeTab site visits' : 'No $_activeTab follow-ups',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFF8FAFC)
                                : const Color(0xFF14213D),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          isSiteVisitSection ? 'Scheduled site visits will appear here.' : 'Scheduled reminders will appear here.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF68738A),
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),

              Divider(
                height: 1,
                color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
              ),

              // ── Bottom "View All" Button ──────────────
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 38,
                  child: OutlinedButton(
                    onPressed:
                        widget.onViewAll ??
                        () => context.go('/requirements?tab=Follow-ups&section=${isSiteVisitSection ? "Site Visit Scheduled" : "Follow ups"}'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: ThemeManager().primaryColor,
                      side: BorderSide(color: ThemeManager().primaryColor, width: 1),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      isSiteVisitSection ? 'View All Site Visits' : 'View All Follow-ups',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
      },
    );
  }

  Widget _buildTab(String key, String label, bool isDark) {
    final isSelected = _activeTab == key;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _activeTab = key),
        child: Container(
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? const Color(0xFF1E293B) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.05),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? ThemeManager().primaryColor
                  : (isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF68738A)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFollowupRow(DashboardFollowup item, bool isDark) {
    final role = (RoleGuard.currentUser?.role ?? '').toLowerCase();
    final isRealAdmin = role == 'admin' || role == 'super admin';

    final clientName = item.clientName.isNotEmpty
        ? item.clientName
        : (item.requirementCustomerName ?? 'Client');
    final phone = item.mobile;
    final modeLabel = ThemeManager().isRentMode ? 'Rent' : 'Re-Sale';
    final property = [
      if (item.propertyTitle != null && item.propertyTitle!.isNotEmpty)
        item.propertyTitle!
      else
        modeLabel,
      if (item.notes != null && item.notes!.isNotEmpty) item.notes!,
    ].join(' · ');

    final dt = parseFollowupDateTime(item.followupDate);
    final timeText = dt != null
        ? DateFormat('d MMM, h:mm a').format(dt)
        : (item.followupDate.isNotEmpty ? item.followupDate : 'Scheduled');

    final displaySalesperson = (item.salespersonName != null &&
            item.salespersonName!.trim().isNotEmpty &&
            item.salespersonName != 'System' &&
            item.salespersonName != 'Unassigned')
        ? item.salespersonName!.trim()
        : ((item.creatorName != null &&
                item.creatorName!.trim().isNotEmpty &&
                item.creatorName != 'System' &&
                item.creatorName != 'Unassigned')
            ? item.creatorName!.trim()
            : null);

    final primaryColor = ThemeManager().primaryColor;

    return InkWell(
      onTap: () => widget.onFollowupTap?.call(item),
      hoverColor: isDark ? const Color(0xFF243044) : const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: primaryColor.withValues(alpha: 0.1),
              child: Text(
                clientName.isNotEmpty ? clientName[0].toUpperCase() : 'C',
                style: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    clientName,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFF8FAFC)
                          : const Color(0xFF14213D),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (isRealAdmin && displaySalesperson != null && displaySalesperson.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.person_outline_rounded,
                          size: 12,
                          color: Color(0xFF6366F1),
                        ),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            'Salesperson: $displaySalesperson',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF6366F1),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (property.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      property,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF68738A),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  timeText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: primaryColor,
                  ),
                ),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  InkWell(
                    onTap: () async {
                      final uri = Uri.parse(
                        'tel:${phone.replaceAll(' ', '')}',
                      );
                      if (await canLaunchUrl(uri)) launchUrl(uri);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.phone_in_talk_rounded,
                          size: 12,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF68738A),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          phone,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF68738A),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
