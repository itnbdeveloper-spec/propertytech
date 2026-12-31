import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../../core/design_system/widgets/crm_network_image.dart';
import 'properties_tokens.dart';

/// Top header for Add / Edit Property matching `.nw-hd` in `add-property.html`.
class NwHeader extends StatelessWidget {
  final bool isEdit;
  final String? editCode;
  final bool isSavingDraft;
  final VoidCallback onBack;

  const NwHeader({
    super.key,
    required this.isEdit,
    this.editCode,
    required this.isSavingDraft,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final title = isEdit
        ? (editCode != null && editCode!.isNotEmpty
            ? 'Edit property · $editCode'
            : 'Edit property')
        : 'Add new property';
    final subtitle = isEdit
        ? 'Update any step — changes save when submitted'
        : 'Four steps · your draft saves automatically';

    return Row(
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: onBack,
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: PvTokens.panelBg(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PvTokens.line(context)),
              ),
              child: Icon(
                Icons.arrow_back_rounded,
                size: 18,
                color: PvTokens.ink(context),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppShellTokens.inter(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: PvTokens.ink(context),
                  letterSpacing: -0.3,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  color: PvTokens.muted(context),
                ),
              ),
            ],
          ),
        ),
        if (!isEdit)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFF10B981),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isSavingDraft ? 'Saving…' : 'Draft saved',
                style: AppShellTokens.inter(
                  fontSize: 12,
                  color: PvTokens.muted(context),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// 4-step wizard bar matching `.nw-steps` in `add-property.html`.
class NwStepBar extends StatelessWidget {
  final int currentStep;
  final List<bool> stepCompleted;
  final ValueChanged<int> onStepTap;

  const NwStepBar({
    super.key,
    required this.currentStep,
    required this.stepCompleted,
    required this.onStepTap,
  });

  static const _steps = [
    ('Basic', 'Type, status & media'),
    ('Location', 'City, area & address'),
    ('Price', 'Price, size & details'),
    ('Owner & Media', 'Contact & remarks'),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCol = constraints.maxWidth < 760;
        if (twoCol) {
          return Column(
            children: [
              Row(
                children: [
                  Expanded(child: _buildItem(context, 0)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildItem(context, 1)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _buildItem(context, 2)),
                  const SizedBox(width: 10),
                  Expanded(child: _buildItem(context, 3)),
                ],
              ),
            ],
          );
        }

        return Row(
          children: [
            for (int i = 0; i < _steps.length; i++) ...[
              Expanded(child: _buildItem(context, i)),
              if (i < _steps.length - 1) const SizedBox(width: 10),
            ],
          ],
        );
      },
    );
  }

  Widget _buildItem(BuildContext context, int index) {
    final active = currentStep == index;
    final done = !active &&
        (index < stepCompleted.length ? stepCompleted[index] : false);
    final info = _steps[index];
    final dark = PvTokens.isDark(context);

    final borderColor = active
        ? (dark ? const Color(0xFF059669) : const Color(0xFFA7F3D0))
        : PvTokens.line(context);
    final badgeBg = active
        ? const Color(0xFF10B981)
        : (done
            ? (dark ? const Color(0x2210B981) : const Color(0xFFECFDF5))
            : PvTokens.softBg(context));
    final badgeFg = active
        ? Colors.white
        : (done
            ? (dark ? const Color(0xFF34D399) : const Color(0xFF047857))
            : PvTokens.muted(context));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: () => onStepTap(index),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: PvTokens.panelBg(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 11, 12, 12),
                  child: Row(
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: badgeBg,
                          shape: BoxShape.circle,
                        ),
                        child: done
                            ? Icon(Icons.check_rounded, size: 14, color: badgeFg)
                            : Text(
                                '${index + 1}',
                                style: AppShellTokens.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: badgeFg,
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              info.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: PvTokens.ink(context),
                              ),
                            ),
                            Text(
                              info.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 11.5,
                                color: PvTokens.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    height: 3,
                    color: active ? const Color(0xFF10B981) : Colors.transparent,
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

/// Main form card container matching `.nw-card` in `add-property.html`.
class NwCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final EdgeInsetsGeometry? padding;

  const NwCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding ?? const EdgeInsets.fromLTRB(24, 22, 24, 24),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppShellTokens.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: PvTokens.ink(context),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              color: PvTokens.muted(context),
            ),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }
}

/// Section divider + colored icon badge header matching `.nw-grp` + `.nw-gh`.
class NwSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color iconColor;
  final Color iconBg;
  final Widget? trailing;

  const NwSectionHeader({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.iconColor = const Color(0xFF047857),
    this.iconBg = const Color(0xFFECFDF5),
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    return Container(
      padding: const EdgeInsets.only(top: 18),
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: PvTokens.line(context))),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: dark ? iconColor.withValues(alpha: 0.16) : iconBg,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                icon,
                size: 16,
                color: dark ? iconColor.withValues(alpha: 0.95) : iconColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppShellTokens.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: PvTokens.ink(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      color: PvTokens.muted(context),
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Field wrapper placing `.nw-l` label above input control.
class NwFieldShell extends StatelessWidget {
  final String label;
  final bool required;
  final String? hint;
  final Color? hintColor;
  final Widget child;
  final String? helperText;

  const NwFieldShell({
    super.key,
    required this.label,
    this.required = false,
    this.hint,
    this.hintColor,
    required this.child,
    this.helperText,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: RichText(
                text: TextSpan(
                  text: label,
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: PvTokens.ink2(context),
                  ),
                  children: [
                    if (required)
                      TextSpan(
                        text: ' *',
                        style: AppShellTokens.inter(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (hint != null && hint!.isNotEmpty) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  hint!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    color: hintColor ?? PvTokens.muted(context),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 7),
        child,
        if (helperText != null && helperText!.isNotEmpty) ...[
          const SizedBox(height: 5),
          Text(
            helperText!,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              color: PvTokens.muted(context),
            ),
          ),
        ],
      ],
    );
  }
}

/// Builds clean `.nw-in` [InputDecoration] for text inputs and dropdowns.
InputDecoration nwInputDecoration(
  BuildContext context, {
  String? hintText,
  String? prefixText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  bool enabled = true,
  bool multiline = false,
}) {
  final dark = PvTokens.isDark(context);
  return InputDecoration(
    hintText: hintText,
    hintStyle: AppShellTokens.inter(
      fontSize: 13.5,
      color: PvTokens.muted(context),
    ),
    prefixText: prefixText,
    prefixStyle: AppShellTokens.inter(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: PvTokens.muted(context),
    ),
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: enabled
        ? PvTokens.panelBg(context)
        : (dark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC)),
    isDense: true,
    contentPadding: EdgeInsets.symmetric(
      horizontal: 12,
      vertical: multiline ? 11 : 12,
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: PvTokens.line(context)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: PvTokens.line(context)),
    ),
    disabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: PvTokens.line(context)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(
        color: Color(0xFF34D399),
        width: 1.5,
      ),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFFCA5A5)),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.3),
    ),
  );
}

/// Option for [NwChipSelector].
class NwChipOption<T> {
  final T value;
  final String label;
  final bool deletable;

  const NwChipOption({
    required this.value,
    required this.label,
    this.deletable = true,
  });
}

/// Chip selector row matching `.nw-chips` / `.nw-chip` in `add-property.html`.
class NwChipSelector<T> extends StatelessWidget {
  final List<NwChipOption<T>> options;
  final T? selectedValue;
  final ValueChanged<T> onSelected;
  final VoidCallback? onAddTap;
  final ValueChanged<T>? onDeleteTap;
  final String addLabel;
  final String? emptyLabel;

  const NwChipSelector({
    super.key,
    required this.options,
    required this.selectedValue,
    required this.onSelected,
    this.onAddTap,
    this.onDeleteTap,
    this.addLabel = '+ Add',
    this.emptyLabel,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);

    if (options.isEmpty && onAddTap == null) {
      return Text(
        emptyLabel ?? 'No options available',
        style: AppShellTokens.inter(
          fontSize: 12.5,
          color: PvTokens.muted(context),
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final opt in options)
          _NwChipButton(
            label: opt.label,
            selected: opt.value == selectedValue,
            dark: dark,
            onTap: () => onSelected(opt.value),
            onDeleteTap: (onDeleteTap != null && opt.deletable)
                ? () => onDeleteTap!(opt.value)
                : null,
          ),
        if (onAddTap != null)
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: onAddTap,
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: dark
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1),
                    style: BorderStyle.solid,
                  ),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    addLabel,
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: PvTokens.muted(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _NwChipButton extends StatefulWidget {
  final String label;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;
  final VoidCallback? onDeleteTap;

  const _NwChipButton({
    required this.label,
    required this.selected,
    required this.dark,
    required this.onTap,
    this.onDeleteTap,
  });

  @override
  State<_NwChipButton> createState() => _NwChipButtonState();
}

class _NwChipButtonState extends State<_NwChipButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? (widget.dark ? const Color(0x1F10B981) : const Color(0xFFECFDF5))
        : PvTokens.panelBg(context);
    final border = widget.selected
        ? const Color(0xFF10B981)
        : (_hovered
            ? (widget.dark
                ? const Color(0xFF475569)
                : const Color(0xFFCBD5E1))
            : PvTokens.line(context));
    final textColor = widget.selected
        ? (widget.dark ? const Color(0xFF34D399) : const Color(0xFF047857))
        : PvTokens.ink2(context);

    final chip = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.onDeleteTap == null) return chip;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        chip,
        Positioned(
          top: -5,
          right: -5,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onDeleteTap,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: widget.dark ? const Color(0xFF1E293B) : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.dark
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1),
                    width: 1,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 2,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.close_rounded,
                  size: 10,
                  color: Color(0xFFEF4444),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Tick toggle button matching `.nw-tick` in `add-property.html`.
class NwTickButton extends StatelessWidget {
  final String label;
  final bool checked;
  final VoidCallback onTap;

  const NwTickButton({
    super.key,
    required this.label,
    required this.checked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final bg = checked
        ? (dark ? const Color(0x1F10B981) : const Color(0xFFECFDF5))
        : PvTokens.panelBg(context);
    final border = checked ? const Color(0xFF10B981) : PvTokens.line(context);
    final textColor = checked
        ? (dark ? const Color(0xFF34D399) : const Color(0xFF047857))
        : PvTokens.ink2(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          height: 38,
          padding: const EdgeInsets.fromLTRB(10, 0, 13, 0),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 130),
                width: 16,
                height: 16,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: checked ? const Color(0xFF10B981) : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(
                    color: checked
                        ? const Color(0xFF10B981)
                        : (dark
                            ? const Color(0xFF475569)
                            : const Color(0xFFCBD5E1)),
                    width: 1.5,
                  ),
                ),
                child: checked
                    ? const Icon(Icons.check_rounded,
                        size: 11, color: Colors.white)
                    : null,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: checked ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Admin visibility switch card matching `.nw-tgl` in `add-property.html`.
class NwShareAdminsCard extends StatelessWidget {
  final bool value;
  final bool isRent;
  final String? listingLabel;
  final ValueChanged<bool> onChanged;

  const NwShareAdminsCard({
    super.key,
    required this.value,
    required this.isRent,
    this.listingLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PvTokens.line(context)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: dark ? const Color(0x1F10B981) : const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              value
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 17,
              color: dark ? const Color(0xFF34D399) : const Color(0xFF047857),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Share this property with other admins',
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: PvTokens.ink(context),
                  ),
                ),
                Text(
                  'Visible to other admins only when ${(listingLabel != null && listingLabel!.trim().isNotEmpty) ? listingLabel!.trim() : (isRent ? 'Rent' : 'Re-Sale')} sharing is also enabled',
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    color: PvTokens.muted(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: () => onChanged(!value),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 36,
                height: 20,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: value
                      ? const Color(0xFF10B981)
                      : (dark
                          ? const Color(0xFF334061)
                          : const Color(0xFFD1D5DB)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  alignment:
                      value ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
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
        ],
      ),
    );
  }
}

/// Interactive map pin selector matching `.nw-map` in `add-property.html`.
class NwMapPinCard extends StatelessWidget {
  final double? latitude;
  final double? longitude;
  final MapController mapController;
  final ValueChanged<LatLng> onPinPicked;
  final VoidCallback onOpenExternalMaps;

  const NwMapPinCard({
    super.key,
    this.latitude,
    this.longitude,
    required this.mapController,
    required this.onPinPicked,
    required this.onOpenExternalMaps,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final hasPin = latitude != null &&
        longitude != null &&
        latitude != 0 &&
        longitude != 0;
    final center = hasPin
        ? LatLng(latitude!, longitude!)
        : const LatLng(23.0500, 72.5100);

    return NwFieldShell(
      label: 'Map pin',
      hint: hasPin
          ? 'Pinned at ${latitude!.toStringAsFixed(4)}, ${longitude!.toStringAsFixed(4)}'
          : 'optional · click the map to place a pin',
      child: Container(
        height: 230,
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF0F172A) : const Color(0xFFEEF2F1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: PvTokens.line(context)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            FlutterMap(
              mapController: mapController,
              options: MapOptions(
                initialCenter: center,
                initialZoom: hasPin ? 14 : 11.5,
                onTap: (_, point) => onPinPicked(point),
              ),
              children: [
                if (!AppShellTokens.isTestEnvironment)
                  TileLayer(
                    urlTemplate:
                        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
                    maxNativeZoom: 18,
                    userAgentPackageName: 'com.propkart.crm',
                    tileBuilder: dark ? darkModeTileBuilder : null,
                  ),
                if (hasPin)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: center,
                        width: 36,
                        height: 36,
                        alignment: Alignment.topCenter,
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: Color(0xFF10B981),
                          size: 36,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context).withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: PvTokens.line(context)),
                ),
                child: Text(
                  'Click on map to drop pin',
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    color: PvTokens.ink2(context),
                  ),
                ),
              ),
            ),
            Positioned(
              right: 10,
              top: 10,
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: GestureDetector(
                  onTap: onOpenExternalMaps,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: PvTokens.panelBg(context).withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: PvTokens.line(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.open_in_new_rounded,
                          size: 13,
                          color: PvTokens.ink(context),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Open Maps',
                          style: AppShellTokens.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: PvTokens.ink(context),
                          ),
                        ),
                      ],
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

/// Simple boolean checklist row model for [NwQualityChecklistCard].
class NwQualityCheck {
  final String label;
  final bool ok;

  const NwQualityCheck(this.label, this.ok);
}

/// Right-hand sticky live preview + listing quality sidebar matching `.nw-side`.
class NwRightSidebar extends StatelessWidget {
  final String title;
  final String areaName;
  final String cityName;
  final String listingTag;
  final String statusLabel;
  final String formattedPrice;
  final bool isRent;
  final bool isNegotiable;
  final String? coverImageUrl;
  final List<String> featureChips;
  final List<NwQualityCheck> checks;

  const NwRightSidebar({
    super.key,
    required this.title,
    required this.areaName,
    required this.cityName,
    required this.listingTag,
    required this.statusLabel,
    required this.formattedPrice,
    required this.isRent,
    required this.isNegotiable,
    this.coverImageUrl,
    required this.featureChips,
    required this.checks,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final passedCount = checks.where((c) => c.ok).length;
    final ratio = checks.isEmpty ? 0.0 : passedCount / checks.length;
    final locLine = [
      if (areaName.trim().isNotEmpty) areaName.trim() else 'Area',
      if (cityName.trim().isNotEmpty) cityName.trim() else 'City',
    ].join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Live Property Preview (.nw-pv)
        Container(
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PvTokens.line(context)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                height: 150,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0xFF1E293B), Color(0xFF334155)]
                        : const [Color(0xFFE2E8F0), Color(0xFFCBD5E1)],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (coverImageUrl != null && coverImageUrl!.isNotEmpty)
                      CrmNetworkImage(
                        url: coverImageUrl!,
                        fit: BoxFit.cover,
                        error: (_) => const SizedBox.shrink(),
                      )
                    else
                      Center(
                        child: Text(
                          'Cover photo appears here',
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            color: PvTokens.muted(context),
                          ),
                        ),
                      ),
                    Positioned(
                      left: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF047857),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          listingTag.toUpperCase(),
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: PvTokens.panelBg(context),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '● $statusLabel',
                          style: AppShellTokens.inter(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: dark
                                ? const Color(0xFF34D399)
                                : const Color(0xFF047857),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.trim().isNotEmpty ? title.trim() : 'Property name',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: title.trim().isNotEmpty
                            ? PvTokens.ink(context)
                            : PvTokens.muted(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      locLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: PvTokens.muted(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    RichText(
                      text: TextSpan(
                        text: formattedPrice.isNotEmpty
                            ? '₹$formattedPrice'
                            : '₹ —',
                        style: AppShellTokens.inter(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: formattedPrice.isNotEmpty
                              ? PvTokens.ink(context)
                              : PvTokens.muted(context),
                        ),
                        children: [
                          if (formattedPrice.isNotEmpty &&
                              (isRent || isNegotiable))
                            TextSpan(
                              text:
                                  '${isRent ? ' / month' : ''}${isNegotiable ? ' · negotiable' : ''}',
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: PvTokens.muted(context),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (featureChips.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final chip in featureChips)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: PvTokens.softBg(context),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                chip,
                                style: AppShellTokens.inter(
                                  fontSize: 11.5,
                                  color: PvTokens.ink2(context),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Listing Quality Card (.nw-chk)
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: PvTokens.panelBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: PvTokens.line(context)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Listing quality',
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.ink(context),
                    ),
                  ),
                  Text(
                    '$passedCount / ${checks.length}',
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: PvTokens.muted(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 5,
                  child: Stack(
                    children: [
                      Container(color: PvTokens.softBg(context)),
                      FractionallySizedBox(
                        widthFactor: math.max(0.0, math.min(1.0, ratio)),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 240),
                          color: const Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              for (final chk in checks)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: chk.ok
                              ? const Color(0xFF10B981)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: chk.ok
                                ? const Color(0xFF10B981)
                                : PvTokens.line(context),
                            width: 1.5,
                          ),
                        ),
                        child: chk.ok
                            ? const Icon(Icons.check_rounded,
                                size: 10, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          chk.label,
                          style: AppShellTokens.inter(
                            fontSize: 12.5,
                            color: chk.ok
                                ? PvTokens.ink(context)
                                : PvTokens.muted(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bottom sticky wizard bar matching `.nw-foot` in `add-property.html`.
class NwBottomBar extends StatelessWidget {
  final int currentStep;
  final bool isEdit;
  final bool isSubmitting;
  final bool draftJustSaved;
  final VoidCallback onCancel;
  final VoidCallback onBack;
  final VoidCallback? onSaveDraft;
  final VoidCallback onNextOrSubmit;
  final VoidCallback? onSaveChangesNow;

  const NwBottomBar({
    super.key,
    required this.currentStep,
    required this.isEdit,
    required this.isSubmitting,
    required this.draftJustSaved,
    required this.onCancel,
    required this.onBack,
    this.onSaveDraft,
    required this.onNextOrSubmit,
    this.onSaveChangesNow,
  });

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    final screenW = MediaQuery.sizeOf(context).width;
    final compact = screenW < 640;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 14 : 28,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: PvTokens.panelBg(context)
            .withValues(alpha: dark ? 0.94 : 0.96),
        border: Border(top: BorderSide(color: PvTokens.line(context))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Row(
            children: [
              _FootButton(
                label: 'Cancel',
                onTap: onCancel,
              ),
              const Spacer(),
              if (!compact) ...[
                Text(
                  'Step ${currentStep + 1} of 4',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: PvTokens.muted(context),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              if (currentStep > 0) ...[
                _FootButton(
                  label: 'Back',
                  onTap: onBack,
                ),
                const SizedBox(width: 8),
              ],
              if (!isEdit && onSaveDraft != null) ...[
                _FootButton(
                  label: draftJustSaved ? 'Saved ✓' : 'Save draft',
                  onTap: onSaveDraft!,
                ),
                const SizedBox(width: 8),
              ],
              if (isEdit && currentStep < 3 && onSaveChangesNow != null) ...[
                _FootButton(
                  label: 'Save Changes',
                  onTap: onSaveChangesNow!,
                ),
                const SizedBox(width: 8),
              ],
              _FootButton(
                label: currentStep < 3
                    ? 'Next'
                    : (isEdit ? 'Save Changes' : 'Add property'),
                primary: true,
                loading: isSubmitting,
                onTap: isSubmitting ? null : onNextOrSubmit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FootButton extends StatelessWidget {
  final String label;
  final bool primary;
  final bool loading;
  final VoidCallback? onTap;

  const _FootButton({
    required this.label,
    this.primary = false,
    this.loading = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bg = primary ? const Color(0xFF047857) : PvTokens.panelBg(context);
    final border = primary ? const Color(0xFF047857) : PvTokens.line(context);
    final fg = primary ? Colors.white : PvTokens.ink(context);

    return MouseRegion(
      cursor: onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border),
            boxShadow: primary
                ? [
                    BoxShadow(
                      color: const Color(0xFF047857).withValues(alpha: 0.35),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: loading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  label,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
        ),
      ),
    );
  }
}

/// Option item for [NwDropdownField].
class NwDropdownOption<T> {
  final T value;
  final String label;

  const NwDropdownOption({required this.value, required this.label});
}

/// PropKart unified dropdown toggle matching `.nw-in` + `.pkd-pop` in
/// `add-property.html` / `assets/dropdown.css` / `assets/dropdown.js`.
class NwDropdownField<T> extends StatefulWidget {
  final T? value;
  final List<NwDropdownOption<T>> options;
  final ValueChanged<T?> onChanged;
  final String hintText;
  final FormFieldValidator<T>? validator;
  final bool enabled;
  final bool? showSearch;

  const NwDropdownField({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hintText = 'Select',
    this.validator,
    this.enabled = true,
    this.showSearch,
  });

  @override
  State<NwDropdownField<T>> createState() => _NwDropdownFieldState<T>();
}

class _NwDropdownFieldState<T> extends State<NwDropdownField<T>>
    with SingleTickerProviderStateMixin {
  final GlobalKey _triggerKey = GlobalKey();
  final GlobalKey<FormFieldState<T>> _fieldKey = GlobalKey<FormFieldState<T>>();
  final TextEditingController _searchController = TextEditingController();
  late final AnimationController _animController;
  OverlayEntry? _overlayEntry;
  bool _hovered = false;
  bool _isOpen = false;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
    );
  }

  @override
  void didUpdateWidget(covariant NwDropdownField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _fieldKey.currentState?.didChange(widget.value);
      });
    }
    if (_isOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _removeOverlay();
    _animController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _close({bool immediate = false}) {
    if (!_isOpen && _overlayEntry == null) return;
    if (mounted) {
      setState(() {
        _isOpen = false;
        _searchQuery = '';
      });
    } else {
      _isOpen = false;
    }
    _searchController.clear();
    if (immediate) {
      _animController.reset();
      _removeOverlay();
      return;
    }
    _animController.reverse().whenComplete(() {
      _removeOverlay();
    });
  }

  void _toggle() {
    if (!widget.enabled) return;
    if (_isOpen) {
      _close();
    } else {
      _open();
    }
  }

  void _open() {
    final renderBox =
        _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _removeOverlay();
    final triggerOffset = renderBox.localToGlobal(Offset.zero);
    final triggerSize = renderBox.size;
    final screenSize = MediaQuery.sizeOf(context);
    final showSearch = widget.showSearch ?? widget.options.length > 8;

    const double maxListHeight = 250;
    final double searchBarHeight = showSearch ? 44 : 0;
    final double estHeight = math.min(
      maxListHeight + searchBarHeight + 16,
      (widget.options.length * 38.0) + searchBarHeight + 16,
    );
    final double spaceBelow =
        screenSize.height - (triggerOffset.dy + triggerSize.height);
    final double spaceAbove = triggerOffset.dy;
    final bool flipUp = spaceBelow < estHeight + 12 && spaceAbove > spaceBelow;

    final double popupWidth = math.min(
      math.max(triggerSize.width, 180.0),
      math.min(360.0, screenSize.width - 16),
    );
    final double left = triggerOffset.dx.clamp(
      8.0,
      math.max(8.0, screenSize.width - popupWidth - 8.0),
    );

    _searchQuery = '';
    _searchController.clear();

    _overlayEntry = OverlayEntry(
      builder: (overlayCtx) {
        final dark = PvTokens.isDark(context);
        final q = _searchQuery.trim().toLowerCase();
        final filtered = q.isEmpty
            ? widget.options
            : widget.options
                .where((o) => o.label.toLowerCase().contains(q))
                .toList();

        final slideTween = Tween<Offset>(
          begin: Offset(0, flipUp ? 0.03 : -0.03),
          end: Offset.zero,
        );
        final scaleTween = Tween<double>(begin: 0.98, end: 1.0);
        final curved = CurvedAnimation(
          parent: _animController,
          curve: Curves.easeOut,
        );

        final double? topPos =
            flipUp ? null : triggerOffset.dy + triggerSize.height + 6;
        final double? bottomPos =
            flipUp ? (screenSize.height - triggerOffset.dy + 6) : null;
        final double maxAvailHeight = math.max(
          140.0,
          (flipUp ? spaceAbove : spaceBelow) - 18.0,
        );

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: () => _close(),
                child: const SizedBox.expand(),
              ),
            ),
            Positioned(
              left: left,
              top: topPos,
              bottom: bottomPos,
              width: popupWidth,
              child: Material(
                color: Colors.transparent,
                child: FadeTransition(
                  opacity: curved,
                  child: SlideTransition(
                    position: slideTween.animate(curved),
                    child: ScaleTransition(
                      scale: scaleTween.animate(curved),
                      alignment: flipUp
                          ? Alignment.bottomCenter
                          : Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.min(320.0, maxAvailHeight),
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: dark
                                ? const Color(0xFF131B33)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: dark
                                  ? const Color(0xFF24304F)
                                  : PvTokens.line(context),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: dark ? 0.45 : 0.22),
                                blurRadius: 36,
                                spreadRadius: -10,
                                offset: const Offset(0, 14),
                              ),
                              BoxShadow(
                                color: const Color(0xFF0F172A)
                                    .withValues(alpha: 0.06),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showSearch)
                                Container(
                                  height: 36,
                                  margin: const EdgeInsets.only(bottom: 6),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  decoration: BoxDecoration(
                                    color: dark
                                        ? const Color(0xFF0F1629)
                                        : const Color(0xFFF9FAFB),
                                    borderRadius: BorderRadius.circular(9),
                                    border: Border.all(
                                      color: PvTokens.line(context),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.search_rounded,
                                        size: 15,
                                        color: PvTokens.muted(context),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: TextField(
                                          controller: _searchController,
                                          autofocus: true,
                                          style: AppShellTokens.inter(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: PvTokens.ink(context),
                                          ),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            contentPadding: EdgeInsets.zero,
                                            hintText: 'Search…',
                                            hintStyle: AppShellTokens.inter(
                                              fontSize: 13,
                                              color: PvTokens.muted(context),
                                            ),
                                          ),
                                          onChanged: (val) {
                                            _searchQuery = val;
                                            _overlayEntry?.markNeedsBuild();
                                          },
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              Flexible(
                                child: filtered.isEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 14, horizontal: 10),
                                        child: Text(
                                          'No match for “$_searchQuery”',
                                          textAlign: TextAlign.center,
                                          style: AppShellTokens.inter(
                                            fontSize: 12.5,
                                            color: PvTokens.muted(context),
                                          ),
                                        ),
                                      )
                                    : ListView.builder(
                                        padding: EdgeInsets.zero,
                                        shrinkWrap: true,
                                        itemCount: filtered.length,
                                        itemBuilder: (_, idx) {
                                          final opt = filtered[idx];
                                          final selected =
                                              opt.value == widget.value;
                                          return _NwDropdownOptionRow(
                                            label: opt.label,
                                            selected: selected,
                                            dark: dark,
                                            onTap: () {
                                              _fieldKey.currentState
                                                  ?.didChange(opt.value);
                                              widget.onChanged(opt.value);
                                              _close();
                                            },
                                          );
                                        },
                                      ),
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
          ],
        );
      },
    );

    overlay.insert(_overlayEntry!);
    setState(() => _isOpen = true);
    _animController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final dark = PvTokens.isDark(context);
    NwDropdownOption<T>? matched;
    for (final opt in widget.options) {
      if (opt.value == widget.value) {
        matched = opt;
        break;
      }
    }
    final bool isPlaceholder =
        matched == null || matched.value == null;
    final String displayLabel = matched?.label ?? widget.hintText;

    return FormField<T>(
      key: _fieldKey,
      initialValue: widget.value,
      validator: widget.validator,
      builder: (fieldState) {
        final hasError = fieldState.hasError;
        final borderColor = hasError
            ? const Color(0xFFFCA5A5)
            : (_isOpen
                ? const Color(0xFF34D399)
                : (_hovered
                    ? (dark
                        ? const Color(0xFF475569)
                        : const Color(0xFFCBD5E1))
                    : PvTokens.line(context)));

        final List<BoxShadow>? focusShadow = hasError
            ? [
                BoxShadow(
                  color: const Color(0xFFEF4444).withValues(alpha: 0.08),
                  spreadRadius: 3,
                ),
              ]
            : (_isOpen
                ? [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.12),
                      spreadRadius: 3,
                    ),
                  ]
                : null);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            MouseRegion(
              cursor: widget.enabled
                  ? SystemMouseCursors.click
                  : SystemMouseCursors.basic,
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: GestureDetector(
                key: _triggerKey,
                onTap: _toggle,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: widget.enabled
                        ? PvTokens.panelBg(context)
                        : (dark
                            ? const Color(0xFF0F172A)
                            : const Color(0xFFF8FAFC)),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: borderColor,
                      width: _isOpen ? 1.4 : 1.0,
                    ),
                    boxShadow: focusShadow,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            fontSize: 13.5,
                            fontWeight: isPlaceholder
                                ? FontWeight.w500
                                : FontWeight.w500,
                            color: isPlaceholder
                                ? PvTokens.muted(context)
                                : PvTokens.ink(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      AnimatedRotation(
                        turns: _isOpen ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 200),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: _isOpen
                              ? const Color(0xFF10B981)
                              : PvTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (hasError && fieldState.errorText != null) ...[
              const SizedBox(height: 5),
              Text(
                fieldState.errorText!,
                style: AppShellTokens.inter(
                  fontSize: 11.5,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _NwDropdownOptionRow extends StatefulWidget {
  final String label;
  final bool selected;
  final bool dark;
  final VoidCallback onTap;

  const _NwDropdownOptionRow({
    required this.label,
    required this.selected,
    required this.dark,
    required this.onTap,
  });

  @override
  State<_NwDropdownOptionRow> createState() => _NwDropdownOptionRowState();
}

class _NwDropdownOptionRowState extends State<_NwDropdownOptionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    if (widget.selected && _hovered) {
      bg = widget.dark
          ? const Color(0x3310B981)
          : const Color(0xFFD1FAE5);
    } else if (widget.selected) {
      bg = widget.dark
          ? const Color(0x2210B981)
          : const Color(0xFFECFDF5);
    } else if (_hovered) {
      bg = widget.dark
          ? const Color(0xFF1C2644)
          : const Color(0xFFF9FAFB);
    } else {
      bg = Colors.transparent;
    }

    final Color textColor = widget.selected
        ? (widget.dark ? const Color(0xFF34D399) : const Color(0xFF047857))
        : (_hovered ? PvTokens.ink(context) : PvTokens.ink2(context));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight:
                        widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: textColor,
                  ),
                ),
              ),
              if (widget.selected) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: Color(0xFF10B981),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
