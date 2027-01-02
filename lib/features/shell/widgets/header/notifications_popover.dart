import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import 'header_icon_badge_button.dart';
import 'header_icons.dart';
import 'header_popover_anchor.dart';

/// Anchored Notifications button + `400px` `.hdd-pop.panel` popover matching
/// `index.html`, `fixes.css`, and `fixes.js` while preserving existing
/// notification data, mark-read, delete, and deep-link handlers.
class NotificationsActionMenu extends StatelessWidget {
  final HeaderMenuCoordinator? coordinator;
  final int unreadCount;
  final List<dynamic> notifications;
  final bool isLoading;
  final bool hasMore;
  final bool compact;
  final VoidCallback? onOpened;
  final VoidCallback? onMarkAllRead;
  final ValueChanged<String>? onMarkRead;
  final ValueChanged<String>? onDelete;
  final ValueChanged<dynamic>? onNotificationTap;
  final VoidCallback? onLoadMore;
  final VoidCallback? onViewAll;
  final bool? browserPermissionGranted;
  final Future<void> Function()? onRequestBrowserPermission;
  final String? navigationKey;

  const NotificationsActionMenu({
    super.key,
    this.coordinator,
    required this.unreadCount,
    required this.notifications,
    this.isLoading = false,
    this.hasMore = false,
    this.compact = false,
    this.onOpened,
    this.onMarkAllRead,
    this.onMarkRead,
    this.onDelete,
    this.onNotificationTap,
    this.onLoadMore,
    this.onViewAll,
    this.browserPermissionGranted,
    this.onRequestBrowserPermission,
    this.navigationKey,
  });

  @override
  Widget build(BuildContext context) {
    return HeaderPopoverAnchor(
      menuId: 'notif',
      coordinator: coordinator,
      targetAnchor: Alignment.bottomRight,
      followerAnchor: Alignment.topRight,
      offset: const Offset(0, 10),
      width: 400.0,
      triggerBuilder: (context, isOpen, toggle) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return HeaderIconBadgeButton(
          icon: Icons.notifications_none_rounded,
          customIcon: HeaderBellIcon(
            color: isOpen
                ? AppShellTokens.textPrimary(isDark)
                : AppShellTokens.textSecondary(isDark),
          ),
          tooltip: 'Notifications',
          badgeCount: unreadCount,
          badgeColor: AppShellTokens.badgeRed,
          isActive: isOpen,
          compact: compact,
          animateBellOnUnread: true,
          navigationKey: navigationKey,
          onPressed: () {
            if (!isOpen) {
              onOpened?.call();
            }
            toggle();
          },
        );
      },
      popoverBuilder: (popoverContext, close) {
        return _NotificationsPopoverContent(
          parentContext: context,
          unreadCount: unreadCount,
          notifications: notifications,
          isLoading: isLoading,
          hasMore: hasMore,
          onMarkAllRead: onMarkAllRead,
          onMarkRead: onMarkRead,
          onDelete: onDelete,
          onNotificationTap: onNotificationTap,
          onLoadMore: onLoadMore,
          onViewAll: onViewAll,
          browserPermissionGranted: browserPermissionGranted,
          onRequestBrowserPermission: onRequestBrowserPermission,
          close: close,
        );
      },
    );
  }
}

class _NotificationsPopoverContent extends StatefulWidget {
  final BuildContext parentContext;
  final int unreadCount;
  final List<dynamic> notifications;
  final bool isLoading;
  final bool hasMore;
  final VoidCallback? onMarkAllRead;
  final ValueChanged<String>? onMarkRead;
  final ValueChanged<String>? onDelete;
  final ValueChanged<dynamic>? onNotificationTap;
  final VoidCallback? onLoadMore;
  final VoidCallback? onViewAll;
  final bool? browserPermissionGranted;
  final Future<void> Function()? onRequestBrowserPermission;
  final VoidCallback close;

  const _NotificationsPopoverContent({
    required this.parentContext,
    required this.unreadCount,
    required this.notifications,
    required this.isLoading,
    required this.hasMore,
    required this.onMarkAllRead,
    required this.onMarkRead,
    required this.onDelete,
    required this.onNotificationTap,
    required this.onLoadMore,
    required this.onViewAll,
    required this.browserPermissionGranted,
    required this.onRequestBrowserPermission,
    required this.close,
  });

  @override
  State<_NotificationsPopoverContent> createState() =>
      _NotificationsPopoverContentState();
}

class _NotificationsPopoverContentState
    extends State<_NotificationsPopoverContent> {
  String _selectedTab = 'All';

  static const _tabs = ['All', 'Unread', 'Leads', 'System'];

  String _categoryBucket(dynamic raw) {
    if (raw is! Map) return 'System';
    final payload = raw['payload'] is Map
        ? Map<String, dynamic>.from(raw['payload'] as Map)
        : const <String, dynamic>{};
    final type = (raw['type'] ?? payload['type'] ?? '').toString().toLowerCase();
    final title = (raw['title'] ?? '').toString().toLowerCase();
    if (type.contains('system') ||
        type.contains('error') ||
        type.contains('audit') ||
        type.contains('property')) {
      return 'System';
    }
    if (type.contains('lead') ||
        type.contains('meta') ||
        type.contains('housing') ||
        type.contains('assign') ||
        type.contains('followup') ||
        type.contains('site_visit') ||
        type.contains('visit') ||
        title.contains('lead') ||
        title.contains('follow-up') ||
        title.contains('site visit')) {
      return 'Leads';
    }
    return 'System';
  }

  String _categoryBadgeLabel(dynamic raw) {
    if (raw is! Map) return 'System';
    final payload = raw['payload'] is Map
        ? Map<String, dynamic>.from(raw['payload'] as Map)
        : const <String, dynamic>{};
    final type = (raw['type'] ?? payload['type'] ?? '').toString().toLowerCase();
    if (type.contains('meta') || type.contains('housing')) return 'Leads';
    if (type.contains('followup')) return 'Follow-ups';
    if (type.contains('site_visit') || type.contains('visit')) return 'Site visit';
    if (type.contains('assign') || type.contains('lead')) return 'Leads';
    if (type.contains('property')) return 'Properties';
    return 'System';
  }

  (IconData, Color, Color) _categoryVisuals(dynamic raw, bool isDark) {
    final badge = _categoryBadgeLabel(raw);
    return switch (badge) {
      'Leads' => (
          Icons.person_add_alt_1_outlined,
          isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg,
          isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald,
        ),
      'Follow-ups' => (
          Icons.schedule_rounded,
          isDark ? const Color(0xFF2E2A22) : AppShellTokens.amberBg,
          isDark ? const Color(0xFFFBBF24) : AppShellTokens.amber,
        ),
      'Site visit' => (
          Icons.check_rounded,
          isDark ? const Color(0xFF221F45) : AppShellTokens.violetBg,
          isDark ? const Color(0xFFC4B5FD) : AppShellTokens.violetDark,
        ),
      'Properties' => (
          Icons.home_work_outlined,
          isDark ? const Color(0xFF16264A) : AppShellTokens.skyBg,
          isDark ? const Color(0xFF93C5FD) : AppShellTokens.blue,
        ),
      _ => (
          Icons.error_outline_rounded,
          isDark ? AppShellTokens.dangerBgDark : AppShellTokens.dangerBg,
          isDark ? AppShellTokens.dangerLightText : AppShellTokens.danger,
        ),
    };
  }

  String _dayBucket(dynamic raw) {
    final iso = (raw is Map ? raw['created_at'] : null)?.toString() ?? '';
    if (iso.isEmpty) return 'Today';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Today';
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return 'Earlier';
  }

  String _relativeTime(String isoString) {
    if (isoString.isEmpty) return 'Just now';
    final dt = DateTime.tryParse(isoString)?.toLocal();
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays} days ago';
  }

  int _countForTab(String tab) {
    return switch (tab) {
      'All' => widget.notifications.length,
      'Unread' => widget.notifications
          .where((n) => n is Map && n['is_read'] != true)
          .length,
      _ => widget.notifications.where((n) => _categoryBucket(n) == tab).length,
    };
  }

  List<dynamic> _filteredList() {
    return widget.notifications.where((n) {
      if (_selectedTab == 'All') return true;
      if (_selectedTab == 'Unread') return n is Map && n['is_read'] != true;
      return _categoryBucket(n) == _selectedTab;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = _filteredList();
    final unreadCount = widget.unreadCount > 0
        ? widget.unreadCount
        : widget.notifications
            .where((n) => n is Map && n['is_read'] != true)
            .length;

    return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Header (.nt-head) ───────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Notifications',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppShellTokens.textPrimary(isDark),
                              ),
                            ),
                            if (unreadCount > 0) ...[
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppShellTokens.dangerBgDark
                                      : const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$unreadCount new',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppShellTokens.dangerLightText
                                        : const Color(0xFFB91C1C),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (unreadCount > 0 || widget.notifications.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        widget.onMarkAllRead?.call();
                      },
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'Mark all as read',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppShellTokens.emeraldLightText
                                : AppShellTokens.emerald,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // ── Filter Tabs (.nt-tabs) ──────────────────────────
            Container(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppShellTokens.border(isDark)),
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < _tabs.length; i++) ...[
                      if (i > 0) const SizedBox(width: 6),
                      _NotifTabPill(
                        label: _tabs[i],
                        count: _countForTab(_tabs[i]),
                        isSelected: _selectedTab == _tabs[i],
                        isDark: isDark,
                        onTap: () => setState(() => _selectedTab = _tabs[i]),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Browser Permission Banner (when applicable) ─────
            if (widget.browserPermissionGranted == false &&
                widget.onRequestBrowserPermission != null)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppShellTokens.emeraldBgDark
                      : AppShellTokens.emeraldBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: isDark
                        ? AppShellTokens.emerald2.withValues(alpha: 0.35)
                        : AppShellTokens.emeraldLine,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.notifications_active_outlined,
                      size: 16,
                      color: isDark
                          ? AppShellTokens.emeraldLightText
                          : AppShellTokens.emerald,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Enable browser notifications for live alerts',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => widget.onRequestBrowserPermission?.call(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 26),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Allow',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppShellTokens.emeraldLightText
                              : AppShellTokens.emerald,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // ── Notification List (.nt-list) ────────────────────
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 390),
              child: widget.isLoading && widget.notifications.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(36),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : items.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 36,
                          ),
                          child: Text(
                            'You’re all caught up 🎉',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                          ),
                        )
                      : ListView(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          children: [
                            ..._buildGroupedItems(items, isDark, widget.close),
                            if (widget.hasMore && widget.onLoadMore != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: TextButton(
                                  onPressed: widget.onLoadMore,
                                  child: Text(
                                    'Load more',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppShellTokens.emeraldLightText
                                          : AppShellTokens.emerald,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
            ),

            // ── Footer (.nt-foot) ───────────────────────────────
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppShellTokens.border(isDark)),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        widget.close();
                        if (widget.onViewAll != null) {
                          widget.onViewAll!();
                        } else {
                          GoRouter.maybeOf(
                            widget.parentContext,
                          )?.go('/notifications');
                        }
                      },
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'View all notifications',
                          textAlign: TextAlign.center,
                          style: TextStyle(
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
                  Container(
                    width: 1,
                    height: 38,
                    color: AppShellTokens.border(isDark),
                  ),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        widget.close();
                        GoRouter.maybeOf(widget.parentContext)?.go('/settings');
                      },
                      borderRadius: const BorderRadius.only(
                        bottomRight: Radius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'Settings',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
  }

  List<Widget> _buildGroupedItems(
    List<dynamic> items,
    bool isDark,
    VoidCallback close,
  ) {
    final widgets = <Widget>[];
    String? currentDay;

    for (final n in items) {
      final day = _dayBucket(n);
      if (day != currentDay) {
        currentDay = day;
        widgets.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              day.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: isDark
                    ? AppShellTokens.darkMuted
                    : AppShellTokens.lightMuted2,
              ),
            ),
          ),
        );
      }

      widgets.add(_buildNotificationItem(n, isDark, close));
    }

    return widgets;
  }

  Widget _buildNotificationItem(
    dynamic n,
    bool isDark,
    VoidCallback close,
  ) {
    final map = n is Map ? n : const <String, dynamic>{};
    final isRead = map['is_read'] == true;
    final id = (map['id'] ?? '').toString();
    final title = (map['title'] ?? '').toString();
    final message = (map['message'] ?? '').toString();
    final when = _relativeTime((map['created_at'] ?? '').toString());
    final catLabel = _categoryBadgeLabel(map);
    final (iconData, iconBg, iconFg) = _categoryVisuals(map, isDark);

    return _NotifItemTile(
      title: title,
      message: message,
      category: catLabel,
      when: when,
      isRead: isRead,
      isDark: isDark,
      iconData: iconData,
      iconBg: iconBg,
      iconFg: iconFg,
      onOpen: () {
        if (!isRead && id.isNotEmpty) {
          widget.onMarkRead?.call(id);
        }
        close();
        widget.onNotificationTap?.call(n);
      },
      onMarkRead: (!isRead && id.isNotEmpty && widget.onMarkRead != null)
          ? () => widget.onMarkRead!(id)
          : null,
      onDelete: (id.isNotEmpty && widget.onDelete != null)
          ? () => widget.onDelete!(id)
          : null,
    );
  }
}

class _NotifTabPill extends StatelessWidget {
  final String label;
  final int count;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _NotifTabPill({
    required this.label,
    required this.count,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    final Color badgeBg;
    final Color badgeFg;

    if (isSelected) {
      bg = isDark ? AppShellTokens.darkInk : AppShellTokens.lightInk;
      fg = isDark ? AppShellTokens.darkInputFill : Colors.white;
      badgeBg = isDark
          ? AppShellTokens.darkInputFill
          : Colors.white.withValues(alpha: 0.20);
      badgeFg = isDark ? AppShellTokens.darkInk : Colors.white;
    } else {
      bg = AppShellTokens.softBg(isDark);
      fg = AppShellTokens.textMuted(isDark);
      badgeBg = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.08);
      badgeFg = fg;
    }

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: badgeFg,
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
}

class _NotifItemTile extends StatefulWidget {
  final String title;
  final String message;
  final String category;
  final String when;
  final bool isRead;
  final bool isDark;
  final IconData iconData;
  final Color iconBg;
  final Color iconFg;
  final VoidCallback onOpen;
  final VoidCallback? onMarkRead;
  final VoidCallback? onDelete;

  const _NotifItemTile({
    required this.title,
    required this.message,
    required this.category,
    required this.when,
    required this.isRead,
    required this.isDark,
    required this.iconData,
    required this.iconBg,
    required this.iconFg,
    required this.onOpen,
    this.onMarkRead,
    this.onDelete,
  });

  @override
  State<_NotifItemTile> createState() => _NotifItemTileState();
}

class _NotifItemTileState extends State<_NotifItemTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final unreadBg = widget.isDark
        ? AppShellTokens.emeraldBgDark.withValues(alpha: 0.45)
        : AppShellTokens.emeraldBg;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onOpen,
        child: Container(
          decoration: BoxDecoration(
            color: _hovered ? AppShellTokens.hoverBg(widget.isDark) : null,
            gradient: !widget.isRead && !_hovered
                ? LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [unreadBg, unreadBg.withValues(alpha: 0.0)],
                    stops: const [0.0, 0.6],
                  )
                : null,
          ),
          child: Stack(
            children: [
              if (!widget.isRead)
                Positioned(
                  left: 5,
                  top: 22,
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: AppShellTokens.emerald2,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 11,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: widget.iconBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        widget.iconData,
                        size: 17,
                        color: widget.iconFg,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  widget.title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    height: 1.35,
                                    color: AppShellTokens.textPrimary(
                                      widget.isDark,
                                    ),
                                  ),
                                ),
                              ),
                              if (widget.onDelete != null && _hovered)
                                InkWell(
                                  onTap: widget.onDelete,
                                  borderRadius: BorderRadius.circular(4),
                                  child: Padding(
                                    padding: const EdgeInsets.only(left: 6),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 14,
                                      color: AppShellTokens.textMuted(
                                        widget.isDark,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (widget.message.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              widget.message,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.4,
                                color: AppShellTokens.textMuted(widget.isDark),
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: widget.iconBg,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  widget.category,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: widget.iconFg,
                                  ),
                                ),
                              ),
                              if (widget.when.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Text(
                                  widget.when,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: widget.isDark
                                        ? AppShellTokens.darkMuted
                                        : AppShellTokens.lightMuted2,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (!widget.isRead) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _NotifMiniButton(
                                  label: 'Open',
                                  primary: true,
                                  isDark: widget.isDark,
                                  onTap: widget.onOpen,
                                ),
                                if (widget.onMarkRead != null) ...[
                                  const SizedBox(width: 6),
                                  _NotifMiniButton(
                                    label: 'Mark as read',
                                    primary: false,
                                    isDark: widget.isDark,
                                    onTap: widget.onMarkRead!,
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotifMiniButton extends StatelessWidget {
  final String label;
  final bool primary;
  final bool isDark;
  final VoidCallback onTap;

  const _NotifMiniButton({
    required this.label,
    required this.primary,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = primary
        ? (isDark ? AppShellTokens.emeraldDark : AppShellTokens.emerald)
        : (isDark ? AppShellTokens.darkPopoverSurface : Colors.white);
    final fg = primary ? Colors.white : AppShellTokens.textSecondary(isDark);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(7),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(7),
        child: Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: primary
                ? null
                : Border.all(color: AppShellTokens.border(isDark)),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}
