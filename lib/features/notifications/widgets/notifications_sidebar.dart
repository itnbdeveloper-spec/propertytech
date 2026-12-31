import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../utils/notification_ui_helper.dart';

/// Descriptor for a category filter item rendered in [NotificationsSidebar].
class NotificationCategoryOption {
  final NotificationCategory category;
  final String label;
  final IconData icon;

  const NotificationCategoryOption({
    required this.category,
    required this.label,
    required this.icon,
  });
}

/// Sticky-style left sidebar (`.panel.nf-side`) matching `notifications.html`
/// with category filter pills, unread/total badges, and quick navigation links.
class NotificationsSidebar extends StatelessWidget {
  final NotificationCategory selectedCategory;
  final ValueChanged<NotificationCategory> onSelectCategory;
  final Map<NotificationCategory, int> totalCounts;
  final Map<NotificationCategory, int> unreadCounts;
  final VoidCallback onTapFollowUps;
  final VoidCallback onTapUnassignedLeads;
  final bool compact;

  const NotificationsSidebar({
    super.key,
    required this.selectedCategory,
    required this.onSelectCategory,
    required this.totalCounts,
    required this.unreadCounts,
    required this.onTapFollowUps,
    required this.onTapUnassignedLeads,
    this.compact = false,
  });

  static const List<NotificationCategoryOption> options = [
    NotificationCategoryOption(
      category: NotificationCategory.all,
      label: 'All',
      icon: Icons.notifications_none_rounded,
    ),
    NotificationCategoryOption(
      category: NotificationCategory.leads,
      label: 'Leads',
      icon: Icons.person_add_alt_1_outlined,
    ),
    NotificationCategoryOption(
      category: NotificationCategory.followUps,
      label: 'Follow-ups',
      icon: Icons.schedule_rounded,
    ),
    NotificationCategoryOption(
      category: NotificationCategory.properties,
      label: 'Properties',
      icon: Icons.home_work_outlined,
    ),
    NotificationCategoryOption(
      category: NotificationCategory.system,
      label: 'System',
      icon: Icons.settings_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
            child: Text(
              'CATEGORIES',
              style: AppShellTokens.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
          ),
          if (compact)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: options.map((opt) {
                final unread = unreadCounts[opt.category] ?? 0;
                final total = totalCounts[opt.category] ?? 0;
                return _SidebarCategoryButton(
                  option: opt,
                  isActive: selectedCategory == opt.category,
                  badgeText: unread > 0 ? '$unread new' : '$total',
                  compact: true,
                  onTap: () => onSelectCategory(opt.category),
                );
              }).toList(),
            )
          else
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 4),
                  _SidebarCategoryButton(
                    option: options[i],
                    isActive: selectedCategory == options[i].category,
                    badgeText: (unreadCounts[options[i].category] ?? 0) > 0
                        ? '${unreadCounts[options[i].category]} new'
                        : '${totalCounts[options[i].category] ?? 0}',
                    compact: false,
                    onTap: () => onSelectCategory(options[i].category),
                  ),
                ],
              ],
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(
              height: 1,
              thickness: 1,
              color: AppShellTokens.border(isDark),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
            child: Text(
              'QUICK LINKS',
              style: AppShellTokens.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
          ),
          if (compact)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _SidebarQuickLinkButton(
                  icon: Icons.event_note_outlined,
                  label: "Today's follow-ups",
                  compact: true,
                  onTap: onTapFollowUps,
                ),
                _SidebarQuickLinkButton(
                  icon: Icons.assignment_ind_outlined,
                  label: 'Unassigned leads',
                  compact: true,
                  onTap: onTapUnassignedLeads,
                ),
              ],
            )
          else ...[
            _SidebarQuickLinkButton(
              icon: Icons.event_note_outlined,
              label: "Today's follow-ups",
              compact: false,
              onTap: onTapFollowUps,
            ),
            const SizedBox(height: 4),
            _SidebarQuickLinkButton(
              icon: Icons.assignment_ind_outlined,
              label: 'Unassigned leads',
              compact: false,
              onTap: onTapUnassignedLeads,
            ),
          ],
        ],
      ),
    );
  }
}

class _SidebarCategoryButton extends StatefulWidget {
  final NotificationCategoryOption option;
  final bool isActive;
  final String badgeText;
  final bool compact;
  final VoidCallback onTap;

  const _SidebarCategoryButton({
    required this.option,
    required this.isActive,
    required this.badgeText,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_SidebarCategoryButton> createState() => _SidebarCategoryButtonState();
}

class _SidebarCategoryButtonState extends State<_SidebarCategoryButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg =
        isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
    final activeFg =
        isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final bgColor = widget.isActive
        ? activeBg
        : (_hovered ? AppShellTokens.hoverBg(isDark) : Colors.transparent);
    final fgColor =
        widget.isActive ? activeFg : AppShellTokens.textSecondary(isDark);
    final badgeBg = widget.isActive
        ? (isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald)
        : AppShellTokens.softBg(isDark);
    final badgeFg = widget.isActive
        ? (isDark ? const Color(0xFF06231C) : Colors.white)
        : AppShellTokens.textMuted(isDark);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Semantics(
        button: true,
        selected: widget.isActive,
        label: '${widget.option.label} notifications (${widget.badgeText})',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(9),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              height: widget.compact ? 36 : 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Row(
                mainAxisSize: widget.compact ? MainAxisSize.min : MainAxisSize.max,
                children: [
                  Icon(widget.option.icon, size: 16, color: fgColor),
                  const SizedBox(width: 9),
                  if (widget.compact)
                    Text(
                      widget.option.label,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight:
                            widget.isActive ? FontWeight.w600 : FontWeight.w500,
                        color: fgColor,
                      ),
                    )
                  else
                    Expanded(
                      child: Text(
                        widget.option.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 13.5,
                          fontWeight: widget.isActive
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: fgColor,
                        ),
                      ),
                    ),
                  SizedBox(width: widget.compact ? 8 : 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      widget.badgeText,
                      style: AppShellTokens.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarQuickLinkButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool compact;
  final VoidCallback onTap;

  const _SidebarQuickLinkButton({
    required this.icon,
    required this.label,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_SidebarQuickLinkButton> createState() =>
      _SidebarQuickLinkButtonState();
}

class _SidebarQuickLinkButtonState extends State<_SidebarQuickLinkButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = AppShellTokens.textSecondary(isDark);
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
            height: widget.compact ? 36 : 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.hoverBg(isDark)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              mainAxisSize:
                  widget.compact ? MainAxisSize.min : MainAxisSize.max,
              children: [
                Icon(widget.icon, size: 16, color: fg),
                const SizedBox(width: 9),
                if (widget.compact)
                  Text(
                    widget.label,
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                  )
                else
                  Expanded(
                    child: Text(
                      widget.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: fg,
                      ),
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
