import 'package:flutter/material.dart';

/// Unified dark bottom-positioned pill SnackBar system for PropKart.
///
/// Provides [AppStatusSnackBar.show] / [AppStatusSnackBar.showWithMessenger]
/// for explicit calls and [PropKartScaffoldMessenger] to style all
/// `ScaffoldMessenger.of(context).showSnackBar(...)` calls globally.
class AppStatusSnackBar {
  static const Color kBackground = Color(0xFF0F172A);
  static const Color kSuccessAccent = Color(0xFF34D399);
  static const Color kWarningAccent = Color(0xFFFBBF24);
  static const Color kErrorAccent = Color(0xFFF87171);
  static const Duration kDefaultDuration = Duration(seconds: 4);

  /// Normalizes any [SnackBar] into the PropKart dark floating bottom pill
  /// with a 4-second auto-dismissal.
  static SnackBar normalize(BuildContext context, SnackBar snackBar) {
    final screenWidth = MediaQuery.maybeSizeOf(context)?.width ?? 1024;
    final horizontalMargin =
        screenWidth > 560 ? (screenWidth - 440) / 2 : 16.0;

    final accent = _inferAccent(snackBar.backgroundColor);
    final hasCustomIcon = snackBar.content is Row;
    final contentWidget = DefaultTextStyle.merge(
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        fontWeight: FontWeight.w500,
      ),
      child: hasCustomIcon
          ? IconTheme.merge(
              data: IconThemeData(color: accent, size: 17),
              child: snackBar.content,
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_inferIcon(accent), size: 17, color: accent),
                const SizedBox(width: 9),
                Expanded(child: snackBar.content),
              ],
            ),
    );

    return SnackBar(
      key: snackBar.key,
      behavior: SnackBarBehavior.floating,
      backgroundColor: kBackground,
      elevation: 10,
      duration: kDefaultDuration,
      margin: EdgeInsets.only(
        bottom: 22,
        left: horizontalMargin,
        right: horizontalMargin,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
      ),
      dismissDirection: snackBar.dismissDirection,
      action: snackBar.action != null
          ? SnackBarAction(
              label: snackBar.action!.label,
              textColor: kSuccessAccent,
              onPressed: snackBar.action!.onPressed,
            )
          : null,
      showCloseIcon: snackBar.showCloseIcon,
      closeIconColor: Colors.white70,
      onVisible: snackBar.onVisible,
      content: contentWidget,
    );
  }

  static Color _inferAccent(Color? bg) {
    if (bg == null || bg == kBackground || bg == const Color(0xFF111827)) {
      return kSuccessAccent;
    }
    final r = (bg.r * 255).round();
    final g = (bg.g * 255).round();
    final b = (bg.b * 255).round();
    // Red / error tones
    if (r > 180 && g < 110 && b < 110) return kErrorAccent;
    // Amber / orange / warning tones
    if (r > 190 && g >= 110 && g <= 210 && b < 100) return kWarningAccent;
    return kSuccessAccent;
  }

  static IconData _inferIcon(Color accent) {
    if (accent == kErrorAccent) return Icons.error_outline_rounded;
    if (accent == kWarningAccent) return Icons.warning_amber_rounded;
    return Icons.check_circle_outline_rounded;
  }

  static void showWithMessenger(
    ScaffoldMessengerState messenger, {
    required String message,
    bool isSuccess = true,
    bool isWarning = false,
    Color? backgroundColor,
    IconData? icon,
    Duration duration = kDefaultDuration,
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    messenger.hideCurrentSnackBar();

    final accent = isWarning
        ? kWarningAccent
        : (isSuccess ? kSuccessAccent : kErrorAccent);
    final iconData = icon ?? _inferIcon(accent);
    final screenWidth = MediaQuery.maybeSizeOf(messenger.context)?.width ?? 1024;
    final horizontalMargin =
        screenWidth > 560 ? (screenWidth - 440) / 2 : 16.0;

    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: kBackground,
        elevation: 10,
        margin: EdgeInsets.only(
          bottom: 22,
          left: horizontalMargin,
          right: horizontalMargin,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.10)),
        ),
        duration: duration,
        dismissDirection: DismissDirection.horizontal,
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(iconData, color: accent, size: 17),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 13.0,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        action: actionLabel != null && onAction != null
            ? SnackBarAction(
                label: actionLabel,
                textColor: kSuccessAccent,
                onPressed: onAction,
              )
            : null,
      ),
    );
  }

  static void show(
    BuildContext context, {
    required String message,
    bool isSuccess = true,
    bool isWarning = false,
    Color? backgroundColor,
    IconData? icon,
    Duration duration = kDefaultDuration,
    VoidCallback? onAction,
    String? actionLabel,
  }) {
    if (!context.mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    showWithMessenger(
      messenger,
      message: message,
      isSuccess: isSuccess,
      isWarning: isWarning,
      backgroundColor: backgroundColor,
      icon: icon,
      duration: duration,
      onAction: onAction,
      actionLabel: actionLabel,
    );
  }
}

/// Global [ScaffoldMessenger] wrapper that normalizes all [SnackBar]s
/// across the application into the unified PropKart dark bottom pill.
class PropKartScaffoldMessenger extends ScaffoldMessenger {
  const PropKartScaffoldMessenger({
    super.key,
    required super.child,
  });

  @override
  ScaffoldMessengerState createState() => _PropKartScaffoldMessengerState();
}

class _PropKartScaffoldMessengerState extends ScaffoldMessengerState {
  @override
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showSnackBar(
    SnackBar snackBar, {
    AnimationStyle? snackBarAnimationStyle,
  }) {
    super.hideCurrentSnackBar();
    final normalized = AppStatusSnackBar.normalize(context, snackBar);
    return super.showSnackBar(
      normalized,
      snackBarAnimationStyle: snackBarAnimationStyle ??
          AnimationStyle(
            duration: const Duration(milliseconds: 220),
            reverseDuration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
    );
  }
}
