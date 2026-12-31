import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../utils/notification_ui_helper.dart';

/// A single notification feed item (`.nt-item`) rendered in the grouped list on
/// [NotificationsScreen], faithful to `notifications.html` and `fixes.js`.
class NotificationFeedItem extends StatefulWidget {
  final dynamic notification;
  final DateTime? now;
  final VoidCallback onTap;
  final VoidCallback onMarkRead;
  final VoidCallback onDismiss;

  const NotificationFeedItem({
    super.key,
    required this.notification,
    this.now,
    required this.onTap,
    required this.onMarkRead,
    required this.onDismiss,
  });

  @override
  State<NotificationFeedItem> createState() => _NotificationFeedItemState();
}

class _NotificationFeedItemState extends State<NotificationFeedItem> {
  bool _hovered = false;
  bool _dismissHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final raw = widget.notification;
    final isRead = NotificationUiHelper.isRead(raw);
    final title = NotificationUiHelper.titleOf(raw);
    final message = NotificationUiHelper.messageOf(raw);
    final badgeLabel = NotificationUiHelper.badgeLabel(raw);
    final (iconData, badgeBg, badgeFg) =
        NotificationUiHelper.categoryVisuals(raw, isDark);
    final relTime = NotificationUiHelper.relativeTime(
      NotificationUiHelper.createdAtIsoOf(raw),
      now: widget.now,
    );
    final compact = MediaQuery.sizeOf(context).width < 700;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          decoration: BoxDecoration(
            color: _hovered
                ? AppShellTokens.hoverBg(isDark)
                : (isDark
                      ? AppShellTokens.surface(true)
                      : AppShellTokens.lightSurface),
            gradient: !isRead && !_hovered
                ? LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      isDark
                          ? AppShellTokens.emeraldBgDark.withValues(alpha: 0.45)
                          : AppShellTokens.emeraldBg.withValues(alpha: 0.65),
                      isDark
                          ? AppShellTokens.surface(true)
                          : AppShellTokens.lightSurface,
                    ],
                  )
                : null,
            border: Border(
              bottom: BorderSide(color: AppShellTokens.border(isDark)),
            ),
          ),
          child: Stack(
            children: [
              if (!isRead)
                Positioned(
                  left: 9,
                  top: 26,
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
                padding: const EdgeInsets.fromLTRB(22, 14, 18, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      alignment: Alignment.center,
                      child: Icon(iconData, size: 17, color: badgeFg),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppShellTokens.inter(
                              fontSize: 13,
                              fontWeight:
                                  isRead ? FontWeight.w500 : FontWeight.w600,
                              height: 1.35,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          if (message.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              message,
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                height: 1.4,
                                color: AppShellTokens.textSecondary(isDark),
                              ),
                            ),
                          ],
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: Text(
                                  badgeLabel,
                                  style: AppShellTokens.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: badgeFg,
                                  ),
                                ),
                              ),
                              if (relTime.isNotEmpty)
                                Text(
                                  relTime,
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    color: AppShellTokens.textMuted(isDark),
                                  ),
                                ),
                            ],
                          ),
                          if (!isRead) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                _MiniActionChip(
                                  label: 'Open',
                                  backgroundColor: isDark
                                      ? AppShellTokens.emeraldBgDark
                                      : AppShellTokens.emeraldBg,
                                  foregroundColor: isDark
                                      ? AppShellTokens.emeraldLightText
                                      : AppShellTokens.emerald,
                                  borderColor: isDark
                                      ? AppShellTokens.emeraldBgDark2
                                      : AppShellTokens.emeraldLine,
                                  fontWeight: FontWeight.w600,
                                  onTap: widget.onTap,
                                ),
                                _MiniActionChip(
                                  label: 'Mark as read',
                                  backgroundColor: isDark
                                      ? AppShellTokens.softBg(true)
                                      : AppShellTokens.lightSurface,
                                  foregroundColor:
                                      AppShellTokens.textSecondary(isDark),
                                  borderColor: AppShellTokens.border(isDark),
                                  fontWeight: FontWeight.w500,
                                  onTap: widget.onMarkRead,
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    AnimatedOpacity(
                      duration: const Duration(milliseconds: 120),
                      opacity: (_hovered || compact) ? 1.0 : 0.45,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        onEnter: (_) => setState(() => _dismissHovered = true),
                        onExit: (_) => setState(() => _dismissHovered = false),
                        child: Semantics(
                          button: true,
                          label: 'Dismiss notification',
                          child: InkWell(
                            onTap: widget.onDismiss,
                            borderRadius: BorderRadius.circular(6),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: _dismissHovered
                                    ? (isDark
                                          ? AppShellTokens.dangerBgDark
                                          : AppShellTokens.dangerBg)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: _dismissHovered
                                    ? (isDark
                                          ? AppShellTokens.dangerLightText
                                          : AppShellTokens.danger)
                                    : AppShellTokens.textMuted(isDark),
                              ),
                            ),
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
    );
  }
}

class _MiniActionChip extends StatelessWidget {
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final Color borderColor;
  final FontWeight fontWeight;
  final VoidCallback onTap;

  const _MiniActionChip({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.borderColor,
    required this.fontWeight,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderColor),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: fontWeight,
              color: foregroundColor,
            ),
          ),
        ),
      ),
    );
  }
}
