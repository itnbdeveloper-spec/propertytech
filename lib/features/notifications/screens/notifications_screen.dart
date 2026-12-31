import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/dio_client.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/services/app_notifier_service.dart';
import '../../../core/services/notification_center.dart';
import '../../properties/widgets/properties_ui/properties_widgets.dart';
import '../utils/notification_ui_helper.dart';
import '../widgets/notification_feed_item.dart';
import '../widgets/notifications_scope.dart';
import '../widgets/notifications_sidebar.dart';

/// Full Notifications center (`/notifications`) matching `notifications.html`,
/// `assets/pages.css`, `assets/fixes.js`, and `assets/dark-fix.css`.
///
/// When rendered inside `CRMAppShell` (which provides [NotificationsScope]),
/// it reads the live merged notification feed and forwards mutations back to
/// the shell so the header badge and popover stay in sync. It also supports
/// standalone instantiation and dependency-injected overrides for testing.
class NotificationsScreen extends StatefulWidget {
  final List<dynamic>? initialNotifications;
  final Future<List<dynamic>> Function()? onLoadNotifications;
  final Future<void> Function(String id)? onMarkRead;
  final Future<void> Function()? onMarkAllRead;
  final Future<void> Function(String id)? onDelete;
  final ValueChanged<dynamic>? onTapNotification;
  final ValueChanged<String>? onNavigateRoute;
  final DateTime Function()? nowProvider;

  const NotificationsScreen({
    super.key,
    this.initialNotifications,
    this.onLoadNotifications,
    this.onMarkRead,
    this.onMarkAllRead,
    this.onDelete,
    this.onTapNotification,
    this.onNavigateRoute,
    this.nowProvider,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _enterController;

  NotificationCategory _selectedCategory = NotificationCategory.all;
  bool _unreadOnly = false;
  NotificationTimeFilter _timeFilter = NotificationTimeFilter.anyTime;
  String _searchQuery = '';

  List<dynamic> _standaloneItems = <dynamic>[];
  bool _standaloneLoading = false;
  bool _standaloneLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    if (widget.initialNotifications != null) {
      _standaloneItems = widget.initialNotifications!
          .map((e) => e is Map ? Map<String, dynamic>.from(e) : e)
          .toList();
      _standaloneLoadedOnce = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _enterController.value = 1.0;
      } else {
        _enterController.forward();
      }
      final scope = NotificationsScope.maybeOf(context);
      if (scope != null && widget.initialNotifications == null) {
        scope.onRefresh();
      } else if (!_standaloneLoadedOnce) {
        _loadStandaloneNotifications();
      }
    });
  }

  @override
  void dispose() {
    _enterController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  DateTime _now() => widget.nowProvider?.call() ?? DateTime.now();

  Future<void> _loadStandaloneNotifications() async {
    if (_standaloneLoading) return;
    setState(() => _standaloneLoading = true);
    try {
      List<dynamic> loaded;
      if (widget.onLoadNotifications != null) {
        loaded = await widget.onLoadNotifications!();
      } else {
        final response = await DioClient.dio.get(
          '/notifications',
          queryParameters: {'page': 1, 'limit': 100},
        );
        final raw = response.data;
        if (raw is List) {
          loaded = raw;
        } else if (raw is Map) {
          final dataNode = raw['data'] ?? raw;
          if (dataNode is List) {
            loaded = dataNode;
          } else if (dataNode is Map && dataNode['notifications'] is List) {
            loaded = List<dynamic>.from(dataNode['notifications'] as List);
          } else {
            loaded = <dynamic>[];
          }
        } else {
          loaded = <dynamic>[];
        }
      }
      if (!mounted) return;
      setState(() {
        _standaloneItems = loaded
            .map((e) => e is Map ? Map<String, dynamic>.from(e) : e)
            .toList();
        _standaloneLoading = false;
        _standaloneLoadedOnce = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _standaloneLoading = false;
        _standaloneLoadedOnce = true;
      });
    }
  }

  List<dynamic> _activeNotifications(NotificationsScope? scope) {
    if (widget.initialNotifications != null || scope == null) {
      return _standaloneItems;
    }
    return scope.notifications;
  }

  bool _isLoading(NotificationsScope? scope) {
    if (widget.initialNotifications != null || scope == null) {
      return _standaloneLoading;
    }
    return scope.isLoading;
  }

  Future<void> _markOneRead(dynamic raw, NotificationsScope? scope) async {
    final id = NotificationUiHelper.idOf(raw);
    if (id.isEmpty) return;

    if (widget.onMarkRead != null) {
      await widget.onMarkRead!(id);
    }

    if (widget.initialNotifications == null && scope != null) {
      await scope.onMarkRead(id);
      return;
    }

    setState(() {
      for (final item in _standaloneItems) {
        if (item is Map && NotificationUiHelper.idOf(item) == id) {
          item['is_read'] = true;
        }
      }
    });

    if (widget.onMarkRead == null && widget.initialNotifications == null) {
      try {
        if (id.startsWith('local_') || id.startsWith('due_')) {
          await NotificationCenter.markAsRead(id);
        } else {
          await DioClient.dio.patch('/notifications/$id/read');
        }
      } catch (_) {}
    }
  }

  Future<void> _markAllRead(NotificationsScope? scope) async {
    if (widget.onMarkAllRead != null) {
      await widget.onMarkAllRead!();
    }

    if (widget.initialNotifications == null && scope != null) {
      await scope.onMarkAllRead();
      return;
    }

    setState(() {
      for (final item in _standaloneItems) {
        if (item is Map) {
          item['is_read'] = true;
        }
      }
    });

    if (widget.onMarkAllRead == null && widget.initialNotifications == null) {
      try {
        await NotificationCenter.markAllAsRead();
        await DioClient.dio.patch('/notifications/read-all');
      } catch (_) {}
    }
  }

  Future<void> _dismissNotification(
    dynamic raw,
    NotificationsScope? scope,
  ) async {
    final id = NotificationUiHelper.idOf(raw);
    if (id.isEmpty) return;

    if (widget.onDelete != null) {
      await widget.onDelete!(id);
    }

    if (widget.initialNotifications == null && scope != null) {
      await scope.onDelete(id);
      return;
    }

    setState(() {
      _standaloneItems.removeWhere(
        (item) => NotificationUiHelper.idOf(item) == id,
      );
    });

    if (widget.onDelete == null && widget.initialNotifications == null) {
      try {
        await NotificationCenter.deleteNotification(
          id,
          title: NotificationUiHelper.titleOf(raw),
          message: NotificationUiHelper.messageOf(raw),
        );
        if (!id.startsWith('local_') && !id.startsWith('due_')) {
          await DioClient.dio.delete('/notifications/$id');
        }
      } catch (_) {}
    }
  }

  Future<void> _handleOpenNotification(
    dynamic raw,
    NotificationsScope? scope,
  ) async {
    if (!NotificationUiHelper.isRead(raw)) {
      await _markOneRead(raw, scope);
    }
    if (widget.onTapNotification != null) {
      widget.onTapNotification!(raw);
      return;
    }
    if (widget.initialNotifications == null && scope != null) {
      scope.onTapNotification(raw);
      return;
    }
    AppNotifierService.handleNotificationTap(raw);
  }

  void _navigateTo(String route) {
    if (widget.onNavigateRoute != null) {
      widget.onNavigateRoute!(route);
      return;
    }
    GoRouter.maybeOf(context)?.go(route);
  }

  List<dynamic> _applyFilters(List<dynamic> items) {
    final q = _searchQuery.trim().toLowerCase();
    final now = _now();
    return items.where((item) {
      if (!NotificationUiHelper.matchesCategory(item, _selectedCategory)) {
        return false;
      }
      if (_unreadOnly && NotificationUiHelper.isRead(item)) {
        return false;
      }
      if (_timeFilter != NotificationTimeFilter.anyTime &&
          NotificationUiHelper.dayBucket(item, now: now) != _timeFilter.label) {
        return false;
      }
      if (q.isNotEmpty) {
        final haystack =
            '${NotificationUiHelper.titleOf(item)} ${NotificationUiHelper.messageOf(item)} ${NotificationUiHelper.badgeLabel(item)}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      return true;
    }).toList();
  }

  Widget _staggerSection({required int index, required Widget child}) {
    final start = (index * 0.1).clamp(0.0, 0.5);
    final curve = CurvedAnimation(
      parent: _enterController,
      curve: Interval(start, 1.0, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (context, inner) {
        return Opacity(
          opacity: curve.value,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - curve.value)),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scope = NotificationsScope.maybeOf(context);
    final items = _activeNotifications(scope);
    final loading = _isLoading(scope);
    final hasMore = widget.initialNotifications == null &&
        scope != null &&
        scope.hasMore;
    final now = _now();

    final unreadCount =
        items.where((n) => !NotificationUiHelper.isRead(n)).length;
    final todayCount = items
        .where((n) => NotificationUiHelper.dayBucket(n, now: now) == 'Today')
        .length;
    final leadsFollowupsCount = items.where((n) {
      final cat = NotificationUiHelper.classifyCategory(n);
      return cat == NotificationCategory.leads ||
          cat == NotificationCategory.followUps;
    }).length;
    final systemCount = items
        .where((n) =>
            NotificationUiHelper.classifyCategory(n) ==
            NotificationCategory.system)
        .length;

    final totalCounts = <NotificationCategory, int>{
      for (final cat in NotificationCategory.values)
        cat: items
            .where((n) => NotificationUiHelper.matchesCategory(n, cat))
            .length,
    };
    final unreadCounts = <NotificationCategory, int>{
      for (final cat in NotificationCategory.values)
        cat: items
            .where((n) =>
                NotificationUiHelper.matchesCategory(n, cat) &&
                !NotificationUiHelper.isRead(n))
            .length,
    };

    final filtered = _applyFilters(items);
    final followUpsRoute = RoleGuard.isTelecaller(RoleGuard.currentUser?.role)
        ? '/telecaller/callbacks'
        : '/requirements';

    return AppShellTokens.applyHeaderTypography(
      context,
      LayoutBuilder(
        builder: (context, constraints) {
          final isCompactWidth = constraints.maxWidth < 900;
          final isMobileWidth = constraints.maxWidth < 768;
          final pagePadding = isMobileWidth
              ? const EdgeInsets.fromLTRB(14, 16, 14, 24)
              : const EdgeInsets.fromLTRB(24, 20, 24, 28);

          return SingleChildScrollView(
            padding: pagePadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _staggerSection(
                  index: 0,
                  child: _buildPageHeader(
                    context: context,
                    isDark: isDark,
                    isMobile: isMobileWidth,
                    hasUnread: unreadCount > 0 || items.isNotEmpty,
                    onOpenSettings: () => _navigateTo('/settings'),
                    onMarkAllRead: () => _markAllRead(scope),
                  ),
                ),
                const SizedBox(height: 18),
                _staggerSection(
                  index: 1,
                  child: _buildSummaryStrip(
                    isDark: isDark,
                    isCompact: isCompactWidth,
                    unreadCount: unreadCount,
                    todayCount: todayCount,
                    leadsFollowupsCount: leadsFollowupsCount,
                    systemCount: systemCount,
                  ),
                ),
                const SizedBox(height: 18),
                _staggerSection(
                  index: 2,
                  child: _buildMainContent(
                    isDark: isDark,
                    isCompact: isCompactWidth,
                    isMobile: isMobileWidth,
                    totalCounts: totalCounts,
                    unreadCounts: unreadCounts,
                    filtered: filtered,
                    loading: loading && items.isEmpty,
                    hasMore: hasMore,
                    now: now,
                    onLoadMore: scope?.onLoadMore,
                    onFollowUps: () => _navigateTo(followUpsRoute),
                    onUnassignedLeads: () => _navigateTo('/requirements'),
                    onTapItem: (item) => _handleOpenNotification(item, scope),
                    onMarkItemRead: (item) => _markOneRead(item, scope),
                    onDismissItem: (item) => _dismissNotification(item, scope),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildPageHeader({
    required BuildContext context,
    required bool isDark,
    required bool isMobile,
    required bool hasUnread,
    required VoidCallback onOpenSettings,
    required VoidCallback onMarkAllRead,
  }) {
    final titleBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Notifications',
          style: AppShellTokens.inter(
            fontSize: isMobile ? 22 : 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
            height: 1.2,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Everything that needs your attention — new leads, follow-ups, properties and system alerts.',
          style: AppShellTokens.inter(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
      ],
    );

    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _SecondaryActionButton(
          icon: Icons.settings_outlined,
          label: 'Notification settings',
          onTap: onOpenSettings,
        ),
        _PrimaryGreenButton(
          label: 'Mark all as read',
          enabled: hasUnread,
          onTap: onMarkAllRead,
        ),
      ],
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleBlock,
          const SizedBox(height: 12),
          actions,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        actions,
      ],
    );
  }

  Widget _buildSummaryStrip({
    required bool isDark,
    required bool isCompact,
    required int unreadCount,
    required int todayCount,
    required int leadsFollowupsCount,
    required int systemCount,
  }) {
    final cards = [
      _SummaryKpiCard(label: 'Unread', value: unreadCount, isDark: isDark),
      _SummaryKpiCard(label: 'Today', value: todayCount, isDark: isDark),
      _SummaryKpiCard(
        label: 'Leads & follow-ups',
        value: leadsFollowupsCount,
        isDark: isDark,
      ),
      _SummaryKpiCard(
        label: 'System alerts',
        value: systemCount,
        isDark: isDark,
      ),
    ];

    if (isCompact) {
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 10),
              Expanded(child: cards[1]),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: cards[2]),
              const SizedBox(width: 10),
              Expanded(child: cards[3]),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _buildMainContent({
    required bool isDark,
    required bool isCompact,
    required bool isMobile,
    required Map<NotificationCategory, int> totalCounts,
    required Map<NotificationCategory, int> unreadCounts,
    required List<dynamic> filtered,
    required bool loading,
    required bool hasMore,
    required DateTime now,
    required VoidCallback? onLoadMore,
    required VoidCallback onFollowUps,
    required VoidCallback onUnassignedLeads,
    required ValueChanged<dynamic> onTapItem,
    required ValueChanged<dynamic> onMarkItemRead,
    required ValueChanged<dynamic> onDismissItem,
  }) {
    final sidebar = NotificationsSidebar(
      selectedCategory: _selectedCategory,
      onSelectCategory: (cat) => setState(() => _selectedCategory = cat),
      totalCounts: totalCounts,
      unreadCounts: unreadCounts,
      onTapFollowUps: onFollowUps,
      onTapUnassignedLeads: onUnassignedLeads,
      compact: isCompact,
    );

    final feedPanel = Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFilterBar(isDark: isDark, isMobile: isMobile),
          if (loading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: AppShellTokens.emerald,
                  ),
                ),
              ),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 20),
              child: Center(
                child: Text(
                  'No notifications here 🎉',
                  textAlign: TextAlign.center,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ),
            )
          else
            _buildGroupedList(
              isDark: isDark,
              items: filtered,
              now: now,
              hasMore: hasMore,
              onLoadMore: onLoadMore,
              onTapItem: onTapItem,
              onMarkItemRead: onMarkItemRead,
              onDismissItem: onDismissItem,
            ),
        ],
      ),
    );

    if (isCompact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sidebar,
          const SizedBox(height: 14),
          feedPanel,
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 230, child: sidebar),
        const SizedBox(width: 18),
        Expanded(child: feedPanel),
      ],
    );
  }

  Widget _buildFilterBar({required bool isDark, required bool isMobile}) {
    final searchField = ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 340),
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          color: isDark
              ? AppShellTokens.darkInputFill
              : AppShellTokens.lightSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isDark
                ? AppShellTokens.darkPopoverBorder
                : AppShellTokens.lightHoverBorder,
          ),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Icon(
              Icons.search_rounded,
              size: 16,
              color: AppShellTokens.textMuted(isDark),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (val) => setState(() => _searchQuery = val),
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textPrimary(isDark),
                ),
                decoration: InputDecoration(
                  hintText: 'Search notifications',
                  hintStyle: AppShellTokens.inter(
                    fontSize: 13,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty)
              InkWell(
                onTap: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final unreadToggle = InkWell(
      onTap: () => setState(() => _unreadOnly = !_unreadOnly),
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: _unreadOnly
                    ? AppShellTokens.emerald
                    : (isDark
                          ? AppShellTokens.darkInputFill
                          : AppShellTokens.lightSurface),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: _unreadOnly
                      ? AppShellTokens.emerald
                      : (isDark
                            ? AppShellTokens.darkPopoverBorder
                            : AppShellTokens.lightHoverBorder),
                  width: 1.3,
                ),
              ),
              alignment: Alignment.center,
              child: _unreadOnly
                  ? const Icon(
                      Icons.check_rounded,
                      size: 12,
                      color: Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              'Unread only',
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
          ],
        ),
      ),
    );

    final timeDropdown = SizedBox(
      width: 118,
      child: PvFilterSelect<NotificationTimeFilter>(
        value: _timeFilter,
        height: 34,
        menuMinWidth: 165,
        soloCompact: true,
        accentWhenNonNull: false,
        options: NotificationTimeFilter.values
            .map((opt) => PvSelectOption(value: opt, label: opt.label))
            .toList(),
        onChanged: (value) {
          setState(() => _timeFilter = value);
        },
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppShellTokens.border(isDark)),
        ),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                searchField,
                const SizedBox(height: 10),
                Row(
                  children: [
                    unreadToggle,
                    const Spacer(),
                    timeDropdown,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: searchField),
                const SizedBox(width: 12),
                unreadToggle,
                const SizedBox(width: 12),
                timeDropdown,
              ],
            ),
    );
  }

  Widget _buildGroupedList({
    required bool isDark,
    required List<dynamic> items,
    required DateTime now,
    required bool hasMore,
    required VoidCallback? onLoadMore,
    required ValueChanged<dynamic> onTapItem,
    required ValueChanged<dynamic> onMarkItemRead,
    required ValueChanged<dynamic> onDismissItem,
  }) {
    final buckets = <String, List<dynamic>>{
      'Today': <dynamic>[],
      'Yesterday': <dynamic>[],
      'Earlier': <dynamic>[],
    };
    for (final item in items) {
      final bucket = NotificationUiHelper.dayBucket(item, now: now);
      (buckets[bucket] ?? buckets['Earlier']!).add(item);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in buckets.entries)
          if (entry.value.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              decoration: BoxDecoration(
                color: isDark
                    ? AppShellTokens.darkInputFill
                    : AppShellTokens.lightBg,
                border: Border(
                  bottom: BorderSide(color: AppShellTokens.border(isDark)),
                ),
              ),
              child: Text(
                entry.key.toUpperCase(),
                style: AppShellTokens.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            ),
            for (final item in entry.value)
              NotificationFeedItem(
                key: ValueKey(
                  'nf_${NotificationUiHelper.idOf(item)}_${NotificationUiHelper.isRead(item)}',
                ),
                notification: item,
                now: now,
                onTap: () => onTapItem(item),
                onMarkRead: () => onMarkItemRead(item),
                onDismiss: () => onDismissItem(item),
              ),
          ],
        if (hasMore && onLoadMore != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Center(
              child: TextButton(
                onPressed: onLoadMore,
                child: Text(
                  'Load more',
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppShellTokens.emeraldLightText
                        : AppShellTokens.emerald,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SummaryKpiCard extends StatelessWidget {
  final String label;
  final int value;
  final bool isDark;

  const _SummaryKpiCard({
    required this.label,
    required this.value,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: AppShellTokens.textMuted(isDark),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '$value',
            style: AppShellTokens.inter(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: AppShellTokens.textPrimary(isDark),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecondaryActionButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SecondaryActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<_SecondaryActionButton> createState() => _SecondaryActionButtonState();
}

class _SecondaryActionButtonState extends State<_SecondaryActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.hoverBg(isDark)
                  : (isDark
                        ? AppShellTokens.surface(true)
                        : AppShellTokens.lightSurface),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: isDark
                    ? AppShellTokens.darkPopoverBorder
                    : AppShellTokens.lightHoverBorder,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  widget.icon,
                  size: 16,
                  color: AppShellTokens.textPrimary(isDark),
                ),
                const SizedBox(width: 7),
                Text(
                  widget.label,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppShellTokens.textPrimary(isDark),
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

class _PrimaryGreenButton extends StatefulWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _PrimaryGreenButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_PrimaryGreenButton> createState() => _PrimaryGreenButtonState();
}

class _PrimaryGreenButtonState extends State<_PrimaryGreenButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.enabled ? widget.onTap : null,
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: _hovered && widget.enabled
                  ? const Color(0xFF065F46)
                  : AppShellTokens.emerald,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Text(
              widget.label,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
