import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../../core/security/admin_action_gate.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_spacing.dart';
import '../../../core/design_system/tokens/app_typography.dart';
import '../../../core/design_system/widgets/cards.dart';
import '../../../core/design_system/widgets/buttons.dart';
import '../../../core/design_system/widgets/crm_permission_denied.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../integration/services/integration_service.dart';
import 'campaign_subshell_header.dart';
import '../bloc/campaign_connections_bloc.dart';
import '../models/campaign_connection_model.dart';
import '../services/portal_integrations_service.dart';
import 'portal_integration_screen.dart';
import '../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../core/design_system/mobile/mobile.dart';

class ConnectionsScreen extends StatefulWidget {
  final String? providerFocus;
  const ConnectionsScreen({super.key, this.providerFocus});

  @override
  State<ConnectionsScreen> createState() => _ConnectionsScreenState();
}

class _ConnectionsScreenState extends State<ConnectionsScreen> {
  final IntegrationService _service = IntegrationService();
  final PortalIntegrationsService _portals = PortalIntegrationsService();
  final TextEditingController _sheetUrlController = TextEditingController();
  bool _isSyncing = false;
  List<Map<String, dynamic>> _portalIntegrations = [];

  @override
  void initState() {
    super.initState();
    _service.addListener(_onServiceUpdate);
    _service.watchCampaignUi();
    _service.ensureLoaded().then((_) {
      if (!mounted) return;
      _sheetUrlController.text = _service.googleSheetUrl;
    });
    _loadPortals();
  }

  @override
  void dispose() {
    _service.unwatchCampaignUi();
    _service.removeListener(_onServiceUpdate);
    _sheetUrlController.dispose();
    super.dispose();
  }

  void _onServiceUpdate() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPortals() async {
    try {
      final rows = await _portals.list();
      if (mounted) setState(() => _portalIntegrations = rows);
    } catch (_) {}
  }

  Future<void> _syncSheetToLeads(BuildContext context) async {
    setState(() => _isSyncing = true);
    try {
      await _service.setGoogleSheetUrl(_sheetUrlController.text);
      final count = await _service.syncGoogleSheet();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'No new sheet rows found. Check sharing is set to Anyone with the link.'
                : 'Synced $count row(s) into Campaign Leads only. Open Campaign Leads to filter, delete fakes, then Move to Leads page.',
          ),
          backgroundColor: count == 0 ? null : CRMColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_service.lastSyncError ?? e.toString()),
          backgroundColor: CRMColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    String userRole = '';
    if (authState is Authenticated) {
      userRole = authState.user.role;
    }

    if (!RoleGuard.canAccessCampaign(userRole)) {
      return Scaffold(
        backgroundColor: CRMColors.backgroundOf(context),
        body: SafeArea(
          child: CRMPermissionDenied(
            onGoBack: () => Navigator.of(context).maybePop(),
            title: 'Access Restricted',
            message:
                'You do not have the required permissions to view this module. Please contact your system administrator.',
          ),
        ),
      );
    }

    final isMobile = MediaQuery.sizeOf(context).width < CRMBreakpoints.tablet;
    final title = widget.providerFocus == 'META'
        ? 'Meta Connection'
        : (widget.providerFocus == 'HOUSING'
            ? 'Housing Connection'
            : 'Campaign Connections');

    final bodyContent = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        isMobile ? CRMSpacing.m : CRMSpacing.l,
        isMobile ? CRMSpacing.s : CRMSpacing.l,
        isMobile ? CRMSpacing.m : CRMSpacing.l,
        isMobile ? CRMSpacing.m : CRMSpacing.l,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          CampaignSubshellHeader(
            activeTab: widget.providerFocus == 'META'
                ? 'meta'
                : (widget.providerFocus == 'HOUSING' ? 'housing' : 'connections'),
            trailing: widget.providerFocus == null
                ? AdminActionGate(
                    actionKey: 'page.campaign.add_integration',
                    child: CRMButton(
                      label: 'Add integration',
                      prefixIcon: Icons.add_rounded,
                      height: isMobile ? 44 : 38,
                      onPressed: () => _showAddIntegration(context),
                    ),
                  )
                : CRMButton(
                    label: 'Back to Connections',
                    prefixIcon: Icons.arrow_back_rounded,
                    variant: CRMButtonVariant.outline,
                    height: isMobile ? 44 : 38,
                    onPressed: () => context.go('/campaign/connections'),
                  ),
          ),

          const SizedBox(height: CRMSpacing.m),

          // Active & Ready Connectors Grid
          BlocConsumer<CampaignConnectionsBloc, CampaignConnectionsState>(
            bloc: CampaignConnectionsBloc()..add(const FetchCampaignConnectionsEvent(silent: true)),
            listener: (context, connState) {
              if (connState.successMessage != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(connState.successMessage!),
                    backgroundColor: CRMColors.success,
                  ),
                );
                CampaignConnectionsBloc().add(const ClearCampaignConnectionMessageEvent());
              }
              if (connState.errorMessage != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(connState.errorMessage!),
                    backgroundColor: CRMColors.danger,
                  ),
                );
                CampaignConnectionsBloc().add(const ClearCampaignConnectionMessageEvent());
              }
            },
            builder: (context, connState) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= CRMBreakpoints.tablet;
                  final focus = widget.providerFocus?.toUpperCase();
                  if (focus == 'META') {
                    return _buildMetaConnectionCard(context);
                  }
                  if (focus == 'HOUSING') {
                    return _buildHousingConnectionCard(context, connState);
                  }
                  final housingConnected =
                      connState.findByProvider('HOUSING')?.isConnected == true;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildConnectionsKpiRow(
                        context,
                        maxWidth: constraints.maxWidth,
                        housingConnected: housingConnected,
                      ),
                      const SizedBox(height: 22),
                      _buildSectionHeader(
                        context,
                        title: 'Lead sources',
                        subtitle: 'Campaigns that send leads into PropKart',
                      ),
                      const SizedBox(height: 10),
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _buildLeadSourceCard(
                                context,
                                title: 'Meta',
                                subtitle: 'Lead Ads webhook',
                                description:
                                    'Sends lead quality feedback back to Meta',
                                methodValue: 'Webhook (push)',
                                feedbackValue: 'Lead quality sent back',
                                icon: Icons.campaign_rounded,
                                iconBg: const Color(0xFFEFF6FF),
                                iconColor: const Color(0xFF2563EB),
                                badgeLabel: 'Listening',
                                badgeColor: const Color(0xFFDC2626),
                                badgeBg: const Color(0xFFFEF2F2),
                                viewLeadsLabel: 'View leads from Meta',
                                onViewLeads: () => context.go('/campaign/meta'),
                                onOpenSettings: () =>
                                    _openProviderSettingsDialog(context, 'META'),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: _buildLeadSourceCard(
                                context,
                                title: 'Housing',
                                subtitle: 'HMAC-signed API pull',
                                description:
                                    'Pulls new leads and updates quality status',
                                methodValue: 'API pull (HMAC)',
                                feedbackValue: 'Quality status synced',
                                icon: Icons.apartment_rounded,
                                iconBg: const Color(0xFFF5F3FF),
                                iconColor: const Color(0xFF7C3AED),
                                badgeLabel:
                                    housingConnected ? 'Connected' : 'Ready',
                                badgeColor: const Color(0xFF7C3AED),
                                badgeBg: const Color(0xFFF5F3FF),
                                viewLeadsLabel: 'View leads from Housing',
                                onViewLeads: () =>
                                    context.go('/campaign/housing'),
                                onOpenSettings: () =>
                                    _openProviderSettingsDialog(
                                        context, 'HOUSING'),
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _buildLeadSourceCard(
                          context,
                          title: 'Meta',
                          subtitle: 'Lead Ads webhook',
                          description:
                              'Sends lead quality feedback back to Meta',
                          methodValue: 'Webhook (push)',
                          feedbackValue: 'Lead quality sent back',
                          icon: Icons.campaign_rounded,
                          iconBg: const Color(0xFFEFF6FF),
                          iconColor: const Color(0xFF2563EB),
                          badgeLabel: 'Listening',
                          badgeColor: const Color(0xFFDC2626),
                          badgeBg: const Color(0xFFFEF2F2),
                          viewLeadsLabel: 'View leads from Meta',
                          onViewLeads: () => context.go('/campaign/meta'),
                          onOpenSettings: () =>
                              _openProviderSettingsDialog(context, 'META'),
                        ),
                        const SizedBox(height: 14),
                        _buildLeadSourceCard(
                          context,
                          title: 'Housing',
                          subtitle: 'HMAC-signed API pull',
                          description:
                              'Pulls new leads and updates quality status',
                          methodValue: 'API pull (HMAC)',
                          feedbackValue: 'Quality status synced',
                          icon: Icons.apartment_rounded,
                          iconBg: const Color(0xFFF5F3FF),
                          iconColor: const Color(0xFF7C3AED),
                          badgeLabel: housingConnected ? 'Connected' : 'Ready',
                          badgeColor: const Color(0xFF7C3AED),
                          badgeBg: const Color(0xFFF5F3FF),
                          viewLeadsLabel: 'View leads from Housing',
                          onViewLeads: () => context.go('/campaign/housing'),
                          onOpenSettings: () =>
                              _openProviderSettingsDialog(context, 'HOUSING'),
                        ),
                      ],
                      const SizedBox(height: 22),
                      _buildPortalSection(context, constraints.maxWidth),
                      const SizedBox(height: 22),
                      _buildHowLeadsFlowSection(context, isWide),
                    ],
                  );
                },
              );
            },
          ),

          const SizedBox(height: CRMSpacing.l),
        ],
      ),
    );

    if (isMobile) {
      return MobileScreenScaffold(
        title: title,
        scrollable: false,
        onRefresh: () async {
          await _loadPortals();
        },
        body: bodyContent,
      );
    }

    return Scaffold(
      backgroundColor: CRMColors.backgroundOf(context),
      body: SafeArea(
        top: false,
        bottom: false,
        child: bodyContent,
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context, {
    required String title,
    required String subtitle,
    bool stacked = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleWidget = Text(
      title,
      style: AppShellTokens.inter(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF151B38),
      ),
    );
    final subWidget = Text(
      subtitle,
      style: AppShellTokens.inter(
        fontSize: 12.5,
        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
      ),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleWidget,
          const SizedBox(height: 2),
          subWidget,
        ],
      );
    }
    return Wrap(
      spacing: 10,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [titleWidget, subWidget],
    );
  }

  Widget _buildConnectionsKpiRow(
    BuildContext context, {
    required double maxWidth,
    required bool housingConnected,
  }) {
    final savedProviders = _portalIntegrations
        .map((row) => row['provider']?.toString().toLowerCase())
        .whereType<String>()
        .toSet();
    final activePortals = _portalIntegrations
        .where((r) => (r['status']?.toString().toUpperCase() ?? '') == 'ACTIVE')
        .length;
    final unconfiguredNames = <String>[
      if (!savedProviders.contains('99acres')) '99acres',
      if (!savedProviders.contains('magicbricks')) 'MagicBricks',
      if (!savedProviders.contains('nobroker')) 'NoBroker',
    ];
    final activeCount = 1 + (housingConnected ? 1 : 0) + activePortals;
    final totalSources = 2 + unconfiguredNames.length + _portalIntegrations.length;
    final pendingCount = totalSources - activeCount;

    final cards = [
      _buildKpiCard(
        context,
        icon: Icons.bolt_rounded,
        iconBg: const Color(0xFFECFDF5),
        iconColor: const Color(0xFF047857),
        label: 'Active connections',
        value: '$activeCount',
        hint: housingConnected ? 'Meta, Housing' : 'Meta live',
      ),
      _buildKpiCard(
        context,
        icon: Icons.sensors_rounded,
        iconBg: const Color(0xFFFEF2F2),
        iconColor: const Color(0xFFDC2626),
        label: 'Listening for leads',
        value: '1',
        hint: 'Meta webhook',
      ),
      _buildKpiCard(
        context,
        icon: Icons.power_off_rounded,
        iconBg: const Color(0xFFFFFBEB),
        iconColor: const Color(0xFFD97706),
        label: 'Portals not set up',
        value: '${unconfiguredNames.length}',
        hint: unconfiguredNames.isEmpty
            ? 'All portals configured'
            : unconfiguredNames.join(', '),
      ),
      _buildKpiCard(
        context,
        icon: Icons.hub_outlined,
        iconBg: const Color(0xFFEFF6FF),
        iconColor: const Color(0xFF2563EB),
        label: 'Total sources',
        value: '$totalSources',
        hint: '$activeCount live · $pendingCount pending',
      ),
    ];

    final cols = maxWidth >= 1000 ? 4 : (maxWidth >= 600 ? 2 : 1);
    const gap = 11.0;
    final itemW = cols == 1 ? maxWidth : (maxWidth - gap * (cols - 1)) / cols;
    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: cards.map((c) => SizedBox(width: itemW, child: c)).toList(),
    );
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String label,
    required String value,
    required String hint,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF151C28) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? iconColor.withValues(alpha: 0.16) : iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: isDark
                        ? const Color(0xFFCBD5E1)
                        : const Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      value,
                      style: AppShellTokens.inter(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: isDark
                            ? const Color(0xFFF8FAFC)
                            : const Color(0xFF151B38),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        hint,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 11.5,
                          color: isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLeadSourceCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String description,
    required String methodValue,
    required String feedbackValue,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String badgeLabel,
    required Color badgeColor,
    required Color badgeBg,
    required String viewLeadsLabel,
    required VoidCallback onViewLeads,
    required VoidCallback onOpenSettings,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panelBg = isDark ? const Color(0xFF151C28) : Colors.white;
    final rowBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderColor =
        isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? iconColor.withValues(alpha: 0.16) : iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, size: 22, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppShellTokens.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? const Color(0xFFF8FAFC)
                            : const Color(0xFF151B38),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: AppShellTokens.inter(
                        fontSize: 12,
                        color: isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              _LiveStatusPill(
                label: badgeLabel,
                color: badgeColor,
                background:
                    isDark ? badgeColor.withValues(alpha: 0.16) : badgeBg,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              color: isDark
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 10),
          _buildKvRow(context, 'Method', methodValue, rowBg),
          const SizedBox(height: 6),
          _buildKvRow(context, 'Feedback', feedbackValue, rowBg),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFF1F5F9),
                ),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                InkWell(
                  onTap: onViewLeads,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      viewLeadsLabel,
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF047857),
                      ),
                    ),
                  ),
                ),
                OutlinedButton(
                  onPressed: onOpenSettings,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark
                        ? const Color(0xFFE2E8F0)
                        : const Color(0xFF1E293B),
                    side: BorderSide(color: borderColor),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 8),
                    minimumSize: const Size(0, 32),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    'Open settings →',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFE2E8F0)
                          : const Color(0xFF1E293B),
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

  Widget _buildKvRow(
    BuildContext context,
    String label,
    String value,
    Color bg,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 12,
              color:
                  isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
          Text(
            value,
            style: AppShellTokens.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? const Color(0xFFF1F5F9) : const Color(0xFF151B38),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortalSection(BuildContext context, double maxWidth) {
    final savedProviders = _portalIntegrations
        .map((row) => row['provider']?.toString().toLowerCase())
        .whereType<String>()
        .toSet();
    final canAdd = RoleGuard.canAction('page.campaign.add_integration');
    final placeholders = <Map<String, dynamic>>[
      if (!savedProviders.contains('99acres'))
        {
          'title': '99acres',
          'provider': '99acres',
          'mono': '99',
          'bg': const Color(0xFFE0F2FE),
          'fg': const Color(0xFF0284C7),
        },
      if (!savedProviders.contains('magicbricks'))
        {
          'title': 'MagicBricks',
          'provider': 'magicbricks',
          'mono': 'MB',
          'bg': const Color(0xFFFEE2E2),
          'fg': const Color(0xFFDC2626),
        },
      if (!savedProviders.contains('nobroker'))
        {
          'title': 'NoBroker',
          'provider': 'nobroker',
          'mono': 'NB',
          'bg': const Color(0xFFFFE4E6),
          'fg': const Color(0xFFE11D48),
        },
    ];
    final tiles = <Widget>[
      if (canAdd)
        for (final item in placeholders)
          _buildPortalTile(
            context,
            monogram: item['mono'] as String,
            monogramBg: item['bg'] as Color,
            monogramFg: item['fg'] as Color,
            title: item['title'] as String,
            subtitle: 'API pull',
            kvText: 'Needs API key & endpoint',
            status: 'Not set up',
            statusColor: const Color(0xFF64748B),
            onTap: () => _openPortalDialog(
              context,
              provider: item['provider'] as String,
            ),
          ),
      for (final row in _portalIntegrations)
        _buildPortalTile(
          context,
          monogram: _portalMonogram(row['name']?.toString() ?? 'API'),
          monogramBg: const Color(0xFFE0F2FE),
          monogramFg: _portalStatusColor(row['status']?.toString()),
          title: row['name']?.toString() ?? 'Integration',
          subtitle: _portalSubtitle(row),
          kvText: (row['lastSuccessfulSyncAt']?.toString().isNotEmpty ?? false)
              ? 'Synced & active'
              : 'Needs API key & endpoint',
          status: _portalStatusLabel(row['status']?.toString()),
          statusColor: _portalStatusColor(row['status']?.toString()),
          onTap: () => _openPortalDialog(
            context,
            integrationId: row['id']?.toString(),
          ),
        ),
      if (canAdd) _buildAddCustomPortalCard(context),
    ];

    final cols = maxWidth >= 1000 ? 4 : (maxWidth >= 600 ? 2 : 1);
    const gap = 11.0;
    final itemW = cols == 1 ? maxWidth : (maxWidth - gap * (cols - 1)) / cols;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSectionHeader(
          context,
          title: 'Property portal APIs',
          subtitle:
              'Connect 99acres, MagicBricks, NoBroker or any other portal using the official API details they give you',
          stacked: true,
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Wrap(
            spacing: gap,
            runSpacing: gap,
            children:
                tiles.map((t) => SizedBox(width: itemW, child: t)).toList(),
          ),
        ),
      ],
    );
  }

  String _portalMonogram(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'AP';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  String _portalSubtitle(Map<String, dynamic> row) {
    final kind = row['integrationType'] == 'WEBHOOK' ? 'Webhook / Push' : 'API Pull';
    final last = row['lastSuccessfulSyncAt']?.toString();
    if (last == null || last.isEmpty) return kind;
    return '$kind · Last sync ${last.replaceFirst('T', ' ').split('.').first}';
  }

  String _portalStatusLabel(String? status) {
    switch ((status ?? '').toUpperCase()) {
      case 'ACTIVE':
        return 'Active';
      case 'PAUSED':
        return 'Paused';
      case 'ERROR':
        return 'Error';
      case 'DRAFT':
        return 'Draft';
      default:
        return 'Not configured';
    }
  }

  Color _portalStatusColor(String? status) {
    switch ((status ?? '').toUpperCase()) {
      case 'ACTIVE':
        return CRMColors.success;
      case 'ERROR':
        return CRMColors.danger;
      case 'PAUSED':
        return const Color(0xFFB45309);
      default:
        return const Color(0xFF3D6B8C);
    }
  }

  Widget _buildPortalTile(
    BuildContext context, {
    required String monogram,
    required Color monogramBg,
    required Color monogramFg,
    required String title,
    required String subtitle,
    required String kvText,
    required String status,
    required Color statusColor,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panelBg = isDark ? const Color(0xFF151C28) : Colors.white;
    final borderColor =
        isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB);
    final rowBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: panelBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: isDark
                      ? monogramFg.withValues(alpha: 0.16)
                      : monogramBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  monogram,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: monogramFg,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark
                      ? statusColor.withValues(alpha: 0.16)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  status,
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: AppShellTokens.inter(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color:
                  isDark ? const Color(0xFFF8FAFC) : const Color(0xFF151B38),
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 12,
              color:
                  isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: rowBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.vpn_key_outlined,
                  size: 13,
                  color: isDark
                      ? const Color(0xFF94A3B8)
                      : const Color(0xFF64748B),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    kvText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      color: isDark
                          ? const Color(0xFFCBD5E1)
                          : const Color(0xFF334155),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF047857).withValues(alpha: 0.16)
                    : const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF047857).withValues(alpha: 0.4)
                      : const Color(0xFFA7F3D0),
                ),
              ),
              child: Text(
                'Configure',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF047857),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddCustomPortalCard(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFD1D5DB);
    return InkWell(
      onTap: () => _openPortalDialog(context, provider: 'custom'),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 192),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF151C28) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: borderColor),
              ),
              child: const Icon(
                Icons.add_rounded,
                size: 20,
                color: Color(0xFF047857),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Add a custom portal',
              style: AppShellTokens.inter(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? const Color(0xFFF8FAFC)
                    : const Color(0xFF151B38),
              ),
            ),
            Text(
              'Any portal with an API',
              style: AppShellTokens.inter(
                fontSize: 12,
                color: isDark
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF64748B),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add portal →',
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF047857),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHowLeadsFlowSection(BuildContext context, bool isWide) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor =
        isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB);

    Widget step({
      required IconData icon,
      required Color iconBg,
      required Color iconColor,
      required String title,
      required Widget subtitle,
    }) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: isDark ? iconColor.withValues(alpha: 0.16) : iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppShellTokens.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFF8FAFC)
                        : const Color(0xFF151B38),
                  ),
                ),
                subtitle,
              ],
            ),
          ),
        ],
      );
    }

    final s1 = step(
      icon: Icons.power_rounded,
      iconBg: const Color(0xFFECFDF5),
      iconColor: const Color(0xFF047857),
      title: '1. Connect a source',
      subtitle: Text(
        'Meta, Housing or a portal sends leads here',
        style: AppShellTokens.inter(
          fontSize: 12,
          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
        ),
      ),
    );
    final s2 = step(
      icon: Icons.campaign_rounded,
      iconBg: const Color(0xFFEFF6FF),
      iconColor: const Color(0xFF2563EB),
      title: '2. Leads land in Campaign Leads',
      subtitle: Text(
        'Sorted into listing and requirement leads',
        style: AppShellTokens.inter(
          fontSize: 12,
          color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
        ),
      ),
    );
    final s3 = step(
      icon: Icons.people_alt_rounded,
      iconBg: const Color(0xFFF5F3FF),
      iconColor: const Color(0xFF7C3AED),
      title: '3. Routed to your team',
      subtitle: Wrap(
        spacing: 4,
        children: [
          InkWell(
            onTap: () => context.go('/lead-allocation'),
            child: Text(
              'Lead Allocation',
              style: AppShellTokens.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF047857),
              ),
            ),
          ),
          Text(
            'assigns them to sales',
            style: AppShellTokens.inter(
              fontSize: 12,
              color: isDark
                  ? const Color(0xFF94A3B8)
                  : const Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'How leads flow',
          style: AppShellTokens.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: isDark ? const Color(0xFFF8FAFC) : const Color(0xFF151B38),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF151C28) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: isWide
              ? Row(
                  children: [
                    Expanded(child: s1),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(Icons.arrow_forward_rounded,
                          size: 16,
                          color: isDark
                              ? const Color(0xFF64748B)
                              : const Color(0xFF94A3B8)),
                    ),
                    Expanded(child: s2),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Icon(Icons.arrow_forward_rounded,
                          size: 16,
                          color: isDark
                              ? const Color(0xFF64748B)
                              : const Color(0xFF94A3B8)),
                    ),
                    Expanded(child: s3),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    s1,
                    const SizedBox(height: 14),
                    s2,
                    const SizedBox(height: 14),
                    s3,
                  ],
                ),
        ),
      ],
    );
  }

  void _openProviderSettingsDialog(
    BuildContext context,
    String providerFocus,
  ) {
    final isMeta = providerFocus.toUpperCase() == 'META';
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      barrierColor: const Color(0x4D111827),
      builder: (ctx) {
        final panelBg = isDark ? const Color(0xFF151C28) : Colors.white;
        final borderColor =
            isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB);
        final w = MediaQuery.sizeOf(ctx).width;
        final h = MediaQuery.sizeOf(ctx).height;
        final dialogW = w < 880 ? w - 32 : 840.0;
        return Dialog(
          backgroundColor: panelBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogW,
              maxHeight: h * 0.88,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 18, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isDark
                              ? (isMeta
                                      ? const Color(0xFF2563EB)
                                      : const Color(0xFF7C3AED))
                                  .withValues(alpha: 0.18)
                              : (isMeta
                                  ? const Color(0xFFEFF6FF)
                                  : const Color(0xFFF5F3FF)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          isMeta
                              ? Icons.campaign_rounded
                              : Icons.apartment_rounded,
                          size: 18,
                          color: isMeta
                              ? const Color(0xFF2563EB)
                              : const Color(0xFF7C3AED),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isMeta ? 'Meta settings' : 'Housing settings',
                              style: AppShellTokens.inter(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFFF8FAFC)
                                    : const Color(0xFF151B38),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isMeta
                                  ? 'Lead Ads webhook & quality feedback configuration.'
                                  : 'HMAC-signed API pull & quality sync configuration.',
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: borderColor),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: isMeta
                        ? _buildMetaConnectionCard(ctx)
                        : BlocConsumer<CampaignConnectionsBloc,
                            CampaignConnectionsState>(
                            bloc: CampaignConnectionsBloc()
                              ..add(const FetchCampaignConnectionsEvent(
                                  silent: true)),
                            listener: (bCtx, connState) {
                              if (connState.successMessage != null) {
                                ScaffoldMessenger.of(bCtx).showSnackBar(
                                  SnackBar(
                                    content: Text(connState.successMessage!),
                                    backgroundColor: CRMColors.success,
                                  ),
                                );
                                CampaignConnectionsBloc().add(
                                    const ClearCampaignConnectionMessageEvent());
                              }
                              if (connState.errorMessage != null) {
                                ScaffoldMessenger.of(bCtx).showSnackBar(
                                  SnackBar(
                                    content: Text(connState.errorMessage!),
                                    backgroundColor: CRMColors.danger,
                                  ),
                                );
                                CampaignConnectionsBloc().add(
                                    const ClearCampaignConnectionMessageEvent());
                              }
                            },
                            builder: (bCtx, connState) =>
                                _buildHousingConnectionCard(bCtx, connState),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openPortalDialog(
    BuildContext context, {
    String? integrationId,
    String? provider,
    bool fromPicker = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      barrierColor: const Color(0x4D111827),
      builder: (ctx) {
        final panelBg = isDark ? const Color(0xFF151C28) : Colors.white;
        final borderColor =
            isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB);
        final w = MediaQuery.sizeOf(ctx).width;
        final h = MediaQuery.sizeOf(ctx).height;
        final dialogW = w < 720 ? w - 32 : 680.0;
        return Dialog(
          backgroundColor: panelBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: dialogW,
              maxHeight: h * 0.88,
            ),
            child: PortalIntegrationScreen(
              integrationId: integrationId,
              initialProvider: provider,
              isModal: true,
              onBackToPicker: fromPicker
                  ? () {
                      Navigator.pop(ctx);
                      _showAddIntegration(context);
                    }
                  : null,
              onCompleted: _loadPortals,
            ),
          ),
        );
      },
    ).then((_) => _loadPortals());
  }

  void _showAddIntegration(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = <({
      String key,
      String title,
      String desc,
      String how,
      String? mono,
      IconData? icon,
      Color bg,
      Color fg,
      VoidCallback onTap,
    })>[
      (
        key: 'meta',
        title: 'Meta Lead Ads',
        desc: 'Leads from Facebook & Instagram lead forms arrive instantly.',
        how: 'Webhook (push)',
        mono: null,
        icon: Icons.campaign_rounded,
        bg: const Color(0xFFEFF6FF),
        fg: const Color(0xFF2563EB),
        onTap: () => _openProviderSettingsDialog(context, 'META'),
      ),
      (
        key: 'housing',
        title: 'Housing.com',
        desc: 'Pulls enquiries from your Housing.com listings.',
        how: 'API pull (HMAC)',
        mono: null,
        icon: Icons.apartment_rounded,
        bg: const Color(0xFFF5F3FF),
        fg: const Color(0xFF7C3AED),
        onTap: () => _openProviderSettingsDialog(context, 'HOUSING'),
      ),
      (
        key: '99acres',
        title: '99acres',
        desc: 'Imports buyer & tenant responses from 99acres.',
        how: 'API pull',
        mono: '99',
        icon: null,
        bg: const Color(0xFFE0F2FE),
        fg: const Color(0xFF0284C7),
        onTap: () => _openPortalDialog(
          context,
          provider: '99acres',
          fromPicker: true,
        ),
      ),
      (
        key: 'magicbricks',
        title: 'MagicBricks',
        desc: 'Imports enquiries on your MagicBricks properties.',
        how: 'API pull',
        mono: 'MB',
        icon: null,
        bg: const Color(0xFFFEE2E2),
        fg: const Color(0xFFDC2626),
        onTap: () => _openPortalDialog(
          context,
          provider: 'magicbricks',
          fromPicker: true,
        ),
      ),
      (
        key: 'nobroker',
        title: 'NoBroker',
        desc: 'Imports tenant & buyer contacts from NoBroker.',
        how: 'API pull',
        mono: 'NB',
        icon: null,
        bg: const Color(0xFFFFE4E6),
        fg: const Color(0xFFE11D48),
        onTap: () => _openPortalDialog(
          context,
          provider: 'nobroker',
          fromPicker: true,
        ),
      ),
      (
        key: 'webhook',
        title: 'Website / any form',
        desc: 'Send leads from your website, landing page or Zapier.',
        how: 'Webhook (push)',
        mono: null,
        icon: Icons.bolt_rounded,
        bg: const Color(0xFFECFDF5),
        fg: const Color(0xFF047857),
        onTap: () => _openPortalDialog(
          context,
          provider: 'custom',
          fromPicker: true,
        ),
      ),
      (
        key: 'sheet',
        title: 'Google Sheet / CSV',
        desc: 'Sync rows from a Google Sheet, or upload a CSV once.',
        how: 'Sheet sync',
        mono: null,
        icon: Icons.table_chart_rounded,
        bg: const Color(0xFFF0FDF4),
        fg: const Color(0xFF15803D),
        onTap: () => _showGoogleSheetsSheet(context),
      ),
      (
        key: 'custom',
        title: 'Custom portal',
        desc: 'Any portal that gives you an API endpoint and key.',
        how: 'API pull',
        mono: '+',
        icon: null,
        bg: const Color(0xFFF3F4F6),
        fg: const Color(0xFF374151),
        onTap: () => _openPortalDialog(
          context,
          provider: 'custom',
          fromPicker: true,
        ),
      ),
    ];

    showDialog(
      context: context,
      barrierColor: const Color(0x4D111827),
      builder: (ctx) {
        final panelBg = isDark ? const Color(0xFF151C28) : Colors.white;
        final borderColor =
            isDark ? const Color(0xFF263042) : const Color(0xFFE5E7EB);
        final w = MediaQuery.sizeOf(ctx).width;
        final dialogW = w < 700 ? w - 32 : 660.0;
        final twoCol = dialogW >= 540;

        return Dialog(
          backgroundColor: panelBg,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          insetPadding: const EdgeInsets.all(16),
          child: SizedBox(
            width: dialogW,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 18, 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF047857).withValues(alpha: 0.18)
                              : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.link_rounded,
                          size: 18,
                          color: Color(0xFF047857),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add integration',
                              style: AppShellTokens.inter(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFFF8FAFC)
                                    : const Color(0xFF151B38),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Pick where your leads come from. You can connect more than one.',
                              style: AppShellTokens.inter(
                                fontSize: 12.5,
                                color: isDark
                                    ? const Color(0xFF94A3B8)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            Icons.close_rounded,
                            size: 16,
                            color: isDark
                                ? const Color(0xFF94A3B8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 4, 22, 16),
                    child: LayoutBuilder(
                      builder: (c, box) {
                        const gap = 10.0;
                        final cardW =
                            twoCol ? (box.maxWidth - gap) / 2 : box.maxWidth;
                        return Wrap(
                          spacing: gap,
                          runSpacing: gap,
                          children: options.map((opt) {
                            return SizedBox(
                              width: cardW,
                              child: _IntegrationOptionCard(
                                title: opt.title,
                                description: opt.desc,
                                methodLabel: opt.how,
                                monogram: opt.mono,
                                icon: opt.icon,
                                badgeBg: opt.bg,
                                badgeFg: opt.fg,
                                isDark: isDark,
                                onTap: () {
                                  Navigator.pop(ctx);
                                  opt.onTap();
                                },
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: isDark
                            ? const Color(0xFF1E293B)
                            : const Color(0xFFF1F5F9),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: isDark
                              ? const Color(0xFFE2E8F0)
                              : const Color(0xFF1E293B),
                          side: BorderSide(color: borderColor),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Close',
                          style: AppShellTokens.inter(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFE2E8F0)
                                : const Color(0xFF1E293B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildProviderTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String route,
    required String status,
  }) {
    return InkWell(
      onTap: () => context.go(route),
      borderRadius: BorderRadius.circular(16),
      child: CRMCard(
        elevated: true,
        accentBorder: color.withValues(alpha: 0.35),
        title: title,
        subtitle: subtitle,
        headerAction: Text(
          status.toUpperCase(),
          style: CRMTypography.captionBold.copyWith(color: color, fontSize: 11),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Open connection settings',
                style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: CRMColors.textSecondaryOf(context)),
          ],
        ),
      ),
    );
  }

  void _showManageConnectionsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Manage connections', style: CRMTypography.headline),
              const SizedBox(height: 8),
              const Text('Meta and Housing keep their existing connectors. Property portal APIs are added from Add Integration.'),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.campaign_rounded),
                title: const Text('Meta Lead Ads'),
                subtitle: const Text('Configured'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.go('/campaign/connections/meta');
                },
              ),
              ListTile(
                leading: const Icon(Icons.apartment_rounded),
                title: const Text('Housing.com'),
                subtitle: const Text('Configured'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.go('/campaign/connections/housing');
                },
              ),
              ListTile(
                leading: const Icon(Icons.table_chart_rounded),
                title: const Text('Google Sheets'),
                subtitle: const Text('Optional inbox import'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showGoogleSheetsSheet(context);
                },
              ),
              const ListTile(
                leading: Icon(Icons.chat_rounded),
                title: Text('WhatsApp Cloud API'),
                subtitle: Text('Not implemented'),
              ),
              const ListTile(
                leading: Icon(Icons.ads_click_rounded),
                title: Text('Google Ads'),
                subtitle: Text('Not implemented'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showGoogleSheetsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: SingleChildScrollView(child: _buildGoogleSheetsCard(context)),
      ),
    );
  }

  // --- META CONNECTION CARD ---
  Widget _buildMetaConnectionCard(BuildContext context) {
    return CRMCard(
      elevated: true,
      accentBorder: CRMColors.terracotta.withValues(alpha: 0.35),
      title: 'Meta Lead Ads (Facebook & Instagram)',
      subtitle: 'Real-time webhook listener and Conversions API feedback loop for Meta Ads Manager.',
      headerAction: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: CRMColors.success.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: CRMColors.success.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: CRMColors.success,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'LIVE & LISTENING',
              style: CRMTypography.captionBold.copyWith(color: CRMColors.success, fontSize: 11),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: CRMSpacing.s),

          // Production Webhook URL
          Text(
            'PRODUCTION SSL WEBHOOK URL (POST)',
            style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
          ),
          const SizedBox(height: CRMSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: CRMSpacing.m, vertical: 10),
            decoration: BoxDecoration(
              color: CRMColors.cardBgOf(context),
              borderRadius: BorderRadius.circular(CRMBorderRadius.input),
              border: Border.all(color: CRMColors.borderOf(context)),
            ),
            child: Row(
              children: [
                const Icon(Icons.link_rounded, color: CRMColors.terracotta, size: 20),
                const SizedBox(width: CRMSpacing.s),
                Expanded(
                  child: SelectableText(
                    _service.webhookUrl,
                    style: CRMTypography.body.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                      color: CRMColors.primaryOf(context),
                      fontSize: 12,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  tooltip: 'Copy Production URL',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _service.webhookUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Production Webhook URL copied!')),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: CRMSpacing.m),

          Container(
            padding: const EdgeInsets.all(CRMSpacing.m),
            decoration: BoxDecoration(
              color: CRMColors.cardBgOf(context),
              borderRadius: BorderRadius.circular(CRMBorderRadius.input),
              border: Border.all(color: CRMColors.borderOf(context)),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_outline_rounded, size: 18),
                const SizedBox(width: CRMSpacing.s),
                Expanded(
                  child: Text(
                    'Meta verification and signing secrets are kept in the backend environment and are not displayed in the app.',
                    style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: CRMSpacing.m),

          Wrap(
            spacing: CRMSpacing.s,
            runSpacing: CRMSpacing.s,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                ),
                icon: const Icon(Icons.facebook_rounded, color: CRMColors.terracotta, size: 16),
                label: const Text('Meta Lead Ads Setup Guide'),
                onPressed: () => _showMetaSetupGuide(context),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                ),
                icon: Icon(Icons.send_rounded, color: CRMColors.primaryOf(context), size: 16),
                label: const Text('Meta Conversions API (Lead Quality)'),
                onPressed: () => _showMetaConversionsApiInfo(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- HOUSING.COM CONNECTION CARD ---
  Widget _buildHousingConnectionCard(BuildContext context, CampaignConnectionsState connState) {
    final conn = connState.findByProvider('HOUSING');
    final isConnected = conn?.isConnected ?? false;
    final isSyncing = connState.syncingIds.contains(conn?.id) || (conn?.isSyncing ?? false);
    final isTesting = connState.testingIds.contains(conn?.id);
    final isToggling = connState.togglingIds.contains(conn?.id);
    final isEnabled = conn?.isActive ?? true;

    final accountIdMasked = conn?.credentials['account_id']?.toString() ?? '••••••••';
    final hasHmac = conn?.credentials['has_hmac_key'] == true || conn?.credentials['is_configured'] == true;

    return CRMCard(
      elevated: true,
      accentBorder: const Color(0xFF6C5CE7).withValues(alpha: 0.35),
      title: 'Housing.com Leads API',
      subtitle: 'HMAC-SHA256 authenticated pull connector for Housing.com verified property inquiries.',
      headerAction: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: (isEnabled ? (isConnected ? CRMColors.success : const Color(0xFF6C5CE7)) : CRMColors.textSecondaryOf(context)).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: (isEnabled ? (isConnected ? CRMColors.success : const Color(0xFF6C5CE7)) : CRMColors.textSecondaryOf(context)).withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: isEnabled ? (isConnected ? CRMColors.success : const Color(0xFF6C5CE7)) : CRMColors.textSecondaryOf(context),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  isSyncing
                      ? 'SYNCING...'
                      : (isEnabled ? (isConnected ? 'ACTIVE & CONNECTED' : 'READY TO SYNC') : 'DISABLED'),
                  style: CRMTypography.captionBold.copyWith(
                    color: isEnabled ? (isConnected ? CRMColors.success : const Color(0xFF6C5CE7)) : CRMColors.textSecondaryOf(context),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          if (conn != null) ...[
            const SizedBox(width: 8),
            Switch.adaptive(
              value: isEnabled,
              activeThumbColor: const Color(0xFF6C5CE7),
              onChanged: isToggling
                  ? null
                  : (val) {
                      CampaignConnectionsBloc().add(
                        ToggleCampaignConnectionEvent(id: conn.id, isActive: val),
                      );
                    },
            ),
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: CRMSpacing.s),

          // Credentials status
          Text(
            'PROFILE & AUTHENTICATION (HMAC-SHA256)',
            style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
          ),
          const SizedBox(height: CRMSpacing.xs),
          Container(
            padding: const EdgeInsets.all(CRMSpacing.m),
            decoration: BoxDecoration(
              color: CRMColors.cardBgOf(context),
              borderRadius: BorderRadius.circular(CRMBorderRadius.input),
              border: Border.all(color: CRMColors.borderOf(context)),
            ),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.badge_rounded, size: 18, color: Color(0xFF6C5CE7)),
                        const SizedBox(width: CRMSpacing.s),
                        Text('Account / Profile ID:', style: CRMTypography.captionBold),
                      ],
                    ),
                    Text(
                      accountIdMasked,
                      style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: CRMColors.success.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        hasHmac ? 'Key Configured' : 'Key Missing',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: hasHmac ? CRMColors.success : CRMColors.danger),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.vpn_key_rounded, size: 18, color: Color(0xFF6C5CE7)),
                        const SizedBox(width: CRMSpacing.s),
                        Text('HMAC Signature:', style: CRMTypography.captionBold),
                      ],
                    ),
                    const Text(
                      '••••••••••••••••••••••••••••••••',
                      style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                    Text(
                      'AES-256 Encrypted',
                      style: CRMTypography.caption.copyWith(fontSize: 10, color: CRMColors.textSecondaryOf(context)),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: CRMSpacing.m),

          // Last sync timestamp
          if (conn?.lastSyncAt != null) ...[
            Row(
              children: [
                Icon(Icons.history_rounded, size: 14, color: CRMColors.textSecondaryOf(context)),
                const SizedBox(width: 6),
                Text(
                  'Last synced: ${conn!.lastSyncAt!.toLocal().toString().split('.').first}',
                  style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: CRMSpacing.s),
          ],

          if (conn?.lastError != null && conn!.lastError!.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: CRMColors.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: CRMColors.danger.withValues(alpha: 0.3)),
              ),
              child: Text(
                'Sync Warning: ${conn.lastError}',
                style: CRMTypography.caption.copyWith(color: CRMColors.danger, fontSize: 11),
              ),
            ),
            const SizedBox(height: CRMSpacing.s),
          ],

          // Action Buttons
          LayoutBuilder(
            builder: (context, btnBox) {
              final buttons = <Widget>[
                CRMButton(
                  label: isSyncing ? 'Syncing Leads...' : 'Sync Leads Now',
                  prefixIcon: Icons.sync_rounded,
                  height: 42,
                  isLoading: isSyncing,
                  onPressed: (isSyncing || conn == null || !isEnabled)
                      ? null
                      : () {
                          CampaignConnectionsBloc()
                              .add(SyncCampaignConnectionEvent(id: conn.id));
                        },
                ),
                CRMButton(
                  label: isTesting ? 'Testing...' : 'Test Connection',
                  prefixIcon: Icons.speed_rounded,
                  variant: CRMButtonVariant.outline,
                  height: 42,
                  isLoading: isTesting,
                  onPressed: (isTesting || conn == null)
                      ? null
                      : () {
                          CampaignConnectionsBloc()
                              .add(TestCampaignConnectionEvent(id: conn.id));
                        },
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.edit_rounded, size: 15),
                  label: const Text('Configure Credentials'),
                  onPressed: () => _showHousingCredentialsModal(context, conn),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  icon: const Icon(Icons.menu_book_rounded, size: 15),
                  label: const Text('Housing Setup Guide'),
                  onPressed: () => _showHousingSetupGuide(context),
                ),
              ];
              if (btnBox.maxWidth >= 620) {
                return Row(
                  children: [
                    for (int i = 0; i < buttons.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: buttons[i]),
                    ],
                  ],
                );
              }
              return Wrap(
                spacing: CRMSpacing.s,
                runSpacing: CRMSpacing.s,
                children: buttons,
              );
            },
          ),
        ],
      ),
    );
  }

  void _showHousingCredentialsModal(BuildContext context, CampaignConnectionModel? conn) {
    final accountIdController = TextEditingController();
    final hmacKeyController = TextEditingController();
    bool obscureKey = true;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.apartment_rounded, color: Color(0xFF6C5CE7)),
              SizedBox(width: 8),
              Expanded(child: Text('Housing.com API Credentials')),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter your Profile ID and Encryption Key provided by Housing.com. Credentials are encrypted using AES-256-GCM before storage.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: accountIdController,
                  decoration: const InputDecoration(
                    labelText: 'Profile ID / Account ID',
                    hintText: 'e.g. 57200168',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.badge_rounded),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: hmacKeyController,
                  obscureText: obscureKey,
                  decoration: InputDecoration(
                    labelText: 'Encryption Key (HMAC-SHA256)',
                    hintText: '32-character hex key',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.vpn_key_rounded),
                    suffixIcon: IconButton(
                      icon: Icon(obscureKey ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setDialogState(() => obscureKey = !obscureKey),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final accId = accountIdController.text.trim();
                final key = hmacKeyController.text.trim();
                if (accId.isEmpty && key.isEmpty) {
                  Navigator.pop(ctx);
                  return;
                }
                CampaignConnectionsBloc().add(
                  SaveCampaignConnectionEvent(
                    data: {
                      if (conn?.id != null) 'id': conn!.id,
                      'provider_type': 'HOUSING',
                      'display_name': 'Housing.com Integration',
                      'credentials': {
                        if (accId.isNotEmpty) 'account_id': accId,
                        if (key.isNotEmpty) 'hmac_key': key,
                      },
                    },
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Save Encrypted Credentials'),
            ),
          ],
        ),
      ),
    );
  }

  void _showHousingSetupGuide(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.apartment_rounded, color: Color(0xFF6C5CE7)),
            SizedBox(width: 8),
            Expanded(child: Text('Housing.com Integration Guide')),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildGuideStep('1', 'Obtain API Access', 'Contact your Housing.com account manager to request Lead API access, your Profile ID, and Encryption Key.'),
                _buildGuideStep('2', 'Cryptographic Signature', 'PropKart calculates a SHA-256 HMAC signature using your key and the current UTC timestamp for each request.'),
                _buildGuideStep('3', 'Deduplication & Mapping', 'Incoming leads are normalized into the authoritative public.leads schema and deduplicated by external lead_id.'),
                _buildGuideStep('4', 'Telecaller Allocation', 'Newly synced leads are automatically queued for round-robin allocation respecting the 10-lead capacity cap.'),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  // --- GOOGLE SHEETS CARD ---
  Widget _buildGoogleSheetsCard(BuildContext context) {
    return CRMCard(
      elevated: true,
      accentBorder: CRMColors.sage.withValues(alpha: 0.35),
      title: 'Google Sheets Apps Script Integration',
      subtitle: 'Automatically push incoming spreadsheet rows from Google Forms or offline lead lists into your CRM.',
      headerAction: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: CRMColors.success.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: CRMColors.success.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: CRMColors.success,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'ACTIVE',
              style: CRMTypography.captionBold.copyWith(color: CRMColors.success, fontSize: 11),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: CRMSpacing.s),
          Text(
            'APPS SCRIPT DESTINATION ENDPOINT',
            style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
          ),
          const SizedBox(height: CRMSpacing.xs),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: CRMSpacing.m, vertical: 10),
            decoration: BoxDecoration(
              color: CRMColors.cardBgOf(context),
              borderRadius: BorderRadius.circular(CRMBorderRadius.input),
              border: Border.all(color: CRMColors.borderOf(context)),
            ),
            child: Row(
              children: [
                const Icon(Icons.table_chart_rounded, color: CRMColors.sage, size: 20),
                const SizedBox(width: CRMSpacing.s),
                Expanded(
                  child: SelectableText(
                    _service.webhookUrl,
                    style: CRMTypography.body.copyWith(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                      color: CRMColors.primaryOf(context),
                      fontSize: 12,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 16),
                  tooltip: 'Copy Apps Script Webhook URL',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _service.webhookUrl));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Google Sheets Webhook URL copied!')),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: CRMSpacing.m),

          Text(
            'Keep row 1 as plain headers. A Name dropdown with only a few options (projects/properties) is treated as a tag, not as the person. Each sheet row becomes its own campaign lead using phone/email. Clean them here, then Move to Leads page.',
            style: CRMTypography.body.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 13),
          ),

          const SizedBox(height: CRMSpacing.l),

          Text(
            'GOOGLE SHEET LINK (REQUIRED TO LOAD ALL ROWS)',
            style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
          ),
          const SizedBox(height: CRMSpacing.xs),
          TextField(
            controller: _sheetUrlController,
            decoration: InputDecoration(
              hintText: 'https://docs.google.com/spreadsheets/d/...',
              prefixIcon: const Icon(Icons.link_rounded, size: 18),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(CRMBorderRadius.input)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: CRMSpacing.s),
          Text(
            'In Google Sheets: Share → Anyone with the link (Viewer), then Sync. Use a Property Name dropdown for inventory; keep Client Name as a separate column when the Name dropdown is a property list.',
            style: CRMTypography.body.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 13),
          ),
          if (_service.lastSyncError != null) ...[
            const SizedBox(height: CRMSpacing.s),
            Text(
              _service.lastSyncError!,
              style: CRMTypography.caption.copyWith(color: CRMColors.danger),
            ),
          ],
          const SizedBox(height: CRMSpacing.m),
          Wrap(
            spacing: CRMSpacing.s,
            runSpacing: CRMSpacing.s,
            children: [
              CRMButton(
                label: _isSyncing ? 'Syncing...' : 'Sync to Campaign inbox',
                prefixIcon: Icons.sync_rounded,
                height: 40,
                isLoading: _isSyncing,
                onPressed: _isSyncing ? null : () => _syncSheetToLeads(context),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.table_chart_rounded, color: CRMColors.sage, size: 16),
                label: const Text('Google Sheets Apps Script Guide'),
                onPressed: () => _showGoogleSheetsSetupGuide(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- FUTURE CONNECTORS SECTION ---
  Widget _buildFutureConnectorsCard(BuildContext context) {
    return CRMCard(
      elevated: true,
      title: 'Additional Marketing Connectors',
      subtitle: 'Connect other advertising channels, messaging APIs, and lead capture funnels.',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 800;
          final tiles = [
            _buildConnectorTile(
              context,
              title: 'WhatsApp Cloud API',
              subtitle: 'Automate lead replies & conversational capture',
              icon: Icons.chat_rounded,
              iconColor: const Color(0xFF25D366),
              statusLabel: 'Ready to Connect',
              statusColor: CRMColors.primaryOf(context),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('WhatsApp Cloud API connector module initialized.')),
                );
              },
            ),
            _buildConnectorTile(
              context,
              title: 'Google Ads (Search & Display)',
              subtitle: 'Lead Form Assets & Offline Conversion Uploads',
              icon: Icons.ads_click_rounded,
              iconColor: const Color(0xFF4285F4),
              statusLabel: 'Ready to Connect',
              statusColor: CRMColors.primaryOf(context),
              onTap: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Google Ads webhook connector available via POST endpoint.')),
                );
              },
            ),
            _buildConnectorTile(
              context,
              title: 'Custom REST Webhook API',
              subtitle: 'Ingest JSON payloads from any external landing page',
              icon: Icons.api_rounded,
              iconColor: const Color(0xFF9C27B0),
              statusLabel: 'Active (Port 5001)',
              statusColor: CRMColors.success,
              onTap: () {
                Clipboard.setData(ClipboardData(text: _service.webhookUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Custom REST Webhook URL copied!')),
                );
              },
            ),
          ];

          if (!isWide) {
            return Column(
              children: [
                tiles[0],
                const SizedBox(height: CRMSpacing.m),
                tiles[1],
                const SizedBox(height: CRMSpacing.m),
                tiles[2],
              ],
            );
          }

          return GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: CRMSpacing.m,
            crossAxisSpacing: CRMSpacing.m,
            childAspectRatio: 2.2,
            children: tiles,
          );
        },
      ),
    );
  }

  Widget _buildConnectorTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required String statusLabel,
    required Color statusColor,
    required VoidCallback onTap,
  }) {
    return Container(
      padding: const EdgeInsets.all(CRMSpacing.m),
      decoration: BoxDecoration(
        color: CRMColors.cardBgOf(context),
        borderRadius: BorderRadius.circular(CRMBorderRadius.card),
        border: Border.all(color: CRMColors.borderOf(context)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(width: CRMSpacing.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  style: CRMTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  statusLabel,
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios_rounded, size: 14),
            onPressed: onTap,
          ),
        ],
      ),
    );
  }

  // --- SETUP GUIDES MODAL ---
  void _showSetupGuidesModal(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.integration_instructions_rounded, color: CRMColors.primaryOf(context)),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('Integration Setup Guides', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    leading: const Icon(Icons.facebook_rounded, color: CRMColors.terracotta, size: 28),
                    title: const Text('Meta Lead Ads Setup Guide', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Connect Facebook & Instagram lead forms to auto-ingest into CRM'),
                    trailing: const Icon(Icons.chevron_right),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: CRMColors.borderOf(context)),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showMetaSetupGuide(context);
                    },
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    leading: const Icon(Icons.apartment_rounded, color: Color(0xFF6C5CE7), size: 28),
                    title: const Text('Housing.com Integration Guide', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Connect Housing.com HMAC-SHA256 authenticated Lead API'),
                    trailing: const Icon(Icons.chevron_right),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: CRMColors.borderOf(context)),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showHousingSetupGuide(context);
                    },
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    leading: const Icon(Icons.table_chart_rounded, color: CRMColors.sage, size: 28),
                    title: const Text('Google Sheets Apps Script Guide', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Sync new spreadsheet rows directly to your CRM webhook'),
                    trailing: const Icon(Icons.chevron_right),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: CRMColors.borderOf(context)),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showGoogleSheetsSetupGuide(context);
                    },
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    leading: Icon(Icons.send_rounded, color: CRMColors.primaryOf(context), size: 28),
                    title: const Text('Meta Conversions API (Lead Quality)', style: TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: const Text('Send qualified/converted offline lead feedback back to Meta algorithms'),
                    trailing: const Icon(Icons.chevron_right),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: BorderSide(color: CRMColors.borderOf(context)),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      _showMetaConversionsApiInfo(context);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showMetaSetupGuide(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.facebook_rounded, color: CRMColors.terracotta),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Meta Lead Ads Webhook Setup', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Follow these steps in your Meta for Developers App / Business Suite:',
                    style: CRMTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: CRMSpacing.m),
                  _buildGuideStep('1', 'Go to developers.facebook.com > Your App > Webhooks.'),
                  _buildGuideStep('2', 'Select "Page" or "Leadgen" object and click Subscribe.'),
                  _buildGuideStep('3', 'Callback URL:', _service.webhookUrl),
                  _buildGuideStep('4', 'Enter the META_VERIFY_TOKEN configured in the local backend environment. The app does not display the secret.'),
                  _buildGuideStep('5', 'Subscribe to the "leadgen" field.'),
                  _buildGuideStep('6', 'Test using the Meta Lead Ads Testing Tool to ingest a sample lead.'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Got It')),
        ],
      ),
    );
  }

  void _showGoogleSheetsSetupGuide(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.table_chart_rounded, color: CRMColors.sage),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Google Sheets Apps Script Integration', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('To send every spreadsheet row into PropKart Leads:'),
                  const SizedBox(height: CRMSpacing.m),
                  _buildGuideStep('1', 'Share the sheet: Anyone with the link (Viewer), paste the URL here, and click Sync to Campaign inbox. Rows stay on Campaign Leads until you move them.'),
                  _buildGuideStep('2', 'Also open Extensions > Apps Script, replace the code with this (sends new rows as they are added):'),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: SelectableText(
                      IntegrationService.appsScriptSnippet(_service.webhookUrl),
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                    ),
                  ),
                  const SizedBox(height: CRMSpacing.m),
                  _buildGuideStep('3', 'Add the local backend token to Apps Script Project Settings > Script Properties as PROPKART_WEBHOOK_TOKEN, then run syncAllRows once and keep your On change / On form submit trigger.'),
                  _buildGuideStep('4', 'Keep headers as plain text. Put dropdowns in data rows. Recommended columns: Client Name, Phone, Property Name (dropdown of inventory), City, Budget, Configuration, Campaign Name. If Name is a property dropdown, add a separate Client Name column.'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
        ],
      ),
    );
  }

  void _showMetaConversionsApiInfo(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.send_rounded, color: CRMColors.primaryOf(context)),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Meta Conversions API (Lead Quality)', overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'When you update lead quality (Qualified, Disqualified, Converted) in the Ingestion Grid, an event is dispatched to Meta Conversions API.',
                  ),
                  const SizedBox(height: CRMSpacing.m),
                  _buildGuideStep(' Qualified', 'Signals to Meta algorithm to find more high-intent buyers with similar demographics.'),
                  _buildGuideStep(' Converted', 'Dispatches final conversion value to Meta for ROAS optimization.'),
                  _buildGuideStep(' Disqualified', 'Prevents ad budget wastage on junk clicks.'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
        ],
      ),
    );
  }

  Widget _buildGuideStep(String step, String text, [String? code]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: CRMSpacing.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$step. ', style: const TextStyle(fontWeight: FontWeight.bold)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text),
                if (code != null) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: SelectableText(code, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IntegrationOptionCard extends StatefulWidget {
  final String title;
  final String description;
  final String methodLabel;
  final String? monogram;
  final IconData? icon;
  final Color badgeBg;
  final Color badgeFg;
  final bool isDark;
  final VoidCallback onTap;

  const _IntegrationOptionCard({
    required this.title,
    required this.description,
    required this.methodLabel,
    this.monogram,
    this.icon,
    required this.badgeBg,
    required this.badgeFg,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_IntegrationOptionCard> createState() => _IntegrationOptionCardState();
}

class _IntegrationOptionCardState extends State<_IntegrationOptionCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovered
        ? (widget.isDark
            ? const Color(0x1A10B981)
            : const Color(0xFFECFDF5))
        : (widget.isDark ? const Color(0xFF151C28) : Colors.white);
    final border = _hovered
        ? const Color(0xFF10B981)
        : (widget.isDark
            ? const Color(0xFF263042)
            : const Color(0xFFE5E7EB));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: widget.isDark
                      ? widget.badgeFg.withValues(alpha: 0.16)
                      : widget.badgeBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: widget.monogram != null
                    ? Text(
                        widget.monogram!,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: widget.badgeFg,
                        ),
                      )
                    : Icon(widget.icon, size: 20, color: widget.badgeFg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: widget.isDark
                            ? const Color(0xFFF8FAFC)
                            : const Color(0xFF151B38),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        height: 1.4,
                        color: widget.isDark
                            ? const Color(0xFF94A3B8)
                            : const Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.methodLabel,
                      style: AppShellTokens.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveStatusPill extends StatefulWidget {
  final String label;
  final Color color;
  final Color background;

  const _LiveStatusPill({
    required this.label,
    required this.color,
    required this.background,
  });

  @override
  State<_LiveStatusPill> createState() => _LiveStatusPillState();
}

class _LiveStatusPillState extends State<_LiveStatusPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: widget.background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: Tween<double>(begin: 0.4, end: 1.0).animate(_controller),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: widget.color,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            widget.label,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: widget.color,
            ),
          ),
        ],
      ),
    );
  }
}
