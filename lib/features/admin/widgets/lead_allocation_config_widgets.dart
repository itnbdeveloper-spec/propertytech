import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';

/// Returns up to 2 uppercase initials for a user display name.
String lcInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'U';
  if (parts.length == 1) {
    return parts.first.substring(0, math.min(2, parts.first.length)).toUpperCase();
  }
  return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
}

const List<Color> _kAvatarPalette = [
  Color(0xFF10B981),
  Color(0xFF0EA5E9),
  Color(0xFF8B5CF6),
  Color(0xFFF59E0B),
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFEC4899),
];

/// Deterministic crisp avatar color matching `.lc-av` palette in reference.
Color lcAvatarColor(String name, {bool isTelecaller = false}) {
  if (isTelecaller) {
    final hash = name.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
    return hash.isEven ? const Color(0xFF2563EB) : const Color(0xFF7C3AED);
  }
  final hash = name.codeUnits.fold<int>(0, (acc, c) => (acc * 31 + c) & 0x7fffffff);
  return _kAvatarPalette[hash % _kAvatarPalette.length];
}

/// Custom animated `.tgl` switch matching `assets/pages.css` (36x20px pill, 200ms).
class LcToggleSwitch extends StatelessWidget {
  final bool value;
  final Color activeColor;
  final ValueChanged<bool>? onChanged;
  final bool isDark;
  final double scale;
  final String? semanticsLabel;

  const LcToggleSwitch({
    super.key,
    required this.value,
    required this.activeColor,
    required this.onChanged,
    required this.isDark,
    this.scale = 1.0,
    this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    final offTrack =
        isDark ? AppShellTokens.darkToggleOff : const Color(0xFFD1D5DB);

    return Semantics(
      toggled: value,
      label: semanticsLabel,
      child: MouseRegion(
        cursor: onChanged != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onChanged != null ? () => onChanged!(!value) : null,
          child: Transform.scale(
            scale: scale,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              width: 36,
              height: 20,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? activeColor : offTrack,
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.20),
                        blurRadius: 2,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Square bordered back button matching `.lc-back` (`38x38`, `borderRadius: 10`).
class LcBackButton extends StatefulWidget {
  final VoidCallback onTap;
  final bool isDark;

  const LcBackButton({
    super.key,
    required this.onTap,
    required this.isDark,
  });

  @override
  State<LcBackButton> createState() => _LcBackButtonState();
}

class _LcBackButtonState extends State<LcBackButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovered
        ? AppShellTokens.hoverBg(widget.isDark)
        : AppShellTokens.surface(widget.isDark);
    return Tooltip(
      message: 'Back to Lead Allocation',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppShellTokens.border(widget.isDark)),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.arrow_back_rounded,
              size: 18,
              color: AppShellTokens.textPrimary(widget.isDark),
            ),
          ),
        ),
      ),
    );
  }
}

/// Live save state pill matching `.lc-saved` (`All changes saved` / `Saving…`).
class LcSaveStatusPill extends StatelessWidget {
  final bool isBusy;
  final bool isDark;

  const LcSaveStatusPill({
    super.key,
    required this.isBusy,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final dotColor = isBusy
        ? const Color(0xFFF59E0B)
        : (isDark ? AppShellTokens.emerald2 : const Color(0xFF10B981));
    final textColor = isBusy
        ? (isDark ? AppShellTokens.emeraldLightText : const Color(0xFF047857))
        : AppShellTokens.textMuted(isDark);

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: Row(
        key: ValueKey<bool>(isBusy),
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isBusy ? 'Saving…' : 'All changes saved',
            style: AppShellTokens.inter(
              fontSize: 12,
              fontWeight: isBusy ? FontWeight.w600 : FontWeight.w500,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Outlined / Primary action button matching `.b` / `.b.pri` / `.b.sm`.
class LcButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final bool primary;
  final bool small;
  final Color? foregroundColor;
  final bool isBusy;
  final VoidCallback? onTap;

  const LcButton({
    super.key,
    required this.label,
    this.icon,
    this.primary = false,
    this.small = false,
    this.foregroundColor,
    this.isBusy = false,
    required this.onTap,
  });

  @override
  State<LcButton> createState() => _LcButtonState();
}

class _LcButtonState extends State<LcButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disabled = widget.onTap == null || widget.isBusy;

    final primaryBg = AppShellTokens.emerald;
    final primaryHover = AppShellTokens.emeraldButtonHover;

    final bg = widget.primary
        ? (_hovered && !disabled ? primaryHover : primaryBg)
        : (_hovered && !disabled
            ? AppShellTokens.hoverBg(isDark)
            : AppShellTokens.surface(isDark));

    final fg = widget.primary
        ? Colors.white
        : (widget.foregroundColor ?? AppShellTokens.textPrimary(isDark));

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: disabled ? null : widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.6 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: widget.small ? 30 : 38,
            padding: EdgeInsets.symmetric(horizontal: widget.small ? 11 : 15),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.small ? 7 : 9),
              border: Border.all(
                color: widget.primary
                    ? primaryBg
                    : AppShellTokens.border(isDark),
              ),
              boxShadow: widget.primary
                  ? [
                      BoxShadow(
                        color: primaryBg.withValues(alpha: 0.35),
                        blurRadius: 12,
                        spreadRadius: -4,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.isBusy) ...[
                  SizedBox(
                    width: widget.small ? 12 : 14,
                    height: widget.small ? 12 : 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.8,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 7),
                ] else if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: widget.small ? 14 : 15,
                    color: fg,
                  ),
                  const SizedBox(width: 7),
                ],
                Text(
                  widget.label,
                  style: AppShellTokens.inter(
                    fontSize: widget.small ? 12 : 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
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

enum LcBadgeTone { green, blue, amber, line, gray }

/// Semantic pill badge matching `.bdg` in `assets/pages.css`.
class LcBadge extends StatelessWidget {
  final String label;
  final LcBadgeTone tone;
  final double height;
  final double fontSize;
  final bool uppercaseMono;

  const LcBadge({
    super.key,
    required this.label,
    required this.tone,
    this.height = 22,
    this.fontSize = 11.5,
    this.uppercaseMono = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    late Color bg;
    late Color fg;
    Color? borderColor;

    switch (tone) {
      case LcBadgeTone.green:
        bg = isDark ? AppShellTokens.emeraldBgDark : const Color(0xFFECFDF5);
        fg = isDark ? AppShellTokens.emeraldLightText : const Color(0xFF047857);
        break;
      case LcBadgeTone.blue:
        bg = isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF);
        fg = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
        break;
      case LcBadgeTone.amber:
        bg = isDark ? const Color(0xFF3A280A) : const Color(0xFFFFFBEB);
        fg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
        borderColor =
            isDark ? const Color(0xFF92400E) : const Color(0xFFFDE68A);
        break;
      case LcBadgeTone.line:
        bg = AppShellTokens.surface(isDark);
        fg = AppShellTokens.textSecondary(isDark);
        borderColor = AppShellTokens.border(isDark);
        break;
      case LcBadgeTone.gray:
        bg = AppShellTokens.softBg(isDark);
        fg = AppShellTokens.textSecondary(isDark);
        break;
    }

    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: borderColor != null ? Border.all(color: borderColor) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                letterSpacing: uppercaseMono ? 0.3 : 0,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive mode toggle option card matching `.lc-opt` with flow breadcrumbs.
class LcRoutingOptionCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final List<String> flowSteps;
  final IconData icon;
  final bool isOn;
  final Color activeColor;
  final Color lightTintBg;
  final Color lightTintBorder;
  final bool isDark;
  final VoidCallback onToggle;

  const LcRoutingOptionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.flowSteps,
    required this.icon,
    required this.isOn,
    required this.activeColor,
    required this.lightTintBg,
    required this.lightTintBorder,
    required this.isDark,
    required this.onToggle,
  });

  @override
  State<LcRoutingOptionCard> createState() => _LcRoutingOptionCardState();
}

class _LcRoutingOptionCardState extends State<LcRoutingOptionCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isOn = widget.isOn;
    final c = widget.activeColor;
    final bg = isOn
        ? (widget.isDark
            ? c.withValues(alpha: 0.14)
            : widget.lightTintBg)
        : AppShellTokens.surface(widget.isDark);
    final borderColor = isOn
        ? c
        : (_hovered
            ? (widget.isDark ? c.withValues(alpha: 0.55) : widget.lightTintBorder)
            : AppShellTokens.border(widget.isDark));

    final iconBoxBg = isOn ? c : AppShellTokens.softBg(widget.isDark);
    final iconColor = isOn ? Colors.white : AppShellTokens.textMuted(widget.isDark);
    final chipBg = isOn
        ? (widget.isDark ? AppShellTokens.darkPopoverSurface : Colors.white)
        : AppShellTokens.softBg(widget.isDark);
    final chipFg = isOn
        ? (widget.isDark ? Color.lerp(c, Colors.white, 0.35)! : c)
        : AppShellTokens.textSecondary(widget.isDark);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onToggle,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: 1.5),
            boxShadow: isOn
                ? [
                    BoxShadow(
                      color: c.withValues(alpha: 0.12),
                      blurRadius: 0,
                      spreadRadius: 4,
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBoxBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(widget.icon, size: 21, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: isOn
                                  ? (widget.isDark
                                      ? Color.lerp(c, Colors.white, 0.3)!
                                      : c)
                                  : AppShellTokens.textPrimary(widget.isDark),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isOn
                                ? (widget.isDark
                                    ? AppShellTokens.darkPopoverSurface
                                    : Colors.white)
                                : AppShellTokens.softBg(widget.isDark),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            isOn ? 'ON' : 'OFF',
                            style: AppShellTokens.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: isOn
                                  ? (widget.isDark
                                      ? Color.lerp(c, Colors.white, 0.3)!
                                      : c)
                                  : AppShellTokens.textMuted(widget.isDark),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: AppShellTokens.textMuted(widget.isDark),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        for (int i = 0; i < widget.flowSteps.length; i++) ...[
                          if (i > 0)
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 13,
                              color: widget.isDark
                                  ? AppShellTokens.darkMuted
                                  : AppShellTokens.lightMuted2,
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: chipBg,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              widget.flowSteps[i],
                              style: AppShellTokens.inter(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: chipFg,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              LcToggleSwitch(
                value: isOn,
                activeColor: c,
                isDark: widget.isDark,
                semanticsLabel: '${widget.title} routing',
                onChanged: (_) => widget.onToggle(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dashed amber manual planning callout matching `.lc-tplbar` when routing is OFF.
class LcManualPlanningBanner extends StatelessWidget {
  final bool isSalesView;
  final ValueChanged<bool> onSelectView;
  final VoidCallback onEnableSelectedMode;
  final bool isDark;

  const LcManualPlanningBanner({
    super.key,
    required this.isSalesView,
    required this.onSelectView,
    required this.onEnableSelectedMode,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF2B210B) : const Color(0xFFFFFBEB);
    final border =
        isDark ? const Color(0xFF92400E) : const Color(0xFFFCD34D);
    final amber = isDark ? const Color(0xFFFCD34D) : const Color(0xFFD97706);

    final segControl = Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.darkPopoverSurface : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SegBtn(
            label: 'Salesperson',
            active: isSalesView,
            isDark: isDark,
            onTap: () => onSelectView(true),
          ),
          const SizedBox(width: 2),
          _SegBtn(
            label: 'Telecaller',
            active: !isSalesView,
            isDark: isDark,
            onTap: () => onSelectView(false),
          ),
        ],
      ),
    );

    return CustomPaint(
      painter: _DashedRoundedRectPainter(
        color: border,
        radius: 14,
        strokeWidth: 1.5,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 760;
            final info = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppShellTokens.darkPopoverSurface
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Icon(Icons.pan_tool_outlined, size: 20, color: amber),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Routing is off · manual allocation',
                        style: AppShellTokens.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Drag & drop still works. Plan the ${isSalesView ? 'salesperson' : 'telecaller'} allocation now — leads stay in the queue until you turn on Salesperson or Telecaller above.',
                        style: AppShellTokens.inter(
                          fontSize: 12.5,
                          color: AppShellTokens.textMuted(isDark),
                          height: 1.38,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );

            final actions = Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                segControl,
                LcButton(
                  label:
                      'Turn on ${isSalesView ? 'Salesperson' : 'Telecaller'}',
                  primary: true,
                  onTap: onEnableSelectedMode,
                ),
              ],
            );

            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  info,
                  const SizedBox(height: 12),
                  actions,
                ],
              );
            }

            return Row(
              children: [
                Expanded(child: info),
                const SizedBox(width: 14),
                actions,
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SegBtn extends StatelessWidget {
  final String label;
  final bool active;
  final bool isDark;
  final VoidCallback onTap;

  const _SegBtn({
    required this.label,
    required this.active,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: active
                ? (isDark ? const Color(0xFF451A03) : const Color(0xFFFEF3C7))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: active
                  ? (isDark
                      ? const Color(0xFFFCD34D)
                      : const Color(0xFFB45309))
                  : AppShellTokens.textMuted(isDark),
            ),
          ),
        ),
      ),
    );
  }
}

/// Animated `.lc-pick` popover overlay for adding a salesperson or telecaller.
class LcQuickAssignPopover {
  LcQuickAssignPopover._();

  static OverlayEntry? _activeEntry;

  static void dismiss() {
    _activeEntry?.remove();
    _activeEntry = null;
  }

  static void show({
    required BuildContext context,
    required GlobalKey anchorKey,
    required String headerLabel,
    required List<Map<String, dynamic>> poolUsers,
    required Set<String> assignedUserIds,
    required bool isTelecaller,
    required ValueChanged<Map<String, dynamic>> onSelectUser,
  }) {
    dismiss();
    final box = anchorKey.currentContext?.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || overlayBox == null) return;

    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    final anchorRect = topLeft & box.size;
    final screenSize = overlayBox.size;

    const menuWidth = 236.0;
    final double left = (anchorRect.right - menuWidth).clamp(
      12.0,
      math.max(12.0, screenSize.width - menuWidth - 12.0),
    );
    final double top = math.min(
      anchorRect.bottom + 6.0,
      math.max(12.0, screenSize.height - 280.0),
    );

    final freeUsers = poolUsers
        .where((u) => !assignedUserIds.contains(u['id']?.toString()))
        .toList();

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayCtx) {
        final isDark = Theme.of(overlayCtx).brightness == Brightness.dark;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: dismiss,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: menuWidth,
              child: _AnimatedPickerCard(
                headerLabel: headerLabel,
                freeUsers: freeUsers,
                isTelecaller: isTelecaller,
                isDark: isDark,
                onSelectUser: (u) {
                  dismiss();
                  onSelectUser(u);
                },
              ),
            ),
          ],
        );
      },
    );

    _activeEntry = entry;
    Overlay.of(context).insert(entry);
  }
}

class _AnimatedPickerCard extends StatefulWidget {
  final String headerLabel;
  final List<Map<String, dynamic>> freeUsers;
  final bool isTelecaller;
  final bool isDark;
  final ValueChanged<Map<String, dynamic>> onSelectUser;

  const _AnimatedPickerCard({
    required this.headerLabel,
    required this.freeUsers,
    required this.isTelecaller,
    required this.isDark,
    required this.onSelectUser,
  });

  @override
  State<_AnimatedPickerCard> createState() => _AnimatedPickerCardState();
}

class _AnimatedPickerCardState extends State<_AnimatedPickerCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 170),
    );
    final curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _opacity = curved;
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.04),
      end: Offset.zero,
    ).animate(curved);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppShellTokens.surface(widget.isDark);
    final border = AppShellTokens.border(widget.isDark);

    return Material(
      color: Colors.transparent,
      child: FadeTransition(
        opacity: _opacity,
        child: SlideTransition(
          position: _slide,
          child: ScaleTransition(
            scale: _scale,
            alignment: Alignment.topRight,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
                boxShadow: AppShellTokens.popoverShadow(widget.isDark),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Text(
                          widget.headerLabel,
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                            color: AppShellTokens.textMuted(widget.isDark),
                          ),
                        ),
                      ),
                      if (widget.freeUsers.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(
                            'Everyone is already assigned here.',
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              color: AppShellTokens.textMuted(widget.isDark),
                            ),
                          ),
                        )
                      else
                        for (final u in widget.freeUsers)
                          _PickerUserRow(
                            user: u,
                            isTelecaller: widget.isTelecaller,
                            isDark: widget.isDark,
                            onTap: () => widget.onSelectUser(u),
                          ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PickerUserRow extends StatefulWidget {
  final Map<String, dynamic> user;
  final bool isTelecaller;
  final bool isDark;
  final VoidCallback onTap;

  const _PickerUserRow({
    required this.user,
    required this.isTelecaller,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_PickerUserRow> createState() => _PickerUserRowState();
}

class _PickerUserRowState extends State<_PickerUserRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final name = widget.user['name']?.toString() ?? 'User';
    final avColor =
        lcAvatarColor(name, isTelecaller: widget.isTelecaller);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            color: _hovered
                ? AppShellTokens.hoverBg(widget.isDark)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: avColor,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  lcInitials(name),
                  style: AppShellTokens.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppShellTokens.textPrimary(widget.isDark),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dashed border helper for empty drop zones (`.lc-empty`) & manual banner (`.lc-tplbar`).
class LcDashedContainer extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  final Color? backgroundColor;
  final double radius;
  final EdgeInsetsGeometry padding;

  const LcDashedContainer({
    super.key,
    required this.child,
    required this.borderColor,
    this.backgroundColor,
    this.radius = 9,
    this.padding = const EdgeInsets.all(10),
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRoundedRectPainter(
        color: borderColor,
        radius: radius,
        strokeWidth: 1.5,
      ),
      child: Container(
        width: double.infinity,
        padding: padding,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: child,
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;

  const _DashedRoundedRectPainter({
    required this.color,
    required this.radius,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    const dashLen = 5.0;
    const gapLen = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dashLen, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}
