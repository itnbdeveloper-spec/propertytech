import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Coordinates mutual exclusion between header dropdown menus (`.hdd`).
///
/// Only one header menu ID can be open at a time; setting another ID
/// automatically closes the previous one.
class HeaderMenuCoordinator extends ValueNotifier<String?> {
  HeaderMenuCoordinator() : super(null);

  bool isOpen(String id) => value == id;

  void open(String id) {
    if (value != id) value = id;
  }

  void close([String? id]) {
    if (id == null || value == id) {
      value = null;
    }
  }

  void toggle(String id) {
    value = value == id ? null : id;
  }
}

/// Anchored popover container matching `.hdd-pop` (`14px` radius, `160ms`
/// fade + slide + scale animation, non-blocking `TapRegion` outside-tap
/// dismiss, and `Esc` dismiss).
class HeaderPopoverAnchor extends StatefulWidget {
  final String menuId;
  final HeaderMenuCoordinator? coordinator;
  final Alignment targetAnchor;
  final Alignment followerAnchor;
  final Offset offset;
  final double width;
  final Widget Function(BuildContext context, bool isOpen, VoidCallback toggle)
      triggerBuilder;
  final Widget Function(BuildContext context, VoidCallback close)
      popoverBuilder;

  const HeaderPopoverAnchor({
    super.key,
    required this.menuId,
    this.coordinator,
    this.targetAnchor = Alignment.bottomRight,
    this.followerAnchor = Alignment.topRight,
    this.offset = const Offset(0, 10),
    required this.width,
    required this.triggerBuilder,
    required this.popoverBuilder,
  });

  @override
  State<HeaderPopoverAnchor> createState() => _HeaderPopoverAnchorState();
}

class _HeaderPopoverAnchorState extends State<HeaderPopoverAnchor>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _overlayController = OverlayPortalController();
  final GlobalKey _triggerKey = GlobalKey();
  late final AnimationController _animController;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  late final Animation<Offset> _slide;
  bool _localOpen = false;

  Object get _tapGroupId => _triggerKey;

  bool get _isOpen => widget.coordinator != null
      ? widget.coordinator!.isOpen(widget.menuId)
      : _localOpen;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    final curved = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    _opacity = curved;
    _scale = Tween<double>(begin: 0.98, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.025),
      end: Offset.zero,
    ).animate(curved);
    widget.coordinator?.addListener(_onCoordinatorChanged);
  }

  @override
  void didUpdateWidget(covariant HeaderPopoverAnchor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coordinator != widget.coordinator) {
      oldWidget.coordinator?.removeListener(_onCoordinatorChanged);
      widget.coordinator?.addListener(_onCoordinatorChanged);
    }
  }

  void _onCoordinatorChanged() {
    if (!mounted) return;
    _syncOverlay(_isOpen);
  }

  void _syncOverlay(bool shouldOpen) {
    if (shouldOpen) {
      if (!_overlayController.isShowing) {
        _overlayController.show();
      }
      _animController.forward(from: 0);
    } else {
      if (_overlayController.isShowing) {
        _animController.reverse().then((_) {
          if (mounted && !_isOpen && _overlayController.isShowing) {
            _overlayController.hide();
          }
        });
      }
    }
    if (mounted) setState(() {});
  }

  void _toggle() {
    if (widget.coordinator != null) {
      widget.coordinator!.toggle(widget.menuId);
    } else {
      _localOpen = !_localOpen;
      _syncOverlay(_localOpen);
    }
  }

  void _close() {
    if (widget.coordinator != null) {
      widget.coordinator!.close(widget.menuId);
    } else if (_localOpen) {
      _localOpen = false;
      _syncOverlay(false);
    }
  }

  (double left, double top, double width) _computePlacement(
    BuildContext overlayContext,
  ) {
    final overlayBox =
        Overlay.of(overlayContext).context.findRenderObject() as RenderBox?;
    final triggerBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    final screenSize = overlayBox?.size ?? MediaQuery.sizeOf(overlayContext);
    final effectiveWidth = widget.width > screenSize.width - 16
        ? screenSize.width - 16
        : widget.width;

    if (triggerBox == null || overlayBox == null || !triggerBox.attached) {
      return (8.0, AppShellTokens.topBarHeight + 8.0, effectiveWidth);
    }

    final origin = triggerBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final targetPt =
        origin + widget.targetAnchor.alongSize(triggerBox.size) + widget.offset;
    final followerXRatio = (widget.followerAnchor.x + 1.0) / 2.0;
    final rawLeft = targetPt.dx - effectiveWidth * followerXRatio;
    final maxLeft = (screenSize.width - effectiveWidth - 8.0)
        .clamp(8.0, double.infinity);
    final clampedLeft = rawLeft.clamp(8.0, maxLeft);

    return (clampedLeft, targetPt.dy, effectiveWidth);
  }

  @override
  void dispose() {
    widget.coordinator?.removeListener(_onCoordinatorChanged);
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return TapRegion(
      groupId: _tapGroupId,
      child: KeyedSubtree(
        key: _triggerKey,
        child: OverlayPortal(
          controller: _overlayController,
          overlayChildBuilder: (overlayContext) {
            final (left, top, effectiveWidth) =
                _computePlacement(overlayContext);

            return Stack(
              children: [
                Positioned(
                  left: left,
                  top: top,
                  width: effectiveWidth,
                  child: CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.escape): _close,
                    },
                    child: TapRegion(
                      groupId: _tapGroupId,
                      onTapOutside: (_) => _close(),
                      child: FadeTransition(
                        opacity: _opacity,
                        child: SlideTransition(
                          position: _slide,
                          child: ScaleTransition(
                            scale: _scale,
                            alignment: widget.followerAnchor,
                            child: Material(
                              color: Colors.transparent,
                              child: AppShellTokens.applyHeaderTypography(
                                overlayContext,
                                Container(
                                  width: effectiveWidth,
                                  decoration: BoxDecoration(
                                    color: AppShellTokens.surface(isDark),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppShellTokens.border(isDark),
                                      width: 1,
                                    ),
                                    boxShadow:
                                        AppShellTokens.popoverShadow(isDark),
                                  ),
                                  child: widget.popoverBuilder(
                                    overlayContext,
                                    _close,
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
          child: widget.triggerBuilder(context, _isOpen, _toggle),
        ),
      ),
    );
  }
}
