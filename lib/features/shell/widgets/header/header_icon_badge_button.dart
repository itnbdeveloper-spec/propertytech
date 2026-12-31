import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Square-rounded `38x38` header action button (`.hbtn`) with an optional
/// numeric pill badge (`.hbadge`) and damped bell-ring animation.
class HeaderIconBadgeButton extends StatefulWidget {
  final IconData icon;
  final Widget? customIcon;
  final String tooltip;
  final VoidCallback? onPressed;
  final int badgeCount;
  final Color badgeColor;
  final bool isActive;
  final bool compact;
  final bool animateBellOnUnread;
  final double iconSize;
  final String? navigationKey;

  const HeaderIconBadgeButton({
    super.key,
    required this.icon,
    this.customIcon,
    required this.tooltip,
    required this.onPressed,
    this.badgeCount = 0,
    this.badgeColor = AppShellTokens.badgeRed,
    this.isActive = false,
    this.compact = false,
    this.animateBellOnUnread = false,
    this.iconSize = 19,
    this.navigationKey,
  });

  @override
  State<HeaderIconBadgeButton> createState() => _HeaderIconBadgeButtonState();
}

class _HeaderIconBadgeButtonState extends State<HeaderIconBadgeButton>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  late final AnimationController _bellController;
  Timer? _ringDelayTimer;
  int _ringCount = 0;

  @override
  void initState() {
    super.initState();
    _bellController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _bellController.addStatusListener((status) {
      if (status == AnimationStatus.completed && _ringCount < 1 && mounted) {
        _ringCount++;
        _bellController.forward(from: 0);
      }
    });
    if (widget.animateBellOnUnread && widget.badgeCount > 0) {
      _scheduleBellRing();
    }
  }

  @override
  void didUpdateWidget(covariant HeaderIconBadgeButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final navChanged = widget.navigationKey != oldWidget.navigationKey;
    final unreadIncreased = widget.badgeCount > oldWidget.badgeCount;
    if (widget.animateBellOnUnread &&
        widget.badgeCount > 0 &&
        (navChanged || unreadIncreased)) {
      _restartBellRing();
    } else if (widget.badgeCount == 0 && oldWidget.badgeCount > 0) {
      _ringDelayTimer?.cancel();
      _bellController.stop();
      _bellController.value = 0;
    }
  }

  void _restartBellRing() {
    _ringDelayTimer?.cancel();
    _bellController.stop();
    _bellController.value = 0;
    _ringCount = 0;
    _scheduleBellRing();
  }

  void _scheduleBellRing() {
    _ringDelayTimer?.cancel();
    _ringDelayTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _bellController.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _ringDelayTimer?.cancel();
    _bellController.dispose();
    super.dispose();
  }

  double _bellAngle(double t) {
    if (t <= 0 || t >= 1) return 0;
    // Matches @keyframes bellRing (1.1s ease .9s 2: 14deg, -12deg, 9deg, -6deg, 3deg, 0)
    const keys = [0.0, 0.15, 0.30, 0.45, 0.60, 0.75, 1.0];
    const degs = [0.0, 14.0, -12.0, 9.0, -6.0, 3.0, 0.0];
    for (var i = 0; i < keys.length - 1; i++) {
      if (t >= keys[i] && t <= keys[i + 1]) {
        final rawLocal = (t - keys[i]) / (keys[i + 1] - keys[i]);
        final local = Curves.ease.transform(rawLocal);
        final deg = degs[i] + (degs[i + 1] - degs[i]) * local;
        return deg * (math.pi / 180.0);
      }
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final size = widget.compact ? 36.0 : AppShellTokens.headerButtonSize;

    final Color bg;
    final Color border;
    final Color iconColor;

    if (widget.isActive) {
      bg = isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
      border = isDark
          ? AppShellTokens.emerald2.withValues(alpha: 0.45)
          : AppShellTokens.emeraldLine;
      iconColor = isDark
          ? AppShellTokens.emeraldLightText
          : AppShellTokens.emerald;
    } else if (_hovered) {
      bg = AppShellTokens.hoverBg(isDark);
      border = isDark
          ? AppShellTokens.darkPopoverBorder
          : AppShellTokens.lightHoverBorder;
      iconColor = AppShellTokens.textPrimary(isDark);
    } else {
      bg = isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightSurface;
      border = isDark ? AppShellTokens.darkTopbarBorder : AppShellTokens.lightLine;
      iconColor = AppShellTokens.textSecondary(isDark);
    }

    final badgeCutout =
        isDark ? AppShellTokens.darkTopbarGlass.withValues(alpha: 1.0) : AppShellTokens.lightSurface;

    Widget iconWidget = widget.customIcon ??
        Icon(
          widget.icon,
          size: widget.iconSize,
          color: iconColor,
        );

    if (widget.animateBellOnUnread) {
      iconWidget = AnimatedBuilder(
        animation: _bellController,
        builder: (context, child) {
          return Transform.rotate(
            angle: _bellAngle(_bellController.value),
            alignment: const Alignment(0, -0.8),
            child: child,
          );
        },
        child: iconWidget,
      );
    }

    final badgeText =
        widget.badgeCount > 99 ? '99+' : widget.badgeCount.toString();

    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(
                AppShellTokens.headerButtonRadius,
              ),
              child: InkWell(
                onTap: widget.onPressed,
                borderRadius: BorderRadius.circular(
                  AppShellTokens.headerButtonRadius,
                ),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  curve: Curves.easeOut,
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(
                      AppShellTokens.headerButtonRadius,
                    ),
                    border: Border.all(color: border, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: iconWidget,
                ),
              ),
            ),
            Positioned(
              top: -5,
              right: -5,
              child: IgnorePointer(
                child: AnimatedScale(
                  scale: widget.badgeCount > 0 ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOutBack,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: AppShellTokens.badgeMinSize,
                      minHeight: AppShellTokens.badgeMinSize,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: widget.badgeColor,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: badgeCutout, width: 2),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      badgeText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                        height: 1.05,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
