import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../modules/config/services/config_service.dart';
import '../../../modules/version/presentation/update_dialogs.dart';
import '../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/design_system/mobile/mobile_screen.dart';
import '../../../core/design_system/widgets/cards.dart';
import '../../../core/design_system/widgets/buttons.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/theme/theme_manager.dart';
import '../../auth/bloc/auth_bloc.dart';
import 'sync_debug_screen.dart';
import 'kpi_config_screen.dart';
import 'location_config_screen.dart';
import '../widgets/backup_management_card.dart';
import '../widgets/settings_profile_security_sections.dart';
import '../widgets/settings_themes_section.dart';
import '../widgets/settings_match_upload_sections.dart';
import '../widgets/settings_toast.dart';
import '../services/page_control_service.dart';
import '../../../core/security/permission_matrix_service.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/design_system/widgets/under_development_screen.dart';
import '../../requirements/services/match_criteria_manager.dart';
import '../services/upload_limits_manager.dart';
import '../services/support_contacts_manager.dart';
import '../../../core/storage/isar_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/api/api_constants.dart';

class SettingsScreen extends StatefulWidget {
  final String? initialSection;

  const SettingsScreen({super.key, this.initialSection});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final ConfigService _configService = ConfigService();
  bool _isLoading = false;
  String _activeSection = 'profile';
  String? _mobileActiveSection;
  double _selectedMatchThreshold = MatchCriteriaManager().threshold.toDouble();
  double _selectedMaxImages = UploadLimitsManager().maxImages.toDouble();
  double _selectedMaxVideos = UploadLimitsManager().maxVideos.toDouble();
  bool _uploadLimitsDirty = false;
  bool _isSavingUploadLimits = false;

  final TextEditingController _supportWhatsappController = TextEditingController();
  final TextEditingController _supportWhatsappHoursController = TextEditingController();
  final TextEditingController _supportPhoneController = TextEditingController();
  final TextEditingController _supportPhoneDisplayController = TextEditingController();
  final TextEditingController _supportEmailController = TextEditingController();
  final TextEditingController _settingsSearchController = TextEditingController();
  bool _supportContactsDirty = false;
  bool _isSavingSupportContacts = false;
  bool _supportContactsDraftReady = false;

  @override
  void initState() {
    super.initState();
    final startSection = widget.initialSection?.trim();
    if (startSection != null && startSection.isNotEmpty) {
      _activeSection = startSection;
    } else if (Uri.base.fragment == 'security') {
      _activeSection = 'security';
    }
    ThemeManager().addListener(_onThemeChanged);
    MatchCriteriaManager().addListener(_onCriteriaChanged);
    UploadLimitsManager().addListener(_onUploadLimitsChanged);
    UploadLimitsManager().fetchFromBackend(silent: true);
    SupportContactsManager().addListener(_onSupportContactsChanged);
    SupportContactsManager().fetchFromBackend(silent: true);
    _hydrateSupportContactsDraft(force: true);
    PageControlService.instance.addListener(_onThemeChanged);
    PermissionMatrixService.instance.addListener(_onThemeChanged);
  }

  void _onThemeChanged() {
    if (mounted) setState(() {});
  }

  void _onCriteriaChanged() {
    if (mounted) {
      setState(() {
        _selectedMatchThreshold = MatchCriteriaManager().threshold.toDouble();
      });
    }
  }

  void _onUploadLimitsChanged() {
    if (!mounted || _uploadLimitsDirty) return;
    setState(() {
      _selectedMaxImages = UploadLimitsManager().maxImages.toDouble();
      _selectedMaxVideos = UploadLimitsManager().maxVideos.toDouble();
    });
  }

  void _onSupportContactsChanged() {
    if (!mounted || _supportContactsDirty) return;
    _hydrateSupportContactsDraft(force: true);
    setState(() {});
  }

  void _hydrateSupportContactsDraft({bool force = false}) {
    if (_supportContactsDirty && !force) return;
    final c = SupportContactsManager().contacts;
    _supportWhatsappController.text = c.whatsapp;
    _supportWhatsappHoursController.text = c.whatsappHours;
    _supportPhoneController.text = c.phone;
    _supportPhoneDisplayController.text = c.phoneDisplay;
    _supportEmailController.text = c.email;
    _supportContactsDraftReady = true;
    _supportContactsDirty = false;
  }

  void _resetUploadLimitDraft() {
    _uploadLimitsDirty = false;
    _selectedMaxImages = UploadLimitsManager().maxImages.toDouble();
    _selectedMaxVideos = UploadLimitsManager().maxVideos.toDouble();
  }

  void _resetSupportContactsDraft() {
    _hydrateSupportContactsDraft(force: true);
  }

  void _setActiveSection(String id) {
    if (_activeSection == id) return;
    setState(() {
      if (_activeSection == 'upload_limits' || id == 'upload_limits') {
        _resetUploadLimitDraft();
      }
      if (_activeSection == 'support_contacts' || id == 'support_contacts') {
        _resetSupportContactsDraft();
      }
      _activeSection = id;
    });
    if (id == 'upload_limits') {
      UploadLimitsManager().fetchFromBackend(silent: true);
    }
    if (id == 'support_contacts') {
      SupportContactsManager().fetchFromBackend(silent: true);
    }
  }

  @override
  void dispose() {
    ThemeManager().removeListener(_onThemeChanged);
    MatchCriteriaManager().removeListener(_onCriteriaChanged);
    UploadLimitsManager().removeListener(_onUploadLimitsChanged);
    SupportContactsManager().removeListener(_onSupportContactsChanged);
    PageControlService.instance.removeListener(_onThemeChanged);
    PermissionMatrixService.instance.removeListener(_onThemeChanged);
    _supportWhatsappController.dispose();
    _supportWhatsappHoursController.dispose();
    _supportPhoneController.dispose();
    _supportPhoneDisplayController.dispose();
    _supportEmailController.dispose();
    _settingsSearchController.dispose();
    super.dispose();
  }

  void _onSettingsQuickSearch(String query, List<_SettingsNavItem> sections) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return;
    final direct = sections.where((s) => s.label.toLowerCase().contains(q)).toList();
    if (direct.isNotEmpty) {
      _setActiveSection(direct.first.id);
      return;
    }
    const aliases = {
      'upload': 'upload_limits',
      'photo': 'upload_limits',
      'video': 'upload_limits',
      'theme': 'themes',
      'colour': 'themes',
      'color': 'themes',
      'dark': 'appearance',
      'area': 'locations',
      'city': 'locations',
      'match': 'match_criteria',
      'kpi': 'kpi_config',
      'dashboard': 'kpi_config',
      'version': 'system',
      'password': 'security',
      'logout': 'security',
      'session': 'security',
      'device': 'security',
      'support': 'support_contacts',
      'whatsapp': 'support_contacts',
      'backup': 'backups',
      'audit': 'audit',
    };
    for (final entry in aliases.entries) {
      if (q.contains(entry.key) && sections.any((s) => s.id == entry.value)) {
        _setActiveSection(entry.value);
        return;
      }
    }
  }

  Widget _buildProfileSectionView(List<_SettingsNavItem> sections) {
    final idx = sections.indexWhere((s) => s.id == 'profile');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Profile',
          title: 'Profile',
          description: 'Your name, contact details and how you sign in.',
          icon: Icons.person_outline_rounded,
          nextLabel: next != null ? 'Next: ${next.label} →' : null,
          onNext: next != null ? () => _setActiveSection(next.id) : null,
        ),
        const SizedBox(height: 14),
        SettingsProfileSection(
          onOpenSecuritySection: () => _setActiveSection('security'),
        ),
      ],
    );
  }

  Widget _buildSecuritySectionView(
    List<_SettingsNavItem> sections, {
    required bool isAdminOrSuperAdmin,
  }) {
    final idx = sections.indexWhere((s) => s.id == 'security');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Security & sessions',
          title: 'Security & sessions',
          description: isAdminOrSuperAdmin
              ? 'Passwords, auto-logout and devices signed in.'
              : 'Password requests and signed-in devices.',
          icon: Icons.shield_outlined,
          nextLabel: next != null ? 'Next: ${next.label} →' : null,
          onNext: next != null ? () => _setActiveSection(next.id) : null,
        ),
        const SizedBox(height: 14),
        const SettingsSecuritySection(),
      ],
    );
  }

  Widget _buildAppearanceCard(
    List<_SettingsNavItem> sections,
    bool isAdminOrSuperAdmin,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentTheme = ThemeManager().currentTheme;
    final accent =
        isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final badgeBg =
        isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
    final badgeBorder =
        isDark ? AppShellTokens.bannerBorderDark : AppShellTokens.emeraldLine;
    final idx = sections.indexWhere((s) => s.id == 'appearance');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;
    final canToggleDarkMode = RoleGuard.canAction(
      isDark
          ? 'page.settings.appearance.light'
          : 'page.settings.appearance.dark',
    );
    final showSyncDiagnostics = isAdminOrSuperAdmin &&
        RoleGuard.canAction('page.settings.appearance.sync_diagnostics');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Appearance',
          title: 'Appearance',
          description: 'Make screens roomier or fit more on them.',
          icon: Icons.tune_rounded,
          nextLabel: next != null ? 'Next: ${next.label} →' : null,
          onNext: next != null
              ? () {
                  _setActiveSection(next.id);
                  if (_mobileActiveSection != null) {
                    setState(() => _mobileActiveSection = next.id);
                  }
                }
              : null,
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: isDark
                ? AppShellTokens.darkPopoverSurface
                : AppShellTokens.lightSurface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _AppearanceSettingRow(
                icon: Icons.palette_outlined,
                iconColor: accent,
                iconBg: badgeBg,
                title: 'Application Theme',
                subtitle:
                    '${currentTheme.name}${currentTheme.isDefault ? " (Default)" : ""}',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: badgeBorder),
                      ),
                      child: Text(
                        currentTheme.isDefault ? 'DEFAULT' : 'ACTIVE',
                        style: AppShellTokens.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.4,
                          color: accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                  ],
                ),
                onTap: () {
                  _setActiveSection('themes');
                  if (_mobileActiveSection != null) {
                    setState(() => _mobileActiveSection = 'themes');
                  }
                },
              ),
              Divider(height: 1, color: AppShellTokens.border(isDark)),
              _AppearanceSettingRow(
                icon: isDark
                    ? Icons.dark_mode_outlined
                    : Icons.light_mode_outlined,
                iconColor: isDark ? accent : AppShellTokens.textSecondary(isDark),
                iconBg: isDark ? badgeBg : AppShellTokens.softBg(false),
                title: 'Dark Mode',
                subtitle: 'Light or dark theme',
                trailing: Switch(
                  value: isDark,
                  activeThumbColor: Colors.white,
                  activeTrackColor:
                      isDark ? AppShellTokens.emerald2 : AppShellTokens.emerald,
                  inactiveThumbColor: Colors.white,
                  inactiveTrackColor: isDark
                      ? AppShellTokens.darkToggleOff
                      : const Color(0xFFD1D5DB),
                  trackOutlineColor:
                      WidgetStateProperty.all(Colors.transparent),
                  onChanged: !canToggleDarkMode
                      ? null
                      : (_) => ThemeManager().toggleTheme(),
                ),
                onTap: !canToggleDarkMode
                    ? null
                    : () => ThemeManager().toggleTheme(),
              ),
              if (isAdminOrSuperAdmin) ...[
                Divider(height: 1, color: AppShellTokens.border(isDark)),
                _AppearanceSettingRow(
                  icon: Icons.bolt_rounded,
                  iconColor: MatchCriteriaManager().thresholdColor,
                  iconBg: MatchCriteriaManager()
                      .thresholdColor
                      .withValues(alpha: 0.12),
                  title: 'Run Match Criteria',
                  subtitle:
                      'Threshold: ${MatchCriteriaManager().threshold}% (${MatchCriteriaManager().thresholdModeLabel})',
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: MatchCriteriaManager()
                              .thresholdColor
                              .withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${MatchCriteriaManager().threshold}%',
                          style: AppShellTokens.inter(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: MatchCriteriaManager().thresholdColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ],
                  ),
                  onTap: () {
                    _setActiveSection('match_criteria');
                    if (_mobileActiveSection != null) {
                      setState(() => _mobileActiveSection = 'match_criteria');
                    }
                  },
                ),
                if (showSyncDiagnostics) ...[
                  Divider(height: 1, color: AppShellTokens.border(isDark)),
                  _AppearanceSettingRow(
                    icon: Icons.sync_rounded,
                    iconColor: accent,
                    iconBg: badgeBg,
                    title: 'Sync Diagnostics',
                    subtitle: 'Network logs and outbox',
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SyncDebugScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildThemesSection(
    List<_SettingsNavItem> sections, {
    bool isSuperAdmin = false,
  }) {
    final idx = sections.indexWhere((s) => s.id == 'themes');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Themes',
          title: 'Themes & Visual Styles',
          description:
              'Pick the brand colour and light or dark mode for the whole CRM.',
          icon: Icons.palette_outlined,
          nextLabel: next != null ? 'Next: ${next.label} →' : null,
          onNext: next != null
              ? () {
                  _setActiveSection(next.id);
                  if (_mobileActiveSection != null) {
                    setState(() => _mobileActiveSection = next.id);
                  }
                }
              : null,
        ),
        const SizedBox(height: 14),
        SettingsThemesSection(isSuperAdmin: isSuperAdmin),
      ],
    );
  }

  Widget _buildSystemSection(
    List<_SettingsNavItem> sections, {
    required bool isSuperAdmin,
  }) {
    final idx = sections.indexWhere((s) => s.id == 'system');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'System',
          title: 'System',
          description: 'Version, live services and support.',
          icon: Icons.info_outline_rounded,
          nextLabel: next != null ? 'Next: ${next.label} →' : null,
          onNext: next == null
              ? null
              : () {
                  _setActiveSection(next.id);
                  if (_mobileActiveSection != null) {
                    setState(() => _mobileActiveSection = next.id);
                  }
                },
        ),
        const SizedBox(height: 14),
        _buildAboutCard(),
        if (isSuperAdmin) ...[
          const SizedBox(height: 14),
          _buildDiagnosticsCard(),
        ],
      ],
    );
  }

  Widget _buildAboutCard() {
    final isSuperAdmin = RoleGuard.isSuperAdmin(RoleGuard.currentUser?.role);
    return FutureBuilder<AppConfigModel>(
        future: _configService.fetchAppConfig(),
        builder: (context, configSnapshot) {
          return FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final dbVersion = configSnapshot.data?.maxVersion.trim();
              final rawVersion = snapshot.data?.version;
              final fallbackVersion = (rawVersion != null && rawVersion.isNotEmpty && rawVersion != '1.0.0' && rawVersion != '1.1.1' && rawVersion != '1.1.2' && rawVersion != '1.1.3' && rawVersion != '1.1.4' && rawVersion != '1.1.5' && rawVersion != '1.1.6' && rawVersion != '1.1.7' && rawVersion != '2.0.0' && rawVersion != '2.0.1')
                  ? rawVersion
                  : AppConstants.appVersion;
              final version = (dbVersion != null && dbVersion.isNotEmpty) ? dbVersion : fallbackVersion;

              final dbBuild = configSnapshot.data?.buildNumber.trim();
              final rawBuild = snapshot.data?.buildNumber;
              final fallbackBuild = (rawBuild != null && rawBuild.isNotEmpty && rawBuild != '1' && rawBuild != '3' && rawBuild != '4' && rawBuild != '5' && rawBuild != '6' && rawBuild != '7' && rawBuild != '8' && rawBuild != '9' && rawBuild != '10' && rawBuild != '14')
                  ? rawBuild
                  : AppConstants.buildNumber;
              final buildNumber = (dbBuild != null && dbBuild.isNotEmpty) ? dbBuild : fallbackBuild;

              return FutureBuilder<String>(
                future: _configService.getLastCheckedTime(),
                builder: (context, lastCheckedSnapshot) {
                  final lastChecked = lastCheckedSnapshot.data ?? 'Never Checked';

                  final shownVersion = version.startsWith('v') ? version : 'v$version';
                  return _SystemStatusCard(
                    version: shownVersion,
                    rawVersion: version.replaceFirst(RegExp(r'^[vV]'), ''),
                    buildNumber: buildNumber,
                    lastChecked: lastChecked,
                    onCheckUpdates: () => _checkForUpdates(context),
                    isSuperAdmin: isSuperAdmin,
                    onUpdateVersion: isSuperAdmin
                        ? (newVer, newBuild) async {
                            await _configService.updateAppVersion(
                              version: newVer,
                              buildNumber: newBuild,
                            );
                            if (mounted) {
                              setState(() {});
                              showSettingsToast(
                                context,
                                'App version updated to v$newVer (Build $newBuild) in database.',
                              );
                            }
                          }
                        : null,
                  );
                },
              );
            },
          );
        },
    );
  }

  Future<void> _checkForUpdates(BuildContext context) async {
    try {
      final config = await _configService.fetchAppConfig();
      if (mounted) {
        setState(() {}); // refresh "Last Checked"
        
        final isUpToDate = config.versionStatus == 'latest' ||
            AppConstants.appVersion.trim() == config.maxVersion.trim();
        if (!isUpToDate &&
            (config.versionStatus == "forceUpdate" || config.versionStatus == "softUpdate")) {
          showDialog(
            context: context,
            builder: (dialogContext) => UpdateDialog(
              isForceUpdate: config.versionStatus == "forceUpdate",
              androidLink: config.androidLink,
              iosLink: config.iosLink,
              newVersion: config.maxVersion,
              releaseNotes: config.releaseNotes,
              onDismiss: () => Navigator.pop(dialogContext),
            ),
          );
        } else {
          showSettingsToast(context, '✓ Your application is up to date (v${config.maxVersion}).');
        }
      }
    } catch (e) {
      if (mounted) {
        showSettingsToast(context, 'Failed to check for updates: $e');
      }
    }
  }

  Widget _buildAuditLogsCard() {
    return CRMCard(
      title: 'Audit Logs',
      child: Padding(
        padding: const EdgeInsets.only(top: CRMSpacing.xs),
        child: ListTile(
          title: Text(
            'System Activity Audit Logs',
            style: CRMTypography.bodyMedium.copyWith(
              color: CRMColors.textOf(context),
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            'User actions and entity changes',
            style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
          ),
          leading: CircleAvatar(
            backgroundColor: CRMColors.primary.withOpacity(0.1),
            radius: 18,
            child: Icon(Icons.history_rounded, color: CRMColors.primary, size: 20),
          ),
          trailing: Icon(Icons.arrow_forward_ios_rounded, size: 16, color: CRMColors.textSecondaryOf(context)),
          contentPadding: EdgeInsets.zero,
          onTap: () {
            context.go('/settings/audit-logs');
          },
        ),
      ),
    );
  }

  Widget _buildActionDisabledNotice(String message) {
    return Row(
      children: [
        Icon(Icons.lock_outline_rounded, size: 16, color: CRMColors.textSecondaryOf(context)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            message,
            style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
          ),
        ),
      ],
    );
  }

  Widget _buildRunMatchCriteriaSection(List<_SettingsNavItem> sections) {
    final canSave = RoleGuard.canAction('page.settings.appearance.match_criteria');
    final manager = MatchCriteriaManager();
    final currentScore = _selectedMatchThreshold.toInt();
    final idx = sections.indexWhere((s) => s.id == 'match_criteria');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;

    Future<void> applyPreset(int percent, String message) async {
      setState(() => _selectedMatchThreshold = percent.toDouble());
      await manager.setThreshold(percent);
      if (!mounted) return;
      showSettingsToast(context, '✓ $message');
    }

    return SettingsMatchCriteriaSection(
      currentScore: currentScore,
      canSave: canSave,
      nextLabel: next != null ? 'Next: ${next.label} →' : null,
      onNext: next != null
          ? () {
              _setActiveSection(next.id);
              if (_mobileActiveSection != null) {
                setState(() => _mobileActiveSection = next.id);
              }
            }
          : null,
      onSliderChanged: (val) {
        setState(() {
          _selectedMatchThreshold = (val / 5).round() * 5.0;
        });
      },
      onSliderChangeEnd: (val) async {
        final v = ((val / 5).round() * 5).toInt();
        await manager.setThreshold(v);
        if (mounted) {
          showSettingsToast(
            context,
            '✓ $v% match score applied to the whole team',
          );
        }
      },
      onPreset: (percent) async {
        switch (percent) {
          case 20:
            await applyPreset(
              20,
              'Match Criteria set to 20% (Loose) and saved in database for the team.',
            );
          case 40:
            await applyPreset(
              40,
              'Match Criteria set to 40% (Flexible) and saved in database for the team.',
            );
          case 60:
            await applyPreset(
              60,
              'Match Criteria set to 60% (Balanced) and saved in database for the team.',
            );
          case 80:
            await applyPreset(
              80,
              'Match Criteria set to 80% (Strict) and saved in database for the team.',
            );
        }
      },
      onApply: () async {
        final v = _selectedMatchThreshold.toInt();
        await manager.setThreshold(v);
        if (mounted) {
          showSettingsToast(
            context,
            '✓ $v% match score applied to the whole team',
          );
        }
      },
      onReset: () async {
        await manager.resetToDefault();
        if (mounted) {
          setState(() => _selectedMatchThreshold = MatchCriteriaManager.defaultThreshold.toDouble());
          showSettingsToast(context, '✓ Reset to default (60%)');
        }
      },
    );
  }


  Future<void> _persistUploadLimits() async {
    if (_isSavingUploadLimits) return;
    final manager = UploadLimitsManager();
    final images = _selectedMaxImages.round().clamp(0, 100);
    final videos = _selectedMaxVideos.round().clamp(0, 20);
    setState(() => _isSavingUploadLimits = true);
    final saved = await manager.setLimits(maxImages: images, maxVideos: videos);
    if (!mounted) return;
    setState(() {
      _isSavingUploadLimits = false;
      if (saved) _uploadLimitsDirty = false;
    });
    showSettingsToast(
      context,
      saved
          ? '✓ Saved · Add property now allows $images photos and $videos videos'
          : 'Failed to save upload limits. Please try again.',
    );
  }

  Widget _buildUploadLimitsSection(List<_SettingsNavItem> sections) {
    final canSave = RoleGuard.canAction('page.settings.upload_limits.save');
    final imageCount = _selectedMaxImages.round().clamp(0, 100);
    final videoCount = _selectedMaxVideos.round().clamp(0, 20);
    final idx = sections.indexWhere((s) => s.id == 'upload_limits');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;

    return SettingsUploadLimitsSection(
      imageCount: imageCount,
      videoCount: videoCount,
      canSave: canSave,
      saving: _isSavingUploadLimits,
      nextLabel: next != null ? 'Next: ${next.label} →' : null,
      onNext: next != null
          ? () {
              _setActiveSection(next.id);
              if (_mobileActiveSection != null) {
                setState(() => _mobileActiveSection = next.id);
              }
            }
          : null,
      onImagesChanged: (val) {
        setState(() {
          _selectedMaxImages = val.roundToDouble();
          _uploadLimitsDirty = true;
        });
      },
      onVideosChanged: (val) {
        setState(() {
          _selectedMaxVideos = val.roundToDouble();
          _uploadLimitsDirty = true;
        });
      },
      onReset: () {
        final manager = UploadLimitsManager();
        setState(() {
          _selectedMaxImages = UploadLimitsManager.defaultMaxImages.toDouble();
          _selectedMaxVideos = UploadLimitsManager.defaultMaxVideos.toDouble();
          _uploadLimitsDirty = _selectedMaxImages.round() != manager.maxImages ||
              _selectedMaxVideos.round() != manager.maxVideos;
        });
      },
      onSave: _isSavingUploadLimits || !canSave ? null : _persistUploadLimits,
    );
  }


  Future<void> _persistSupportContacts() async {
    final draft = SupportContacts(
      whatsapp: _supportWhatsappController.text.trim(),
      whatsappHours: _supportWhatsappHoursController.text.trim(),
      phone: _supportPhoneController.text.trim(),
      phoneDisplay: _supportPhoneDisplayController.text.trim(),
      email: _supportEmailController.text.trim(),
    );
    if (!draft.email.contains('@') || draft.whatsappDigits.isEmpty || draft.phone.isEmpty) {
      if (!mounted) return;
      showSettingsToast(context, 'Enter a valid WhatsApp number, phone number, and email.');
      return;
    }

    setState(() => _isSavingSupportContacts = true);
    final ok = await SupportContactsManager().save(draft);
    if (!mounted) return;
    setState(() {
      _isSavingSupportContacts = false;
      if (ok) {
        _supportContactsDirty = false;
        _hydrateSupportContactsDraft(force: true);
      }
    });
    showSettingsToast(
      context,
      ok ? '✓ Support contacts saved' : 'Failed to save support contacts.',
    );
  }

  Widget _buildSupportContactsSection() {
    if (!_supportContactsDraftReady) {
      _hydrateSupportContactsDraft(force: true);
    }
    final canSave = RoleGuard.canAction('page.settings.support_contacts.save');
    final fieldStyle = CRMTypography.body.copyWith(color: CRMColors.textOf(context));

    InputDecoration deco(String hint) => InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: CRMColors.cardBgOf(context),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: CRMColors.borderOf(context)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: CRMColors.borderOf(context)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: CRMColors.primaryOf(context)),
          ),
        );

    Widget labeledField({
      required String label,
      required String help,
      required TextEditingController controller,
      TextInputType? keyboardType,
    }) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: CRMTypography.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(help, style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context))),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            enabled: canSave,
            style: fieldStyle,
            keyboardType: keyboardType,
            decoration: deco(label),
            onChanged: (_) {
              if (!_supportContactsDirty) setState(() => _supportContactsDirty = true);
            },
          ),
        ],
      );
    }

    return CRMCard(
      elevated: true,
      title: 'Support Contacts',
      child: Padding(
        padding: const EdgeInsets.only(top: CRMSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'These details appear on the Support page for WhatsApp, Call, and Email. Changes apply for your organization.',
              style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
            ),
            const SizedBox(height: CRMSpacing.l),
            labeledField(
              label: 'WhatsApp number',
              help: 'Digits with country code, e.g. 919876543210 (no + or spaces).',
              controller: _supportWhatsappController,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: CRMSpacing.m),
            labeledField(
              label: 'WhatsApp hours label',
              help: 'Shown under WhatsApp support, e.g. Mon–Sat, 9:30 AM – 7 PM.',
              controller: _supportWhatsappHoursController,
            ),
            const SizedBox(height: CRMSpacing.m),
            labeledField(
              label: 'Phone number (dial)',
              help: 'Used for the Call button, e.g. +917900000000.',
              controller: _supportPhoneController,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: CRMSpacing.m),
            labeledField(
              label: 'Phone display text',
              help: 'Friendly text shown on the Support card, e.g. +91 79 0000 0000.',
              controller: _supportPhoneDisplayController,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: CRMSpacing.m),
            labeledField(
              label: 'Support email',
              help: 'Used for the Email button and card subtitle.',
              controller: _supportEmailController,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: CRMSpacing.l),
            if (!canSave) ...[
              _buildActionDisabledNotice('Updating support contacts is disabled by Super Admin.'),
              const SizedBox(height: CRMSpacing.s),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton(
                  onPressed: (_isSavingSupportContacts || !canSave) ? null : () {
                    setState(_resetSupportContactsDraft);
                  },
                  child: const Text('Reset'),
                ),
                ElevatedButton.icon(
                  onPressed: (_isSavingSupportContacts || !canSave || !_supportContactsDirty) ? null : _persistSupportContacts,
                  icon: _isSavingSupportContacts
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.check_circle_rounded, size: 18),
                  label: const Text('Save Changes'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CRMColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = CRMBreakpoints.isPhone(context);

    final authState = context.watch<AuthBloc>().state;
    String currentUserName = 'Guest';
    String currentUserEmail = '';
    String currentUserRole = '';
    bool isAdminOrSuperAdmin = false;
    bool isSuperAdmin = false;

    if (authState is Authenticated) {
      currentUserEmail = authState.user.email;
      currentUserRole = authState.user.role;
      final roleLower = authState.user.role.toLowerCase();
      isAdminOrSuperAdmin = roleLower.contains('admin');
      isSuperAdmin = roleLower == 'super admin';
      currentUserName = authState.user.fullName;
    }

    final permService = PermissionMatrixService.instance;
    final sections = <_SettingsNavItem>[
      if (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.profile'))
        const _SettingsNavItem(
          id: 'profile',
          label: 'Profile',
          icon: Icons.person_outline_rounded,
          group: 'ACCOUNT',
        ),
      const _SettingsNavItem(
        id: 'security',
        label: 'Security & sessions',
        icon: Icons.shield_outlined,
        group: 'ACCOUNT',
      ),
      if (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.themes'))
        const _SettingsNavItem(
          id: 'themes',
          label: 'Themes',
          icon: Icons.palette_outlined,
          group: 'LOOK & FEEL',
        ),
      if (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.appearance'))
        const _SettingsNavItem(
          id: 'appearance',
          label: 'Appearance',
          icon: Icons.tune_rounded,
          group: 'LOOK & FEEL',
        ),
      if (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.locations'))
        const _SettingsNavItem(
          id: 'locations',
          label: 'Locations',
          icon: Icons.location_city_outlined,
          group: 'CRM',
        ),
      if (isAdminOrSuperAdmin && (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.match_criteria')))
        const _SettingsNavItem(
          id: 'match_criteria',
          label: 'Run Match Criteria',
          icon: Icons.bolt_rounded,
          group: 'CRM',
        ),
      if (isAdminOrSuperAdmin && (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.upload_limits')))
        const _SettingsNavItem(
          id: 'upload_limits',
          label: 'Upload Limits',
          icon: Icons.photo_library_outlined,
          group: 'CRM',
        ),
      if (isSuperAdmin)
        const _SettingsNavItem(
          id: 'support_contacts',
          label: 'Support Contacts',
          icon: Icons.support_agent_outlined,
          group: 'CRM',
        ),
      if (isAdminOrSuperAdmin && (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.kpi_config')))
        const _SettingsNavItem(
          id: 'kpi_config',
          label: 'KPI Configuration',
          icon: Icons.dashboard_customize_outlined,
          group: 'CRM',
        ),
      if (isSuperAdmin)
        const _SettingsNavItem(
          id: 'backups',
          label: 'Automated Backups',
          icon: Icons.cloud_download_rounded,
          group: 'CRM',
        ),
      if (isSuperAdmin)
        const _SettingsNavItem(
          id: 'audit',
          label: 'Audit Logs',
          icon: Icons.history_rounded,
          group: 'CRM',
        ),

      if (isSuperAdmin || permService.hasPermission(currentUserRole, 'page.settings.system'))
        const _SettingsNavItem(
          id: 'system',
          label: 'System',
          icon: Icons.info_outline_rounded,
          group: 'ABOUT',
        ),
    ];

    if (!sections.any((s) => s.id == _activeSection)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _setActiveSection('profile');
      });
    }

    Widget sectionContent() {
      if (!isSuperAdmin &&
          _activeSection != 'profile' &&
          _activeSection != 'security' &&
          PageControlService.instance.isSettingsSectionUnderDevelopment(_activeSection, currentUserRole)) {
        final ctrl = PageControlService.instance.getControlForSettingsSection(_activeSection);
        final activeNav = sections.firstWhere(
          (s) => s.id == _activeSection,
          orElse: () => const _SettingsNavItem(id: '', label: 'Settings', icon: Icons.settings),
        );
        return UnderDevelopmentScreen(
          pageTitle: ctrl?.title ?? activeNav.label,
          route: ctrl?.route,
          customMessage: ctrl?.message,
          userRole: currentUserRole,
          isEmbedded: true,
        );
      }

      switch (_activeSection) {

        case 'themes':
          return _buildThemesSection(sections, isSuperAdmin: isSuperAdmin);
        case 'appearance':
          return _buildAppearanceCard(sections, isAdminOrSuperAdmin);
        case 'locations':
          return _buildLocationConfigCard(sections);
        case 'match_criteria':
          return _buildRunMatchCriteriaSection(sections);
        case 'upload_limits':
          return _buildUploadLimitsSection(sections);
        case 'support_contacts':
          return _buildSupportContactsSection();
        case 'kpi_config':
          final kpiIdx = sections.indexWhere((s) => s.id == 'kpi_config');
          final kpiNext = (kpiIdx >= 0 && sections.length > 1)
              ? sections[(kpiIdx + 1) % sections.length]
              : null;
          return KpiConfigScreen(
            isEmbedded: true,
            nextLabel: kpiNext != null ? 'Next: ${kpiNext.label} →' : null,
            onNext: kpiNext == null
                ? null
                : () {
                    _setActiveSection(kpiNext.id);
                    if (_mobileActiveSection != null) {
                      setState(() => _mobileActiveSection = kpiNext.id);
                    }
                  },
          );
        case 'backups':
          if (!isSuperAdmin) return _buildProfileSectionView(sections);
          return const BackupManagementCard();
        case 'audit':
          return _buildAuditLogsCard();
        case 'system':
          return _buildSystemSection(sections, isSuperAdmin: isSuperAdmin);
        case 'security':
          return _buildSecuritySectionView(
            sections,
            isAdminOrSuperAdmin: isAdminOrSuperAdmin,
          );
        case 'profile':
        default:
          return _buildProfileSectionView(sections);
      }
    }

    if (isMobile) {
      if (_mobileActiveSection == null) {
        return _buildMobileSettingsMenu(
          isAdminOrSuperAdmin: isAdminOrSuperAdmin,
          isSuperAdmin: isSuperAdmin,
          currentUserName: currentUserName,
          currentUserEmail: currentUserEmail,
          currentUserRole: currentUserRole,
        );
      }
      final activeNav = sections.firstWhere(
        (s) => s.id == _mobileActiveSection,
        orElse: () => const _SettingsNavItem(id: 'settings', label: 'Settings', icon: Icons.settings),
      );
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          setState(() => _mobileActiveSection = null);
        },
        child: MobileScreenScaffold(
          title: activeNav.label,
          showBack: true,
          onBack: () => setState(() => _mobileActiveSection = null),
          padding: const EdgeInsets.all(CRMSpacing.m),
          scrollable: true,
          body: sectionContent(),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final desktopSidebarItems = <Widget>[];
    String? lastGroup;
    for (final item in sections) {
      if (item.group != null && item.group != lastGroup) {
        final isFirstGroup = lastGroup == null;
        lastGroup = item.group;
        desktopSidebarItems.add(
          Padding(
            padding: EdgeInsets.fromLTRB(8, isFirstGroup ? 2 : 10, 8, 6),
            child: Text(
              item.group!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
          ),
        );
      }
      desktopSidebarItems.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: _buildSettingsNavTile(
            item,
            userRole: currentUserRole,
            isSuperAdmin: isSuperAdmin,
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(CRMSpacing.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final showSearch = constraints.maxWidth >= 820;
                      final titleCol = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Settings',
                            style: AppShellTokens.inter(
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Your profile, how PropKart looks, and how the CRM matches, uploads and reports.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 13,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                          ),
                        ],
                      );
                      final searchBox = Container(
                        width: 320,
                        height: 38,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppShellTokens.surface(true)
                              : AppShellTokens.lightSurface,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: AppShellTokens.border(isDark)),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 16,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _settingsSearchController,
                                style: AppShellTokens.inter(
                                  fontSize: 13,
                                  color: AppShellTokens.textPrimary(isDark),
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Search settings, e.g. upload size',
                                  hintStyle: AppShellTokens.inter(
                                    fontSize: 13,
                                    color: AppShellTokens.textMuted(isDark),
                                  ),
                                  isDense: true,
                                  contentPadding: EdgeInsets.zero,
                                  border: InputBorder.none,
                                ),
                                onChanged: (v) => _onSettingsQuickSearch(v, sections),
                                onSubmitted: (v) => _onSettingsQuickSearch(v, sections),
                              ),
                            ),
                          ],
                        ),
                      );

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: titleCol),
                          if (showSearch) ...[
                            const SizedBox(width: 16),
                            searchBox,
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 264,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppShellTokens.surface(true)
                                : AppShellTokens.lightSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppShellTokens.border(isDark)),
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: desktopSidebarItems,
                            ),
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: SingleChildScrollView(child: sectionContent()),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildMobileSettingsMenu({
    required bool isAdminOrSuperAdmin,
    required bool isSuperAdmin,
    required String currentUserName,
    required String currentUserEmail,
    required String currentUserRole,
  }) {
    return MobileScreenScaffold(
      title: 'Settings',
      padding: const EdgeInsets.symmetric(horizontal: CRMSpacing.m, vertical: CRMSpacing.m),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Account & Security Group
          _buildSettingsGroupHeader('Account & Security'),
          _buildMobileSettingsCard([
            _buildMobileSettingsTile(
              icon: Icons.person_outline_rounded,
              title: 'Profile',
              subtitle: currentUserName.isNotEmpty ? currentUserName : currentUserEmail,
              onTap: () {
                _setActiveSection('profile');
                setState(() => _mobileActiveSection = 'profile');
              },
            ),
            const Divider(height: 1, indent: 48),
            _buildMobileSettingsTile(
              icon: Icons.shield_outlined,
              title: 'Security & sessions',
              subtitle: isAdminOrSuperAdmin
                  ? 'Password, auto-logout & signed-in devices'
                  : 'Password request & signed-in devices',
              onTap: () {
                _setActiveSection('security');
                setState(() => _mobileActiveSection = 'security');
              },
            ),
            const Divider(height: 1, indent: 48),
            _buildMobileSettingsTile(
              icon: Icons.security_rounded,
              title: 'Profile & MFA Security',
              subtitle: 'TOTP Authentication & Session Management',
              onTap: () => context.go('/profile'),
            ),
          ]),
          const SizedBox(height: CRMSpacing.l),

          // Preferences & Appearance Group
          _buildSettingsGroupHeader('Preferences & Appearance'),
          _buildMobileSettingsCard([
            _buildMobileSettingsTile(
              icon: Icons.palette_outlined,
              title: 'Themes',
              subtitle: 'Presets & custom accent colors',
              isUnderDev: !isSuperAdmin &&
                  PageControlService.instance.isSettingsSectionUnderDevelopment('themes', currentUserRole),
              onTap: () {
                _setActiveSection('themes');
                setState(() => _mobileActiveSection = 'themes');
              },
            ),
            const Divider(height: 1, indent: 48),
            _buildMobileSettingsTile(
              icon: Icons.tune_rounded,
              title: 'Appearance',
              subtitle: 'Dark mode, contrast & layout settings',
              isUnderDev: !isSuperAdmin &&
                  PageControlService.instance.isSettingsSectionUnderDevelopment('appearance', currentUserRole),
              onTap: () {
                _setActiveSection('appearance');
                setState(() => _mobileActiveSection = 'appearance');
              },
            ),
          ]),
          const SizedBox(height: CRMSpacing.l),

          // Operations & Inventory Group
          _buildSettingsGroupHeader('Operations & Inventory'),
          _buildMobileSettingsCard([
            _buildMobileSettingsTile(
              icon: Icons.location_city_outlined,
              title: 'Locations',
              subtitle: 'Manage active operational micro-markets',
              isUnderDev: !isSuperAdmin &&
                  PageControlService.instance.isSettingsSectionUnderDevelopment('locations', currentUserRole),
              onTap: () {
                _setActiveSection('locations');
                setState(() => _mobileActiveSection = 'locations');
              },
            ),
            if (isAdminOrSuperAdmin) ...[
              const Divider(height: 1, indent: 48),
              _buildMobileSettingsTile(
                icon: Icons.bolt_rounded,
                title: 'Run Match Criteria',
                subtitle: 'Lead & property matching thresholds',
                isUnderDev: !isSuperAdmin &&
                    PageControlService.instance.isSettingsSectionUnderDevelopment('match_criteria', currentUserRole),
                onTap: () {
                  _setActiveSection('match_criteria');
                  setState(() => _mobileActiveSection = 'match_criteria');
                },
              ),
              const Divider(height: 1, indent: 48),
              _buildMobileSettingsTile(
                icon: Icons.photo_library_outlined,
                title: 'Upload Limits',
                subtitle: 'Images & video attachment thresholds',
                isUnderDev: !isSuperAdmin &&
                    PageControlService.instance.isSettingsSectionUnderDevelopment('upload_limits', currentUserRole),
                onTap: () {
                  _setActiveSection('upload_limits');
                  setState(() => _mobileActiveSection = 'upload_limits');
                },
              ),
              if (isSuperAdmin) ...[
                const Divider(height: 1, indent: 48),
                _buildMobileSettingsTile(
                  icon: Icons.support_agent_outlined,
                  title: 'Support Contacts',
                  subtitle: 'WhatsApp, phone & email on Support page',
                  onTap: () {
                    _setActiveSection('support_contacts');
                    setState(() => _mobileActiveSection = 'support_contacts');
                  },
                ),
              ],
              const Divider(height: 1, indent: 48),
              _buildMobileSettingsTile(
                icon: Icons.dashboard_customize_outlined,
                title: 'KPI Configuration',
                subtitle: 'Target thresholds & sales quotas',
                isUnderDev: !isSuperAdmin &&
                    PageControlService.instance.isSettingsSectionUnderDevelopment('kpi_config', currentUserRole),
                onTap: () {
                  _setActiveSection('kpi_config');
                  setState(() => _mobileActiveSection = 'kpi_config');
                },
              ),
            ],
          ]),
          const SizedBox(height: CRMSpacing.l),

          // System & Diagnostics Group
          _buildSettingsGroupHeader('System & Diagnostics'),
          _buildMobileSettingsCard([
            _buildMobileSettingsTile(
              icon: Icons.info_outline_rounded,
              title: 'System & About',
              subtitle: 'Version, build info & telemetry',
              isUnderDev: !isSuperAdmin &&
                  PageControlService.instance.isSettingsSectionUnderDevelopment('system', currentUserRole),
              onTap: () {
                _setActiveSection('system');
                setState(() => _mobileActiveSection = 'system');
              },
            ),
            if (RoleGuard.canAction('page.settings.appearance.sync_diagnostics')) ...[
              const Divider(height: 1, indent: 48),
              _buildMobileSettingsTile(
                icon: Icons.sync_rounded,
                title: 'Sync Diagnostics',
                subtitle: 'Offline queue, sync events & database health',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const SyncDebugScreen()),
                ),
              ),
            ],
            if (isSuperAdmin) ...[
              const Divider(height: 1, indent: 48),
              _buildMobileSettingsTile(
                icon: Icons.cloud_download_rounded,
                title: 'Automated Backups',
                subtitle: 'Cloud snapshots & restore points',
                onTap: () {
                  _setActiveSection('backups');
                  setState(() => _mobileActiveSection = 'backups');
                },
              ),
              const Divider(height: 1, indent: 48),
              _buildMobileSettingsTile(
                icon: Icons.history_rounded,
                title: 'Audit Logs',
                subtitle: 'System activity & security events',
                onTap: () {
                  _setActiveSection('audit');
                  setState(() => _mobileActiveSection = 'audit');
                },
              ),

            ],
          ]),
          const SizedBox(height: CRMSpacing.xxl),
        ],
      ),
    );
  }

  Widget _buildSettingsGroupHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: CRMSpacing.s),
      child: Text(
        title.toUpperCase(),
        style: CRMTypography.captionBold.copyWith(
          color: CRMColors.textSecondaryOf(context),
          letterSpacing: 0.8,
          fontSize: 11.5,
        ),
      ),
    );
  }

  Widget _buildMobileSettingsCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: CRMColors.cardBgOf(context),
        borderRadius: BorderRadius.circular(CRMBorderRadius.card),
        border: Border.all(
          color: CRMColors.borderOf(context).withValues(alpha: 0.6),
          width: 0.8,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _buildMobileSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isUnderDev = false,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isUnderDev
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                    : CRMColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: isUnderDev ? const Color(0xFFD97706) : CRMColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: CRMTypography.bodyMedium.copyWith(
                            color: CRMColors.textOf(context),
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isUnderDev) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                              width: 0.8,
                            ),
                          ),
                          child: const Text(
                            'Under Dev',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: CRMTypography.caption.copyWith(
                      color: CRMColors.textSecondaryOf(context),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: CRMColors.textMutedOf(context),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsNavTile(
    _SettingsNavItem item, {
    String? userRole,
    bool isSuperAdmin = false,
  }) {
    final selected = item.id == _activeSection;
    final isUnderDev = !isSuperAdmin &&
        item.id != 'profile' &&
        item.id != 'security' &&
        PageControlService.instance.isSettingsSectionUnderDevelopment(item.id, userRole);
    return _SettingsNavTileButton(
      label: item.label,
      icon: item.icon,
      selected: selected,
      isUnderDev: isUnderDev,
      onTap: () => _setActiveSection(item.id),
    );
  }

  Widget _buildLocationConfigCard(List<_SettingsNavItem> sections) {
    final idx = sections.indexWhere((s) => s.id == 'locations');
    final next = (idx >= 0 && sections.length > 1)
        ? sections[(idx + 1) % sections.length]
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Locations',
          title: 'Locations',
          description:
              'Cities and areas offered in property, lead and filter forms.',
          icon: Icons.location_on_outlined,
          nextLabel: next != null ? 'Next: ${next.label} →' : null,
          onNext: next != null
              ? () {
                  _setActiveSection(next.id);
                  if (_mobileActiveSection != null) {
                    setState(() => _mobileActiveSection = next.id);
                  }
                }
              : null,
        ),
        const SizedBox(height: 14),
        const LocationConfigScreen(isEmbedded: true),
      ],
    );
  }

  Widget _buildDiagnosticsCard() {
    return CRMCard(
      title: 'System',
      child: Padding(
        padding: const EdgeInsets.only(top: CRMSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CRMButton(
              label: 'Verify Error Monitoring (${ApiConstants.errorMonitoringProvider})',
              onPressed: () {
                throw StateError('This is test exception to verify ${ApiConstants.errorMonitoringProvider} error telemetry setup');
              },
            ),
            const SizedBox(height: CRMSpacing.m),
            CRMButton(
              label: 'Test Isar Database',
              onPressed: () async {
                try {
                  await IsarService().initialize();
                  final isarInstance = IsarService().isar;
                  if (mounted && (isarInstance.path?.isNotEmpty ?? false)) {
                    showSettingsToast(context, '✓ Isar DB initialized successfully');
                  }
                } catch (e, stack) {
                  debugPrint('🚨 Isar initialization diagnostics failed: $e');
                  debugPrint(stack.toString());
                  if (mounted) {
                    showSettingsToast(context, 'Isar DB initialization failed: $e');
                  }
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SystemStatusCard extends StatefulWidget {
  final String version;
  final String rawVersion;
  final String buildNumber;
  final String lastChecked;
  final VoidCallback onCheckUpdates;
  final bool isSuperAdmin;
  final Future<void> Function(String version, String buildNumber)? onUpdateVersion;

  const _SystemStatusCard({
    required this.version,
    required this.rawVersion,
    required this.buildNumber,
    required this.lastChecked,
    required this.onCheckUpdates,
    this.isSuperAdmin = false,
    this.onUpdateVersion,
  });

  @override
  State<_SystemStatusCard> createState() => _SystemStatusCardState();
}

class _SystemStatusCardState extends State<_SystemStatusCard> {
  late final TextEditingController _versionController;
  late final TextEditingController _buildController;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _versionController = TextEditingController(text: widget.rawVersion);
    _buildController = TextEditingController(text: widget.buildNumber);
  }

  @override
  void didUpdateWidget(_SystemStatusCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.rawVersion != widget.rawVersion && !_saving) {
      _versionController.text = widget.rawVersion;
    }
    if (oldWidget.buildNumber != widget.buildNumber && !_saving) {
      _buildController.text = widget.buildNumber;
    }
  }

  @override
  void dispose() {
    _versionController.dispose();
    _buildController.dispose();
    super.dispose();
  }

  Future<void> _submitVersion() async {
    final ver = _versionController.text.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final build = _buildController.text.trim();
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(ver)) {
      setState(() => _errorText = 'Enter a valid version like 1.1.9');
      return;
    }
    if (!RegExp(r'^\d+$').hasMatch(build)) {
      setState(() => _errorText = 'Enter a valid integer build number like 11');
      return;
    }
    setState(() {
      _saving = true;
      _errorText = null;
    });
    try {
      await widget.onUpdateVersion?.call(ver, build);
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = 'Failed to update version in database.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final line = isDark ? AppShellTokens.darkSoft : AppShellTokens.lightSoft;

    Widget row(String label, Widget value) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
            ),
            value,
          ],
        ),
      );
    }

    Widget valueText(String text, {Color? color}) {
      return Text(
        text,
        style: AppShellTokens.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: color ?? AppShellTokens.textPrimary(isDark),
        ),
      );
    }

    Widget action({
      required String label,
      required VoidCallback onTap,
      bool primary = false,
    }) {
      return _SystemActionButton(label: label, onTap: onTap, primary: primary);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row('App version', valueText(widget.version)),
          row('Build Number', valueText(widget.buildNumber)),
          row('Live CRM sync', valueText('● Active', color: green)),
          row('Last Checked', valueText(widget.lastChecked)),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: action(
              label: 'Check for updates',
              onTap: widget.onCheckUpdates,
              primary: true,
            ),
          ),
          if (widget.isSuperAdmin && widget.onUpdateVersion != null) ...[
            const SizedBox(height: 18),
            Divider(height: 1, color: line),
            const SizedBox(height: 14),
            Text(
              'Update App Version (Super Admin)',
              style: AppShellTokens.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Update the version and build number in the database so all users see the latest version.',
              style: AppShellTokens.inter(
                fontSize: 12,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _versionController,
                    enabled: !_saving,
                    decoration: InputDecoration(
                      labelText: 'App Version (e.g. 1.1.9)',
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: AppShellTokens.border(isDark)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _buildController,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Build Number (e.g. 11)',
                      isDense: true,
                      filled: true,
                      fillColor: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: BorderSide(color: AppShellTokens.border(isDark)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                action(
                  label: _saving ? 'Updating...' : 'Update Version',
                  onTap: _saving ? () {} : _submitVersion,
                  primary: true,
                ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: AppShellTokens.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _SystemActionButton extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final bool primary;

  const _SystemActionButton({
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  State<_SystemActionButton> createState() => _SystemActionButtonState();
}

class _SystemActionButtonState extends State<_SystemActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = widget.primary
        ? (_hovered ? AppShellTokens.emeraldButtonHover : AppShellTokens.emerald)
        : (_hovered
            ? AppShellTokens.hoverBg(isDark)
            : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface));
    final fg = widget.primary ? Colors.white : AppShellTokens.textPrimary(isDark);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: widget.primary ? bg : AppShellTokens.border(isDark),
            ),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsNavTileButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool isUnderDev;
  final VoidCallback onTap;

  const _SettingsNavTileButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.isUnderDev,
    required this.onTap,
  });

  @override
  State<_SettingsNavTileButton> createState() => _SettingsNavTileButtonState();
}

class _SettingsNavTileButtonState extends State<_SettingsNavTileButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final activeBg = isDark ? AppShellTokens.emeraldBgDark2 : AppShellTokens.emeraldBg;
    final hoverBg = isDark ? const Color(0xFF1E293B) : AppShellTokens.lightBg;
    final bg = widget.selected
        ? activeBg
        : (_hovered ? hoverBg : Colors.transparent);
    final fg = widget.selected ? green : AppShellTokens.textSecondary(isDark);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Icon(
                widget.icon,
                size: 16,
                color: widget.isUnderDev ? const Color(0xFFD97706) : fg,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13.5,
                    fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: widget.selected
                        ? green
                        : AppShellTokens.textSecondary(isDark),
                  ),
                ),
              ),
              if (widget.isUnderDev) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                      width: 0.8,
                    ),
                  ),
                  child: const Text(
                    'Under Dev',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ),
              ] else if (widget.selected)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: green,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppearanceSettingRow extends StatefulWidget {
  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  const _AppearanceSettingRow({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  State<_AppearanceSettingRow> createState() => _AppearanceSettingRowState();
}

class _AppearanceSettingRowState extends State<_AppearanceSettingRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hoverBg = isDark
        ? AppShellTokens.darkSoft.withValues(alpha: 0.7)
        : AppShellTokens.lightBg;

    return MouseRegion(
      cursor:
          widget.onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          color: _hovered && widget.onTap != null ? hoverBg : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: widget.iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(widget.icon, size: 19, color: widget.iconColor),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              widget.trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsNavItem {
  final String id;
  final String label;
  final IconData icon;
  final String? group;

  const _SettingsNavItem({
    required this.id,
    required this.label,
    required this.icon,
    this.group,
  });
}
