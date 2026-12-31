import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../auth/models/user_model.dart';

/// Security panel (`.panel`) matching `profile.html`, combining inline
/// Two-Factor Authentication (2FA) setup/verification/disable with Password,
/// Auto-logout, and Active sessions controls.
class ProfileSecurityCard extends StatefulWidget {
  final UserModel user;
  final int autoLogoutHours;
  final bool showQrPanel;
  final String? mfaSecret;
  final String? mfaOtpAuthUrl;
  final bool mfaLoading;
  final String? mfaError;
  final VoidCallback onStartMfaSetup;
  final Future<void> Function(String code) onVerifyMfa;
  final VoidCallback onDisableMfa;
  final VoidCallback onChangePassword;
  final VoidCallback onEditAutoLogout;
  final Future<void> Function() onSignOutOthers;
  final bool canEditAutoLogout;
  final bool hasPendingPasswordRequest;

  const ProfileSecurityCard({
    super.key,
    required this.user,
    required this.autoLogoutHours,
    required this.showQrPanel,
    this.mfaSecret,
    this.mfaOtpAuthUrl,
    this.mfaLoading = false,
    this.mfaError,
    required this.onStartMfaSetup,
    required this.onVerifyMfa,
    required this.onDisableMfa,
    required this.onChangePassword,
    required this.onEditAutoLogout,
    required this.onSignOutOthers,
    required this.canEditAutoLogout,
    this.hasPendingPasswordRequest = false,
  });

  @override
  State<ProfileSecurityCard> createState() => _ProfileSecurityCardState();
}

class _ProfileSecurityCardState extends State<ProfileSecurityCard> {
  final TextEditingController _totpController = TextEditingController();
  bool _copiedSetupKey = false;
  bool _signedOutOthersDone = false;
  String? _localTotpError;

  @override
  void dispose() {
    _totpController.dispose();
    super.dispose();
  }

  String _formatSecretGroups(String secret) {
    final clean = secret.replaceAll(RegExp(r'\s+'), '');
    final buf = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(clean[i]);
    }
    return buf.toString();
  }

  Future<void> _submitCode() async {
    final code = _totpController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _localTotpError = 'Enter the 6-digit code from your app');
      return;
    }
    setState(() => _localTotpError = null);
    await widget.onVerifyMfa(code);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roleLower = widget.user.role.toLowerCase();
    final isPrivileged = roleLower == 'admin' || roleLower == 'super admin';
    final isEmployeeManaged = roleLower == 'sales' || roleLower == 'telecaller';
    final isEnabled = widget.user.mfaEnabled;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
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
                        ? const Color(0xFF2E2A22)
                        : AppShellTokens.amberBg,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.shield_outlined,
                    size: 18,
                    color: isDark
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFFD97706),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Security',
                        style: AppShellTokens.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'Protect your ${roleLower.isEmpty ? 'account' : '$roleLower account'}',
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
                if (isPrivileged)
                  _buildTwoFactorCard(isDark: isDark, isEnabled: isEnabled),
                if (isPrivileged) const SizedBox(height: 12),

                // Security action rows (.pf-sec)
                _SecurityRow(
                  icon: Icons.vpn_key_outlined,
                  title: 'Password',
                  subtitle: isEmployeeManaged
                      ? (widget.hasPendingPasswordRequest
                          ? 'Password change request pending admin approval'
                          : 'Request your administrator to update your sign-in password')
                      : 'Change the password you use to sign in',
                  actionLabel: isEmployeeManaged && widget.hasPendingPasswordRequest
                      ? 'Pending approval'
                      : 'Change password',
                  actionColor: isEmployeeManaged && widget.hasPendingPasswordRequest
                      ? (isDark
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFFD97706))
                      : null,
                  isFirst: !isPrivileged,
                  isDark: isDark,
                  onTap: widget.onChangePassword,
                ),
                _SecurityRow(
                  icon: Icons.schedule_rounded,
                  title: 'Auto-logout',
                  subtitle:
                      'Signed out after ${widget.autoLogoutHours} hours of inactivity · set in Lead Allocation',
                  actionLabel: widget.canEditAutoLogout ? 'Edit' : 'Settings',
                  isDark: isDark,
                  onTap: widget.onEditAutoLogout,
                ),
                _SecurityRow(
                  icon: Icons.desktop_windows_outlined,
                  title: 'Active sessions',
                  subtitle: 'Sign out of every other browser and device',
                  actionLabel:
                      _signedOutOthersDone ? 'Signed out ✓' : 'Sign out others',
                  actionColor: _signedOutOthersDone
                      ? (isDark
                            ? AppShellTokens.emeraldLightText
                            : const Color(0xFF16A34A))
                      : (isDark
                            ? AppShellTokens.dangerLightText
                            : AppShellTokens.danger),
                  isDark: isDark,
                  onTap: () async {
                    try {
                      await widget.onSignOutOthers();
                      if (mounted) {
                        setState(() => _signedOutOthersDone = true);
                      }
                    } catch (_) {
                      // Failure banner handled by parent callback.
                    }
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTwoFactorCard({
    required bool isDark,
    required bool isEnabled,
  }) {
    final bgColor = isEnabled
        ? (isDark ? AppShellTokens.emeraldBgDark2 : const Color(0xFFF0FDF4))
        : (isDark ? const Color(0xFF2B2415) : AppShellTokens.amberBg);
    final borderColor = isEnabled
        ? (isDark ? const Color(0xFF1F5A4C) : const Color(0xFFBBF7D0))
        : (isDark ? const Color(0xFF5A4A22) : const Color(0xFFFDE68A));
    final totpError = _localTotpError ?? widget.mfaError;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Two-factor authentication (2FA)',
                style: AppShellTokens.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: isEnabled
                      ? (isDark
                            ? AppShellTokens.emeraldBgDark
                            : AppShellTokens.emeraldBg)
                      : (isDark
                            ? AppShellTokens.dangerBgDark
                            : AppShellTokens.dangerBg),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  isEnabled ? 'On' : 'Off',
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: isEnabled
                        ? (isDark
                              ? AppShellTokens.emeraldLightText
                              : AppShellTokens.emerald)
                        : (isDark
                              ? AppShellTokens.dangerLightText
                              : AppShellTokens.danger),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Require a 6-digit code from an authenticator app every time you sign in.',
            style: AppShellTokens.inter(
              fontSize: 12.5,
              color: AppShellTokens.textSecondary(isDark),
            ),
          ),
          const SizedBox(height: 10),

          // 3 numbered steps (.pf-steps)
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked = constraints.maxWidth < 680;
              final stepCards = [
                _StepBox(
                  step: '1',
                  title: 'Install an app',
                  subtitle: 'e.g. Google or Microsoft Authenticator',
                  borderColor: borderColor,
                  isDark: isDark,
                ),
                _StepBox(
                  step: '2',
                  title: 'Scan the QR code',
                  subtitle: "We'll show it after you click Enable",
                  borderColor: borderColor,
                  isDark: isDark,
                ),
                _StepBox(
                  step: '3',
                  title: 'Enter the code',
                  subtitle: 'Confirm the 6-digit code to finish',
                  borderColor: borderColor,
                  isDark: isDark,
                ),
              ];
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < stepCards.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      stepCards[i],
                    ],
                  ],
                );
              }
              return IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < stepCards.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: stepCards[i]),
                    ],
                  ],
                ),
              );
            },
          ),

          // Inline QR & verification panel (.pf-qr)
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: (!isEnabled && widget.showQrPanel)
                ? Container(
                    margin: const EdgeInsets.only(top: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppShellTokens.darkPopoverSurface
                          : AppShellTokens.lightSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 460;
                        final qrData = (widget.mfaOtpAuthUrl ?? '').isNotEmpty
                            ? widget.mfaOtpAuthUrl!
                            : 'otpauth://totp/PropKart:${widget.user.email}?secret=${widget.mfaSecret ?? 'JBSWY3DPEHPK3PXP'}&issuer=PropKart';
                        final qrBox = Container(
                          width: 128,
                          height: 128,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppShellTokens.border(isDark)),
                          ),
                          child: QrImageView(
                            data: qrData,
                            version: QrVersions.auto,
                            backgroundColor: Colors.white,
                          ),
                        );
                        final formattedSecret = _formatSecretGroups(
                          widget.mfaSecret ?? 'JBSWY3DPEHPK3PXP',
                        );
                        final verifyBlock = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Scan with your authenticator app',
                              style: AppShellTokens.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppShellTokens.textPrimary(isDark),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Then type the 6-digit code it shows.',
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                color: AppShellTokens.textSecondary(isDark),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  width: 132,
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppShellTokens.darkInputFill
                                        : AppShellTokens.lightSurface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: totpError != null
                                          ? AppShellTokens.danger
                                          : AppShellTokens.border(isDark),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: TextField(
                                    controller: _totpController,
                                    maxLength: 6,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    textAlign: TextAlign.center,
                                    onChanged: (_) {
                                      if (_localTotpError != null) {
                                        setState(() => _localTotpError = null);
                                      }
                                    },
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 4,
                                      color: AppShellTokens.textPrimary(isDark),
                                    ),
                                    decoration: InputDecoration(
                                      counterText: '',
                                      hintText: '000000',
                                      hintStyle: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 16,
                                        letterSpacing: 4,
                                        color: AppShellTokens.textMuted(isDark),
                                      ),
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      border: InputBorder.none,
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: widget.mfaLoading ? null : _submitCode,
                                  borderRadius: BorderRadius.circular(7),
                                  child: Container(
                                    height: 32,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF16A34A),
                                      borderRadius: BorderRadius.circular(7),
                                    ),
                                    alignment: Alignment.center,
                                    child: widget.mfaLoading
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            'Verify',
                                            style: AppShellTokens.inter(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                                            ),
                                          ),
                                  ),
                                ),
                              ],
                            ),
                            if (totpError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                totpError,
                                style: AppShellTokens.inter(
                                  fontSize: 12,
                                  color: isDark
                                      ? AppShellTokens.dangerLightText
                                      : AppShellTokens.danger,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  'Can’t scan? Enter this key:',
                                  style: AppShellTokens.inter(
                                    fontSize: 12,
                                    color: AppShellTokens.textMuted(isDark),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppShellTokens.darkInputFill
                                        : AppShellTokens.lightBg,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: AppShellTokens.border(isDark),
                                    ),
                                  ),
                                  child: SelectableText(
                                    formattedSecret,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1.4,
                                      color: AppShellTokens.textPrimary(isDark),
                                    ),
                                  ),
                                ),
                                InkWell(
                                  onTap: () async {
                                    await Clipboard.setData(
                                      ClipboardData(
                                        text: widget.mfaSecret ??
                                            'JBSWY3DPEHPK3PXP',
                                      ),
                                    );
                                    if (!mounted) return;
                                    setState(() => _copiedSetupKey = true);
                                    Future.delayed(
                                      const Duration(milliseconds: 1400),
                                      () {
                                        if (mounted) {
                                          setState(
                                            () => _copiedSetupKey = false,
                                          );
                                        }
                                      },
                                    );
                                  },
                                  child: Text(
                                    _copiedSetupKey ? 'Copied' : 'Copy',
                                    style: AppShellTokens.inter(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppShellTokens.emeraldLightText
                                          : AppShellTokens.emerald,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );

                        if (isNarrow) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              qrBox,
                              const SizedBox(height: 12),
                              verifyBlock,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            qrBox,
                            const SizedBox(width: 14),
                            Expanded(child: verifyBlock),
                          ],
                        );
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          // Action footer (.pf-2fa .act)
          const SizedBox(height: 12),
          if (isEnabled)
            Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '✓ 2FA is on. You’ll be asked for a code at every sign-in.',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppShellTokens.emeraldLightText
                        : AppShellTokens.emerald,
                  ),
                ),
                InkWell(
                  onTap: widget.mfaLoading ? null : widget.onDisableMfa,
                  child: Text(
                    'Disable 2FA',
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? AppShellTokens.dangerLightText
                          : AppShellTokens.danger,
                    ),
                  ),
                ),
              ],
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                InkWell(
                  onTap: widget.mfaLoading ? null : widget.onStartMfaSetup,
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    height: 30,
                    padding: const EdgeInsets.symmetric(horizontal: 11),
                    decoration: BoxDecoration(
                      color: const Color(0xFF16A34A),
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.mfaLoading)
                          const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        else
                          const Icon(
                            Icons.qr_code_2_rounded,
                            size: 15,
                            color: Colors.white,
                          ),
                        const SizedBox(width: 6),
                        Text(
                          'Enable 2FA',
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Text(
                  'Takes about 2 minutes · RFC 6238 TOTP',
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _StepBox extends StatelessWidget {
  final String step;
  final String title;
  final String subtitle;
  final Color borderColor;
  final bool isDark;

  const _StepBox({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.borderColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? AppShellTokens.darkPopoverSurface
            : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: borderColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: const Color(0xFFF59E0B),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  step,
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFFB45309),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: AppShellTokens.inter(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: AppShellTokens.inter(
              fontSize: 12,
              color: AppShellTokens.textSecondary(isDark),
            ),
          ),
        ],
      ),
    );
  }
}

class _SecurityRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String actionLabel;
  final Color? actionColor;
  final bool isFirst;
  final bool isDark;
  final VoidCallback onTap;

  const _SecurityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.actionLabel,
    this.actionColor,
    this.isFirst = false,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final linkColor = actionColor ??
        (isDark ? AppShellTokens.emeraldLightText : const Color(0xFF16A34A));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: isFirst
            ? null
            : Border(top: BorderSide(color: AppShellTokens.softBg(isDark))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: AppShellTokens.textSecondary(isDark)),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 2,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  title,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                Text(
                  subtitle,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                actionLabel,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: linkColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
