import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/mobile/mobile.dart';
import '../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/design_system/widgets/crm_permission_denied.dart';
import '../../../core/security/role_guard.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../bloc/campaign_connections_bloc.dart';
import '../models/campaign_connection_model.dart';
import '../services/campaign_connections_service.dart';
import '../services/portal_integrations_service.dart';
import '../widgets/sources_widgets.dart';

enum _SourceKind { connection, portal }

class _SourceItem {
  final String? id;
  final _SourceKind kind;
  final String name;
  final String subtitle;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String statusLabel;
  final SourcesBadgeTone statusTone;
  final String typeLabel;
  final bool live;
  final String route;
  final String settingsRoute;
  final bool canDelete;
  final bool canToggle;

  const _SourceItem({
    required this.id,
    required this.kind,
    required this.name,
    required this.subtitle,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.statusLabel,
    required this.statusTone,
    required this.typeLabel,
    required this.live,
    required this.route,
    required this.settingsRoute,
    this.canDelete = false,
    this.canToggle = false,
  });
}

/// Lists every campaign source added for the workspace matching `sources.html`,
/// with search, live/paused filtering, sync/pause/delete actions, and quick-add tiles.
class SourcesScreen extends StatefulWidget {
  final CampaignConnectionsService? connectionsService;
  final PortalIntegrationsService? portalsService;

  const SourcesScreen({
    super.key,
    this.connectionsService,
    this.portalsService,
  });

  @override
  State<SourcesScreen> createState() => _SourcesScreenState();
}

class _SourcesScreenState extends State<SourcesScreen> {
  late final PortalIntegrationsService _portals =
      widget.portalsService ?? PortalIntegrationsService();
  late final CampaignConnectionsService _connections =
      widget.connectionsService ?? CampaignConnectionsService();

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  List<Map<String, dynamic>> _portalIntegrations = [];
  bool _loadingPortals = true;
  final Set<String> _busySourceKeys = {};
  final Set<String> _sessionConnectionIds = {};

  CampaignConnectionsBloc _resolveBloc(BuildContext context) {
    try {
      return context.read<CampaignConnectionsBloc>();
    } catch (_) {
      return CampaignConnectionsBloc();
    }
  }

  @override
  void initState() {
    super.initState();
    _loadPortals();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _resolveBloc(context)
          .add(const FetchCampaignConnectionsEvent(silent: true));
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadPortals({bool force = false}) async {
    try {
      final rows = force ? await _portals.list() : await _portals.listCached();
      if (mounted) setState(() => _portalIntegrations = rows);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _loadingPortals = false);
    }
  }

  Future<void> _refresh() async {
    _resolveBloc(context)
        .add(const FetchCampaignConnectionsEvent(silent: true));
    await _loadPortals(force: true);
  }

  String _busyKey(_SourceItem item) => '${item.kind.name}:${item.id ?? item.name}';

  Future<void> _syncSource(_SourceItem item) async {
    if (item.id == null) return;
    final key = _busyKey(item);
    setState(() => _busySourceKeys.add(key));
    try {
      if (item.kind == _SourceKind.connection) {
        await _connections.syncConnection(item.id!);
      } else {
        await _portals.test(item.id!);
      }
      if (!mounted) return;
      showSourcesToast(
        context,
        'Synced ${item.name} just now',
        icon: Icons.sync_rounded,
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      showSourcesToast(
        context,
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busySourceKeys.remove(key));
    }
  }

  Future<void> _toggleSourceLive(_SourceItem item) async {
    if (item.id == null) return;
    final nextLive = !item.live;
    final key = _busyKey(item);
    setState(() {
      _busySourceKeys.add(key);
      if (item.kind == _SourceKind.connection) {
        _sessionConnectionIds.add(item.id!);
      }
    });

    try {
      if (item.kind == _SourceKind.connection) {
        await _connections.toggleConnection(item.id!, nextLive);
      } else if (nextLive) {
        await _portals.activate(item.id!);
      } else {
        await _portals.pause(item.id!);
      }
      if (!mounted) return;
      showSourcesToast(
        context,
        nextLive
            ? '${item.name} resumed · new leads will come in again'
            : '${item.name} paused · no new leads until you resume',
        icon: nextLive
            ? Icons.play_arrow_rounded
            : Icons.pause_circle_outline_rounded,
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      showSourcesToast(
        context,
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busySourceKeys.remove(key));
    }
  }

  Future<void> _deleteSource(_SourceItem item) async {
    if (item.id == null) return;
    final confirmed = await showSourcesDeleteDialog(context, name: item.name);
    if (confirmed != true || !mounted) return;

    final key = _busyKey(item);
    setState(() => _busySourceKeys.add(key));
    try {
      if (item.kind == _SourceKind.connection) {
        await _connections.deleteConnection(item.id!);
      } else {
        await _portals.remove(item.id!);
      }
      if (!mounted) return;
      showSourcesToast(
        context,
        '${item.name} campaign deleted',
        icon: Icons.delete_outline_rounded,
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      showSourcesToast(
        context,
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _busySourceKeys.remove(key));
    }
  }

  List<_SourceItem> _buildSourceItems(
    BuildContext context,
    String userRole,
    CampaignConnectionsState connState,
    bool isDark,
  ) {
    final loaded = connState.status == CampaignConnectionsStatus.success;
    final failed = connState.status == CampaignConnectionsStatus.failure;
    final meta = connState.findByProvider('META');
    final housing = connState.findByProvider('HOUSING');
    final showMeta = (loaded && meta != null) || failed;
    final showHousing = (loaded && housing != null) || failed;
    final canManage =
        RoleGuard.isAdmin(userRole) || RoleGuard.isSuperAdmin(userRole);

    final items = <_SourceItem>[];

    if (showMeta && RoleGuard.canViewPage(userRole, '/campaign/meta')) {
      final live = meta?.isActive ?? true;
      items.add(
        _SourceItem(
          id: meta?.id,
          kind: _SourceKind.connection,
          name: 'Meta',
          subtitle: 'Meta Ads lead forms (Facebook & Instagram)',
          icon: Icons.campaign_outlined,
          iconBg: isDark ? const Color(0xFF172554) : const Color(0xFFEFF6FF),
          iconFg: isDark ? const Color(0xFF93C5FD) : const Color(0xFF2563EB),
          statusLabel: live ? 'Listening' : 'Paused',
          statusTone: live ? SourcesBadgeTone.red : SourcesBadgeTone.gray,
          typeLabel: 'Webhook',
          live: live,
          route: '/campaign/meta',
          settingsRoute: '/campaign/connections',
          canDelete: canManage && meta != null,
          canToggle: canManage && meta != null,
        ),
      );
    }

    if (showHousing && RoleGuard.canViewPage(userRole, '/campaign/housing')) {
      final live = housing?.isActive ?? true;
      items.add(
        _SourceItem(
          id: housing?.id,
          kind: _SourceKind.connection,
          name: 'Housing',
          subtitle: 'Housing.com verified property inquiries',
          icon: Icons.apartment_rounded,
          iconBg: isDark ? const Color(0xFF2B214D) : const Color(0xFFF5F3FF),
          iconFg: isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED),
          statusLabel: !live
              ? 'Paused'
              : (housing?.isConnected == true ? 'Connected' : 'Ready'),
          statusTone: live ? SourcesBadgeTone.violet : SourcesBadgeTone.gray,
          typeLabel: 'API pull',
          live: live,
          route: '/campaign/housing',
          settingsRoute: '/campaign/connections',
          canDelete: canManage && housing != null,
          canToggle: canManage && housing != null,
        ),
      );
    }

    for (final row in _portalIntegrations) {
      final id = row['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final statusUpper = (row['status']?.toString() ?? '').toUpperCase();
      final live = statusUpper != 'PAUSED';
      items.add(
        _SourceItem(
          id: id,
          kind: _SourceKind.portal,
          name: row['name']?.toString() ?? 'Portal',
          subtitle: _portalSubtitle(row),
          icon: Icons.hub_outlined,
          iconBg: isDark ? const Color(0xFF0F2933) : const Color(0xFFECFEFF),
          iconFg: isDark ? const Color(0xFF67E8F9) : const Color(0xFF0891B2),
          statusLabel: _portalStatusLabel(statusUpper),
          statusTone: _portalStatusTone(statusUpper),
          typeLabel:
              row['integrationType'] == 'WEBHOOK' ? 'Webhook' : 'API pull',
          live: live,
          route: '/campaign/portal-leads/$id',
          settingsRoute: '/campaign/connections',
          canDelete: canManage,
          canToggle: canManage,
        ),
      );
    }

    for (final conn in _otherConnections(connState.connections)) {
      final live = conn.isActive;
      items.add(
        _SourceItem(
          id: conn.id,
          kind: _SourceKind.connection,
          name: conn.displayName,
          subtitle: 'Campaign connection',
          icon: Icons.extension_rounded,
          iconBg: isDark
              ? AppShellTokens.emeraldBgDark
              : AppShellTokens.emeraldBg,
          iconFg: isDark
              ? AppShellTokens.emeraldLightText
              : AppShellTokens.emerald,
          statusLabel: live ? 'Active' : 'Paused',
          statusTone: live ? SourcesBadgeTone.green : SourcesBadgeTone.gray,
          typeLabel: conn.providerType == 'GOOGLE_SHEETS'
              ? 'Sheet sync'
              : 'Webhook',
          live: live,
          route:
              '/campaign/leads?source=${Uri.encodeComponent(conn.displayName)}',
          settingsRoute: '/campaign/connections',
          canDelete: canManage,
          canToggle: canManage,
        ),
      );
    }

    return items;
  }

  Iterable<CampaignConnectionModel> _otherConnections(
    List<CampaignConnectionModel> connections,
  ) {
    return connections.where((conn) {
      final type = conn.providerType.toUpperCase();
      return type != 'HOUSING' &&
          type != 'META' &&
          (conn.isActive || _sessionConnectionIds.contains(conn.id));
    });
  }

  String _portalSubtitle(Map<String, dynamic> row) {
    final kind =
        row['integrationType'] == 'WEBHOOK' ? 'Webhook / Push' : 'API pull';
    final provider = row['provider']?.toString() ?? '';
    return provider.isEmpty
        ? 'Property portal · $kind'
        : 'Property portal · $provider · $kind';
  }

  String _portalStatusLabel(String statusUpper) {
    switch (statusUpper) {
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

  SourcesBadgeTone _portalStatusTone(String statusUpper) {
    switch (statusUpper) {
      case 'ACTIVE':
        return SourcesBadgeTone.green;
      case 'ERROR':
        return SourcesBadgeTone.red;
      case 'PAUSED':
        return SourcesBadgeTone.gray;
      case 'DRAFT':
        return SourcesBadgeTone.amber;
      default:
        return SourcesBadgeTone.blue;
    }
  }

  List<_SourceItem> _applyFilters(List<_SourceItem> items) {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return items;
    return items.where((item) {
      final haystack =
          '${item.name} ${item.subtitle} ${item.typeLabel} ${item.statusLabel}'
              .toLowerCase();
      return haystack.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    String userRole = '';
    if (authState is Authenticated) {
      userRole = authState.user.role;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageBg = isDark
        ? AppShellTokens.darkSidebarBg
        : AppShellTokens.lightSurface;

    if (!RoleGuard.canAccessCampaign(userRole)) {
      return Scaffold(
        backgroundColor: pageBg,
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
    final canManageConnections =
        RoleGuard.canViewPage(userRole, '/campaign/connections');
    final canViewLeads = RoleGuard.canViewPage(userRole, '/requirements');
    final bloc = _resolveBloc(context);

    final bodyContent = BlocBuilder<CampaignConnectionsBloc, CampaignConnectionsState>(
      bloc: bloc,
      builder: (context, connState) {
        final allItems =
            _buildSourceItems(context, userRole, connState, isDark);
        final filteredItems = _applyFilters(allItems);
        final isInitialLoading = _loadingPortals ||
            connState.status == CampaignConnectionsStatus.initial ||
            connState.status == CampaignConnectionsStatus.loading;

        return RefreshIndicator(
          onRefresh: _refresh,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              isMobile ? 16 : 24,
              isMobile ? 14 : 20,
              isMobile ? 16 : 24,
              28,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Page Header (.pg-head)
                SourcesEntranceItem(
                  index: 0,
                  child: _buildHeader(
                    context,
                    isMobile: isMobile,
                    isDark: isDark,
                    canManageConnections: canManageConnections,
                  ),
                ),
                const SizedBox(height: 18),

                // 2. Tools Bar (.so-tools): Search + count
                SourcesEntranceItem(
                  index: 1,
                  child: _buildToolsBar(
                    isDark: isDark,
                    totalCount: allItems.length,
                  ),
                ),
                const SizedBox(height: 18),

                // 3. Sources Table Panel (.panel.so-panel)
                SourcesEntranceItem(
                  index: 2,
                  child: _buildSourcesPanel(
                    context,
                    items: filteredItems,
                    isLoading: isInitialLoading,
                    isDark: isDark,
                    isMobile: isMobile,
                  ),
                ),
                const SizedBox(height: 18),

                // 4. Add More Sources Section (.so-add)
                SourcesEntranceItem(
                  index: 3,
                  child: _buildAddMoreSourcesSection(
                    context,
                    isDark: isDark,
                    canManageConnections: canManageConnections,
                    canViewLeads: canViewLeads,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (isMobile) {
      return MobileScreenScaffold(
        title: 'Sources',
        scrollable: false,
        onRefresh: _refresh,
        body: Container(color: pageBg, child: bodyContent),
      );
    }

    return Scaffold(
      backgroundColor: pageBg,
      body: SafeArea(
        top: false,
        bottom: false,
        child: bodyContent,
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required bool isMobile,
    required bool isDark,
    required bool canManageConnections,
  }) {
    final manageButton = canManageConnections
        ? SourcesSecondaryButton(
            icon: Icons.keyboard_command_key_rounded,
            label: 'Manage connections',
            onTap: () => context.go('/campaign/connections'),
          )
        : null;

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Every campaign added to your workspace. Open a source to see its leads.',
            style: AppShellTokens.inter(
              fontSize: 13,
              color: AppShellTokens.textMuted(isDark),
            ),
          ),
          if (manageButton != null) ...[
            const SizedBox(height: 12),
            manageButton,
          ],
        ],
      );
    }

    return Wrap(
      spacing: 12,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sources',
              style: AppShellTokens.inter(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Every campaign added to your workspace. Open a source to see its leads.',
              style: AppShellTokens.inter(
                fontSize: 13,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
          ],
        ),
        ?manageButton,
      ],
    );
  }

  Widget _buildToolsBar({
    required bool isDark,
    required int totalCount,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 760;
        final searchBox = SizedBox(
          width: isCompact ? constraints.maxWidth : 340,
          child: SourcesSearchField(
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
        );
        final countText = Text(
          '$totalCount ${totalCount == 1 ? 'source' : 'sources'}',
          style: AppShellTokens.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppShellTokens.textMuted(isDark),
          ),
        );

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchBox,
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: countText,
              ),
            ],
          );
        }

        return Row(
          children: [
            searchBox,
            const Spacer(),
            countText,
          ],
        );
      },
    );
  }

  Widget _buildSourcesPanel(
    BuildContext context, {
    required List<_SourceItem> items,
    required bool isLoading,
    required bool isDark,
    required bool isMobile,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!isMobile) _buildTableHeader(isDark),
            if (items.isEmpty && !isLoading)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 40,
                ),
                child: Column(
                  children: [
                    Text(
                      'No sources here',
                      style: AppShellTokens.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Try another filter.',
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                  ],
                ),
              )
            else if (isMobile)
              for (int i = 0; i < items.length; i++)
                _buildMobileSourceRow(
                  context,
                  items[i],
                  isDark: isDark,
                  showDivider: i < items.length - 1,
                )
            else
              for (int i = 0; i < items.length; i++)
                _SourcesDesktopTableRow(
                  item: items[i],
                  isDark: isDark,
                  showDivider: i < items.length - 1,
                  isBusy: _busySourceKeys.contains(_busyKey(items[i])),
                  onOpenLeads: () => context.go(items[i].route),
                  onOpenSettings: () => context.go(items[i].settingsRoute),
                  onSync: items[i].id != null ? () => _syncSource(items[i]) : null,
                  onToggleLive: items[i].canToggle
                      ? () => _toggleSourceLive(items[i])
                      : null,
                  onDelete:
                      items[i].canDelete ? () => _deleteSource(items[i]) : null,
                ),
            if (isLoading)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppShellTokens.emerald,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTableHeader(bool isDark) {
    final labelStyle = AppShellTokens.inter(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      color: AppShellTokens.textMuted(isDark),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: AppShellTokens.hoverBg(isDark),
        border: Border(
          bottom: BorderSide(color: AppShellTokens.border(isDark)),
        ),
      ),
      child: Row(
        children: [
          Expanded(flex: 5, child: Text('SOURCE', style: labelStyle)),
          Expanded(flex: 2, child: Text('STATUS', style: labelStyle)),
          Expanded(flex: 2, child: Text('TYPE', style: labelStyle)),
          Expanded(
            flex: 4,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('ACTIONS', style: labelStyle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileSourceRow(
    BuildContext context,
    _SourceItem item, {
    required bool isDark,
    required bool showDivider,
  }) {
    final busy = _busySourceKeys.contains(_busyKey(item));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(
                bottom: BorderSide(color: AppShellTokens.softBg(isDark)),
              )
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 180),
            opacity: item.live ? 1.0 : 0.55,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: item.iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(item.icon, size: 20, color: item.iconFg),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: AppShellTokens.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        item.subtitle,
                        style: AppShellTokens.inter(
                          fontSize: 12,
                          color: AppShellTokens.textMuted(isDark),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          SourcesBadge(
                            label: item.statusLabel,
                            tone: item.statusTone,
                          ),
                          SourcesBadge(
                            label: item.typeLabel,
                            tone: SourcesBadgeTone.gray,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: SourcesRowActions(
              isLive: item.live,
              canManage: item.canToggle,
              canDelete: item.canDelete,
              isBusy: busy,
              onOpenLeads: () => context.go(item.route),
              onOpenSettings: () => context.go(item.settingsRoute),
              onSync: item.id != null ? () => _syncSource(item) : null,
              onToggleLive:
                  item.canToggle ? () => _toggleSourceLive(item) : null,
              onDelete: item.canDelete ? () => _deleteSource(item) : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddMoreSourcesSection(
    BuildContext context, {
    required bool isDark,
    required bool canManageConnections,
    required bool canViewLeads,
  }) {
    final cards = <Widget>[
      SourcesAddCard(
        badgeText: '99',
        badgeBg: isDark ? const Color(0xFF0C2B3D) : const Color(0xFFE0F2FE),
        badgeFg: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
        title: '99acres',
        subtitle: 'Portal · API pull',
        onTap: () => _handleQuickAddTap(
          context,
          canNavigate: canManageConnections,
          route: '/campaign/connections',
        ),
      ),
      SourcesAddCard(
        badgeText: 'MB',
        badgeBg: isDark ? const Color(0xFF3A1E2A) : const Color(0xFFFEE2E2),
        badgeFg: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
        title: 'MagicBricks',
        subtitle: 'Portal · API pull',
        onTap: () => _handleQuickAddTap(
          context,
          canNavigate: canManageConnections,
          route: '/campaign/connections',
        ),
      ),
      SourcesAddCard(
        badgeText: 'NB',
        badgeBg: isDark ? const Color(0xFF3E1929) : const Color(0xFFFFE4E6),
        badgeFg: isDark ? const Color(0xFFFDA4AF) : const Color(0xFFE11D48),
        title: 'NoBroker',
        subtitle: 'Portal · API pull',
        onTap: () => _handleQuickAddTap(
          context,
          canNavigate: canManageConnections,
          route: '/campaign/connections',
        ),
      ),
      SourcesAddCard(
        badgeIcon: Icons.gps_fixed_rounded,
        badgeBg: isDark ? const Color(0xFF0F2D37) : const Color(0xFFECFEFF),
        badgeFg: isDark ? const Color(0xFF67E8F9) : const Color(0xFF0891B2),
        title: 'Webhook',
        subtitle: 'Any form or website',
        onTap: () => _handleQuickAddTap(
          context,
          canNavigate: canManageConnections,
          route: '/campaign/connections',
        ),
      ),
      SourcesAddCard(
        badgeIcon: Icons.edit_outlined,
        badgeBg: isDark ? const Color(0xFF3D2C10) : const Color(0xFFFFFBEB),
        badgeFg: isDark ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
        title: 'Manual',
        subtitle: 'Add leads by hand',
        onTap: () => _handleQuickAddTap(
          context,
          canNavigate: canViewLeads,
          route: '/requirements',
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Add more sources',
          style: AppShellTokens.inter(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Bring in leads from more places',
          style: AppShellTokens.inter(
            fontSize: 12.5,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            const gap = 11.0;
            final cols = w >= 1020 ? 5 : (w >= 460 ? 2 : 1);
            final cardWidth = (w - (gap * (cols - 1))) / cols;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final card in cards)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
      ],
    );
  }

  void _handleQuickAddTap(
    BuildContext context, {
    required bool canNavigate,
    required String route,
  }) {
    if (!canNavigate) {
      showSourcesToast(
        context,
        'Contact your administrator to configure this source.',
        isError: true,
      );
      return;
    }
    context.go(route);
  }
}

class _SourcesDesktopTableRow extends StatefulWidget {
  final _SourceItem item;
  final bool isDark;
  final bool showDivider;
  final bool isBusy;
  final VoidCallback onOpenLeads;
  final VoidCallback onOpenSettings;
  final VoidCallback? onSync;
  final VoidCallback? onToggleLive;
  final VoidCallback? onDelete;

  const _SourcesDesktopTableRow({
    required this.item,
    required this.isDark,
    required this.showDivider,
    required this.isBusy,
    required this.onOpenLeads,
    required this.onOpenSettings,
    this.onSync,
    this.onToggleLive,
    this.onDelete,
  });

  @override
  State<_SourcesDesktopTableRow> createState() =>
      _SourcesDesktopTableRowState();
}

class _SourcesDesktopTableRowState extends State<_SourcesDesktopTableRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isDark = widget.isDark;
    final rowBg = _hovered
        ? (isDark ? AppShellTokens.darkSoft : const Color(0xFFFAFAFA))
        : AppShellTokens.surface(isDark);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: rowBg,
          border: widget.showDivider
              ? Border(
                  bottom: BorderSide(color: AppShellTokens.softBg(isDark)),
                )
              : null,
        ),
        child: Row(
          children: [
            // Source + Status + Type dim smoothly to 0.55 when paused (.so-row.paused td:not(:last-child))
            Expanded(
              flex: 9,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: item.live ? 1.0 : 0.55,
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: item.iconBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.icon,
                              size: 20,
                              color: item.iconFg,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppShellTokens.inter(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppShellTokens.textPrimary(isDark),
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SourcesBadge(
                          label: item.statusLabel,
                          tone: item.statusTone,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: SourcesBadge(
                          label: item.typeLabel,
                          tone: SourcesBadgeTone.gray,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: Align(
                alignment: Alignment.centerRight,
                child: SourcesRowActions(
                  isLive: item.live,
                  canManage: item.canToggle,
                  canDelete: item.canDelete,
                  isBusy: widget.isBusy,
                  onOpenLeads: widget.onOpenLeads,
                  onOpenSettings: widget.onOpenSettings,
                  onSync: widget.onSync,
                  onToggleLive: widget.onToggleLive,
                  onDelete: widget.onDelete,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
