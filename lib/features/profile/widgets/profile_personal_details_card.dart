import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/admin_action_gate.dart';
import '../../auth/models/user_model.dart';

/// Personal Details panel (`.panel`) matching `profile.html`, preserving
/// RBAC permission gates (`AdminActionBuilder` for name/mobile edits), inline
/// `'Cancel'` reset, `'Save changes'` persistence, and locked account info rows.
class ProfilePersonalDetailsCard extends StatefulWidget {
  final GlobalKey<FormState> formKey;
  final UserModel user;
  final TextEditingController fullNameController;
  final TextEditingController mobileController;
  final FocusNode? mobileFocusNode;
  final String formattedCreatedDate;
  final String managedByLabel;
  final bool isSaving;
  final bool justSaved;
  final bool Function(String action)? canAction;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  const ProfilePersonalDetailsCard({
    super.key,
    required this.formKey,
    required this.user,
    required this.fullNameController,
    required this.mobileController,
    this.mobileFocusNode,
    required this.formattedCreatedDate,
    required this.managedByLabel,
    required this.isSaving,
    required this.justSaved,
    this.canAction,
    required this.onCancel,
    required this.onSave,
  });

  @override
  State<ProfilePersonalDetailsCard> createState() =>
      _ProfilePersonalDetailsCardState();
}

class _ProfilePersonalDetailsCardState
    extends State<ProfilePersonalDetailsCard> {
  Widget _buildPermissionField({
    required String actionKey,
    required Widget Function(bool canEdit) builder,
  }) {
    if (widget.canAction != null) {
      return builder(widget.canAction!(actionKey));
    }
    return AdminActionBuilder(
      actionKey: actionKey,
      builder: (_, canEdit) => builder(canEdit),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = widget.user;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Form(
        key: widget.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header (.pf-ph)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: AppShellTokens.border(isDark)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppShellTokens.emeraldBgDark
                          : const Color(0xFFF0FDF4),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.person_outline_rounded,
                      size: 18,
                      color: isDark
                          ? AppShellTokens.emeraldLightText
                          : const Color(0xFF16A34A),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Personal Details',
                          style: AppShellTokens.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppShellTokens.textPrimary(isDark),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          'Update your display name and contact phone number',
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Body (.pf-bd)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final stacked = constraints.maxWidth < 600;
                      final nameField = _buildPermissionField(
                        actionKey: 'page.settings.profile.name',
                        builder: (canEdit) => _ProfileInputBox(
                          label: 'Full name *',
                          controller: widget.fullNameController,
                          icon: Icons.person_outline_rounded,
                          hintText: 'Enter your full name',
                          readOnly: !canEdit,
                          lockedTooltip: canEdit
                              ? null
                              : 'Name editing is disabled by Super Admin',
                          validator: (val) => val == null || val.trim().isEmpty
                              ? 'Full name required'
                              : null,
                        ),
                      );
                      final mobileField = _buildPermissionField(
                        actionKey: 'page.settings.profile.mobile',
                        builder: (canEdit) => _ProfileInputBox(
                          label: 'Mobile number',
                          controller: widget.mobileController,
                          focusNode: widget.mobileFocusNode,
                          icon: Icons.phone_outlined,
                          hintText: '+91 XXXXX XXXXX',
                          helperText: 'Used for OTP and lead alerts',
                          keyboardType: TextInputType.phone,
                          readOnly: !canEdit,
                          lockedTooltip: canEdit
                              ? null
                              : 'Mobile editing is disabled by Super Admin',
                        ),
                      );

                      if (stacked) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            nameField,
                            const SizedBox(height: 14),
                            mobileField,
                          ],
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: nameField),
                          const SizedBox(width: 14),
                          Expanded(child: mobileField),
                        ],
                      );
                    },
                  ),

                  const SizedBox(height: 16),

                  // ACCOUNT INFO (.pf-info)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'ACCOUNT INFO',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Managed by ${widget.managedByLabel}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppShellTokens.textMuted(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppShellTokens.darkInputFill
                          : AppShellTokens.lightBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppShellTokens.border(isDark)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _AccountInfoRow(
                          icon: Icons.mail_outline_rounded,
                          label: 'Email (system login)',
                          value: user.email,
                          locked: true,
                          isFirst: true,
                          isDark: isDark,
                        ),
                        _AccountInfoRow(
                          icon: Icons.shield_outlined,
                          label: 'System access role',
                          value: user.role,
                          locked: true,
                          isDark: isDark,
                        ),
                        _AccountInfoRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Registered on',
                          value: widget.formattedCreatedDate,
                          locked: false,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Footer (.pf-ft)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppShellTokens.border(isDark)),
                ),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stacked = constraints.maxWidth < 520;
                  final note = Text(
                    'Email and role are managed by ${widget.managedByLabel} support',
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                  );
                  final buttons = Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _SmallOutlinedButton(
                        label: 'Cancel',
                        isDark: isDark,
                        onTap: widget.isSaving ? null : widget.onCancel,
                      ),
                      _SmallSaveButton(
                        label: widget.justSaved ? '✓ Saved' : '✓ Save changes',
                        isLoading: widget.isSaving,
                        onTap: widget.isSaving ? null : widget.onSave,
                      ),
                    ],
                  );

                  if (stacked) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        note,
                        const SizedBox(height: 10),
                        Align(alignment: Alignment.centerRight, child: buttons),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: note),
                      const SizedBox(width: 12),
                      buttons,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileInputBox extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final IconData icon;
  final String hintText;
  final String? helperText;
  final TextInputType? keyboardType;
  final bool readOnly;
  final String? lockedTooltip;
  final String? Function(String?)? validator;

  const _ProfileInputBox({
    required this.label,
    required this.controller,
    this.focusNode,
    required this.icon,
    required this.hintText,
    this.helperText,
    this.keyboardType,
    required this.readOnly,
    this.lockedTooltip,
    this.validator,
  });

  @override
  State<_ProfileInputBox> createState() => _ProfileInputBoxState();
}

class _ProfileInputBoxState extends State<_ProfileInputBox> {
  late final FocusNode _focusNode;
  bool _ownsFocusNode = false;
  bool _focused = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode != null) {
      _focusNode = widget.focusNode!;
    } else {
      _focusNode = FocusNode();
      _ownsFocusNode = true;
    }
    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (mounted) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    if (_ownsFocusNode) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = _validationError != null;
    final borderColor = hasError
        ? AppShellTokens.danger
        : (_focused
              ? const Color(0xFF16A34A)
              : AppShellTokens.border(isDark));

    return FormField<String>(
      initialValue: widget.controller.text,
      validator: (val) {
        final msg = widget.validator?.call(widget.controller.text);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _validationError != msg) {
            setState(() => _validationError = msg);
          }
        });
        return msg;
      },
      builder: (fieldState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.label,
              style: AppShellTokens.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppShellTokens.darkInputFill
                    : AppShellTokens.lightSurface,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(color: borderColor),
                boxShadow: _focused
                    ? [
                        BoxShadow(
                          color: const Color(0xFF16A34A).withValues(alpha: 0.12),
                          blurRadius: 0,
                          spreadRadius: 3,
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    widget.icon,
                    size: 16,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focusNode,
                      readOnly: widget.readOnly,
                      keyboardType: widget.keyboardType,
                      onChanged: (value) {
                        fieldState.didChange(value);
                        if (_validationError != null) {
                          setState(() => _validationError = null);
                        }
                      },
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                      decoration: InputDecoration(
                        hintText: widget.hintText,
                        hintStyle: AppShellTokens.inter(
                          fontSize: 13.5,
                          color: AppShellTokens.textMuted(isDark),
                        ),
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                      ),
                    ),
                  ),
                  if (widget.readOnly && widget.lockedTooltip != null)
                    Tooltip(
                      message: widget.lockedTooltip!,
                      child: Icon(
                        Icons.lock_outline_rounded,
                        size: 15,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                ],
              ),
            ),
            if (hasError)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  _validationError!,
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    color: isDark
                        ? AppShellTokens.dangerLightText
                        : AppShellTokens.danger,
                  ),
                ),
              )
            else if (widget.helperText != null)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  widget.helperText!,
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _AccountInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool locked;
  final bool isFirst;
  final bool isDark;

  const _AccountInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.locked,
    this.isFirst = false,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final lockedBadge = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: AppShellTokens.softBg(isDark),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.lock_outline_rounded,
            size: 11,
            color: AppShellTokens.textSecondary(isDark),
          ),
          const SizedBox(width: 4),
          Text(
            'Locked',
            style: AppShellTokens.inter(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppShellTokens.textSecondary(isDark),
            ),
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        border: isFirst
            ? null
            : Border(top: BorderSide(color: AppShellTokens.border(isDark))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 340;
          if (isNarrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 15, color: AppShellTokens.textMuted(isDark)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          color: AppShellTokens.textSecondary(isDark),
                        ),
                      ),
                    ),
                    if (locked) ...[
                      const SizedBox(width: 8),
                      lockedBadge,
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: AppShellTokens.textMuted(isDark)),
              const SizedBox(width: 10),
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Flexible(
                      child: Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                    ),
                    if (locked) ...[
                      const SizedBox(width: 8),
                      lockedBadge,
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SmallOutlinedButton extends StatelessWidget {
  final String label;
  final bool isDark;
  final VoidCallback? onTap;

  const _SmallOutlinedButton({
    required this.label,
    required this.isDark,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: AppShellTokens.border(isDark)),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: AppShellTokens.inter(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
      ),
    );
  }
}

class _SmallSaveButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final VoidCallback? onTap;

  const _SmallSaveButton({
    required this.label,
    required this.isLoading,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF16A34A),
          borderRadius: BorderRadius.circular(7),
        ),
        alignment: Alignment.center,
        child: isLoading
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}
