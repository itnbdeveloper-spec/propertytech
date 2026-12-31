import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../shell/widgets/header/header_icons.dart';

/// Header field for AI Search (`.ais-box`).
///
/// Features a 3-stop flowing gradient border on focus, twinkling sparkle chip,
/// rotating typewriter prompt when idle, platform-aware `Ctrl K` / `⌘K` badge,
/// clear button, and gradient submit arrow (`#aisGo`).
class AiSearchField extends StatefulWidget {
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onOpened;
  final VoidCallback? onClear;
  final bool dense;
  final bool autofocus;
  final Object? tapGroupId;

  const AiSearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onOpened,
    this.onClear,
    this.dense = false,
    this.autofocus = false,
    this.tapGroupId,
  });

  static const placeholder = 'Search or ask anything in PropKart…';
  static const radius = AppShellTokens.aiSearchRadius;

  @override
  State<AiSearchField> createState() => _AiSearchFieldState();
}

class _AiSearchFieldState extends State<AiSearchField>
    with TickerProviderStateMixin {
  static const List<String> _hints = [
    'Try “2 BHK in Gota under ₹25k”',
    'Ask “Who has follow-ups today?”',
    'Ask “Which area has the most demand?”',
    'Search a lead, property or locality',
  ];

  late final AnimationController _borderFlowController;
  late final AnimationController _twinkleController;
  late final AnimationController _caretController;
  TextEditingController? _ownedController;
  FocusNode? _ownedFocusNode;
  Timer? _typeTimer;
  int _hintIndex = 0;
  int _charIndex = 0;
  bool _deleting = false;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_ownedController ??= TextEditingController());

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_ownedFocusNode ??= FocusNode());

  bool get _hasText => _effectiveController.text.isNotEmpty;
  bool get _focused => _effectiveFocusNode.hasFocus;

  static bool get _isApplePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  void initState() {
    super.initState();
    _borderFlowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _twinkleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
    _caretController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _effectiveFocusNode.addListener(_onFocusChanged);
    _effectiveController.addListener(_onTextChanged);

    if (_focused) {
      _borderFlowController.repeat();
    } else if (!widget.dense && !_hasText) {
      _caretController.repeat();
    }
    if (!widget.dense) {
      _scheduleNextTypeTick(const Duration(milliseconds: 45));
    }
  }

  @override
  void didUpdateWidget(covariant AiSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)
          ?.removeListener(_onFocusChanged);
      _effectiveFocusNode.addListener(_onFocusChanged);
      _onFocusChanged();
    }
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownedController)
          ?.removeListener(_onTextChanged);
      _effectiveController.addListener(_onTextChanged);
    }
  }

  void _syncCaretAnimation() {
    final shouldShowCaret = !_focused && !_hasText && !widget.dense;
    if (shouldShowCaret) {
      if (!_caretController.isAnimating) {
        _caretController.repeat();
      }
    } else {
      if (_caretController.isAnimating) {
        _caretController.stop();
      }
    }
  }

  void _onFocusChanged() {
    if (!mounted) return;
    if (_focused) {
      _borderFlowController.repeat();
    } else {
      _borderFlowController.stop();
    }
    _syncCaretAnimation();
    setState(() {});
  }

  void _onTextChanged() {
    if (!mounted) return;
    _syncCaretAnimation();
    setState(() {});
  }

  void _scheduleNextTypeTick(Duration delay) {
    _typeTimer?.cancel();
    _typeTimer = Timer(delay, _tickTypewriter);
  }

  void _tickTypewriter() {
    if (!mounted || widget.dense) return;
    if (_focused || _hasText) {
      _scheduleNextTypeTick(const Duration(milliseconds: 400));
      return;
    }

    final word = _hints[_hintIndex];
    if (!_deleting && _charIndex < word.length) {
      setState(() => _charIndex++);
      _scheduleNextTypeTick(const Duration(milliseconds: 45));
      return;
    }
    if (!_deleting) {
      _deleting = true;
      _scheduleNextTypeTick(const Duration(milliseconds: 1800));
      return;
    }
    if (_charIndex > 0) {
      setState(() => _charIndex--);
      _scheduleNextTypeTick(const Duration(milliseconds: 22));
      return;
    }
    _deleting = false;
    _hintIndex = (_hintIndex + 1) % _hints.length;
    _scheduleNextTypeTick(const Duration(milliseconds: 300));
  }

  @override
  void dispose() {
    _typeTimer?.cancel();
    (widget.focusNode ?? _ownedFocusNode)?.removeListener(_onFocusChanged);
    (widget.controller ?? _ownedController)?.removeListener(_onTextChanged);
    _ownedFocusNode?.dispose();
    _ownedController?.dispose();
    _borderFlowController.dispose();
    _twinkleController.dispose();
    _caretController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final hideChipLabel = widget.dense || screenWidth <= 900;
    final focused = _focused;
    final hasText = _hasText;
    final showTypewriter = !focused && !hasText && !widget.dense;

    final fill = isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightSurface;
    final textColor = AppShellTokens.textPrimary(isDark);
    final hintColor = isDark ? AppShellTokens.darkMuted : AppShellTokens.lightMuted2;
    final currentHint = _hints[_hintIndex].substring(
      0,
      _charIndex.clamp(0, _hints[_hintIndex].length),
    );

    final fieldBody = Semantics(
      textField: true,
      label: 'AI Search',
      child: AnimatedBuilder(
        animation: _borderFlowController,
        builder: (context, child) {
          final isVibrantBorder = focused || isDark;
          final flowOffset = focused ? _borderFlowController.value * 3.0 : 0.0;
          final borderGradient = LinearGradient(
            begin: Alignment(-1.0 + flowOffset, 0),
            end: Alignment(
              (isVibrantBorder ? 2.0 : 1.0) + flowOffset,
              0,
            ),
            tileMode: TileMode.repeated,
            colors: isVibrantBorder
                ? AppShellTokens.aiFocusBorderColors
                : AppShellTokens.aiIdleBorderColors,
            stops: isVibrantBorder
                ? const [0.0, 0.33, 0.67, 1.0]
                : const [0.0, 0.5, 1.0],
          );

          return AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            height: widget.dense
                ? AppShellTokens.aiSearchDenseHeight
                : AppShellTokens.aiSearchHeight,
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AiSearchField.radius),
              gradient: borderGradient,
              boxShadow: focused
                  ? [
                      BoxShadow(
                        color: AppShellTokens.emerald2.withValues(alpha: 0.10),
                        blurRadius: 0,
                        spreadRadius: 4,
                      ),
                      BoxShadow(
                        color: AppShellTokens.sky.withValues(
                          alpha: isDark ? 0.38 : 0.35,
                        ),
                        blurRadius: 24,
                        spreadRadius: -10,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : const [],
            ),
            child: child,
          );
        },
        child: Container(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(AiSearchField.radius - 1.5),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            children: [
              _AiSearchChip(
                showLabel: !hideChipLabel,
                dense: widget.dense,
                isDark: isDark,
                twinkleAnimation: _twinkleController,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    TextField(
                      controller: _effectiveController,
                      focusNode: _effectiveFocusNode,
                      onChanged: widget.onChanged,
                      onSubmitted: widget.onSubmitted,
                      onTap: widget.onOpened,
                      autofocus: widget.autofocus,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: textColor,
                      ),
                      decoration: InputDecoration(
                        hintText: AiSearchField.placeholder,
                        hintStyle: TextStyle(
                          color: showTypewriter ? Colors.transparent : hintColor,
                          fontSize: widget.dense ? 12.5 : 13.5,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                    if (showTypewriter)
                      IgnorePointer(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                currentHint,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: hintColor,
                                ),
                              ),
                            ),
                            AnimatedBuilder(
                              animation: _caretController,
                              builder: (context, child) => Opacity(
                                opacity: _caretController.value < 0.5 ? 1.0 : 0.0,
                                child: child,
                              ),
                              child: Container(
                                width: 1,
                                height: 14,
                                margin: const EdgeInsets.only(left: 2),
                                color: AppShellTokens.darkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              if (hasText) ...[
                const SizedBox(width: 6),
                _ClearSearchButton(
                  isDark: isDark,
                  onTap: () {
                    if (widget.onClear != null) {
                      widget.onClear!();
                    } else {
                      _effectiveController.clear();
                      widget.onChanged?.call('');
                    }
                  },
                ),
              ] else if (!focused && !hideChipLabel) ...[
                const SizedBox(width: 6),
                _ShortcutKeycap(
                  label: _isApplePlatform ? '⌘K' : 'Ctrl K',
                  isDark: isDark,
                ),
              ],
              const SizedBox(width: 8),
              _AiSubmitButton(
                active: hasText,
                onTap: () {
                  final q = _effectiveController.text.trim();
                  if (q.isNotEmpty) {
                    widget.onSubmitted?.call(q);
                  } else {
                    _effectiveFocusNode.requestFocus();
                    widget.onOpened?.call();
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.tapGroupId != null) {
      return TapRegion(groupId: widget.tapGroupId, child: fieldBody);
    }
    return fieldBody;
  }
}

class _AiSearchChip extends StatelessWidget {
  final bool showLabel;
  final bool dense;
  final bool isDark;
  final Animation<double> twinkleAnimation;

  const _AiSearchChip({
    required this.showLabel,
    required this.dense,
    required this.isDark,
    required this.twinkleAnimation,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28,
      padding: showLabel
          ? const EdgeInsets.fromLTRB(8, 0, 10, 0)
          : const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: isDark
              ? [
                  AppShellTokens.emeraldBgDark.withValues(alpha: 0.9),
                  const Color(0xFF16264A),
                  const Color(0xFF221F45),
                ]
              : AppShellTokens.aiChipLightBg,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: twinkleAnimation,
            builder: (context, child) {
              final wave = math.sin(twinkleAnimation.value * math.pi);
              final scale = 1.0 + (0.15 * wave);
              final angle = (12.0 * math.pi / 180.0) * wave;
              return Transform.rotate(
                angle: angle,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: const AiSparkleIcon(size: 15),
          ),
          if (showLabel) ...[
            const SizedBox(width: 6),
            ShaderMask(
              shaderCallback: (rect) => LinearGradient(
                colors: isDark
                    ? [
                        AppShellTokens.emeraldLightText,
                        const Color(0xFF38BDF8),
                        const Color(0xFFC4B5FD),
                      ]
                    : AppShellTokens.aiChipTextColors,
              ).createShader(rect),
              child: Text(
                'AI Search',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: dense ? 11 : 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClearSearchButton extends StatefulWidget {
  final bool isDark;
  final VoidCallback onTap;

  const _ClearSearchButton({required this.isDark, required this.onTap});

  @override
  State<_ClearSearchButton> createState() => _ClearSearchButtonState();
}

class _ClearSearchButtonState extends State<_ClearSearchButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Clear search',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.softBg(widget.isDark)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.close_rounded,
              size: 16,
              color: AppShellTokens.textMuted(widget.isDark),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShortcutKeycap extends StatelessWidget {
  final String label;
  final bool isDark;

  const _ShortcutKeycap({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppShellTokens.hoverBg(isDark),
        borderRadius: BorderRadius.circular(6),
        border: Border(
          top: BorderSide(color: AppShellTokens.border(isDark)),
          left: BorderSide(color: AppShellTokens.border(isDark)),
          right: BorderSide(color: AppShellTokens.border(isDark)),
          bottom: BorderSide(color: AppShellTokens.border(isDark), width: 2),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppShellTokens.textMuted(isDark),
        ),
      ),
    );
  }
}

class _AiSubmitButton extends StatefulWidget {
  final bool active;
  final VoidCallback onTap;

  const _AiSubmitButton({required this.active, required this.onTap});

  @override
  State<_AiSubmitButton> createState() => _AiSubmitButtonState();
}

class _AiSubmitButtonState extends State<_AiSubmitButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Ask AI',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _pressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 120),
            child: AnimatedOpacity(
              opacity: widget.active ? 1.0 : 0.35,
              duration: const Duration(milliseconds: 200),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppShellTokens.aiSparkleColors,
                    stops: const [0.0, 0.6, 1.0],
                  ),
                ),
                alignment: Alignment.center,
                child: const HeaderArrowRightIcon(
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
