import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import 'properties_tokens.dart';

/// Floating dark pill snackbar matching `.pkf-toast` in `properties.html`.
void showPvToast(
  BuildContext context,
  String message, {
  bool isError = false,
  bool isWarning = false,
  String? actionLabel,
  VoidCallback? onAction,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  final width = MediaQuery.sizeOf(context).width;
  final accent = isError
      ? const Color(0xFFF87171)
      : (isWarning ? const Color(0xFFFBBF24) : const Color(0xFF34D399));
  final icon = isError
      ? Icons.error_outline_rounded
      : (isWarning
          ? Icons.warning_amber_rounded
          : Icons.check_circle_outline_rounded);

  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF0F172A),
      elevation: 10,
      duration: const Duration(seconds: 4),
      margin: EdgeInsets.only(
        bottom: 22,
        left: width > 560 ? (width - 440) / 2 : 16,
        right: width > 560 ? (width - 440) / 2 : 16,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
      ),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: accent),
          const SizedBox(width: 9),
          Expanded(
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
      action: actionLabel != null && onAction != null
          ? SnackBarAction(
              label: actionLabel,
              textColor: const Color(0xFF34D399),
              onPressed: onAction,
            )
          : null,
    ),
  );
}

/// Staggered fade + subtle upward slide matching `.pg > *` in `properties.html`.
class PvEntranceItem extends StatefulWidget {
  final int index;
  final Widget child;

  const PvEntranceItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<PvEntranceItem> createState() => _PvEntranceItemState();
}

class _PvEntranceItemState extends State<PvEntranceItem> {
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

/// Header action button matching `.b`, `.b.pri`, and `.b.ghost` in `properties.html`.
class PvHeaderButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;
  final bool ghost;
  final bool small;
  final bool expand;

  const PvHeaderButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.ghost = false,
    this.small = false,
    this.expand = false,
  });

  @override
  State<PvHeaderButton> createState() => _PvHeaderButtonState();
}

class _PvHeaderButtonState extends State<PvHeaderButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final enabled = widget.onPressed != null;

    Color bg;
    Color border;
    Color fg;
    if (widget.primary) {
      bg = !enabled
          ? AppShellTokens.emerald.withValues(alpha: 0.5)
          : (_hovered
              ? AppShellTokens.emeraldButtonHover
              : AppShellTokens.emerald);
      border = bg;
      fg = Colors.white;
    } else if (widget.ghost) {
      bg = _hovered ? PvTokens.softBg(context) : Colors.transparent;
      border = Colors.transparent;
      fg = _hovered ? PvTokens.ink(context) : PvTokens.ink2(context);
    } else {
      bg = _hovered
          ? (dark ? AppShellTokens.hoverBg(true) : const Color(0xFFF9FAFB))
          : PvTokens.panelBg(context);
      border = _hovered
          ? (dark ? const Color(0xFF3B4968) : const Color(0xFFD1D5DB))
          : PvTokens.line(context);
      fg = PvTokens.ink(context);
    }

    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          alignment: widget.expand ? Alignment.center : null,
          height: widget.small ? 30 : 36,
          padding: EdgeInsets.symmetric(horizontal: widget.small ? 10 : 13),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(widget.small ? 8 : 9),
            border: Border.all(color: border),
            boxShadow: widget.primary && _hovered && enabled
                ? [
                    BoxShadow(
                      color: AppShellTokens.emerald.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: widget.small ? 14 : 15, color: fg),
                const SizedBox(width: 6),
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

enum PvBadgeTone { neutral, emerald, amber, red, rose, gray }

/// Top tab button matching `.tabs2 button` in `properties.html`.
class PvTabButton extends StatefulWidget {
  final String label;
  final int? count;
  final PvBadgeTone badgeTone;
  final bool selected;
  final IconData? leadingIcon;
  final Color? leadingColor;
  final VoidCallback onTap;

  const PvTabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
    this.badgeTone = PvBadgeTone.neutral,
    this.leadingIcon,
    this.leadingColor,
  });

  @override
  State<PvTabButton> createState() => _PvTabButtonState();
}

class _PvTabButtonState extends State<PvTabButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final green = dark ? AppShellTokens.emeraldLightText : PvTokens.green;
    final activeBorder = AppShellTokens.emerald;
    final textColor = widget.selected
        ? green
        : (_hovered ? PvTokens.ink(context) : PvTokens.muted(context));

    Color badgeBg;
    Color badgeFg;
    switch (widget.badgeTone) {
      case PvBadgeTone.amber:
        badgeBg = dark ? PvTokens.amberBgDark : PvTokens.amberBg;
        badgeFg = dark ? const Color(0xFFFCD34D) : PvTokens.amberInk;
        break;
      case PvBadgeTone.red:
        badgeBg = dark ? PvTokens.redBgDark : PvTokens.redBg;
        badgeFg = dark ? const Color(0xFFFCA5A5) : PvTokens.red;
        break;
      case PvBadgeTone.rose:
        badgeBg = PvTokens.rose;
        badgeFg = Colors.white;
        break;
      case PvBadgeTone.gray:
        badgeBg = PvTokens.softBg(context);
        badgeFg = PvTokens.muted(context);
        break;
      case PvBadgeTone.emerald:
      case PvBadgeTone.neutral:
        badgeBg = widget.selected
            ? PvTokens.emeraldPillBg(context)
            : PvTokens.softBg(context);
        badgeFg = widget.selected ? green : PvTokens.muted(context);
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
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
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
              if (widget.leadingIcon != null) ...[
                Icon(
                  widget.leadingIcon,
                  size: 15,
                  color: widget.leadingColor ?? textColor,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                widget.label,
                style: AppShellTokens.inter(
                  fontSize: 13.5,
                  fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                ),
              ),
              if (widget.count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 1.5),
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

/// Category selector pill matching `.pv-cats` in `properties.html`.
class PvCategoryPill extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const PvCategoryPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<PvCategoryPill> createState() => _PvCategoryPillState();
}

class _PvCategoryPillState extends State<PvCategoryPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final activeBg = dark ? AppShellTokens.emerald : const Color(0xFF111827);
    final bg = widget.selected
        ? activeBg
        : (_hovered ? PvTokens.softBg(context) : PvTokens.panelBg(context));
    final borderColor = widget.selected
        ? activeBg
        : (_hovered
            ? PvTokens.ink2(context).withValues(alpha: 0.35)
            : PvTokens.line(context));
    final textColor = widget.selected
        ? Colors.white
        : (_hovered ? PvTokens.ink(context) : PvTokens.ink2(context));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Option item for [PvSegmentedToggle].
class PvSegmentOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const PvSegmentOption({
    required this.value,
    required this.label,
    this.icon,
  });
}

/// Segmented control matching `.pm-seg` (Rent/Re-sale) and `.seg2` (Cards/Table).
class PvSegmentedToggle<T> extends StatelessWidget {
  final T value;
  final List<PvSegmentOption<T>> options;
  final ValueChanged<T> onChanged;
  final bool compact;

  const PvSegmentedToggle({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: PvTokens.softBg(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final opt in options)
            _SegmentButton<T>(
              option: opt,
              selected: opt.value == value,
              dark: dark,
              compact: compact,
              onTap: () => onChanged(opt.value),
            ),
        ],
      ),
    );
  }
}

class _SegmentButton<T> extends StatefulWidget {
  final PvSegmentOption<T> option;
  final bool selected;
  final bool dark;
  final bool compact;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.option,
    required this.selected,
    required this.dark,
    required this.compact,
    required this.onTap,
  });

  @override
  State<_SegmentButton<T>> createState() => _SegmentButtonState<T>();
}

class _SegmentButtonState<T> extends State<_SegmentButton<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final activeBg = widget.dark ? AppShellTokens.surface(true) : Colors.white;
    final fg = widget.selected
        ? PvTokens.ink(context)
        : (_hovered ? PvTokens.ink(context) : PvTokens.muted(context));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          height: widget.compact ? 29 : 30,
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 11 : 14,
          ),
          decoration: BoxDecoration(
            color: widget.selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            boxShadow: widget.selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: widget.dark ? 0.3 : 0.08),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.option.icon != null) ...[
                Icon(widget.option.icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                widget.option.label,
                style: AppShellTokens.inter(
                  fontSize: widget.compact ? 12.5 : 13,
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

/// Option for [PvFilterSelect].
class PvSelectOption<T> {
  final T value;
  final String label;
  final String? badge;
  final bool hasLeadingDot;
  final Color? dotColor;

  const PvSelectOption({
    required this.value,
    required this.label,
    this.badge,
    this.hasLeadingDot = false,
    this.dotColor,
  });
}

/// Custom animated dropdown matching `.fld.sel` + `.pkd` in `properties.html` / `dropdown.css`.
class PvFilterSelect<T> extends StatefulWidget {
  final T value;
  final List<PvSelectOption<T>> options;
  final ValueChanged<T> onChanged;
  final String? label;
  final String? inlineLabel;
  final String? displayText;
  final String hintText;
  final double? width;
  final double height;
  final double? menuMinWidth;
  final bool compact;
  final bool soloCompact;
  final bool accentWhenNonNull;
  final T? neutralValue;
  final bool alwaysNotifyOnSelect;
  final Widget Function(BuildContext context, bool isOpen, bool isHovered)?
      triggerBuilder;

  const PvFilterSelect({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.label,
    this.inlineLabel,
    this.displayText,
    this.hintText = 'Select',
    this.width,
    this.height = 40,
    this.menuMinWidth,
    this.compact = false,
    this.soloCompact = false,
    this.accentWhenNonNull = true,
    this.neutralValue,
    this.alwaysNotifyOnSelect = false,
    this.triggerBuilder,
  });

  @override
  State<PvFilterSelect<T>> createState() => _PvFilterSelectState<T>();
}

class _PvFilterSelectState<T> extends State<PvFilterSelect<T>>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  final ScrollController _scrollController = ScrollController();
  late final AnimationController _animController;
  late final Animation<double> _opacityAnim;
  late final Animation<double> _scaleAnim;
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _opacityAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _scaleAnim = Tween<double>(begin: 0.98, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _removeOverlay(immediate: true);
    _scrollController.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(context);
    final overlay = Overlay.of(context, rootOverlay: true);

    final spaceBelow = screen.height - (offset.dy + size.height) - 16;
    final openAbove = spaceBelow < 180 && offset.dy > 200;
    final maxMenuHeight = math.max(120.0, math.min(290.0, openAbove ? offset.dy - 24 : spaceBelow));
    final menuWidth = math.max(
      size.width,
      widget.menuMinWidth ?? (widget.inlineLabel != null ? 170.0 : size.width),
    );
    final alignRight = (offset.dx + menuWidth) > screen.width - 12;
    final slideAnim = Tween<Offset>(
      begin: Offset(0, openAbove ? 0.04 : -0.04),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic));

    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final dark = PvTokens.isDark(context);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: openAbove
                  ? (alignRight ? Alignment.topRight : Alignment.topLeft)
                  : (alignRight ? Alignment.bottomRight : Alignment.bottomLeft),
              followerAnchor: openAbove
                  ? (alignRight ? Alignment.bottomRight : Alignment.bottomLeft)
                  : (alignRight ? Alignment.topRight : Alignment.topLeft),
              offset: Offset(0, openAbove ? -6 : 6),
              child: Material(
                color: Colors.transparent,
                child: FadeTransition(
                  opacity: _opacityAnim,
                  child: SlideTransition(
                    position: slideAnim,
                    child: ScaleTransition(
                      scale: _scaleAnim,
                      alignment: openAbove
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                      child: Container(
                        width: menuWidth,
                        constraints: BoxConstraints(maxHeight: maxMenuHeight),
                        decoration: BoxDecoration(
                          color: PvTokens.panelBg(context),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: dark
                                ? AppShellTokens.darkPopoverBorder
                                : PvTokens.line(context),
                          ),
                          boxShadow: AppShellTokens.popoverShadow(dark),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(13),
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context)
                                .copyWith(scrollbars: false),
                            child: SingleChildScrollView(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final opt in widget.options)
                                    _FilterSelectRow<T>(
                                      option: opt,
                                      selected: opt.value == widget.value,
                                      onTap: () {
                                        _closeMenu();
                                        if (widget.alwaysNotifyOnSelect ||
                                            opt.value != widget.value) {
                                          widget.onChanged(opt.value);
                                        }
                                      },
                                    ),
                                ],
                              ),
                            ),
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

    overlay.insert(_overlayEntry!);
    setState(() => _isOpen = true);
    _animController.forward(from: 0);
  }

  Future<void> _closeMenu() async {
    if (!_isOpen) return;
    if (mounted) setState(() => _isOpen = false);
    if (!AppShellTokens.isTestEnvironment) {
      try {
        await _animController.reverse();
      } catch (_) {}
    }
    _removeOverlay(immediate: true);
  }

  void _removeOverlay({bool immediate = false}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (immediate) _isOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    PvSelectOption<T>? selectedOpt;
    for (final o in widget.options) {
      if (o.value == widget.value) {
        selectedOpt = o;
        break;
      }
    }

    final hasActiveSelection = widget.accentWhenNonNull &&
        widget.value != widget.neutralValue &&
        widget.value != null;

    final borderColor = _isOpen
        ? AppShellTokens.emerald
        : (hasActiveSelection
            ? PvTokens.greenBorder
            : (_hovered
                ? (dark ? const Color(0xFF3E4F71) : const Color(0xFFD1D5DB))
                : PvTokens.line(context)));

    final bgColor = hasActiveSelection && widget.inlineLabel == null
        ? (dark ? const Color(0x1410B981) : PvTokens.greenSoft)
        : (widget.soloCompact && _hovered && !_isOpen
            ? PvTokens.softBg(context)
            : PvTokens.panelBg(context));

    final chevColor = _isOpen
        ? (dark ? AppShellTokens.emeraldLightText : PvTokens.green)
        : PvTokens.muted(context);

    final labelStyle = AppShellTokens.inter(
      fontSize: 10.5,
      fontWeight: FontWeight.w500,
      color: PvTokens.muted(context),
      height: 1.1,
    );
    final valueStyle = AppShellTokens.inter(
      fontSize: widget.soloCompact ? 12 : (widget.compact ? 12.5 : 13),
      fontWeight: widget.soloCompact || hasActiveSelection
          ? FontWeight.w600
          : FontWeight.w500,
      color: hasActiveSelection && widget.inlineLabel == null
          ? (dark ? AppShellTokens.emeraldLightText : PvTokens.green)
          : PvTokens.ink(context),
    );
    final triggerText =
        widget.displayText ?? selectedOpt?.label ?? widget.hintText;

    final Widget content = widget.inlineLabel != null || widget.label == null
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.inlineLabel != null) ...[
                Text(
                  widget.inlineLabel!,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: PvTokens.muted(context),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              if (widget.width != null)
                Expanded(
                  child: Text(
                    triggerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: valueStyle,
                  ),
                )
              else
                Flexible(
                  child: Text(
                    triggerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: valueStyle,
                  ),
                ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: widget.soloCompact ? 15 : 16,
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
          child: widget.triggerBuilder != null
              ? widget.triggerBuilder!(context, _isOpen, _hovered)
              : AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutCubic,
                  width: widget.width,
                  height: widget.height,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.soloCompact ? 10 : 11,
                  ),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius:
                        BorderRadius.circular(widget.soloCompact ? 8 : 9),
                    border: Border.all(
                      color: borderColor,
                      width: _isOpen || hasActiveSelection ? 1.3 : 1,
                    ),
                    boxShadow: _isOpen
                        ? [
                            BoxShadow(
                              color:
                                  PvTokens.greenBright.withValues(alpha: 0.16),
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

class _FilterSelectRow<T> extends StatefulWidget {
  final PvSelectOption<T> option;
  final bool selected;
  final VoidCallback onTap;

  const _FilterSelectRow({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_FilterSelectRow<T>> createState() => _FilterSelectRowState<T>();
}

class _FilterSelectRowState<T> extends State<_FilterSelectRow<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = widget.selected
        ? PvTokens.emeraldPillBg(context)
        : (_hovered ? PvTokens.softBg(context) : Colors.transparent);
    final fg = widget.selected
        ? (dark ? AppShellTokens.emeraldLightText : PvTokens.green)
        : PvTokens.ink(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              if (widget.option.hasLeadingDot) ...[
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: widget.option.dotColor ?? PvTokens.greenBright,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  widget.option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (widget.option.badge != null) ...[
                const SizedBox(width: 6),
                Text(
                  widget.option.badge!,
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    color: PvTokens.muted(context),
                  ),
                ),
              ],
              if (widget.selected) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: dark ? AppShellTokens.emeraldLightText : PvTokens.green,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Date preset pill chip matching `.pv-chips .chip` in `properties.html`.
class PvDateFilterChip extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const PvDateFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<PvDateFilterChip> createState() => _PvDateFilterChipState();
}

class _PvDateFilterChipState extends State<PvDateFilterChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final activeColor = dark ? AppShellTokens.emerald : PvTokens.green;
    final bg = widget.selected
        ? activeColor
        : (_hovered ? PvTokens.softBg(context) : PvTokens.panelBg(context));
    final border = widget.selected
        ? activeColor
        : (_hovered ? PvTokens.ink2(context).withValues(alpha: 0.4) : PvTokens.line(context));
    final fg = widget.selected ? Colors.white : PvTokens.ink2(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border),
          ),
          child: Text(
            widget.label,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

/// Media filter toggle chip matching `.pv-mc button` (`With Photos` / `No Photos`).
class PvMediaChip extends StatefulWidget {
  final String label;
  final IconData icon;
  final int count;
  final bool selected;
  final bool destructiveTone;
  final VoidCallback onTap;

  const PvMediaChip({
    super.key,
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
    this.destructiveTone = false,
  });

  @override
  State<PvMediaChip> createState() => _PvMediaChipState();
}

class _PvMediaChipState extends State<PvMediaChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final activeBorder = widget.destructiveTone
        ? PvTokens.red
        : AppShellTokens.emerald;
    final activeBg = widget.destructiveTone
        ? (dark ? PvTokens.redBgDark : PvTokens.redBg)
        : PvTokens.emeraldPillBg(context);
    final activeFg = widget.destructiveTone
        ? (dark ? const Color(0xFFFCA5A5) : PvTokens.red)
        : (dark ? AppShellTokens.emeraldLightText : PvTokens.green);

    final bg = widget.selected
        ? activeBg
        : (_hovered ? PvTokens.softBg(context) : PvTokens.panelBg(context));
    final border = widget.selected
        ? activeBorder
        : PvTokens.line(context);
    final fg = widget.selected ? activeFg : PvTokens.ink2(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(widget.icon, size: 14, color: fg),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                decoration: BoxDecoration(
                  color: widget.selected
                      ? activeFg.withValues(alpha: 0.14)
                      : PvTokens.softBg(context),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${widget.count}',
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: widget.selected ? activeFg : PvTokens.muted(context),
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

/// Interactive status badge matching `.pv-stpill` (`Available`, `Rented Out`, `To Be Available`, etc.).
class PvStatusPill extends StatelessWidget {
  final String label;
  final bool isAvailable;
  final bool showDropdownChevron;

  const PvStatusPill({
    super.key,
    required this.label,
    required this.isAvailable,
    this.showDropdownChevron = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = PvTokens.statusColors(
      context,
      label,
      isAvailable: isAvailable,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: style.dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: style.fg,
              ),
            ),
          ),
          if (showDropdownChevron) ...[
            const SizedBox(width: 3),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 14,
              color: style.fg,
            ),
          ],
        ],
      ),
    );
  }
}

/// Horizontal card shell matching `.pv-h` in `properties.html` & `fixes.css`.
class PvPropertyCardShell extends StatefulWidget {
  final bool selected;
  final EdgeInsetsGeometry padding;
  final Widget child;

  const PvPropertyCardShell({
    super.key,
    required this.selected,
    required this.child,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  State<PvPropertyCardShell> createState() => _PvPropertyCardShellState();
}

class _PvPropertyCardShellState extends State<PvPropertyCardShell> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = widget.selected
        ? PvTokens.selectedCardBg(context)
        : PvTokens.panelBg(context);
    final border = widget.selected
        ? AppShellTokens.emerald
        : (_hovered
            ? (dark ? const Color(0xFF3E4F71) : const Color(0xFFD1D5DB))
            : PvTokens.line(context));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: widget.padding,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: border,
            width: widget.selected ? 1.4 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: _hovered ? (dark ? 0.28 : 0.08) : (dark ? 0.16 : 0.03),
              ),
              blurRadius: _hovered ? 18 : 6,
              offset: Offset(0, _hovered ? 6 : 2),
            ),
          ],
        ),
        child: widget.child,
      ),
    );
  }
}

/// Small rounded icon button matching `.pv-acts .ib` (bookmark, view, edit, share, more).
class PvCardIconAction extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final Color? activeColor;
  final Color? activeBg;
  final Color? activeBorder;

  const PvCardIconAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.activeColor,
    this.activeBg,
    this.activeBorder,
  });

  @override
  State<PvCardIconAction> createState() => _PvCardIconActionState();
}

class _PvCardIconActionState extends State<PvCardIconAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.active
        ? (widget.activeBg ?? PvTokens.emeraldPillBg(context))
        : (_hovered ? PvTokens.softBg(context) : PvTokens.panelBg(context));
    final border = widget.active
        ? (widget.activeBorder ?? PvTokens.emeraldPillBorder(context))
        : (_hovered ? PvTokens.ink2(context).withValues(alpha: 0.35) : PvTokens.line(context));
    final fg = widget.active
        ? (widget.activeColor ?? PvTokens.green)
        : (_hovered ? PvTokens.ink(context) : PvTokens.ink2(context));

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: border),
            ),
            child: Icon(widget.icon, size: 15, color: fg),
          ),
        ),
      ),
    );
  }
}

/// Pager bar matching `.pv-pager` / `.pk-pg` in `properties.html` & `fixes.css`.
class PvPagerBar extends StatelessWidget {
  final int totalItems;
  final int currentPageZeroBased;
  final int pageSize;
  final List<int> pageSizeOptions;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPageSizeChanged;

  const PvPagerBar({
    super.key,
    required this.totalItems,
    required this.currentPageZeroBased,
    required this.pageSize,
    required this.onPageChanged,
    required this.onPageSizeChanged,
    this.pageSizeOptions = const [10, 20, 50, 100],
  });

  List<int> _visiblePages(int totalPages, int currentOneBased) {
    if (totalPages <= 7) {
      return List.generate(totalPages, (i) => i + 1);
    }
    final pages = <int>{1, totalPages};
    for (int i = currentOneBased - 1; i <= currentOneBased + 1; i++) {
      if (i > 1 && i < totalPages) pages.add(i);
    }
    final sorted = pages.toList()..sort();
    final tokens = <int>[];
    for (int i = 0; i < sorted.length; i++) {
      if (i > 0 && sorted[i] - sorted[i - 1] > 1) {
        tokens.add(-1);
      }
      tokens.add(sorted[i]);
    }
    return tokens;
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final totalPages = math.max(1, (totalItems / pageSize).ceil());
    final safeZeroPage = currentPageZeroBased.clamp(0, totalPages - 1);
    final safeOnePage = safeZeroPage + 1;
    final start = totalItems == 0 ? 0 : (safeZeroPage * pageSize) + 1;
    final end = totalItems == 0 ? 0 : math.min((safeZeroPage + 1) * pageSize, totalItems);
    final width = MediaQuery.sizeOf(context).width;
    final isCompact = width < 780;

    final infoWidget = RichText(
      text: TextSpan(
        style: AppShellTokens.inter(
          fontSize: 12.5,
          color: PvTokens.muted(context),
        ),
        children: [
          const TextSpan(text: 'Showing '),
          TextSpan(
            text: '$start–$end',
            style: AppShellTokens.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PvTokens.ink(context),
            ),
          ),
          const TextSpan(text: ' of '),
          TextSpan(
            text: '$totalItems',
            style: AppShellTokens.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PvTokens.ink(context),
            ),
          ),
          const TextSpan(text: ' properties'),
        ],
      ),
    );

    final sizeChoices = pageSizeOptions.contains(pageSize)
        ? pageSizeOptions
        : ([...pageSizeOptions, pageSize]..sort());

    final rowsWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Rows per page',
          style: AppShellTokens.inter(
            fontSize: 12.5,
            color: PvTokens.muted(context),
          ),
        ),
        const SizedBox(width: 8),
        PvFilterSelect<int>(
          value: pageSize,
          width: 74,
          height: 32,
          compact: true,
          accentWhenNonNull: false,
          options: [
            for (final sz in sizeChoices)
              PvSelectOption<int>(value: sz, label: '$sz'),
          ],
          onChanged: onPageSizeChanged,
        ),
      ],
    );

    final pageTokens = _visiblePages(totalPages, safeOnePage);
    final pageControls = Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _PvPagerPill(
          label: '‹ Prev',
          enabled: safeZeroPage > 0,
          onTap: () => onPageChanged(safeZeroPage - 1),
        ),
        for (final p in pageTokens)
          if (p == -1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '…',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  color: PvTokens.muted(context),
                ),
              ),
            )
          else
            _PvPagerPill(
              label: '$p',
              active: p == safeOnePage,
              enabled: true,
              onTap: () => onPageChanged(p - 1),
            ),
        _PvPagerPill(
          label: 'Next ›',
          enabled: safeZeroPage + 1 < totalPages,
          onTap: () => onPageChanged(safeZeroPage + 1),
        ),
      ],
    );

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: dark
              ? AppShellTokens.darkPopoverBorder
              : PvTokens.line(context),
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

class _PvPagerPill extends StatefulWidget {
  final String label;
  final bool active;
  final bool enabled;
  final VoidCallback onTap;

  const _PvPagerPill({
    required this.label,
    this.active = false,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_PvPagerPill> createState() => _PvPagerPillState();
}

class _PvPagerPillState extends State<_PvPagerPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = widget.active
        ? AppShellTokens.emerald
        : (_hovered && widget.enabled
            ? PvTokens.softBg(context)
            : PvTokens.panelBg(context));
    final border = widget.active
        ? AppShellTokens.emerald
        : (dark ? AppShellTokens.darkPopoverBorder : PvTokens.line(context));
    final fg = widget.active
        ? Colors.white
        : (widget.enabled
            ? PvTokens.ink(context)
            : PvTokens.muted(context).withValues(alpha: 0.45));

    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          constraints: const BoxConstraints(minWidth: 32, minHeight: 30),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: border),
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

enum PvStatTone { neutral, green, blue, amber }

/// Clean flat KPI tile matching `.pv-stats button` in `properties.html` / `fixes.css`.
class PvStatTile extends StatefulWidget {
  final String label;
  final int count;
  final PvStatTone tone;
  final bool active;
  final VoidCallback? onTap;

  const PvStatTile({
    super.key,
    required this.label,
    required this.count,
    this.tone = PvStatTone.neutral,
    this.active = false,
    this.onTap,
  });

  @override
  State<PvStatTile> createState() => _PvStatTileState();
}

class _PvStatTileState extends State<PvStatTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final Color valueColor;
    switch (widget.tone) {
      case PvStatTone.green:
        valueColor = dark ? AppShellTokens.emeraldLightText : PvTokens.green;
        break;
      case PvStatTone.blue:
        valueColor = dark ? const Color(0xFF60A5FA) : PvTokens.blueDark;
        break;
      case PvStatTone.amber:
        valueColor = dark ? const Color(0xFFFBBF24) : PvTokens.amberInk;
        break;
      case PvStatTone.neutral:
        valueColor = PvTokens.ink(context);
        break;
    }

    final border = widget.active
        ? AppShellTokens.emerald
        : (_hovered ? PvTokens.emeraldPillBorder(context) : PvTokens.line(context));
    final bg = widget.active
        ? PvTokens.selectedCardBg(context)
        : PvTokens.panelBg(context);

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: border,
              width: widget.active ? 1.4 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: PvTokens.muted(context),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${widget.count}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                  height: 1.15,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Option item for [PvMultiFilterSelect].
class PvMultiOption {
  final String id;
  final String label;

  const PvMultiOption({required this.id, required this.label});
}

/// Multi-select filter matching `.fld.sel` + `.pkd` height & typography in `properties.html`.
class PvMultiFilterSelect extends StatefulWidget {
  final String label;
  final String emptyLabel;
  final List<String> selectedIds;
  final List<PvMultiOption> options;
  final ValueChanged<List<String>> onChanged;
  final double? width;
  final double height;
  final bool searchable;
  final String searchHint;

  const PvMultiFilterSelect({
    super.key,
    required this.label,
    required this.emptyLabel,
    required this.selectedIds,
    required this.options,
    required this.onChanged,
    this.width,
    this.height = 42,
    this.searchable = false,
    this.searchHint = 'Search...',
  });

  @override
  State<PvMultiFilterSelect> createState() => _PvMultiFilterSelectState();
}

class _PvMultiFilterSelectState extends State<PvMultiFilterSelect>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _animController;
  late final Animation<double> _opacityAnim;
  late final Animation<double> _scaleAnim;
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
    _opacityAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _removeOverlay(immediate: true);
    _searchController.dispose();
    _scrollController.dispose();
    _animController.dispose();
    super.dispose();
  }

  String _summaryText() {
    if (widget.selectedIds.isEmpty) return widget.emptyLabel;
    if (widget.selectedIds.length == 1) {
      final id = widget.selectedIds.first;
      for (final opt in widget.options) {
        if (opt.id == id) return opt.label;
      }
      return id;
    }
    return '${widget.selectedIds.length} selected';
  }

  void _toggleMenu() {
    if (_isOpen) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(context);
    final overlay = Overlay.of(context, rootOverlay: true);

    final spaceBelow = screen.height - (offset.dy + size.height) - 16;
    final openAbove = spaceBelow < 180 && offset.dy > 200;
    final maxAllowedHeight = widget.searchable ? 320.0 : 280.0;
    final maxMenuHeight = math.max(
        140.0, math.min(maxAllowedHeight, openAbove ? offset.dy - 24 : spaceBelow));
    final menuWidth = math.max(size.width, widget.searchable ? 232.0 : 200.0);
    final alignRight = (offset.dx + menuWidth) > screen.width - 12;
    _searchController.clear();

    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final dark = PvTokens.isDark(context);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: openAbove
                  ? (alignRight ? Alignment.topRight : Alignment.topLeft)
                  : (alignRight ? Alignment.bottomRight : Alignment.bottomLeft),
              followerAnchor: openAbove
                  ? (alignRight ? Alignment.bottomRight : Alignment.bottomLeft)
                  : (alignRight ? Alignment.topRight : Alignment.topLeft),
              offset: Offset(0, openAbove ? -6 : 6),
              child: Material(
                color: Colors.transparent,
                child: FadeTransition(
                  opacity: _opacityAnim,
                  child: ScaleTransition(
                    scale: _scaleAnim,
                    alignment:
                        openAbove ? Alignment.bottomCenter : Alignment.topCenter,
                    child: StatefulBuilder(
                      builder: (ctx2, setMenuState) {
                        final query = _searchController.text.trim().toLowerCase();
                        final visibleOptions = !widget.searchable || query.isEmpty
                            ? widget.options
                            : widget.options
                                .where((o) => o.label.toLowerCase().contains(query))
                                .toList();
                        return Container(
                          width: menuWidth,
                          constraints: BoxConstraints(maxHeight: maxMenuHeight),
                          decoration: BoxDecoration(
                            color: PvTokens.panelBg(context),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: dark
                                  ? AppShellTokens.darkPopoverBorder
                                  : PvTokens.line(context),
                            ),
                            boxShadow: AppShellTokens.popoverShadow(dark),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.searchable)
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 7),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: PvTokens.line(context),
                                        ),
                                      ),
                                    ),
                                    child: SizedBox(
                                      height: 34,
                                      child: TextField(
                                        controller: _searchController,
                                        autofocus: !AppShellTokens.isTestEnvironment,
                                        onChanged: (_) => setMenuState(() {}),
                                        style: AppShellTokens.inter(
                                          fontSize: 12.5,
                                          color: PvTokens.ink(context),
                                        ),
                                        decoration: InputDecoration(
                                          hintText: widget.searchHint,
                                          hintStyle: AppShellTokens.inter(
                                            fontSize: 12,
                                            color: PvTokens.muted(context),
                                          ),
                                          prefixIcon: Icon(
                                            Icons.search_rounded,
                                            size: 15,
                                            color: PvTokens.muted(context),
                                          ),
                                          prefixIconConstraints:
                                              const BoxConstraints(
                                            minWidth: 30,
                                            minHeight: 30,
                                          ),
                                          suffixIcon: query.isNotEmpty
                                              ? IconButton(
                                                  padding: EdgeInsets.zero,
                                                  constraints:
                                                      const BoxConstraints(
                                                    minWidth: 26,
                                                    minHeight: 26,
                                                  ),
                                                  icon: Icon(
                                                    Icons.close_rounded,
                                                    size: 14,
                                                    color: PvTokens.muted(
                                                        context),
                                                  ),
                                                  onPressed: () {
                                                    _searchController.clear();
                                                    setMenuState(() {});
                                                  },
                                                )
                                              : null,
                                          filled: true,
                                          fillColor: dark
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFFF8FAFC),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 6,
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            borderSide: BorderSide(
                                              color: PvTokens.line(context),
                                            ),
                                          ),
                                          enabledBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            borderSide: BorderSide(
                                              color: PvTokens.line(context),
                                            ),
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            borderSide: BorderSide(
                                              color: AppShellTokens.emerald,
                                              width: 1.3,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                if (widget.selectedIds.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: PvTokens.line(context),
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          '${widget.selectedIds.length} selected',
                                          style: AppShellTokens.inter(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: PvTokens.muted(context),
                                          ),
                                        ),
                                        GestureDetector(
                                          onTap: () {
                                            widget.onChanged(const []);
                                            setMenuState(() {});
                                          },
                                          child: Text(
                                            'Clear',
                                            style: AppShellTokens.inter(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600,
                                              color: PvTokens.emeraldPillText(
                                                  context),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                Flexible(
                                  child: visibleOptions.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.all(14),
                                          child: Text(
                                            widget.options.isEmpty
                                                ? 'No options available'
                                                : 'No matching results',
                                            style: AppShellTokens.inter(
                                              fontSize: 12,
                                              color: PvTokens.muted(context),
                                            ),
                                          ),
                                        )
                                      : ScrollConfiguration(
                                          behavior:
                                              ScrollConfiguration.of(context)
                                                  .copyWith(scrollbars: false),
                                          child: SingleChildScrollView(
                                            controller: _scrollController,
                                            padding: const EdgeInsets.all(5),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                for (final opt
                                                    in visibleOptions)
                                                  _MultiSelectRow(
                                                    label: opt.label,
                                                    checked: widget.selectedIds
                                                        .contains(opt.id),
                                                    onTap: () {
                                                      final next =
                                                          List<String>.from(
                                                              widget
                                                                  .selectedIds);
                                                      if (next
                                                          .contains(opt.id)) {
                                                        next.remove(opt.id);
                                                      } else {
                                                        next.add(opt.id);
                                                      }
                                                      widget.onChanged(next);
                                                      setMenuState(() {});
                                                    },
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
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
    setState(() => _isOpen = true);
    _animController.forward(from: 0);
  }

  Future<void> _closeMenu() async {
    if (!_isOpen) return;
    if (mounted) setState(() => _isOpen = false);
    if (!AppShellTokens.isTestEnvironment) {
      try {
        await _animController.reverse();
      } catch (_) {}
    }
    _removeOverlay(immediate: true);
  }

  void _removeOverlay({bool immediate = false}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (immediate) _isOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final hasSelection = widget.selectedIds.isNotEmpty;
    final borderColor = _isOpen
        ? AppShellTokens.emerald
        : (hasSelection
            ? PvTokens.greenBorder
            : (_hovered
                ? (dark ? const Color(0xFF3E4F71) : const Color(0xFFD1D5DB))
                : PvTokens.line(context)));
    final bgColor = hasSelection
        ? (dark ? const Color(0x1410B981) : PvTokens.greenSoft)
        : PvTokens.panelBg(context);
    final chevColor = _isOpen ? AppShellTokens.emerald : PvTokens.muted(context);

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
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: borderColor,
                width: _isOpen || hasSelection ? 1.3 : 1,
              ),
              boxShadow: _isOpen
                  ? [
                      BoxShadow(
                        color: PvTokens.greenBright.withValues(alpha: 0.16),
                        spreadRadius: 3,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: PvTokens.muted(context),
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        _summaryText(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight:
                              hasSelection ? FontWeight.w600 : FontWeight.w500,
                          color: hasSelection
                              ? (dark
                                  ? AppShellTokens.emeraldLightText
                                  : PvTokens.green)
                              : PvTokens.ink(context),
                        ),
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
            ),
          ),
        ),
      ),
    );
  }
}

class _MultiSelectRow extends StatefulWidget {
  final String label;
  final bool checked;
  final VoidCallback onTap;

  const _MultiSelectRow({
    required this.label,
    required this.checked,
    required this.onTap,
  });

  @override
  State<_MultiSelectRow> createState() => _MultiSelectRowState();
}

class _MultiSelectRowState extends State<_MultiSelectRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = widget.checked
        ? PvTokens.emeraldPillBg(context)
        : (_hovered ? PvTokens.softBg(context) : Colors.transparent);
    final fg = widget.checked
        ? (dark ? AppShellTokens.emeraldLightText : PvTokens.green)
        : PvTokens.ink(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Row(
            children: [
              Icon(
                widget.checked
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                size: 16,
                color: widget.checked
                    ? AppShellTokens.emerald
                    : PvTokens.muted(context),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    fontWeight:
                        widget.checked ? FontWeight.w600 : FontWeight.w500,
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

/// Floating bottom dark selection pill matching `.pkf-bulk` in `properties.html` / Image 3.
class PvFloatingBulkBar extends StatelessWidget {
  final int selectedCount;
  final VoidCallback? onShare;
  final VoidCallback onCompare;
  final VoidCallback onMoveToBin;
  final VoidCallback? onArchiveSelected;
  final VoidCallback? onExportPdf;
  final VoidCallback? onExportExcel;
  final VoidCallback? onExportCsv;
  final VoidCallback onClear;

  const PvFloatingBulkBar({
    super.key,
    required this.selectedCount,
    this.onShare,
    required this.onCompare,
    required this.onMoveToBin,
    this.onArchiveSelected,
    this.onExportPdf,
    this.onExportExcel,
    this.onExportCsv,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final noun = selectedCount == 1 ? 'property selected' : 'properties selected';
    final width = MediaQuery.sizeOf(context).width;
    final compact = width < 720;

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
                  color: PvTokens.greenBright,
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
              if (onShare != null)
                _BulkBarButton(
                  icon: Icons.share_outlined,
                  label: compact ? 'Share' : 'Share property',
                  onTap: onShare!,
                ),
              _BulkBarButton(
                icon: Icons.compare_arrows_rounded,
                label: compact ? 'Compare' : 'Compare property',
                onTap: onCompare,
              ),
              _BulkBarButton(
                icon: Icons.delete_outline_rounded,
                label: compact ? 'Bin' : 'Move to bin',
                danger: true,
                onTap: onMoveToBin,
              ),
              if (onArchiveSelected != null ||
                  onExportPdf != null ||
                  onExportExcel != null ||
                  onExportCsv != null)
                _BulkMoreMenuButton(
                  onArchiveSelected: onArchiveSelected,
                  onExportPdf: onExportPdf,
                  onExportExcel: onExportExcel,
                  onExportCsv: onExportCsv,
                ),
              _BulkBarButton(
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

class _BulkMoreMenuButton extends StatefulWidget {
  final VoidCallback? onArchiveSelected;
  final VoidCallback? onExportPdf;
  final VoidCallback? onExportExcel;
  final VoidCallback? onExportCsv;

  const _BulkMoreMenuButton({
    this.onArchiveSelected,
    this.onExportPdf,
    this.onExportExcel,
    this.onExportCsv,
  });

  @override
  State<_BulkMoreMenuButton> createState() => _BulkMoreMenuButtonState();
}

class _BulkMoreMenuButtonState extends State<_BulkMoreMenuButton> {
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
                                    key: const ValueKey('export-submenu'),
                                    onEnter: (_) =>
                                        setMenuState(() => _exportHovered = true),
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
                                    key: ValueKey('export-submenu-empty')),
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
                                if (widget.onArchiveSelected != null)
                                  MouseRegion(
                                    onEnter: (_) => setMenuState(
                                        () => _exportHovered = false),
                                    child: menuRow(
                                      icon: Icons.archive_outlined,
                                      label: 'Archive selected',
                                      onTap: () {
                                        setState(() => _removeOverlay());
                                        widget.onArchiveSelected!();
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

class _BulkBarButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final bool danger;
  final bool muted;
  final VoidCallback onTap;

  const _BulkBarButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.muted = false,
  });

  @override
  State<_BulkBarButton> createState() => _BulkBarButtonState();
}

class _BulkBarButtonState extends State<_BulkBarButton> {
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
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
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



/// Option item rendered inside [PvPropertyMoreMenu] matching `.pv-menu button`.
class PvMoreMenuItem {
  final String value;
  final String label;
  final IconData icon;
  final Color? iconColor;
  final bool isDanger;
  final VoidCallback onTap;

  const PvMoreMenuItem({
    required this.value,
    required this.label,
    required this.icon,
    this.iconColor,
    this.isDanger = false,
    required this.onTap,
  });
}

/// Three-dot action button + floating popover menu matching `.pv-acts .ib` and `.pv-menu`
/// from `properties.html` and `assets/fixes.css`.
class PvPropertyMoreMenu extends StatefulWidget {
  final List<PvMoreMenuItem> items;
  final String tooltip;

  const PvPropertyMoreMenu({
    super.key,
    required this.items,
    this.tooltip = 'More actions',
  });

  @override
  State<PvPropertyMoreMenu> createState() => _PvPropertyMoreMenuState();
}

class _PvPropertyMoreMenuState extends State<PvPropertyMoreMenu>
    with SingleTickerProviderStateMixin {
  final GlobalKey _triggerKey = GlobalKey();
  late final AnimationController _animController;
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      reverseDuration: const Duration(milliseconds: 100),
    );
  }

  @override
  void dispose() {
    _removeOverlayImmediate();
    _animController.dispose();
    super.dispose();
  }

  void _removeOverlayImmediate() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _isOpen = false;
  }

  Future<void> _close() async {
    if (!_isOpen) return;
    if (mounted) setState(() => _isOpen = false);
    try {
      await _animController.reverse();
    } catch (_) {}
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _toggle() {
    if (widget.items.isEmpty) return;
    if (_isOpen) {
      _close();
      return;
    }
    final renderBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    final overlayState = Overlay.of(context, rootOverlay: true);
    final overlayBox =
        overlayState.context.findRenderObject() as RenderBox?;
    if (renderBox == null || overlayBox == null) return;

    final offset = renderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final triggerSize = renderBox.size;
    final screenSize = overlayBox.size;

    const double minMenuWidth = 200.0;
    final double estHeight = widget.items.length * 36.0 + 14.0;
    final bool flipUp =
        offset.dy + triggerSize.height + 6 + estHeight > screenSize.height - 12;
    final double top = flipUp
        ? (offset.dy - estHeight - 6).clamp(8.0, screenSize.height - estHeight - 8)
        : (offset.dy + triggerSize.height + 6)
            .clamp(8.0, screenSize.height - estHeight - 8);
    final double right = (screenSize.width - (offset.dx + triggerSize.width))
        .clamp(8.0, screenSize.width - minMenuWidth - 8);

    _overlayEntry = OverlayEntry(
      builder: (overlayCtx) {
        final dark = PvTokens.isDark(overlayCtx);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _close,
                onSecondaryTap: _close,
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              right: right,
              top: top,
              child: Material(
                color: Colors.transparent,
                child: AnimatedBuilder(
                  animation: _animController,
                  builder: (ctx, child) {
                    final t = Curves.easeOutCubic.transform(_animController.value);
                    return Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, (1 - t) * (flipUp ? 6 : -6)),
                        child: Transform.scale(
                          scale: 0.96 + 0.04 * t,
                          alignment:
                              flipUp ? Alignment.bottomRight : Alignment.topRight,
                          child: child,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: minMenuWidth,
                      maxWidth: 280,
                    ),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: PvTokens.panelBg(overlayCtx),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PvTokens.line(overlayCtx)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: dark ? 0.45 : 0.16),
                          blurRadius: 36,
                          spreadRadius: -8,
                          offset: const Offset(0, 14),
                        ),
                        BoxShadow(
                          color: const Color(0xFF0F172A)
                              .withValues(alpha: dark ? 0.25 : 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: IntrinsicWidth(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: widget.items
                            .map(
                              (item) => _PvMoreMenuRow(
                                item: item,
                                onSelect: () async {
                                  await _close();
                                  item.onTap();
                                },
                              ),
                            )
                            .toList(),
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

    overlayState.insert(_overlayEntry!);
    setState(() => _isOpen = true);
    _animController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: _triggerKey,
      child: PvCardIconAction(
        icon: Icons.more_horiz_rounded,
        tooltip: widget.tooltip,
        active: _isOpen,
        activeColor: PvTokens.ink(context),
        activeBg: PvTokens.softBg(context),
        activeBorder: PvTokens.ink2(context).withValues(alpha: 0.35),
        onTap: widget.items.isEmpty ? null : _toggle,
      ),
    );
  }
}

class _PvMoreMenuRow extends StatefulWidget {
  final PvMoreMenuItem item;
  final VoidCallback onSelect;

  const _PvMoreMenuRow({
    required this.item,
    required this.onSelect,
  });

  @override
  State<_PvMoreMenuRow> createState() => _PvMoreMenuRowState();
}

class _PvMoreMenuRowState extends State<_PvMoreMenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final dangerColor = dark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
    final textColor = widget.item.isDanger
        ? dangerColor
        : (_hovered ? PvTokens.ink(context) : PvTokens.ink2(context));
    final iconColor = widget.item.isDanger
        ? dangerColor
        : (widget.item.iconColor ?? PvTokens.muted(context));
    final hoverBg = widget.item.isDanger
        ? (dark
            ? const Color(0xFFDC2626).withValues(alpha: 0.14)
            : const Color(0xFFFEF2F2))
        : PvTokens.softBg(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: _hovered ? hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.item.icon, size: 16, color: iconColor),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  widget.item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: textColor,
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

/// Export button + animated dropdown menu (`PDF`, `Excel (.xlsx)`, `CSV`) matching
/// `.ex-wrap` and `.ex-menu` in `properties.html`, `shell.css`, and `dropdown.css`.
class PvExportMenuButton extends StatefulWidget {
  final int rowCount;
  final bool enabled;
  final VoidCallback onExportPdf;
  final VoidCallback onExportExcel;
  final VoidCallback onExportCsv;

  const PvExportMenuButton({
    super.key,
    required this.rowCount,
    required this.enabled,
    required this.onExportPdf,
    required this.onExportExcel,
    required this.onExportCsv,
  });

  @override
  State<PvExportMenuButton> createState() => _PvExportMenuButtonState();
}

class _PvExportMenuButtonState extends State<PvExportMenuButton>
    with SingleTickerProviderStateMixin {
  final LayerLink _layerLink = LayerLink();
  late final AnimationController _animController;
  late final Animation<double> _opacityAnim;
  OverlayEntry? _overlayEntry;
  bool _isOpen = false;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _opacityAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _removeOverlay(immediate: true);
    _animController.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (!widget.enabled) return;
    if (_isOpen) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final size = renderBox.size;
    final offset = renderBox.localToGlobal(Offset.zero);
    final screen = MediaQuery.sizeOf(context);
    final overlay = Overlay.of(context, rootOverlay: true);

    const double menuWidth = 250.0;
    const double estHeight = 200.0;
    final spaceBelow = screen.height - (offset.dy + size.height) - 16;
    final openAbove = spaceBelow < estHeight && offset.dy > estHeight + 16;
    final alignLeft = offset.dx + size.width < menuWidth + 8;

    final slideAnim = Tween<Offset>(
      begin: Offset(0, openAbove ? 0.04 : -0.04),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );

    _overlayEntry = OverlayEntry(
      builder: (ctx) {
        final dark = PvTokens.isDark(ctx);
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: openAbove
                  ? (alignLeft ? Alignment.topLeft : Alignment.topRight)
                  : (alignLeft ? Alignment.bottomLeft : Alignment.bottomRight),
              followerAnchor: openAbove
                  ? (alignLeft ? Alignment.bottomLeft : Alignment.bottomRight)
                  : (alignLeft ? Alignment.topLeft : Alignment.topRight),
              offset: Offset(0, openAbove ? -8 : 8),
              child: Material(
                color: Colors.transparent,
                child: FadeTransition(
                  opacity: _opacityAnim,
                  child: SlideTransition(
                    position: slideAnim,
                    child: Container(
                      width: menuWidth,
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: PvTokens.panelBg(ctx),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: dark
                              ? AppShellTokens.darkPopoverBorder
                              : PvTokens.line(ctx),
                        ),
                        boxShadow: AppShellTokens.popoverShadow(dark),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'EXPORT',
                                  style: AppShellTokens.inter(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: PvTokens.muted(ctx),
                                  ),
                                ),
                                Text(
                                  '${widget.rowCount} rows',
                                  style: AppShellTokens.inter(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: PvTokens.muted(ctx),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _ExportMenuRow(
                            icon: Icons.picture_as_pdf_outlined,
                            iconBg: dark
                                ? PvTokens.redBgDark
                                : const Color(0xFFFEF2F2),
                            iconColor: dark
                                ? const Color(0xFFFCA5A5)
                                : const Color(0xFFDC2626),
                            title: 'PDF',
                            subtitle: 'Formatted report to share or print',
                            onTap: () {
                              _closeMenu();
                              widget.onExportPdf();
                            },
                          ),
                          _ExportMenuRow(
                            icon: Icons.table_chart_outlined,
                            iconBg: dark
                                ? PvTokens.greenBadgeDark
                                : const Color(0xFFECFDF5),
                            iconColor: dark
                                ? AppShellTokens.emeraldLightText
                                : const Color(0xFF047857),
                            title: 'Excel (.xlsx)',
                            subtitle: 'One sheet per section',
                            onTap: () {
                              _closeMenu();
                              widget.onExportExcel();
                            },
                          ),
                          _ExportMenuRow(
                            icon: Icons.description_outlined,
                            iconBg: dark
                                ? PvTokens.blueBgDark
                                : const Color(0xFFEFF6FF),
                            iconColor: dark
                                ? const Color(0xFF93C5FD)
                                : const Color(0xFF2563EB),
                            title: 'CSV',
                            subtitle: 'Plain data for any tool',
                            onTap: () {
                              _closeMenu();
                              widget.onExportCsv();
                            },
                          ),
                        ],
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
    setState(() => _isOpen = true);
    _animController.forward(from: 0);
  }

  Future<void> _closeMenu() async {
    if (!_isOpen) return;
    if (mounted) setState(() => _isOpen = false);
    if (!AppShellTokens.isTestEnvironment) {
      try {
        await _animController.reverse();
      } catch (_) {}
    }
    _removeOverlay(immediate: true);
  }

  void _removeOverlay({bool immediate = false}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (immediate) _isOpen = false;
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = _isOpen || _hovered
        ? (dark ? AppShellTokens.hoverBg(true) : const Color(0xFFF9FAFB))
        : PvTokens.panelBg(context);
    final border = _isOpen
        ? AppShellTokens.emerald
        : (_hovered && widget.enabled
            ? (dark ? const Color(0xFF3B4968) : const Color(0xFFD1D5DB))
            : PvTokens.line(context));
    final fg = widget.enabled ? PvTokens.ink(context) : PvTokens.muted(context);

    return CompositedTransformTarget(
      link: _layerLink,
      child: MouseRegion(
        cursor: widget.enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleMenu,
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.55,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: border,
                  width: _isOpen ? 1.3 : 1,
                ),
                boxShadow: _isOpen
                    ? [
                        BoxShadow(
                          color: PvTokens.greenBright.withValues(alpha: 0.16),
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.download_rounded, size: 15, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    'Export',
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: _isOpen
                          ? (dark
                              ? AppShellTokens.emeraldLightText
                              : PvTokens.green)
                          : PvTokens.muted(context),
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

class _ExportMenuRow extends StatefulWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ExportMenuRow({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_ExportMenuRow> createState() => _ExportMenuRowState();
}

class _ExportMenuRowState extends State<_ExportMenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: _hovered ? PvTokens.softBg(context) : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: widget.iconBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: Icon(
                  widget.icon,
                  size: 17,
                  color: widget.iconColor,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: PvTokens.ink(context),
                      ),
                    ),
                    Text(
                      widget.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w400,
                        color: PvTokens.muted(context),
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