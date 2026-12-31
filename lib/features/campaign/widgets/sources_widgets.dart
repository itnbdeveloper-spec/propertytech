import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';

/// Badge color variants matching `.bdg` tokens in `pages.css` / `sources.html`.
enum SourcesBadgeTone { red, violet, green, blue, amber, gray }

/// Displays a floating dark pill toast matching `.pkf-toast` in `fixes.css`.
void showSourcesToast(
  BuildContext context,
  String message, {
  bool isError = false,
  IconData? icon,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 8,
      backgroundColor: isError ? const Color(0xFF991B1B) : const Color(0xFF111827),
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      duration: const Duration(milliseconds: 2400),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null || isError) ...[
            Icon(
              icon ?? Icons.error_outline_rounded,
              size: 16,
              color: isError ? const Color(0xFFFCA5A5) : const Color(0xFF34D399),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Text(
              message,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Staggered entrance animation matching `.pg > * { animation: pgIn .45s ease both }`.
class SourcesEntranceItem extends StatefulWidget {
  final int index;
  final Widget child;

  const SourcesEntranceItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<SourcesEntranceItem> createState() => _SourcesEntranceItemState();
}

class _SourcesEntranceItemState extends State<SourcesEntranceItem> {
  bool _visible = false;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index * 40).clamp(0, 200);
    if (delayMs == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOut,
      opacity: _visible ? 1.0 : 0.0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOut,
        offset: _visible ? Offset.zero : const Offset(0, 0.03),
        child: widget.child,
      ),
    );
  }
}

/// Styled `.bdg` status/type pill matching `pages.css`.
class SourcesBadge extends StatelessWidget {
  final String label;
  final SourcesBadgeTone tone;

  const SourcesBadge({
    super.key,
    required this.label,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    late final Color bg;
    late final Color fg;
    Color? border;

    switch (tone) {
      case SourcesBadgeTone.red:
        bg = isDark ? const Color(0xFF3A1E2A) : const Color(0xFFFEF2F2);
        fg = isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626);
        break;
      case SourcesBadgeTone.violet:
        bg = isDark ? const Color(0xFF2B214D) : const Color(0xFFF5F3FF);
        fg = isDark ? const Color(0xFFC4B5FD) : const Color(0xFF6D28D9);
        break;
      case SourcesBadgeTone.green:
        bg = isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
        fg = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
        break;
      case SourcesBadgeTone.blue:
        bg = isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF);
        fg = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
        break;
      case SourcesBadgeTone.amber:
        bg = isDark ? const Color(0xFF3D2C10) : const Color(0xFFFFFBEB);
        fg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
        border = isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A);
        break;
      case SourcesBadgeTone.gray:
        bg = AppShellTokens.softBg(isDark);
        fg = AppShellTokens.textSecondary(isDark);
        break;
    }

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: border != null ? Border.all(color: border) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Search field matching `.fld.search` in `sources.html` + `pages.css`.
class SourcesSearchField extends StatefulWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  const SourcesSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
  });

  @override
  State<SourcesSearchField> createState() => _SourcesSearchFieldState();
}

class _SourcesSearchFieldState extends State<SourcesSearchField> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) setState(() => _focused = _focusNode.hasFocus);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: _focused ? AppShellTokens.emerald2 : AppShellTokens.border(isDark),
        ),
        boxShadow: _focused
            ? [
                BoxShadow(
                  color: AppShellTokens.emerald2.withValues(alpha: 0.14),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: Row(
        children: [
          Icon(
            Icons.search_rounded,
            size: 16,
            color: AppShellTokens.textMuted(isDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              onChanged: widget.onChanged,
              style: AppShellTokens.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: AppShellTokens.textPrimary(isDark),
              ),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: 'Search sources…',
                hintStyle: AppShellTokens.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            ),
          ),
          if (widget.controller.text.isNotEmpty)
            GestureDetector(
              onTap: () {
                widget.controller.clear();
                widget.onChanged('');
              },
              child: Icon(
                Icons.close_rounded,
                size: 15,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
        ],
      ),
    );
  }
}

/// Filter option item for `.seg2`.
class SourcesFilterOption {
  final String key;
  final String label;
  final int count;

  const SourcesFilterOption({
    required this.key,
    required this.label,
    required this.count,
  });
}

/// Segmented control matching `.seg2` in `sources.html` + `pages.css`.
class SourcesFilterSegment extends StatelessWidget {
  final String selectedKey;
  final List<SourcesFilterOption> options;
  final ValueChanged<String> onSelected;

  const SourcesFilterSegment({
    super.key,
    required this.selectedKey,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppShellTokens.softBg(isDark),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final opt in options)
            _SourcesSegmentButton(
              label: opt.label,
              count: opt.count,
              selected: opt.key == selectedKey,
              isDark: isDark,
              onTap: () => onSelected(opt.key),
            ),
        ],
      ),
    );
  }
}

class _SourcesSegmentButton extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _SourcesSegmentButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: selected ? AppShellTokens.surface(isDark) : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.08),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected
                      ? AppShellTokens.textPrimary(isDark)
                      : AppShellTokens.textMuted(isDark),
                ),
              ),
              const SizedBox(width: 5),
              Text(
                '$count',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top-right secondary button (`⌘ Manage connections`) matching `.b` in `pages.css`.
class SourcesSecondaryButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const SourcesSecondaryButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<SourcesSecondaryButton> createState() => _SourcesSecondaryButtonState();
}

class _SourcesSecondaryButtonState extends State<SourcesSecondaryButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: _hovered
                ? AppShellTokens.hoverBg(isDark)
                : AppShellTokens.surface(isDark),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 15,
                color: AppShellTokens.textPrimary(isDark),
              ),
              const SizedBox(width: 8),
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
    );
  }
}

/// Row actions matching `.so-act` in `sources.html`:
/// `[▶ Resume]` (when paused), `Open campaign leads →`, and `⋮` animated dropdown.
class SourcesRowActions extends StatefulWidget {
  final bool isLive;
  final bool canManage;
  final bool canDelete;
  final bool isBusy;
  final VoidCallback onOpenLeads;
  final VoidCallback onOpenSettings;
  final VoidCallback? onSync;
  final VoidCallback? onToggleLive;
  final VoidCallback? onDelete;

  const SourcesRowActions({
    super.key,
    required this.isLive,
    required this.canManage,
    required this.canDelete,
    required this.isBusy,
    required this.onOpenLeads,
    required this.onOpenSettings,
    this.onSync,
    this.onToggleLive,
    this.onDelete,
  });

  @override
  State<SourcesRowActions> createState() => _SourcesRowActionsState();
}

class _SourcesRowActionsState extends State<SourcesRowActions> {
  final GlobalKey _menuButtonKey = GlobalKey();
  bool _openHovered = false;
  bool _moreHovered = false;
  bool _resumeHovered = false;

  Future<void> _openOverflowMenu() async {
    final buttonBox =
        _menuButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (buttonBox == null) return;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (overlay == null) return;

    final offset = buttonBox.localToGlobal(Offset.zero, ancestor: overlay);
    final rect = offset & buttonBox.size;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final action = await showMenu<String>(
      context: context,
      color: AppShellTokens.surface(isDark),
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppShellTokens.border(isDark)),
      ),
      position: RelativeRect.fromLTRB(
        rect.right - 190,
        rect.bottom + 6,
        overlay.size.width - rect.right,
        overlay.size.height - rect.bottom - 6,
      ),
      items: [
        PopupMenuItem<String>(
          value: 'settings',
          height: 36,
          child: _SourcesMenuItemRow(
            icon: Icons.settings_outlined,
            label: 'Open settings',
            isDark: isDark,
          ),
        ),
        if (widget.onSync != null)
          PopupMenuItem<String>(
            value: 'sync',
            height: 36,
            child: _SourcesMenuItemRow(
              icon: Icons.sync_rounded,
              label: 'Sync now',
              isDark: isDark,
            ),
          ),
        if (widget.canDelete && widget.onDelete != null) ...[
          const PopupMenuDivider(height: 6),
          PopupMenuItem<String>(
            value: 'delete',
            height: 36,
            child: _SourcesMenuItemRow(
              icon: Icons.delete_outline_rounded,
              label: 'Delete campaign',
              isDanger: true,
              isDark: isDark,
            ),
          ),
        ],
      ],
    );

    if (!mounted || action == null) return;
    switch (action) {
      case 'settings':
        widget.onOpenSettings();
        break;
      case 'sync':
        widget.onSync?.call();
        break;
      case 'delete':
        widget.onDelete?.call();
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final openBg = isDark
        ? AppShellTokens.emeraldBgDark
        : const Color(0xFFECFDF5);
    final openBorder = isDark
        ? AppShellTokens.bannerBorderDark
        : const Color(0xFFA7F3D0);
    final openFg = isDark
        ? AppShellTokens.emeraldLightText
        : const Color(0xFF047857);

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!widget.isLive && widget.canManage && widget.onToggleLive != null)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _resumeHovered = true),
            onExit: (_) => setState(() => _resumeHovered = false),
            child: GestureDetector(
              onTap: widget.isBusy ? null : widget.onToggleLive,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF3D2C10)
                      : (_resumeHovered
                          ? const Color(0xFFFEF3C7)
                          : const Color(0xFFFFFBEB)),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF78350F)
                        : const Color(0xFFFDE68A),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.play_arrow_rounded,
                      size: 14,
                      color: isDark
                          ? const Color(0xFFFCD34D)
                          : const Color(0xFFB45309),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Resume',
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFFFCD34D)
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _openHovered = true),
          onExit: (_) => setState(() => _openHovered = false),
          child: GestureDetector(
            onTap: widget.onOpenLeads,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 11),
              decoration: BoxDecoration(
                color: _openHovered
                    ? openBg.withValues(alpha: isDark ? 0.95 : 0.85)
                    : openBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: openBorder),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Open campaign leads',
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: openFg,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(Icons.arrow_forward_rounded, size: 13, color: openFg),
                ],
              ),
            ),
          ),
        ),
        MouseRegion(
          key: _menuButtonKey,
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _moreHovered = true),
          onExit: (_) => setState(() => _moreHovered = false),
          child: GestureDetector(
            onTap: widget.isBusy ? null : _openOverflowMenu,
            child: Tooltip(
              message: 'More actions',
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: 33,
                height: 33,
                decoration: BoxDecoration(
                  color: _moreHovered
                      ? AppShellTokens.hoverBg(isDark)
                      : AppShellTokens.surface(isDark),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppShellTokens.border(isDark)),
                ),
                child: widget.isBusy
                    ? Center(
                        child: SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: AppShellTokens.emerald,
                          ),
                        ),
                      )
                    : Icon(
                        Icons.more_vert_rounded,
                        size: 16,
                        color: _moreHovered
                            ? AppShellTokens.emerald
                            : AppShellTokens.textSecondary(isDark),
                      ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SourcesMenuItemRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isDanger;
  final bool isDark;

  const _SourcesMenuItemRow({
    required this.icon,
    required this.label,
    required this.isDark,
    this.isDanger = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = isDanger
        ? (isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626))
        : AppShellTokens.textPrimary(isDark);
    return Row(
      children: [
        Icon(icon, size: 15, color: fg),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ],
    );
  }
}

/// Dashed border card matching `.so-a` in `sources.html`.
class SourcesAddCard extends StatefulWidget {
  final String? badgeText;
  final IconData? badgeIcon;
  final Color badgeBg;
  final Color badgeFg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const SourcesAddCard({
    super.key,
    this.badgeText,
    this.badgeIcon,
    required this.badgeBg,
    required this.badgeFg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<SourcesAddCard> createState() => _SourcesAddCardState();
}

class _SourcesAddCardState extends State<SourcesAddCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final idleBorder = isDark
        ? AppShellTokens.darkPopoverBorder
        : const Color(0xFFD1D5DB);
    final borderColor = _hovered ? AppShellTokens.emerald2 : idleBorder;
    final addTextColor = isDark
        ? AppShellTokens.emeraldLightText
        : AppShellTokens.emerald;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: CustomPaint(
          painter: _SourcesDashedBorderPainter(
            color: borderColor,
            strokeWidth: 1.1,
            dashLength: 5,
            gap: 4,
            radius: 12,
          ),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.hoverBg(isDark)
                  : AppShellTokens.surface(isDark),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: widget.badgeBg,
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Center(
                        child: widget.badgeIcon != null
                            ? Icon(
                                widget.badgeIcon,
                                size: 17,
                                color: widget.badgeFg,
                              )
                            : Text(
                                widget.badgeText ?? '',
                                style: AppShellTokens.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: widget.badgeFg,
                                ),
                              ),
                      ),
                    ),
                    Text(
                      '+ Add',
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: addTextColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: AppShellTokens.textMuted(isDark),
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

class _SourcesDashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashLength;
  final double gap;
  final double radius;

  const _SourcesDashedBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.dashLength,
    required this.gap,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
          Radius.circular(radius),
        ),
      );

    final dashed = Path();
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final end = (distance + dashLength).clamp(0.0, metric.length);
        dashed.addPath(metric.extractPath(distance, end), Offset.zero);
        distance += dashLength + gap;
      }
    }
    canvas.drawPath(dashed, paint);
  }

  @override
  bool shouldRepaint(covariant _SourcesDashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashLength != dashLength ||
        oldDelegate.gap != gap ||
        oldDelegate.radius != radius;
  }
}

/// Delete confirmation modal matching `.pkf-dlg` in `sources.html` + `fixes.css`.
Future<bool?> showSourcesDeleteDialog(
  BuildContext context, {
  required String name,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: AppShellTokens.surface(isDark),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppShellTokens.dangerBgDark
                          : AppShellTokens.dangerBg,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: isDark
                          ? AppShellTokens.dangerLightText
                          : AppShellTokens.danger,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Delete $name campaign?',
                          style: AppShellTokens.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppShellTokens.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'This removes the $name campaign connection from your workspace. Leads already in PropKart stay in Leads and Properties.',
                          style: AppShellTokens.inter(
                            fontSize: 12.5,
                            height: 1.45,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              decoration: BoxDecoration(
                color: AppShellTokens.hoverBg(isDark),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(16),
                ),
                border: Border(
                  top: BorderSide(color: AppShellTokens.border(isDark)),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      side: BorderSide(color: AppShellTokens.border(isDark)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: Text(
                      'Cancel',
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppShellTokens.danger,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: Text(
                      'Delete campaign',
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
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

class CampaignSelectOption<T> {
  final T value;
  final String label;

  const CampaignSelectOption({
    required this.value,
    required this.label,
  });
}

/// Unified animated dropdown matching `.pkd-tr` + `.pkd-pop` in `dropdown.css`.
class CampaignSelectDropdown<T> extends StatefulWidget {
  final T value;
  final List<CampaignSelectOption<T>> options;
  final ValueChanged<T> onChanged;
  final String? label;
  final double height;
  final double? minMenuWidth;
  final double maxMenuWidth;
  final bool alignRight;

  const CampaignSelectDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.height = 38,
    this.minMenuWidth,
    this.maxMenuWidth = 320,
    this.alignRight = false,
  });

  @override
  State<CampaignSelectDropdown<T>> createState() =>
      _CampaignSelectDropdownState<T>();
}

class _CampaignSelectDropdownState<T> extends State<CampaignSelectDropdown<T>> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted && _isOpen) {
      setState(() => _isOpen = false);
    } else {
      _isOpen = false;
    }
  }

  void _toggle() {
    if (_overlayEntry != null) {
      _removeOverlay();
    } else {
      _showOverlay();
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final size = renderBox.size;
    final pos = renderBox.localToGlobal(Offset.zero);
    final screenH = MediaQuery.sizeOf(context).height;
    const topSafe = 76.0;
    const bottomSafe = 16.0;
    final spaceAbove = (pos.dy - topSafe).clamp(0.0, screenH);
    final spaceBelow = (screenH - (pos.dy + size.height) - bottomSafe).clamp(0.0, screenH);
    final openUpward = spaceBelow < 200 && spaceAbove > spaceBelow;
    final availableHeight = (openUpward ? spaceAbove : spaceBelow).clamp(140.0, 290.0);

    setState(() => _isOpen = true);

    final overlay = Overlay.of(context, rootOverlay: true);
    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primary = AppShellTokens.emerald;
        final panelBg = isDark ? const Color(0xFF131B33) : Colors.white;
        final borderColor =
            isDark ? const Color(0xFF24304F) : const Color(0xFFE5E7EB);
        final activeBg =
            isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
        final activeFg = isDark ? AppShellTokens.emeraldLightText : primary;
        final menuWidth = (widget.minMenuWidth ?? size.width)
            .clamp(160.0, widget.maxMenuWidth);

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeOverlay,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: openUpward
                  ? (widget.alignRight ? Alignment.topRight : Alignment.topLeft)
                  : (widget.alignRight
                      ? Alignment.bottomRight
                      : Alignment.bottomLeft),
              followerAnchor: openUpward
                  ? (widget.alignRight
                      ? Alignment.bottomRight
                      : Alignment.bottomLeft)
                  : (widget.alignRight
                      ? Alignment.topRight
                      : Alignment.topLeft),
              offset: Offset(0, openUpward ? -6 : 6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, (openUpward ? 6 : -6) * (1 - t)),
                    child: child,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    width: menuWidth,
                    constraints: BoxConstraints(maxHeight: availableHeight),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: panelBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.45 : 0.16),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.options.map((opt) {
                          final selected = opt.value == widget.value;
                          return InkWell(
                            onTap: () {
                              _removeOverlay();
                              widget.onChanged(opt.value);
                            },
                            borderRadius: BorderRadius.circular(9),
                            hoverColor: isDark
                                ? const Color(0xFF1C2644)
                                : const Color(0xFFF3F4F6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    selected ? activeBg : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      opt.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppShellTokens.inter(
                                        fontSize: 13,
                                        fontWeight: selected
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: selected
                                            ? activeFg
                                            : (isDark
                                                ? AppShellTokens.darkInk
                                                : AppShellTokens.lightInk),
                                      ),
                                    ),
                                  ),
                                  if (selected) ...[
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: activeFg,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_overlayEntry!);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppShellTokens.emerald;
    final selectedOption = widget.options.firstWhere(
      (o) => o.value == widget.value,
      orElse: () => widget.options.first,
    );

    return CompositedTransformTarget(
      link: _layerLink,
      child: InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          height: widget.height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _isOpen
                  ? primary
                  : (isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE5E7EB)),
              width: _isOpen ? 1.5 : 1.0,
            ),
            boxShadow: _isOpen
                ? [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.14),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.label != null)
                      Text(
                        widget.label!,
                        style: AppShellTokens.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: isDark
                              ? AppShellTokens.darkMuted
                              : AppShellTokens.lightMuted,
                          height: 1.1,
                        ),
                      ),
                    Text(
                      selectedOption.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppShellTokens.darkInk
                            : AppShellTokens.lightInk,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: _isOpen
                      ? primary
                      : (isDark
                          ? AppShellTokens.darkMuted
                          : AppShellTokens.lightMuted),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CampaignSlideMenuItem<T> {
  final T? value;
  final Widget? child;
  final bool isDivider;

  const CampaignSlideMenuItem({
    required T this.value,
    required Widget this.child,
  }) : isDivider = false;

  const CampaignSlideMenuItem.divider()
      : value = null,
        child = null,
        isDivider = true;
}

/// Slide-down animated action menu matching `CampaignSelectDropdown` frame & animation
/// while preserving custom-colored row widgets.
class CampaignSlideMenu<T> extends StatefulWidget {
  final List<CampaignSlideMenuItem<T>> items;
  final ValueChanged<T> onSelected;
  final Widget Function(BuildContext context, bool isOpen) builder;
  final double minWidth;
  final double maxWidth;
  final String? tooltip;
  final bool alignRight;

  const CampaignSlideMenu({
    super.key,
    required this.items,
    required this.onSelected,
    required this.builder,
    this.minWidth = 260,
    this.maxWidth = 310,
    this.tooltip,
    this.alignRight = false,
  });

  @override
  State<CampaignSlideMenu<T>> createState() => _CampaignSlideMenuState<T>();
}

class _CampaignSlideMenuState<T> extends State<CampaignSlideMenu<T>> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (mounted && _isOpen) {
      setState(() => _isOpen = false);
    } else {
      _isOpen = false;
    }
  }

  void _toggle() {
    if (_overlayEntry != null) {
      _removeOverlay();
    } else {
      _showOverlay();
    }
  }

  void _showOverlay() {
    if (_overlayEntry != null) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final size = renderBox.size;
    final pos = renderBox.localToGlobal(Offset.zero);
    final screenH = MediaQuery.sizeOf(context).height;
    const topSafe = 76.0;
    const bottomSafe = 16.0;
    final spaceAbove = (pos.dy - topSafe).clamp(0.0, screenH);
    final spaceBelow = (screenH - (pos.dy + size.height) - bottomSafe).clamp(0.0, screenH);
    final openUpward = spaceBelow < 220 && spaceAbove > spaceBelow;
    final availableHeight = (openUpward ? spaceAbove : spaceBelow).clamp(150.0, 330.0);

    setState(() => _isOpen = true);

    final overlay = Overlay.of(context, rootOverlay: true);
    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final panelBg = isDark ? const Color(0xFF131B33) : Colors.white;
        final borderColor =
            isDark ? const Color(0xFF24304F) : const Color(0xFFE5E7EB);

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeOverlay,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: openUpward
                  ? (widget.alignRight ? Alignment.topRight : Alignment.topLeft)
                  : (widget.alignRight
                      ? Alignment.bottomRight
                      : Alignment.bottomLeft),
              followerAnchor: openUpward
                  ? (widget.alignRight
                      ? Alignment.bottomRight
                      : Alignment.bottomLeft)
                  : (widget.alignRight
                      ? Alignment.topRight
                      : Alignment.topLeft),
              offset: Offset(0, openUpward ? -6 : 6),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, (openUpward ? 6 : -6) * (1 - t)),
                    child: child,
                  ),
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    constraints: BoxConstraints(
                      minWidth: widget.minWidth,
                      maxWidth: widget.maxWidth,
                      maxHeight: availableHeight,
                    ),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: panelBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black
                              .withValues(alpha: isDark ? 0.45 : 0.16),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.items.map((item) {
                          if (item.isDivider) {
                            return Divider(
                              height: 9,
                              thickness: 1,
                              color: isDark
                                  ? const Color(0xFF24304F)
                                  : const Color(0xFFF3F4F6),
                            );
                          }
                          return InkWell(
                            onTap: () {
                              _removeOverlay();
                              widget.onSelected(item.value as T);
                            },
                            borderRadius: BorderRadius.circular(9),
                            hoverColor: isDark
                                ? const Color(0xFF1C2644)
                                : const Color(0xFFF3F4F6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              child: item.child,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_overlayEntry!);
  }

  @override
  Widget build(BuildContext context) {
    final trigger = CompositedTransformTarget(
      link: _layerLink,
      child: InkWell(
        onTap: _toggle,
        borderRadius: BorderRadius.circular(8),
        child: widget.builder(context, _isOpen),
      ),
    );
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      return Tooltip(message: widget.tooltip!, child: trigger);
    }
    return trigger;
  }
}
