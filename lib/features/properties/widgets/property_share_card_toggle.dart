import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../models/property_model.dart';
import '../services/property_sharing_controller.dart';
import 'properties_ui/properties_tokens.dart';
import 'properties_ui/properties_widgets.dart';

/// Quick per-property ON/OFF control on property cards & table rows: whether this
/// property is visible to other Admins and their employees.
class PropertyShareCardToggle extends StatelessWidget {
  final PropertyModel property;
  final double bottomSpacing;

  const PropertyShareCardToggle({
    super.key,
    required this.property,
    this.bottomSpacing = 0,
  });

  @override
  Widget build(BuildContext context) {
    final sharing = PropertySharingController.instance;
    return ListenableBuilder(
      listenable: sharing,
      builder: (context, _) {
        sharing.ensureLoaded();
        if (!sharing.canToggleProperty(property)) return const SizedBox.shrink();

        final dark = PvTokens.isDark(context);
        final shared = sharing.isPropertyShared(property.id);
        final saving = sharing.isSavingProperty(property.id);
        final bg = shared
            ? (dark ? const Color(0xFF123A35) : const Color(0xFFF0FDF4))
            : (dark ? const Color(0xFF1A2440) : const Color(0xFFF9FAFB));
        final border = shared
            ? (dark ? const Color(0xFF1F5A4C) : const Color(0xFF86EFAC))
            : (dark ? const Color(0xFF2A3655) : const Color(0xFFE5E7EB));
        final color = shared
            ? (dark ? const Color(0xFF6EE7B7) : const Color(0xFF15803D))
            : (dark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280));
        final trackColor = shared
            ? const Color(0xFF2F9E6B)
            : (dark ? const Color(0xFF334155) : const Color(0xFFD1D5DB));

        Future<void> toggle() async {
          if (saving) return;
          final nextValue = !shared;
          final ok = await sharing.setPropertyShared(property.id, nextValue);
          if (!context.mounted) return;
          showPvToast(
            context,
            ok
                ? (nextValue
                    ? 'Property is now visible to other Admins.'
                    : 'Property is now hidden from other Admins.')
                : 'Could not update property visibility. Please try again.',
            isError: !ok,
          );
        }

        return Padding(
          padding: EdgeInsets.only(bottom: bottomSpacing),
          child: Tooltip(
            message: 'Share with Others in Network',
            child: Semantics(
              toggled: shared,
              button: true,
              label: 'Share with Others in Network',
              child: MouseRegion(
                cursor: saving
                    ? SystemMouseCursors.wait
                    : SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: toggle,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    height: 32,
                    padding: const EdgeInsets.only(left: 10, right: 5),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: border, width: 1.2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          shared
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 14,
                          color: color,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Share with Others in Network',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: color,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnimatedContainer(
                          key: ValueKey('share-network-switch-${property.id}'),
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          width: 34,
                          height: 20,
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: trackColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: AnimatedAlign(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            alignment: shared
                                ? Alignment.centerRight
                                : Alignment.centerLeft,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x33000000),
                                    blurRadius: 3,
                                    offset: Offset(0, 1),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
