import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';

/// Dark centered toast matching `.pkf-toast` in the PropKart settings reference.
///
/// The pill is only as wide as the message. Nothing is painted to its left or right.
VoidCallback? _dismissActiveSettingsToast;

void showSettingsToast(BuildContext context, String message) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  _dismissActiveSettingsToast?.call();

  late final OverlayEntry entry;
  var removed = false;

  void remove() {
    if (removed) return;
    removed = true;
    if (identical(_dismissActiveSettingsToast, remove)) {
      _dismissActiveSettingsToast = null;
    }
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (context) => _SettingsToastLayer(
      message: message,
      onDismissed: remove,
    ),
  );
  _dismissActiveSettingsToast = remove;
  overlay.insert(entry);
}

class _SettingsToastLayer extends StatefulWidget {
  const _SettingsToastLayer({
    required this.message,
    required this.onDismissed,
  });

  final String message;
  final VoidCallback onDismissed;

  @override
  State<_SettingsToastLayer> createState() => _SettingsToastLayerState();
}

class _SettingsToastLayerState extends State<_SettingsToastLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curve;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _curve = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.4),
      end: Offset.zero,
    ).animate(_curve);
    _play();
  }

  Future<void> _play() async {
    await _controller.forward();
    await Future<void>.delayed(const Duration(milliseconds: 2400));
    if (!mounted) return;
    await _controller.reverse();
    if (!mounted) return;
    widget.onDismissed();
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 28,
      child: IgnorePointer(
        child: Center(
          child: FadeTransition(
            opacity: _curve,
            child: SlideTransition(
              position: _slide,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF111827),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  child: Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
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
