import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import 'leads_tokens.dart';

/// Staggered fade + subtle upward slide matching `.pg > *` animation in `leads.html`.
class LeadsEntranceItem extends StatefulWidget {
  final int index;
  final Widget child;

  const LeadsEntranceItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<LeadsEntranceItem> createState() => _LeadsEntranceItemState();
}

class _LeadsEntranceItemState extends State<LeadsEntranceItem> {
  bool _visible = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (AppShellTokens.isTestEnvironment) {
      _visible = true;
      return;
    }
    final delayMs = (widget.index * 35).clamp(0, 175);
    if (delayMs == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      _timer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (AppShellTokens.isTestEnvironment) return widget.child;
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      opacity: _visible ? 1.0 : 0.0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 340),
        curve: Curves.easeOutCubic,
        offset: _visible ? Offset.zero : const Offset(0, 0.025),
        child: widget.child,
      ),
    );
  }
}

/// Header action button matching `.b` and `.b.pri` in `leads.html`.
class LeadsHeaderButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;
  final IconData? icon;
  final bool primary;
  final bool small;

  const LeadsHeaderButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.small = false,
  });

  @override
  State<LeadsHeaderButton> createState() => _LeadsHeaderButtonState();
}

class _LeadsHeaderButtonState extends State<LeadsHeaderButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final green = AppShellTokens.emerald;
    final greenHover = AppShellTokens.emeraldButtonHover;

    final bg = widget.primary
        ? (_hovered ? greenHover : green)
        : (_hovered
            ? (dark ? AppShellTokens.darkSoft : const Color(0xFFF9FAFB))
            : LeadsTokens.panelBg(context));

    final border = widget.primary
        ? (_hovered ? greenHover : green)
        : (_hovered
            ? (dark ? const Color(0xFF475569) : const Color(0xFFD1D5DB))
            : LeadsTokens.line(context));

    final fg = widget.primary ? Colors.white : LeadsTokens.ink(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          height: widget.small ? 32 : 38,
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 11 : 15),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: border),
            boxShadow: widget.primary
                ? [
                    BoxShadow(
                      color: green.withValues(alpha: _hovered ? 0.40 : 0.25),
                      blurRadius: _hovered ? 16 : 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: widget.small ? 14 : 15, color: fg),
                SizedBox(width: widget.small ? 5 : 6),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: widget.small ? 12 : 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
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

/// Badge tone variants matching `.tabs2 .n`, `.n.am`, `.n.rd`, `.n.gy`.
enum LeadsBadgeTone { neutral, emerald, amber, red, gray }

/// Top tab button matching `.tabs2 button` in `leads.html` (#ldTabs).
class LeadsTabButton extends StatefulWidget {
  final String label;
  final int? count;
  final LeadsBadgeTone badgeTone;
  final bool selected;
  final VoidCallback onTap;

  const LeadsTabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.badgeTone = LeadsBadgeTone.neutral,
  });

  @override
  State<LeadsTabButton> createState() => _LeadsTabButtonState();
}

class _LeadsTabButtonState extends State<LeadsTabButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final green = dark ? AppShellTokens.emeraldLightText : LeadsTokens.green;
    final activeBorder = AppShellTokens.emerald;
    final textColor = widget.selected
        ? green
        : (_hovered ? LeadsTokens.ink(context) : LeadsTokens.muted(context));

    Color badgeBg;
    Color badgeFg;
    switch (widget.badgeTone) {
      case LeadsBadgeTone.amber:
        badgeBg = dark ? LeadsTokens.amberBgDark : LeadsTokens.amberBg;
        badgeFg = dark ? const Color(0xFFFCD34D) : LeadsTokens.amberInk;
        break;
      case LeadsBadgeTone.red:
        badgeBg = dark ? LeadsTokens.redBgDark : LeadsTokens.redBg;
        badgeFg = dark ? const Color(0xFFFCA5A5) : LeadsTokens.red;
        break;
      case LeadsBadgeTone.gray:
        badgeBg = LeadsTokens.softBg(context);
        badgeFg = LeadsTokens.muted(context);
        break;
      case LeadsBadgeTone.emerald:
      case LeadsBadgeTone.neutral:
        badgeBg = widget.selected
            ? LeadsTokens.emeraldPillBg(context)
            : LeadsTokens.softBg(context);
        badgeFg = widget.selected ? green : LeadsTokens.muted(context);
        break;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: widget.selected ? activeBorder : Colors.transparent,
                width: 2.2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: AppShellTokens.inter(
                  fontSize: 13.5,
                  fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                ),
              ),
              if (widget.count != null) ...[
                const SizedBox(width: 7),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${widget.count}',
                    style: AppShellTokens.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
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

/// Option descriptor for [LeadsFilterSelect].
class LeadsSelectOption<T> {
  final T value;
  final String label;

  const LeadsSelectOption({required this.value, required this.label});
}

/// Animated custom dropdown matching `.fld.sel` + `.pkd` in `leads.html` / `dropdown.css`.
///
/// Supports both stacked filter layout (`Category` label above selected value)
/// and inline compact layout (`Sort  Newest first` or `10` rows-per-page),
/// with emerald focus glow, rotating chevron, viewport flip, and scrollable menu.
class LeadsFilterSelect<T> extends StatefulWidget {
  final String? label;
  final bool inlineLabel;
  final T? value;
  final List<LeadsSelectOption<T>> options;
  final ValueChanged<T?> onChanged;
  final String hintText;
  final double? width;
  final double height;
  final double menuMaxHeight;
  final double minMenuWidth;
  final bool highlight;
  final bool shrinkWrap;
  final double fontSize;
  final EdgeInsetsGeometry? padding;
  final double iconSize;
  final double borderRadius;

  const LeadsFilterSelect({
    super.key,
    this.label,
    this.inlineLabel = false,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hintText = 'Select...',
    this.width,
    this.height = 48,
    this.menuMaxHeight = 260,
    this.minMenuWidth = 140,
    this.highlight = false,
    this.shrinkWrap = false,
    this.fontSize = 13,
    this.padding,
    this.iconSize = 17,
    this.borderRadius = 9,
  });

  @override
  State<LeadsFilterSelect<T>> createState() => _LeadsFilterSelectState<T>();
}

class _LeadsFilterSelectState<T> extends State<LeadsFilterSelect<T>> {
  final LayerLink _layerLink = LayerLink();
  final ScrollController _menuScrollController = ScrollController();
  OverlayEntry? _entry;
  bool _hovered = false;
  T? _hoveredOption;

  bool get _isOpen => _entry != null;

  @override
  void didUpdateWidget(covariant LeadsFilterSelect<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_entry != null &&
        (oldWidget.value != widget.value ||
            oldWidget.options != widget.options)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _entry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _removeOverlay(notify: false);
    _menuScrollController.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _removeOverlay();
    } else {
      _openOverlay();
    }
  }

  void _removeOverlay({bool notify = true}) {
    _entry?.remove();
    _entry = null;
    _hoveredOption = null;
    if (notify && mounted) setState(() {});
  }

  void _openOverlay() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final triggerSize = renderBox.size;
    final triggerOffset = renderBox.localToGlobal(Offset.zero);
    final media = MediaQuery.of(context);
    final screenH = media.size.height;
    final spaceBelow =
        screenH - (triggerOffset.dy + triggerSize.height) - 14;
    final estimatedH = (widget.options.length * 40.0 + 16.0)
        .clamp(48.0, widget.menuMaxHeight);
    final openUpward = spaceBelow < estimatedH && triggerOffset.dy > estimatedH;
    final menuWidth = math.max(triggerSize.width, widget.minMenuWidth);

    _entry = OverlayEntry(
      builder: (overlayContext) {
        final dark = LeadsTokens.isDark(context);
        final popBg = AppShellTokens.surface(dark);
        final popBorder = LeadsTokens.line(context);
        final activeBg = LeadsTokens.emeraldPillBg(context);
        final activeFg = LeadsTokens.emeraldPillText(context);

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
              targetAnchor:
                  openUpward ? Alignment.topLeft : Alignment.bottomLeft,
              followerAnchor:
                  openUpward ? Alignment.bottomLeft : Alignment.topLeft,
              offset: Offset(0, openUpward ? -6 : 6),
              child: Material(
                type: MaterialType.transparency,
                child: SizedBox(
                  width: menuWidth,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 140),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) {
                      final scale = 0.97 + (0.03 * t);
                      final dy = (openUpward ? 4.0 : -4.0) * (1.0 - t);
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, dy),
                          child: Transform.scale(
                            scale: scale,
                            alignment: openUpward
                                ? Alignment.bottomCenter
                                : Alignment.topCenter,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      constraints: BoxConstraints(maxHeight: widget.menuMaxHeight),
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: popBg,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: popBorder),
                        boxShadow: AppShellTokens.popoverShadow(dark),
                      ),
                      child: Scrollbar(
                        controller: _menuScrollController,
                        thumbVisibility: widget.options.length > 6,
                        radius: const Radius.circular(6),
                        child: SingleChildScrollView(
                          controller: _menuScrollController,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: widget.options.map((opt) {
                              final selected = opt.value == widget.value;
                              final isHover = _hoveredOption == opt.value;
                              return MouseRegion(
                                cursor: SystemMouseCursors.click,
                                onEnter: (_) {
                                  if (_hoveredOption != opt.value) {
                                    _hoveredOption = opt.value;
                                    _entry?.markNeedsBuild();
                                  }
                                },
                                onExit: (_) {
                                  if (_hoveredOption == opt.value) {
                                    _hoveredOption = null;
                                    _entry?.markNeedsBuild();
                                  }
                                },
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () {
                                    _removeOverlay();
                                    widget.onChanged(opt.value);
                                  },
                                  child: Container(
                                    constraints:
                                        const BoxConstraints(minHeight: 36),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? activeBg
                                          : isHover
                                              ? (dark
                                                  ? AppShellTokens.darkSoft
                                                  : const Color(0xFFF9FAFB))
                                              : Colors.transparent,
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
                                                  : LeadsTokens.ink(context),
                                            ),
                                          ),
                                        ),
                                        if (selected) ...[
                                          const SizedBox(width: 8),
                                          Icon(
                                            Icons.check_rounded,
                                            size: 15,
                                            color: activeFg,
                                          ),
                                        ],
                                      ],
                                    ),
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
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context, rootOverlay: true).insert(_entry!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final selectedOpt =
        widget.options.where((o) => o.value == widget.value).firstOrNull;
    final hasAccent = widget.highlight;

    final borderColor = _isOpen
        ? LeadsTokens.greenBright
        : hasAccent
            ? AppShellTokens.emerald
            : _hovered
                ? (dark
                    ? const Color(0xFF475569)
                    : const Color(0xFFD1D5DB))
                : LeadsTokens.line(context);

    final bgColor = hasAccent
        ? LeadsTokens.emeraldPillBg(context)
        : LeadsTokens.panelBg(context);

    final chevColor = _isOpen || hasAccent
        ? LeadsTokens.emeraldPillText(context)
        : LeadsTokens.muted(context);

    final labelStyle = AppShellTokens.inter(
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
      color: hasAccent
          ? LeadsTokens.emeraldPillText(context)
          : LeadsTokens.muted(context),
    );

    final valueStyle = AppShellTokens.inter(
      fontSize: widget.fontSize,
      fontWeight: hasAccent ? FontWeight.w600 : FontWeight.w500,
      color: selectedOpt != null
          ? (hasAccent
              ? LeadsTokens.emeraldPillText(context)
              : LeadsTokens.ink(context))
          : LeadsTokens.muted(context),
    );

    final Widget labelTextWidget = Text(
      selectedOpt?.label ?? widget.hintText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: valueStyle,
    );

    final Widget content = widget.inlineLabel || widget.label == null
        ? Row(
            mainAxisSize: widget.shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
            children: [
              if (widget.label != null) ...[
                Text(
                  widget.label!,
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: LeadsTokens.muted(context),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              if (widget.shrinkWrap)
                Flexible(fit: FlexFit.loose, child: labelTextWidget)
              else
                Expanded(child: labelTextWidget),
              SizedBox(width: widget.shrinkWrap ? 4 : 6),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: widget.iconSize,
                  color: chevColor,
                ),
              ),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      widget.label!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
                    const SizedBox(height: 1),
                    Text(
                      selectedOpt?.label ?? widget.hintText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: valueStyle,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: chevColor,
                ),
              ),
            ],
          );

    return CompositedTransformTarget(
      link: _layerLink,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleMenu,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            width: widget.width,
            height: widget.height,
            padding: widget.padding ?? const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: borderColor,
                width: _isOpen || hasAccent ? 1.3 : 1,
              ),
              boxShadow: _isOpen
                  ? [
                      BoxShadow(
                        color: LeadsTokens.greenBright.withValues(alpha: 0.16),
                        spreadRadius: 3,
                      ),
                    ]
                  : null,
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

enum LeadsQuickTone { gray, amber, blue }

/// Quick-action filter card matching `.ld-act` in `leads.html`.
class LeadsQuickActionCard extends StatefulWidget {
  final int count;
  final String title;
  final String subtitle;
  final LeadsQuickTone tone;
  final bool selected;
  final VoidCallback onTap;

  const LeadsQuickActionCard({
    super.key,
    required this.count,
    required this.title,
    required this.subtitle,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  @override
  State<LeadsQuickActionCard> createState() => _LeadsQuickActionCardState();
}

class _LeadsQuickActionCardState extends State<LeadsQuickActionCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);

    late final Color bg;
    late final Color border;
    late final Color badgeBg;
    switch (widget.tone) {
      case LeadsQuickTone.amber:
        bg = dark ? LeadsTokens.amberBgDark : LeadsTokens.amberBg;
        border = widget.selected
            ? LeadsTokens.amber
            : (dark ? const Color(0xFF78350F) : LeadsTokens.amberBorder);
        badgeBg = LeadsTokens.amber;
        break;
      case LeadsQuickTone.blue:
        bg = dark ? const Color(0xFF162745) : LeadsTokens.blueBg;
        border = widget.selected
            ? LeadsTokens.blueDark
            : (dark ? const Color(0xFF284375) : LeadsTokens.blueBorder);
        badgeBg = LeadsTokens.blueDark;
        break;
      case LeadsQuickTone.gray:
        bg = dark ? AppShellTokens.darkSoft : const Color(0xFFF9FAFB);
        border = widget.selected
            ? LeadsTokens.greenBright
            : LeadsTokens.line(context);
        badgeBg = dark ? const Color(0xFF334155) : LeadsTokens.grayInk;
        break;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _hovered && !widget.selected
                  ? badgeBg.withValues(alpha: 0.6)
                  : border,
              width: widget.selected ? 1.5 : 1,
            ),
            boxShadow: widget.selected
                ? [
                    BoxShadow(
                      color: badgeBg.withValues(alpha: 0.14),
                      spreadRadius: 2,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${widget.count}',
                  style: AppShellTokens.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: LeadsTokens.ink(context),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: LeadsTokens.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              AnimatedSlide(
                duration: const Duration(milliseconds: 140),
                offset: _hovered ? const Offset(0.15, 0) : Offset.zero,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: LeadsTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paginator footer matching `.pk-pg` in `leads.html` / `pager.js`.
class LeadsPagerBar extends StatelessWidget {
  final int totalItems;
  final int totalPages;
  final int currentPage;
  final int rowsPerPage;
  final String itemNoun;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onRowsPerPageChanged;

  const LeadsPagerBar({
    super.key,
    required this.totalItems,
    required this.totalPages,
    required this.currentPage,
    required this.rowsPerPage,
    this.itemNoun = 'leads',
    required this.onPageChanged,
    required this.onRowsPerPageChanged,
  });

  List<int> _visiblePages(int safeTotal, int safeCurrent) {
    if (safeTotal <= 6) {
      return List.generate(safeTotal, (i) => i + 1);
    }
    final pages = <int>{1, safeTotal, safeCurrent};
    if (safeCurrent > 1) pages.add(safeCurrent - 1);
    if (safeCurrent < safeTotal) pages.add(safeCurrent + 1);
    final sorted = pages.toList()..sort();
    final result = <int>[];
    for (var i = 0; i < sorted.length; i++) {
      if (i > 0 && sorted[i] - sorted[i - 1] > 1) {
        result.add(-1); // ellipsis
      }
      result.add(sorted[i]);
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final safeTotalPages = totalPages < 1 ? 1 : totalPages;
    final safePage = currentPage.clamp(1, safeTotalPages);
    final from = totalItems == 0 ? 0 : (safePage - 1) * rowsPerPage + 1;
    final to = totalItems == 0 ? 0 : math.min(safePage * rowsPerPage, totalItems);
    final dark = LeadsTokens.isDark(context);
    final isCompact = MediaQuery.sizeOf(context).width < 680;

    final infoWidget = Text(
      'Showing $from–$to of $totalItems $itemNoun',
      style: AppShellTokens.inter(
        fontSize: 12.5,
        color: LeadsTokens.muted(context),
      ),
    );

    final rowsWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Rows per page',
          style: AppShellTokens.inter(
            fontSize: 12.5,
            color: LeadsTokens.muted(context),
          ),
        ),
        const SizedBox(width: 8),
        LeadsFilterSelect<int>(
          value: rowsPerPage,
          width: 72,
          height: 32,
          minMenuWidth: 92,
          options: const [
            LeadsSelectOption(value: 10, label: '10'),
            LeadsSelectOption(value: 25, label: '25'),
            LeadsSelectOption(value: 50, label: '50'),
          ],
          onChanged: (val) {
            if (val != null) onRowsPerPageChanged(val);
          },
        ),
      ],
    );

    final pageTokens = _visiblePages(safeTotalPages, safePage);
    final pageControls = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _PagerPill(
          label: '‹ Prev',
          enabled: safePage > 1,
          onTap: () => onPageChanged(safePage - 1),
        ),
        for (final p in pageTokens)
          if (p == -1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '…',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  color: LeadsTokens.muted(context),
                ),
              ),
            )
          else
            _PagerPill(
              label: '$p',
              active: p == safePage,
              enabled: true,
              onTap: () => onPageChanged(p),
            ),
        _PagerPill(
          label: 'Next ›',
          enabled: safePage < safeTotalPages,
          onTap: () => onPageChanged(safePage + 1),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: LeadsTokens.panelBg(context),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: dark
              ? AppShellTokens.darkPopoverBorder
              : LeadsTokens.line(context),
        ),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [infoWidget, rowsWidget],
                ),
                const SizedBox(height: 8),
                pageControls,
              ],
            )
          : Row(
              children: [
                infoWidget,
                const Spacer(),
                rowsWidget,
                const SizedBox(width: 14),
                pageControls,
              ],
            ),
    );
  }
}

class _PagerPill extends StatefulWidget {
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  const _PagerPill({
    required this.label,
    this.active = false,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_PagerPill> createState() => _PagerPillState();
}

class _PagerPillState extends State<_PagerPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final activeBg = dark ? AppShellTokens.emerald : const Color(0xFF111827);
    final bg = widget.active
        ? activeBg
        : _hovered && widget.enabled
            ? (dark ? AppShellTokens.darkSoft : const Color(0xFFF3F4F6))
            : LeadsTokens.panelBg(context);
    final fg = widget.active
        ? Colors.white
        : widget.enabled
            ? LeadsTokens.ink(context)
            : LeadsTokens.muted(context).withValues(alpha: 0.45);

    return MouseRegion(
      cursor:
          widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 30,
          constraints: const BoxConstraints(minWidth: 30),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.active ? activeBg : LeadsTokens.line(context),
            ),
          ),
          child: Text(
            widget.label,
            style: AppShellTokens.inter(
              fontSize: 12,
              fontWeight: widget.active ? FontWeight.w700 : FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact pill badge matching `.bdg` in `leads.html`.
class LeadsBadge extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;
  final Color? border;
  final IconData? icon;
  final VoidCallback? onTap;

  const LeadsBadge({
    super.key,
    required this.label,
    required this.bg,
    required this.fg,
    this.border,
    this.icon,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: border != null ? Border.all(color: border!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(onTap: onTap, child: child),
    );
  }
}

/// Timeline entry for [LeadsDetailInspector].
class LeadsTimelineEntry {
  final Color dotColor;
  final String meta;
  final String text;

  const LeadsTimelineEntry({
    required this.dotColor,
    required this.meta,
    required this.text,
  });
}

/// Requirement line on a lead card.
/// One or two details stay fully visible. More than two shows the first two
/// and "..."; hovering that line opens a black tooltip with the rest.
class _RequirementDetailsLine extends StatelessWidget {
  const _RequirementDetailsLine({required this.specsLine});

  final String specsLine;

  static bool _isPlaceholder(String value) {
    final lower = value.trim().toLowerCase();
    return lower.isEmpty || lower == 'any config' || lower == 'any' || lower == '-' || lower == 'n/a';
  }

  @override
  Widget build(BuildContext context) {
    final style = AppShellTokens.inter(
      fontSize: 13,
      fontWeight: FontWeight.w500,
      color: LeadsTokens.ink2(context),
    );

    final segments = specsLine.split(' · ').map((part) => part.trim()).where((part) => part.isNotEmpty).toList();
    String? listing;
    final details = <String>[];
    for (final segment in segments) {
      if (segment.toLowerCase().startsWith('for ')) {
        listing = segment;
        continue;
      }
      for (final piece in segment.split(',')) {
        final name = piece.trim();
        if (!_isPlaceholder(name)) details.add(name);
      }
    }

    if (details.length <= 2) {
      return Text(
        specsLine,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }

    final visible = '${details[0]}, ${details[1]} ...';
    final shown = listing == null ? visible : '$visible · $listing';
    final remaining = details.skip(2).join(', ');

    return Tooltip(
      richMessage: WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            remaining,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      preferBelow: true,
      verticalOffset: 8,
      waitDuration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        shown,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// Area chip on a lead card. One or two localities stay visible.
/// More than two shows the first two and "...", with the rest in a black tooltip.
class _AreaDetailsBadge extends StatelessWidget {
  const _AreaDetailsBadge({
    required this.areasText,
    required this.fg,
    required this.border,
    this.onTap,
  });

  final String areasText;
  final Color fg;
  final Color border;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final areas = areasText
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    final shown = areas.length <= 2 ? areasText : '${areas[0]}, ${areas[1]} ...';
    final badge = LeadsBadge(
      label: shown,
      icon: Icons.location_on_outlined,
      bg: LeadsTokens.panelBg(context),
      fg: fg,
      border: border,
      onTap: onTap,
    );
    if (areas.length <= 2) return badge;

    return Tooltip(
      richMessage: WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Text(
            areas.skip(2).join(', '),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
      preferBelow: true,
      verticalOffset: 8,
      waitDuration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(8),
      ),
      child: badge,
    );
  }
}

/// Desktop List Card matching `.ld-card` in `leads.html`.
class LeadsDesktopListCard extends StatefulWidget {
  final String clientName;
  final String code;
  final String specsLine;
  final String budgetText;
  final String areasText;
  final bool hasUnmappedArea;
  final VoidCallback? onFixUnmappedArea;
  final String? sourceLabel;
  final bool needsMoreDetails;
  final bool selectedForView;
  final bool checkedForBulk;
  final bool isClosed;
  final bool isWon;
  final String? closedReasonText;
  final String? closedMetaText;
  final String dateText;
  final int notesCount;
  final Widget statusControl;
  final Widget assignControl;
  final Widget? matchesPill;
  final VoidCallback onSelectCard;
  final ValueChanged<bool?>? onBulkCheckChanged;
  final VoidCallback onCall;
  final VoidCallback onWhatsApp;
  final VoidCallback? onShare;
  final VoidCallback onViewLead;
  final VoidCallback? onEditLead;
  final VoidCallback onOpenNotes;
  final VoidCallback? onDeleteLead;

  const LeadsDesktopListCard({
    super.key,
    required this.clientName,
    required this.code,
    required this.specsLine,
    required this.budgetText,
    required this.areasText,
    required this.hasUnmappedArea,
    this.onFixUnmappedArea,
    required this.sourceLabel,
    required this.needsMoreDetails,
    required this.selectedForView,
    required this.checkedForBulk,
    required this.isClosed,
    required this.isWon,
    this.closedReasonText,
    this.closedMetaText,
    required this.dateText,
    required this.notesCount,
    required this.statusControl,
    required this.assignControl,
    this.matchesPill,
    required this.onSelectCard,
    this.onBulkCheckChanged,
    required this.onCall,
    required this.onWhatsApp,
    this.onShare,
    required this.onViewLead,
    this.onEditLead,
    required this.onOpenNotes,
    this.onDeleteLead,
  });

  @override
  State<LeadsDesktopListCard> createState() => _LeadsDesktopListCardState();
}

class _LeadsDesktopListCardState extends State<LeadsDesktopListCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final initial = widget.clientName.trim().isNotEmpty
        ? widget.clientName.trim()[0].toUpperCase()
        : 'L';
    final srcStyle = widget.sourceLabel != null && widget.sourceLabel!.isNotEmpty
        ? LeadsTokens.sourceColors(widget.sourceLabel!, dark: dark)
        : null;

    final bg = widget.selectedForView
        ? LeadsTokens.selectedCardBg(context)
        : widget.isClosed
            ? LeadsTokens.subCardBg(context)
            : LeadsTokens.panelBg(context);

    final borderColor = widget.selectedForView
        ? LeadsTokens.greenBorder
        : _hovered
            ? (dark ? const Color(0x5534D399) : LeadsTokens.greenTintBorder)
            : LeadsTokens.line(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onSelectCard,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: borderColor,
              width: widget.selectedForView ? 1.4 : 1,
            ),
            boxShadow: widget.selectedForView
                ? [
                    BoxShadow(
                      color: LeadsTokens.greenBright.withValues(alpha: 0.12),
                      spreadRadius: 2.5,
                    ),
                  ]
                : null,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: widget.checkedForBulk,
                    activeColor: LeadsTokens.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                    onChanged: widget.onBulkCheckChanged,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: LeadsTokens.avatarBg(widget.clientName, dark: dark),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  initial,
                  style: AppShellTokens.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: LeadsTokens.avatarFg(widget.clientName, dark: dark),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 7,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          widget.clientName,
                          style: AppShellTokens.inter(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: LeadsTokens.ink(context),
                          ),
                        ),
                        LeadsBadge(
                          label: widget.code,
                          bg: LeadsTokens.softBg(context),
                          fg: LeadsTokens.muted(context),
                          border: LeadsTokens.line(context),
                        ),
                        if (widget.needsMoreDetails)
                          LeadsBadge(
                            label: 'Needs more details',
                            bg: dark
                                ? LeadsTokens.amberBgDark
                                : LeadsTokens.amberBg,
                            fg: dark
                                ? const Color(0xFFFCD34D)
                                : LeadsTokens.amberInk,
                            border: dark
                                ? const Color(0xFF78350F)
                                : LeadsTokens.amberBorder,
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    _RequirementDetailsLine(specsLine: widget.specsLine),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        LeadsBadge(
                          label: widget.budgetText,
                          bg: LeadsTokens.emeraldPillBg(context),
                          fg: LeadsTokens.emeraldPillText(context),
                        ),
                        _AreaDetailsBadge(
                          areasText: widget.areasText,
                          fg: widget.hasUnmappedArea
                              ? LeadsTokens.amber
                              : LeadsTokens.ink2(context),
                          border: widget.hasUnmappedArea
                              ? LeadsTokens.amber
                              : LeadsTokens.line(context),
                          onTap: widget.hasUnmappedArea
                              ? widget.onFixUnmappedArea
                              : null,
                        ),
                        if (srcStyle != null)
                          LeadsBadge(
                            label: widget.sourceLabel!,
                            bg: srcStyle.bg,
                            fg: srcStyle.fg,
                            border: srcStyle.border,
                          ),
                        if (widget.matchesPill != null) widget.matchesPill!,
                      ],
                    ),
                    if (widget.closedReasonText != null &&
                        widget.closedReasonText!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: widget.isWon
                              ? LeadsTokens.emeraldPillBg(context)
                              : (dark
                                  ? LeadsTokens.redBgDark
                                  : LeadsTokens.redBg),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: widget.isWon
                                ? LeadsTokens.emeraldPillBorder(context)
                                : (dark
                                    ? const Color(0xFF7F1D1D)
                                    : LeadsTokens.redBorder),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: (widget.closedMetaText != null &&
                                  widget.closedMetaText!.isNotEmpty)
                              ? MainAxisSize.max
                              : MainAxisSize.min,
                          children: [
                            Icon(
                              widget.isWon
                                  ? Icons.emoji_events_rounded
                                  : Icons.lock_outline_rounded,
                              size: 13,
                              color: widget.isWon
                                  ? LeadsTokens.emeraldPillText(context)
                                  : LeadsTokens.red,
                            ),
                            const SizedBox(width: 6),
                            if (widget.closedMetaText != null &&
                                widget.closedMetaText!.isNotEmpty)
                              Expanded(
                                child: Text(
                                  widget.closedReasonText!,
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: widget.isWon
                                        ? LeadsTokens.emeraldPillText(context)
                                        : LeadsTokens.red,
                                  ),
                                ),
                              )
                            else
                              Flexible(
                                child: Text(
                                  widget.closedReasonText!,
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: widget.isWon
                                        ? LeadsTokens.emeraldPillText(context)
                                        : LeadsTokens.red,
                                  ),
                                ),
                              ),
                            if (widget.closedMetaText != null &&
                                widget.closedMetaText!.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  widget.closedMetaText!,
                                  textAlign: TextAlign.right,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: widget.isWon
                                        ? LeadsTokens.emeraldPillText(context)
                                        : LeadsTokens.red,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  widget.statusControl,
                  const SizedBox(height: 6),
                  widget.assignControl,
                  const SizedBox(height: 5),
                  Text(
                    widget.dateText,
                    style: AppShellTokens.inter(
                      fontSize: 11.5,
                      color: LeadsTokens.muted(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _CardIconBtn(
                        tooltip: 'Call ${widget.clientName}',
                        icon: Icons.phone_outlined,
                        onTap: widget.onCall,
                      ),
                      const SizedBox(width: 6),
                      _CardIconBtn(
                        tooltip: 'Share matching properties',
                        icon: Icons.share_outlined,
                        enabled: true,
                        onTap: widget.onShare ?? widget.onWhatsApp,
                      ),
                      const SizedBox(width: 6),
                      _CardIconBtn(
                        tooltip: 'View full lead',
                        icon: Icons.visibility_outlined,
                        onTap: widget.onViewLead,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.onEditLead != null && !widget.isClosed) ...[
                        _CardIconBtn(
                          tooltip: 'Update lead',
                          icon: Icons.edit_outlined,
                          onTap: widget.onEditLead!,
                        ),
                        const SizedBox(width: 6),
                      ],
                      _CardIconBtn(
                        tooltip: 'Notes (${widget.notesCount})',
                        icon: Icons.note_add_outlined,
                        badgeCount: widget.notesCount,
                        onTap: widget.onOpenNotes,
                      ),
                      if (widget.onDeleteLead != null) ...[
                        const SizedBox(width: 6),
                        _CardIconBtn(
                          tooltip: 'Delete (move to bin)',
                          icon: Icons.delete_outline_rounded,
                          dangerHover: true,
                          onTap: widget.onDeleteLead!,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardIconBtn extends StatefulWidget {
  final String tooltip;
  final IconData icon;
  final Color? color;
  final bool enabled;
  final bool dangerHover;
  final int badgeCount;
  final VoidCallback onTap;

  const _CardIconBtn({
    required this.tooltip,
    required this.icon,
    this.color,
    this.enabled = true,
    this.dangerHover = false,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  State<_CardIconBtn> createState() => _CardIconBtnState();
}

class _CardIconBtnState extends State<_CardIconBtn> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final bg = _hovered && widget.enabled
        ? (widget.dangerHover
            ? (dark ? LeadsTokens.redBgDark : LeadsTokens.redBg)
            : LeadsTokens.softBg(context))
        : LeadsTokens.panelBg(context);
    final border = _hovered && widget.enabled
        ? (widget.dangerHover ? LeadsTokens.redBorder : LeadsTokens.greenBorder)
        : LeadsTokens.line(context);
    final iconColor = widget.color ??
        (dark ? const Color(0xFFCBD5E1) : const Color(0xFF334155));

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.enabled ? widget.onTap : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: border),
            ),
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Icon(
                  widget.icon,
                  size: 15,
                  color: widget.enabled
                      ? iconColor
                      : iconColor.withValues(alpha: 0.45),
                ),
                if (widget.badgeCount > 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: LeadsTokens.green,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${widget.badgeCount}',
                        style: AppShellTokens.inter(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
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

/// Conversion steps from `lead-view.html` (`.lv-steps`).
class _LeadConversionBar extends StatelessWidget {
  const _LeadConversionBar({required this.status});

  final String status;

  static const _steps = [
    'Not started',
    'Assigned to sales',
    'Follow-up',
    'Interested',
    'Site visit',
    'Negotiation',
    'Won',
  ];

  int get _index {
    final s = status.toLowerCase();
    if (s.contains('reject') || s.contains('not interested') || s == 'dead' || s == 'bin') return -1;
    if (s.contains('won') || s.contains('closed') || s.contains('deal')) return 6;
    if (s.contains('negotiat')) return 5;
    if (s.contains('site') || s.contains('visit')) return 4;
    if (s.contains('interest') || s == 'live' || s == 'active') return 3;
    if (s.contains('follow')) return 2;
    if (s.contains('assign') || s.contains('allocat')) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final index = _index;
    if (index < 0) {
      final dark = LeadsTokens.isDark(context);
      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: dark ? LeadsTokens.redBgDark : LeadsTokens.redBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: dark ? const Color(0xFF7F1D1D) : LeadsTokens.redBorder),
        ),
        child: Text(
          status,
          style: AppShellTokens.inter(fontSize: 13, fontWeight: FontWeight.w700, color: LeadsTokens.red),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CONVERSION',
            style: AppShellTokens.inter(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: LeadsTokens.muted(context),
            ),
          ),
          const SizedBox(height: 8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: LeadsTokens.panelBg(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: LeadsTokens.line(context)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < _steps.length; i++)
                      _ConversionStep(
                        label: _steps[i],
                        done: i < index,
                        current: i == index,
                        last: i == _steps.length - 1,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ConversionStep extends StatelessWidget {
  const _ConversionStep({
    required this.label,
    required this.done,
    required this.current,
    required this.last,
  });

  final String label;
  final bool done;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final Color bg;
    final Color fg;
    if (current) {
      bg = LeadsTokens.green;
      fg = Colors.white;
    } else if (done) {
      bg = dark ? const Color(0x2410B981) : LeadsTokens.greenBadgeBg;
      fg = dark ? AppShellTokens.emeraldLightText : LeadsTokens.green;
    } else {
      bg = Colors.transparent;
      fg = LeadsTokens.muted(context);
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: 118,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          right: last ? BorderSide.none : BorderSide(color: LeadsTokens.line(context)),
        ),
      ),
      child: Column(
        children: [
          Text(
            done ? '✓ $label' : label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: AppShellTokens.inter(fontSize: 12, fontWeight: FontWeight.w600, height: 1.2, color: fg),
          ),
          if (current) ...[
            const SizedBox(height: 2),
            Text(
              'current',
              style: AppShellTokens.inter(fontSize: 10.5, fontWeight: FontWeight.w500, color: Colors.white.withValues(alpha: 0.8)),
            ),
          ],
        ],
      ),
    );
  }
}

/// Sticky right Client Detail Inspector matching `.ld-det` in `leads.html`.
class LeadsDetailInspector extends StatefulWidget {
  final String clientName;
  final String subtitle;
  final String lookingForText;
  final String budgetText;
  final String propertyTypeText;
  final bool propertyTypeMissing;
  final String areasText;
  final String? sourceLabel;
  final String addedByText;
  final String conversionStatus;
  final String? remarksText;
  final bool isClosed;
  final bool isWon;
  final bool isExternalDeal;
  final Widget statusControl;
  final Widget assignControl;
  final Widget matchButton;
  final int matchCountHint;
  final List<LeadsTimelineEntry> timeline;
  final VoidCallback onViewFullLead;
  final VoidCallback onCallClient;
  final VoidCallback onWhatsAppClient;
  final VoidCallback? onUpdateLead;
  final VoidCallback? onFollowupLead;
  final String followupLabel;
  final IconData followupIcon;
  final VoidCallback? onDeleteLead;
  final Future<void> Function(String note) onSaveQuickNote;
  final VoidCallback onSeeAllNotes;

  const LeadsDetailInspector({
    super.key,
    required this.clientName,
    required this.subtitle,
    required this.lookingForText,
    required this.budgetText,
    required this.propertyTypeText,
    required this.propertyTypeMissing,
    required this.areasText,
    required this.sourceLabel,
    required this.addedByText,
    required this.conversionStatus,
    this.remarksText,
    required this.isClosed,
    this.isWon = false,
    this.isExternalDeal = false,
    required this.statusControl,
    required this.assignControl,
    required this.matchButton,
    required this.matchCountHint,
    required this.timeline,
    required this.onViewFullLead,
    required this.onCallClient,
    required this.onWhatsAppClient,
    this.onUpdateLead,
    this.onFollowupLead,
    this.followupLabel = 'Follow-up',
    this.followupIcon = Icons.schedule_rounded,
    this.onDeleteLead,
    required this.onSaveQuickNote,
    required this.onSeeAllNotes,
  });

  @override
  State<LeadsDetailInspector> createState() => _LeadsDetailInspectorState();
}

class _LeadsDetailInspectorState extends State<LeadsDetailInspector> {
  final TextEditingController _noteController = TextEditingController();
  bool _savingNote = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _submitNote() async {
    final text = _noteController.text.trim();
    if (text.isEmpty || _savingNote) return;
    setState(() => _savingNote = true);
    try {
      await widget.onSaveQuickNote(text);
      if (mounted) _noteController.clear();
    } finally {
      if (mounted) setState(() => _savingNote = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    final initial = widget.clientName.trim().isNotEmpty
        ? widget.clientName.trim()[0].toUpperCase()
        : 'L';
    final visibleTimeline = widget.timeline.take(4).toList();

    return Container(
      decoration: BoxDecoration(
        color: LeadsTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: LeadsTokens.line(context)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: LeadsTokens.avatarBg(
                          widget.clientName,
                          dark: dark,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        initial,
                        style: AppShellTokens.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: LeadsTokens.avatarFg(
                            widget.clientName,
                            dark: dark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.clientName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: LeadsTokens.ink(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.subtitle,
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              color: LeadsTokens.muted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        LeadsHeaderButton(
                          label: 'View lead',
                          icon: Icons.visibility_outlined,
                          small: true,
                          onPressed: widget.onViewFullLead,
                        ),
                        const SizedBox(height: 6),
                        widget.statusControl,
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: LeadsHeaderButton(
                        label: 'Call client',
                        icon: Icons.phone_outlined,
                        primary: true,
                        onPressed: widget.onCallClient,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LeadsHeaderButton(
                        label: 'WhatsApp',
                        icon: Icons.chat_bubble_outline_rounded,
                        onPressed: widget.onWhatsAppClient,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (widget.onUpdateLead != null && !widget.isClosed)
                      LeadsHeaderButton(
                        label: 'Update',
                        icon: Icons.edit_outlined,
                        small: true,
                        onPressed: widget.onUpdateLead!,
                      ),
                    if (widget.onFollowupLead != null && !widget.isClosed)
                      LeadsHeaderButton(
                        label: widget.followupLabel,
                        icon: widget.followupIcon,
                        small: true,
                        onPressed: widget.onFollowupLead!,
                      ),
                    if (widget.onDeleteLead != null)
                      _DangerSmallButton(
                        label: 'Delete',
                        onPressed: widget.onDeleteLead!,
                      ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: LeadsTokens.softBg(context),
              border: Border(
                bottom: BorderSide(color: LeadsTokens.line(context)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'REMARKS',
                  style: AppShellTokens.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: LeadsTokens.muted(context),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: LeadsTokens.panelBg(context),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: LeadsTokens.line(context)),
                  ),
                  child: Text(
                    (widget.remarksText != null &&
                            widget.remarksText!.trim().isNotEmpty)
                        ? widget.remarksText!.trim()
                        : 'No remarks yet',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: (widget.remarksText != null &&
                              widget.remarksText!.trim().isNotEmpty)
                          ? FontWeight.w500
                          : FontWeight.w400,
                      color: (widget.remarksText != null &&
                              widget.remarksText!.trim().isNotEmpty)
                          ? LeadsTokens.ink(context)
                          : LeadsTokens.muted(context),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Body specs & actions
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'REQUIREMENT',
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: LeadsTokens.muted(context),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _KvBox(
                        label: 'Looking for',
                        value: widget.lookingForText,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _KvBox(
                        label: 'Budget / month',
                        value: widget.budgetText,
                        okTone: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _KvBox(
                  label: 'Property type',
                  value: widget.propertyTypeText,
                  warnTone: widget.propertyTypeMissing,
                ),
                const SizedBox(height: 8),
                _KvBox(
                  label: 'Localities',
                  value: widget.areasText,
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: LeadsTokens.subCardBg(context),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: LeadsTokens.line(context)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Assigned to',
                        style: AppShellTokens.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: LeadsTokens.muted(context),
                        ),
                      ),
                      const SizedBox(height: 4),
                      widget.assignControl,
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0xFF162745) : LeadsTokens.blueBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: dark
                          ? const Color(0xFF284375)
                          : LeadsTokens.blueBorder,
                    ),
                  ),
                  child: (widget.isWon && widget.isExternalDeal)
                      ? Row(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: LeadsTokens.green,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Icon(
                                Icons.handshake_outlined,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Another side property deal final',
                                    style: AppShellTokens.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: dark
                                          ? const Color(0xFFBFDBFE)
                                          : LeadsTokens.blueTextDark,
                                    ),
                                  ),
                                  Text(
                                    'Deal finalized outside PropKart inventory',
                                    style: AppShellTokens.inter(
                                      fontSize: 11,
                                      color: dark
                                          ? const Color(0xFF93C5FD)
                                          : const Color(0xFF3B82F6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: LeadsTokens.blueDark,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                '${widget.matchCountHint}',
                                style: AppShellTokens.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.isWon
                                        ? (widget.matchCountHint > 1
                                            ? '${widget.matchCountHint} won properties'
                                            : 'Won property')
                                        : (widget.matchCountHint > 0
                                            ? '${widget.matchCountHint} properties match'
                                            : 'Check inventory matches'),
                                    style: AppShellTokens.inter(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: dark
                                          ? const Color(0xFFBFDBFE)
                                          : LeadsTokens.blueTextDark,
                                    ),
                                  ),
                                  Text(
                                    widget.isWon
                                        ? 'Finalized property for this client'
                                        : 'Specs, budget & area checked',
                                    style: AppShellTokens.inter(
                                      fontSize: 11,
                                      color: dark
                                          ? const Color(0xFF93C5FD)
                                          : const Color(0xFF3B82F6),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            widget.matchButton,
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'ACTIVITY & NOTES',
                      style: AppShellTokens.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: LeadsTokens.muted(context),
                      ),
                    ),
                    Text(
                      '${widget.timeline.length} entries',
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: LeadsTokens.muted(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
                  decoration: BoxDecoration(
                    color: LeadsTokens.panelBg(context),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: LeadsTokens.line(context)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _noteController,
                          style: AppShellTokens.inter(
                            fontSize: 12.5,
                            color: LeadsTokens.ink(context),
                          ),
                          decoration: InputDecoration(
                            hintText: 'Add a note after the call…',
                            hintStyle: AppShellTokens.inter(
                              fontSize: 12.5,
                              color: LeadsTokens.muted(context),
                            ),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                          onSubmitted: (_) => _submitNote(),
                        ),
                      ),
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _savingNote ? null : _submitNote,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: LeadsTokens.emeraldPillBg(context),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: LeadsTokens.emeraldPillBorder(context),
                              ),
                            ),
                            child: Text(
                              _savingNote ? 'Saving…' : 'Save',
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: LeadsTokens.emeraldPillText(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (var i = 0; i < visibleTimeline.length; i++)
                  _TimelineRow(
                    entry: visibleTimeline[i],
                    isLast: i == visibleTimeline.length - 1,
                  ),
                if (widget.timeline.length > 4)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: widget.onSeeAllNotes,
                        child: Text(
                          'See all ${widget.timeline.length} entries →',
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: LeadsTokens.emeraldPillText(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.only(top: 10),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: LeadsTokens.line(context)),
                    ),
                  ),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (widget.sourceLabel != null &&
                          widget.sourceLabel!.isNotEmpty)
                        LeadsBadge(
                          label: 'Source: ${widget.sourceLabel}',
                          bg: dark ? const Color(0xFF162745) : LeadsTokens.blueBg,
                          fg: dark ? const Color(0xFF93C5FD) : LeadsTokens.blue,
                          border: dark
                              ? const Color(0xFF284375)
                              : LeadsTokens.blueBorder,
                        ),
                      LeadsBadge(
                        label: widget.addedByText,
                        bg: LeadsTokens.panelBg(context),
                        fg: LeadsTokens.muted(context),
                        border: LeadsTokens.line(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KvBox extends StatelessWidget {
  final String label;
  final String value;
  final bool warnTone;
  final bool okTone;

  const _KvBox({
    required this.label,
    required this.value,
    this.warnTone = false,
    this.okTone = false,
  });

  @override
  Widget build(BuildContext context) {
    final valueColor = warnTone
        ? LeadsTokens.red
        : okTone
            ? LeadsTokens.emeraldPillText(context)
            : LeadsTokens.ink(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: LeadsTokens.subCardBg(context),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 11,
              color: LeadsTokens.muted(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final LeadsTimelineEntry entry;
  final bool isLast;

  const _TimelineRow({required this.entry, required this.isLast});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 2 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              const SizedBox(height: 4),
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: entry.dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              if (!isLast)
                Container(
                  width: 2,
                  height: 24,
                  margin: const EdgeInsets.only(top: 3),
                  color: LeadsTokens.softBg(context),
                ),
            ],
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.meta,
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: LeadsTokens.muted(context),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  entry.text,
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    color: LeadsTokens.ink(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DangerSmallButton extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;

  const _DangerSmallButton({required this.label, required this.onPressed});

  @override
  State<_DangerSmallButton> createState() => _DangerSmallButtonState();
}

class _DangerSmallButtonState extends State<_DangerSmallButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = LeadsTokens.isDark(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: _hovered
                ? (dark ? LeadsTokens.redBgDark : LeadsTokens.redBg)
                : LeadsTokens.panelBg(context),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: dark ? const Color(0xFF7F1D1D) : LeadsTokens.redBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.delete_outline_rounded,
                size: 14,
                color: LeadsTokens.red,
              ),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: AppShellTokens.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: LeadsTokens.red,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating dark pill bulk selection bar matching `.pkf-bulk` in `leads.html`.
class LeadsFloatingBulkBar extends StatelessWidget {
  final int selectedCount;
  final VoidCallback onMarkInterested;
  final VoidCallback onMarkRejected;
  final VoidCallback? onTransfer;
  final VoidCallback? onMoveToBin;
  final VoidCallback? onChangeStatus;
  final VoidCallback? onExport;
  final VoidCallback? onExportPdf;
  final VoidCallback? onExportExcel;
  final VoidCallback? onExportCsv;
  final VoidCallback onClear;
  final bool showTransfer;
  final bool showMoveToBin;
  final bool showMore;

  const LeadsFloatingBulkBar({
    super.key,
    required this.selectedCount,
    required this.onMarkInterested,
    required this.onMarkRejected,
    this.onTransfer,
    this.onMoveToBin,
    this.onChangeStatus,
    this.onExport,
    this.onExportPdf,
    this.onExportExcel,
    this.onExportCsv,
    required this.onClear,
    this.showTransfer = true,
    this.showMoveToBin = true,
    this.showMore = true,
  });

  @override
  Widget build(BuildContext context) {
    final noun = selectedCount == 1 ? 'lead selected' : 'leads selected';
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 860;

    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(maxWidth: width - 24),
        padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.55),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$selectedCount',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                noun,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
              Container(
                width: 1,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: const Color(0xFF374151),
              ),
              _LeadsBulkBarButton(
                icon: Icons.check_rounded,
                label: compact ? 'Interested' : 'Mark interested',
                onTap: onMarkInterested,
              ),
              _LeadsBulkBarButton(
                icon: Icons.block_rounded,
                label: compact ? 'Reject' : 'Mark rejected',
                onTap: onMarkRejected,
              ),
              if (showTransfer && onTransfer != null)
                _LeadsBulkBarButton(
                  icon: Icons.person_outline_rounded,
                  label: 'Transfer',
                  onTap: onTransfer!,
                ),
              if (showMoveToBin && onMoveToBin != null)
                _LeadsBulkBarButton(
                  icon: Icons.delete_outline_rounded,
                  label: compact ? 'Bin' : 'Move to bin',
                  danger: true,
                  onTap: onMoveToBin!,
                ),
              if (showMore)
                _LeadsBulkMoreMenuButton(
                  onChangeStatus: onChangeStatus,
                  onExportPdf: onExportPdf ?? onExport,
                  onExportExcel: onExportExcel ?? onExport,
                  onExportCsv: onExportCsv ?? onExport,
                ),
              _LeadsBulkBarButton(
                icon: Icons.close_rounded,
                label: 'Clear',
                muted: true,
                onTap: onClear,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating dark pill bulk selection bar for Follow-ups tabs.
class _LeadsBulkMoreMenuButton extends StatefulWidget {
  final VoidCallback? onChangeStatus;
  final VoidCallback? onExportPdf;
  final VoidCallback? onExportExcel;
  final VoidCallback? onExportCsv;

  const _LeadsBulkMoreMenuButton({
    this.onChangeStatus,
    this.onExportPdf,
    this.onExportExcel,
    this.onExportCsv,
  });

  @override
  State<_LeadsBulkMoreMenuButton> createState() =>
      _LeadsBulkMoreMenuButtonState();
}

class _LeadsBulkMoreMenuButtonState extends State<_LeadsBulkMoreMenuButton> {
  final LayerLink _layerLink = LayerLink();
  OverlayEntry? _overlayEntry;
  bool _exportHovered = false;

  @override
  void dispose() {
    _removeOverlay();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _exportHovered = false;
  }

  void _toggleMenu() {
    if (_overlayEntry != null) {
      setState(() => _removeOverlay());
      return;
    }
    final overlay = Overlay.of(context, rootOverlay: true);
    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final hasExport = widget.onExportPdf != null ||
            widget.onExportExcel != null ||
            widget.onExportCsv != null;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => setState(() => _removeOverlay()),
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topRight,
              followerAnchor: Alignment.bottomRight,
              offset: const Offset(0, -10),
              child: StatefulBuilder(
                builder: (menuCtx, setMenuState) {
                  Widget menuRow({
                    required IconData icon,
                    required String label,
                    required VoidCallback onTap,
                    IconData? leadingChevron,
                  }) {
                    return InkWell(
                      onTap: onTap,
                      borderRadius: BorderRadius.circular(8),
                      hoverColor: Colors.white.withValues(alpha: 0.08),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (leadingChevron != null) ...[
                              Icon(leadingChevron,
                                  size: 15, color: const Color(0xFF9CA3AF)),
                              const SizedBox(width: 4),
                            ],
                            Icon(icon, size: 15, color: Colors.white),
                            const SizedBox(width: 8),
                            Text(
                              label,
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return Material(
                    color: Colors.transparent,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (hasExport)
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 160),
                            transitionBuilder: (child, anim) => SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0.18, 0),
                                end: Offset.zero,
                              ).animate(CurvedAnimation(
                                parent: anim,
                                curve: Curves.easeOutCubic,
                              )),
                              child: FadeTransition(opacity: anim, child: child),
                            ),
                            child: _exportHovered
                                ? MouseRegion(
                                    key: const ValueKey('leads-export-submenu'),
                                    onEnter: (_) => setMenuState(
                                        () => _exportHovered = true),
                                    onExit: (_) => setMenuState(
                                        () => _exportHovered = false),
                                    child: Container(
                                      margin: const EdgeInsets.only(right: 6),
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1F2937),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.1),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.45),
                                            blurRadius: 18,
                                            offset: const Offset(0, 8),
                                          ),
                                        ],
                                      ),
                                      child: IntrinsicWidth(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            if (widget.onExportPdf != null)
                                              menuRow(
                                                icon: Icons
                                                    .picture_as_pdf_outlined,
                                                label: 'PDF',
                                                onTap: () {
                                                  setState(
                                                      () => _removeOverlay());
                                                  widget.onExportPdf!();
                                                },
                                              ),
                                            if (widget.onExportExcel != null)
                                              menuRow(
                                                icon:
                                                    Icons.table_chart_outlined,
                                                label: 'Excel (.xlsx)',
                                                onTap: () {
                                                  setState(
                                                      () => _removeOverlay());
                                                  widget.onExportExcel!();
                                                },
                                              ),
                                            if (widget.onExportCsv != null)
                                              menuRow(
                                                icon:
                                                    Icons.description_outlined,
                                                label: 'CSV',
                                                onTap: () {
                                                  setState(
                                                      () => _removeOverlay());
                                                  widget.onExportCsv!();
                                                },
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey('leads-export-submenu-empty')),
                          ),
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F2937),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.1),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.45),
                                blurRadius: 18,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: IntrinsicWidth(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (widget.onChangeStatus != null)
                                  MouseRegion(
                                    onEnter: (_) => setMenuState(
                                        () => _exportHovered = false),
                                    child: menuRow(
                                      icon: Icons.label_outline_rounded,
                                      label: 'Change status',
                                      onTap: () {
                                        setState(() => _removeOverlay());
                                        widget.onChangeStatus!();
                                      },
                                    ),
                                  ),
                                if (hasExport)
                                  MouseRegion(
                                    onEnter: (_) => setMenuState(
                                        () => _exportHovered = true),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: _exportHovered
                                            ? Colors.white
                                                .withValues(alpha: 0.08)
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: menuRow(
                                        leadingChevron:
                                            Icons.chevron_left_rounded,
                                        icon: Icons.download_rounded,
                                        label: 'Export',
                                        onTap: () => setMenuState(() =>
                                            _exportHovered = !_exportHovered),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
    overlay.insert(_overlayEntry!);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: _toggleMenu,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'More',
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFE5E7EB),
                  ),
                ),
                const SizedBox(width: 2),
                Icon(
                  _overlayEntry != null
                      ? Icons.arrow_drop_up_rounded
                      : Icons.arrow_drop_down_rounded,
                  size: 16,
                  color: const Color(0xFFE5E7EB),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LeadsFollowupBulkBar extends StatelessWidget {
  final int selectedCount;
  final VoidCallback? onCancelFollowups;
  final VoidCallback? onMarkInterested;
  final VoidCallback? onMarkRejected;
  final VoidCallback? onDelete;
  final VoidCallback onClear;

  const LeadsFollowupBulkBar({
    super.key,
    required this.selectedCount,
    this.onCancelFollowups,
    this.onMarkInterested,
    this.onMarkRejected,
    this.onDelete,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final noun = selectedCount == 1 ? 'follow-up selected' : 'follow-ups selected';
    final width = MediaQuery.sizeOf(context).width;

    return Material(
      color: Colors.transparent,
      child: Container(
        constraints: BoxConstraints(maxWidth: width - 24),
        padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
        decoration: BoxDecoration(
          color: const Color(0xFF111827),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.55),
              blurRadius: 32,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$selectedCount',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                noun,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
              Container(
                width: 1,
                height: 22,
                margin: const EdgeInsets.symmetric(horizontal: 10),
                color: const Color(0xFF374151),
              ),
              if (onCancelFollowups != null)
                _LeadsBulkBarButton(
                  icon: Icons.event_busy_rounded,
                  label: 'Cancel follow-ups',
                  onTap: onCancelFollowups!,
                ),
              if (onMarkInterested != null)
                _LeadsBulkBarButton(
                  icon: Icons.check_rounded,
                  label: 'Interested',
                  onTap: onMarkInterested!,
                ),
              if (onMarkRejected != null)
                _LeadsBulkBarButton(
                  icon: Icons.block_rounded,
                  label: 'Rejected',
                  danger: true,
                  onTap: onMarkRejected!,
                ),
              if (onDelete != null)
                _LeadsBulkBarButton(
                  icon: Icons.delete_outline_rounded,
                  label: 'Delete',
                  danger: true,
                  onTap: onDelete!,
                ),
              _LeadsBulkBarButton(
                icon: Icons.close_rounded,
                label: 'Clear',
                muted: true,
                onTap: onClear,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeadsBulkBarButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final bool muted;
  final VoidCallback onTap;

  const _LeadsBulkBarButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.muted = false,
  });

  @override
  State<_LeadsBulkBarButton> createState() => _LeadsBulkBarButtonState();
}

class _LeadsBulkBarButtonState extends State<_LeadsBulkBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovered
        ? (widget.danger ? const Color(0xFF7F1D1D) : const Color(0xFF1F2937))
        : Colors.transparent;
    final fg = widget.danger
        ? (_hovered ? Colors.white : const Color(0xFFFCA5A5))
        : (widget.muted
            ? (_hovered ? Colors.white : const Color(0xFF9CA3AF))
            : (_hovered ? Colors.white : const Color(0xFFE5E7EB)));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 15, color: fg),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LeadsPageGlanceItem {
  final String label;
  final int count;
  final Color color;

  const LeadsPageGlanceItem({
    required this.label,
    required this.count,
    required this.color,
  });
}

/// "This page at a glance" 3-column breakdown card matching `leads.html`.
class LeadsPageGlanceCard extends StatelessWidget {
  final int totalOnPage;
  final List<LeadsPageGlanceItem> bySource;
  final List<LeadsPageGlanceItem> byBhk;
  final List<LeadsPageGlanceItem> byOwner;

  const LeadsPageGlanceCard({
    super.key,
    required this.totalOnPage,
    required this.bySource,
    required this.byBhk,
    required this.byOwner,
  });

  @override
  Widget build(BuildContext context) {
    if (totalOnPage == 0) return const SizedBox.shrink();
    final dark = LeadsTokens.isDark(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: LeadsTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: LeadsTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'This page at a glance',
            style: AppShellTokens.inter(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: LeadsTokens.ink(context),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'The $totalOnPage lead${totalOnPage == 1 ? '' : 's'} listed above',
            style: AppShellTokens.inter(
              fontSize: 12,
              color: LeadsTokens.muted(context),
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = [
                _GlanceColumn(title: 'BY SOURCE', items: bySource, dark: dark),
                _GlanceColumn(title: 'BY BHK', items: byBhk, dark: dark),
                _GlanceColumn(title: 'BY OWNER', items: byOwner, dark: dark),
              ];
              if (constraints.maxWidth < 720) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    cols[0],
                    const SizedBox(height: 14),
                    cols[1],
                    const SizedBox(height: 14),
                    cols[2],
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cols[0]),
                  const SizedBox(width: 24),
                  Expanded(child: cols[1]),
                  const SizedBox(width: 24),
                  Expanded(child: cols[2]),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GlanceColumn extends StatelessWidget {
  final String title;
  final List<LeadsPageGlanceItem> items;
  final bool dark;

  const _GlanceColumn({
    required this.title,
    required this.items,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) {
    final maxCount = items.fold<int>(
      1,
      (m, e) => e.count > m ? e.count : m,
    );
    final trackColor =
        dark ? const Color(0xFF1F2937) : const Color(0xFFF1F5F9);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: AppShellTokens.inter(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: LeadsTokens.muted(context),
          ),
        ),
        const SizedBox(height: 10),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(
              children: [
                SizedBox(
                  width: 82,
                  child: Text(
                    item.label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      color: LeadsTokens.ink2(context),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      height: 6,
                      color: trackColor,
                      alignment: Alignment.centerLeft,
                      child: FractionallySizedBox(
                        widthFactor: (item.count / maxCount).clamp(0.08, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: item.color,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 24,
                  child: Text(
                    '${item.count}',
                    textAlign: TextAlign.right,
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: LeadsTokens.ink(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
