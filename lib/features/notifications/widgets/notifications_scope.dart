import 'package:flutter/material.dart';

/// Exposes live shell notification state and mutations to descendant routes
/// (such as [NotificationsScreen]) so mark-read, mark-all-read, and delete
/// actions update the top bar badge, notification popover, and full page in
/// lockstep.
class NotificationsScope extends InheritedWidget {
  final List<dynamic> notifications;
  final int unreadCount;
  final bool isLoading;
  final bool hasMore;
  final VoidCallback onRefresh;
  final VoidCallback onLoadMore;
  final Future<void> Function(String id) onMarkRead;
  final Future<void> Function() onMarkAllRead;
  final Future<void> Function(String id) onDelete;
  final ValueChanged<dynamic> onTapNotification;

  const NotificationsScope({
    super.key,
    required this.notifications,
    required this.unreadCount,
    required this.isLoading,
    required this.hasMore,
    required this.onRefresh,
    required this.onLoadMore,
    required this.onMarkRead,
    required this.onMarkAllRead,
    required this.onDelete,
    required this.onTapNotification,
    required super.child,
  });

  static NotificationsScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<NotificationsScope>();
  }

  @override
  bool updateShouldNotify(NotificationsScope oldWidget) {
    return notifications != oldWidget.notifications ||
        unreadCount != oldWidget.unreadCount ||
        isLoading != oldWidget.isLoading ||
        hasMore != oldWidget.hasMore;
  }
}
