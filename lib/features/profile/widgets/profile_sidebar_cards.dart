import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../auth/models/user_model.dart';

/// Right-column Organisation & workspace verification card (`.panel.pf-org`)
/// matching `profile.html` and supporting Super Admin, Admin, and Team roles.
class ProfileOrganisationCard extends StatefulWidget {
  final UserModel user;
  final String? loadedAdminName;
  final String? loadedAdminEmail;
  final String? loadedAdminRole;
  final bool isLoadingAdminInfo;

  const ProfileOrganisationCard({
    super.key,
    required this.user,
    this.loadedAdminName,
    this.loadedAdminEmail,
    this.loadedAdminRole,
    this.isLoadingAdminInfo = false,
  });

  @override
  State<ProfileOrganisationCard> createState() =>
      _ProfileOrganisationCardState();
}

class _ProfileOrganisationCardState extends State<ProfileOrganisationCard> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roleLower = widget.user.role.toLowerCase();
    final isSuperAdmin = roleLower == 'super admin';
    final isAdmin = roleLower == 'admin';

    final String heading = isSuperAdmin
        ? 'Account Hierarchy'
        : (isAdmin ? 'Organisation' : 'Assigned Administrator');
    final String subheading = isSuperAdmin
        ? 'Primary root administrator'
        : (isAdmin
              ? 'Your workspace provider'
              : 'Managed by your workspace admin');

    final String providerName = isSuperAdmin
        ? 'Primary Workspace Root'
        : (isAdmin
              ? (widget.user.organizationName?.trim().isNotEmpty == true
                    ? widget.user.organizationName!
                    : 'NB PropertyTech')
              : (widget.loadedAdminName?.trim().isNotEmpty == true
                    ? widget.loadedAdminName!
                    : 'Workspace Administrator'));

    final String providerBadge = isSuperAdmin
        ? 'Enterprise Root'
        : (isAdmin
              ? 'Platform provider'
              : (widget.loadedAdminRole ?? 'Admin'));

    final String supportEmail = (isAdmin || isSuperAdmin)
        ? 'broker-support@nbpropertytech.com'
        : (widget.loadedAdminEmail?.trim().isNotEmpty == true
              ? widget.loadedAdminEmail!
              : 'broker-support@nbpropertytech.com');

    final String verifiedTitle =
        isSuperAdmin ? 'Root authority' : 'Verified workspace';
    final String verifiedDesc = isSuperAdmin
        ? 'Full enterprise Super Administrator permissions enabled'
        : (isAdmin
              ? 'Onboarded, verified and authorised by NB PropertyTech'
              : 'Added and authorised inside $providerName workspace');

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                    Icons.check_rounded,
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
                        heading,
                        style: AppShellTokens.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subheading,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: widget.isLoadingAdminInfo && !isAdmin && !isSuperAdmin
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppShellTokens.emerald,
                        ),
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // .card
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppShellTokens.darkInputFill
                              : AppShellTokens.lightBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: AppShellTokens.border(isDark),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppShellTokens.darkPopoverSurface
                                    : AppShellTokens.lightSurface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: AppShellTokens.border(isDark),
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                isSuperAdmin
                                    ? Icons.workspace_premium_outlined
                                    : Icons.business_outlined,
                                size: 19,
                                color: AppShellTokens.textSecondary(isDark),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    providerName,
                                    style: AppShellTokens.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppShellTokens.textPrimary(isDark),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppShellTokens.emeraldBgDark
                                          : AppShellTokens.emeraldBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      providerBadge,
                                      style: AppShellTokens.inter(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? AppShellTokens.emeraldLightText
                                            : AppShellTokens.emerald,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // .mail
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.mail_outline_rounded,
                              size: 14,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                supportEmail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppShellTokens.inter(
                                  fontSize: 12.5,
                                  color: AppShellTokens.textSecondary(isDark),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: supportEmail),
                                );
                                if (!mounted) return;
                                setState(() => _copied = true);
                                Future.delayed(
                                  const Duration(milliseconds: 1200),
                                  () {
                                    if (mounted) {
                                      setState(() => _copied = false);
                                    }
                                  },
                                );
                              },
                              borderRadius: BorderRadius.circular(6),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Text(
                                  _copied ? 'Copied' : 'Copy',
                                  style: AppShellTokens.inter(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppShellTokens.emeraldLightText
                                        : const Color(0xFF16A34A),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // .ver
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppShellTokens.emeraldBgDark2
                              : const Color(0xFFF0FDF4),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF1F5A4C)
                                : const Color(0xFFBBF7D0),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: isDark
                                    ? AppShellTokens.emeraldLightText
                                    : const Color(0xFF15803D),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    verifiedTitle,
                                    style: AppShellTokens.inter(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppShellTokens.emeraldLightText
                                          : const Color(0xFF15803D),
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    verifiedDesc,
                                    style: AppShellTokens.inter(
                                      fontSize: 12,
                                      color: isDark
                                          ? const Color(0xFFC4CCDB)
                                          : const Color(0xFF15803D),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// Right-column Account checklist card (`.panel.pf-chk`) matching `profile.html`
/// with live completion fraction, animated progress bar, and pending actions.
class ProfileChecklistCard extends StatelessWidget {
  final UserModel user;
  final VoidCallback onAddMobile;
  final VoidCallback onEnableTwoFactor;

  const ProfileChecklistCard({
    super.key,
    required this.user,
    required this.onAddMobile,
    required this.onEnableTwoFactor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasName = user.fullName.trim().isNotEmpty;
    final hasMobile = (user.mobile ?? '').trim().isNotEmpty;
    final isVerified = user.isActive;
    final roleLower = user.role.toLowerCase();
    final supportsMfa = roleLower == 'admin' || roleLower == 'super admin';
    final fourthDone = supportsMfa ? user.mfaEnabled : true;
    final fourthLabel = supportsMfa
        ? 'Two-factor authentication on'
        : 'System access role assigned';

    final items = [
      (label: 'Profile name set', done: hasName, actionLabel: null, onTap: null),
      (
        label: 'Mobile number added',
        done: hasMobile,
        actionLabel: 'Add →',
        onTap: onAddMobile,
      ),
      (
        label: 'Workspace verified',
        done: isVerified,
        actionLabel: null,
        onTap: null,
      ),
      (
        label: fourthLabel,
        done: fourthDone,
        actionLabel: supportsMfa ? 'Enable →' : null,
        onTap: supportsMfa ? onEnableTwoFactor : null,
      ),
    ];

    final completedCount = items.where((item) => item.done).length;
    final progress = completedCount / items.length;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Account checklist',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$completedCount of ${items.length}',
                style: AppShellTokens.inter(
                  fontSize: 12,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 6,
            decoration: BoxDecoration(
              color: AppShellTokens.softBg(isDark),
              borderRadius: BorderRadius.circular(999),
            ),
            clipBehavior: Clip.antiAlias,
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOutCubic,
                    width: constraints.maxWidth * progress,
                    height: 6,
                    color: const Color(0xFF16A34A),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: item.done
                          ? const Color(0xFF16A34A)
                          : (isDark
                                ? AppShellTokens.surface(true)
                                : AppShellTokens.lightSurface),
                      border: item.done
                          ? null
                          : Border.all(
                              color: const Color(0xFFF59E0B),
                              width: 2,
                            ),
                    ),
                    alignment: Alignment.center,
                    child: item.done
                        ? const Icon(
                            Icons.check_rounded,
                            size: 12,
                            color: Colors.white,
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.label,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight:
                            item.done ? FontWeight.w400 : FontWeight.w600,
                        color: item.done
                            ? AppShellTokens.textPrimary(isDark)
                            : (isDark
                                  ? const Color(0xFFFBBF24)
                                  : const Color(0xFFC2410C)),
                      ),
                    ),
                  ),
                  if (!item.done &&
                      item.actionLabel != null &&
                      item.onTap != null)
                    InkWell(
                      onTap: item.onTap,
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          item.actionLabel!,
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppShellTokens.emeraldLightText
                                : const Color(0xFF16A34A),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
