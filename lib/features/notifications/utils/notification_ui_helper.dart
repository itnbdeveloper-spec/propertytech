import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';

/// Filter categories for the full Notifications page (`notifications.html`).
enum NotificationCategory {
  all,
  leads,
  followUps,
  properties,
  system,
}

/// Time-range filter options (`#nfWhen`) for the full Notifications page.
enum NotificationTimeFilter {
  anyTime('Any time'),
  today('Today'),
  yesterday('Yesterday'),
  earlier('Earlier');

  final String label;
  const NotificationTimeFilter(this.label);
}

/// Shared UI helpers for formatting, categorizing, and styling notifications
/// across both the header notification popover and the `/notifications` page.
class NotificationUiHelper {
  NotificationUiHelper._();

  static String idOf(dynamic raw) {
    if (raw is! Map) return '';
    return (raw['id'] ?? '').toString();
  }

  static bool isRead(dynamic raw) {
    if (raw is! Map) return true;
    final v = raw['is_read'];
    return v == true || v == 'true' || v == 1;
  }

  static String titleOf(dynamic raw) {
    if (raw is! Map) return 'Notification';
    final title = (raw['title'] ?? '').toString().trim();
    return title.isEmpty ? 'Notification' : title;
  }

  static String messageOf(dynamic raw) {
    if (raw is! Map) return '';
    return (raw['message'] ?? '').toString().trim();
  }

  static String createdAtIsoOf(dynamic raw) {
    if (raw is! Map) return '';
    return (raw['created_at'] ?? '').toString();
  }

  static String _typeOf(dynamic raw) {
    if (raw is! Map) return '';
    final payload = raw['payload'] is Map
        ? Map<String, dynamic>.from(raw['payload'] as Map)
        : const <String, dynamic>{};
    return (raw['type'] ?? payload['type'] ?? '').toString().toLowerCase();
  }

  /// Categorizes a notification into the 5-category sidebar model from
  /// `notifications.html` (`All`, `Leads`, `Follow-ups`, `Properties`, `System`).
  static NotificationCategory classifyCategory(dynamic raw) {
    final type = _typeOf(raw);
    final title = titleOf(raw).toLowerCase();
    if (type.contains('followup') ||
        type.contains('site_visit') ||
        type.contains('visit') ||
        type.contains('callback') ||
        title.contains('follow-up') ||
        title.contains('followup') ||
        title.contains('site visit')) {
      return NotificationCategory.followUps;
    }
    if (type.contains('property') || title.contains('property')) {
      return NotificationCategory.properties;
    }
    if (type.contains('meta') ||
        type.contains('housing') ||
        type.contains('assign') ||
        type.contains('lead') ||
        title.contains('lead')) {
      return NotificationCategory.leads;
    }
    return NotificationCategory.system;
  }

  static bool matchesCategory(dynamic raw, NotificationCategory category) {
    if (category == NotificationCategory.all) return true;
    return classifyCategory(raw) == category;
  }

  static String badgeLabel(dynamic raw) {
    final type = _typeOf(raw);
    final title = titleOf(raw).toLowerCase();
    if (type.contains('meta') || type.contains('housing')) return 'Leads';
    if (type.contains('followup') || title.contains('follow-up')) {
      return 'Follow-ups';
    }
    if (type.contains('site_visit') ||
        type.contains('visit') ||
        title.contains('site visit')) {
      return 'Site visit';
    }
    if (type.contains('assign') ||
        type.contains('lead') ||
        title.contains('lead')) {
      return 'Leads';
    }
    if (type.contains('property') || title.contains('property')) {
      return 'Properties';
    }
    return 'System';
  }

  static (IconData, Color, Color) categoryVisuals(dynamic raw, bool isDark) {
    final badge = badgeLabel(raw);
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

  static String dayBucket(dynamic raw, {DateTime? now}) {
    final iso = createdAtIsoOf(raw);
    if (iso.isEmpty) return 'Today';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Today';
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final day = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return 'Earlier';
  }

  static String relativeTime(String isoString, {DateTime? now}) {
    if (isoString.isEmpty) return 'Just now';
    final dt = DateTime.tryParse(isoString)?.toLocal();
    if (dt == null) return '';
    final ref = now ?? DateTime.now();
    final diff = ref.difference(dt);
    if (diff.isNegative || diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'Yesterday';
    return '${diff.inDays} days ago';
  }
}
