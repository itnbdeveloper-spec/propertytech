import 'dart:ui';

import 'package:flutter/material.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/permission_matrix_service.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/theme/theme_manager.dart';
import '../../dashboard/models/kpi_models.dart';
import '../../dashboard/repository/dashboard_repository.dart';
import '../widgets/settings_profile_security_sections.dart';
import '../widgets/settings_toast.dart';

/// Clean, authoritative, and simplified KPI Configuration screen.
/// Directly maps KPI names, database count source tables, target display pages,
/// and role-wise visibility in a clear and responsive table.
class KpiConfigScreen extends StatefulWidget {
  final bool isEmbedded;
  final String? nextLabel;
  final VoidCallback? onNext;
  const KpiConfigScreen({
    super.key,
    this.isEmbedded = false,
    this.nextLabel,
    this.onNext,
  });

  @override
  State<KpiConfigScreen> createState() => _KpiConfigScreenState();
}

class _KpiConfigScreenState extends State<KpiConfigScreen> {
  final DashboardRepository _service = DashboardRepository();

  bool _isLoading = true;
  String _errorMessage = '';
  List<KpiRegistryItem> _kpiList = [];

  // Filter & Search states
  String _searchQuery = '';
  String _selectedPageFilter = 'All';
  String _selectedRoleFilter = 'All';
  String _selectedStatusFilter = 'All';

  // Available Pages
  static const List<String> kAvailablePages = [
    'Dashboard',
    'Properties',
    'Leads',
    'Reports',
    'Campaign',
    'Locality Intelligence',
  ];

  // Canonical KPI Templates Catalog for Searchable Dropdown
  static final List<Map<String, dynamic>> kCountSourceTemplates = [
    // Leads & Pipeline
    {
      'id': 'total_leads',
      'label': 'Total Inbound Leads',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': 'leads (deleted_at IS NULL)',
      'icon': 'insights_rounded',
      'defaultPages': ['Dashboard', 'Leads', 'Reports'],
      'why': 'Total unique inquiries captured across all marketing channels.'
    },
    {
      'id': 'fresh_uncontacted',
      'label': 'Fresh / Uncontacted Leads',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "stage = 'NEW' & call_disposition IS NULL",
      'icon': 'inbox_rounded',
      'defaultPages': ['Dashboard', 'Leads', 'Campaign'],
      'why': 'New incoming inquiries awaiting first telecaller outbound contact.'
    },
    {
      'id': 'cnr',
      'label': 'Call Not Received (CNR)',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "call_disposition = 'CNR' OR allocation_status = 'CNR'",
      'icon': 'phone_missed_rounded',
      'defaultPages': ['Dashboard', 'Leads', 'Reports'],
      'why': 'Unreachable prospect inquiries scheduled for retry calling cycles.'
    },
    {
      'id': 'callback',
      'label': 'Scheduled Callbacks',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "call_disposition = 'CALLBACK' OR allocation_status = 'CALLBACK'",
      'icon': 'phone_callback_rounded',
      'defaultPages': ['Dashboard', 'Leads'],
      'why': 'Customers requesting follow-up at a specific scheduled time.'
    },
    {
      'id': 'followup',
      'label': 'Active Follow-ups',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "call_disposition = 'FOLLOWUP' OR allocation_status = 'FOLLOWUP'",
      'icon': 'sync_rounded',
      'defaultPages': ['Dashboard', 'Leads', 'Reports'],
      'why': 'Ongoing prospect nurturing conversations requiring regular touchpoints.'
    },
    {
      'id': 'allocated_to_telecaller',
      'label': 'Allocated to Telecallers',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': 'assigned_telecaller_id IS NOT NULL',
      'icon': 'support_agent_rounded',
      'defaultPages': ['Dashboard', 'Leads', 'Campaign'],
      'why': 'Inbound leads distributed to active telecaller calling queues.'
    },
    {
      'id': 'sales_handover',
      'label': 'Qualified Sales Handover',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "stage = 'SALES' & assigned_to IS NOT NULL",
      'icon': 'handshake_rounded',
      'defaultPages': ['Dashboard', 'Leads', 'Reports'],
      'why': 'Budget and locality validated prospects actively assigned to sales reps.'
    },
    {
      'id': 'deal_won',
      'label': 'Deals Won',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "stage = 'WON'",
      'icon': 'verified_rounded',
      'defaultPages': ['Dashboard', 'Reports'],
      'why': 'Executed transactions with finalized client agreements.'
    },
    {
      'id': 'not_interested',
      'label': 'Not Interested / Lost',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "stage = 'LOST' OR rejection_reason IS NOT NULL",
      'icon': 'cancel_outlined',
      'defaultPages': ['Dashboard', 'Leads', 'Reports'],
      'why': 'Prospects that declined, dropped out, or have budget mismatches.'
    },
    {
      'id': 'owner_listing',
      'label': 'Owner Property Listings',
      'category': 'Leads & Pipeline',
      'table': 'leads',
      'rule': "lead_type = 'Property Listing'",
      'icon': 'real_estate_agent_rounded',
      'defaultPages': ['Dashboard', 'Properties'],
      'why': 'Direct property owner submissions offering units for lease or sale.'
    },

    // Properties & Inventory
    {
      'id': 'available_inventory',
      'label': 'Available Inventory',
      'category': 'Properties & Inventory',
      'table': 'properties',
      'rule': "status = 'Available' & deleted_at IS NULL",
      'icon': 'home_work_rounded',
      'defaultPages': ['Dashboard', 'Properties', 'Locality Intelligence'],
      'why': 'Active verified units ready for prospective tenant/buyer site visits.'
    },
    {
      'id': 'total_listed_properties',
      'label': 'Total Listed Properties',
      'category': 'Properties & Inventory',
      'table': 'properties',
      'rule': 'deleted_at IS NULL',
      'icon': 'inventory_2_rounded',
      'defaultPages': ['Properties', 'Reports'],
      'why': 'All registered real estate assets in company database.'
    },
    {
      'id': 'rented_sold_properties',
      'label': 'Rented / Sold Properties',
      'category': 'Properties & Inventory',
      'table': 'properties',
      'rule': "status IN ('Rented', 'Sold')",
      'icon': 'task_alt_rounded',
      'defaultPages': ['Properties', 'Reports'],
      'why': 'Successfully closed properties off active market circulation.'
    },

    // Site Visits & Field Operations
    {
      'id': 'site_visits_done',
      'label': 'Site Visits Done',
      'category': 'Site Visits & Field',
      'table': 'site_visits',
      'rule': "status = 'DONE' & deleted_at IS NULL",
      'icon': 'location_on_rounded',
      'defaultPages': ['Dashboard', 'Reports'],
      'why': 'Physical in-person property tours conducted by sales reps.'
    },
    {
      'id': 'site_visits_scheduled',
      'label': 'Scheduled Upcoming Visits',
      'category': 'Site Visits & Field',
      'table': 'site_visits',
      'rule': "status = 'SCHEDULED'",
      'icon': 'event_available_rounded',
      'defaultPages': ['Dashboard', 'Reports'],
      'why': 'Upcoming confirmed on-site customer inspection appointments.'
    },

    // Campaigns & Ingestion
    {
      'id': 'meta_ads_leads',
      'label': 'Meta Ads Leads',
      'category': 'Campaigns & Ingestion',
      'table': 'integration_leads',
      'rule': "source = 'Meta Ads' (deduplicated)",
      'icon': 'campaign_rounded',
      'defaultPages': ['Campaign', 'Reports'],
      'why': 'Facebook and Instagram Lead Ad form submissions.'
    },
    {
      'id': 'housing_leads',
      'label': 'Housing.com Leads',
      'category': 'Campaigns & Ingestion',
      'table': 'integration_leads',
      'rule': "source = 'Housing'",
      'icon': 'travel_explore_rounded',
      'defaultPages': ['Campaign', 'Reports'],
      'why': 'Inbound direct inquiries from Housing.com portal syndication.'
    },
    {
      'id': 'webhook_api_leads',
      'label': 'Webhook API Leads',
      'category': 'Campaigns & Ingestion',
      'table': 'integration_leads',
      'rule': "source = 'Webhook API'",
      'icon': 'webhook_rounded',
      'defaultPages': ['Campaign'],
      'why': 'Custom API webhook submissions from third-party landing pages.'
    },

    // Team & Capacity
    {
      'id': 'active_telecallers',
      'label': 'Active Telecallers',
      'category': 'Team & Capacity',
      'table': 'users',
      'rule': "role = 'Telecaller' & is_active = true",
      'icon': 'groups_rounded',
      'defaultPages': ['Dashboard', 'Reports'],
      'why': 'Number of active calling personnel logged into allocation queues.'
    },
    {
      'id': 'active_sales_users',
      'label': 'Active Sales Personnel',
      'category': 'Team & Capacity',
      'table': 'users',
      'rule': "role = 'Sales' & is_active = true",
      'icon': 'badge_rounded',
      'defaultPages': ['Dashboard', 'Reports'],
      'why': 'Field executives authorized to receive qualified customer handovers.'
    },
  ];

  late String _kpiActionSignature;

  bool get _canAddKpi => RoleGuard.canAction('page.settings.kpi.add');
  bool get _canToggleKpi => RoleGuard.canAction('page.settings.kpi.active');
  bool get _canUseKpiActions => RoleGuard.canAction('page.settings.kpi.actions');

  String _currentKpiActionSignature() =>
      [_canAddKpi, _canToggleKpi, _canUseKpiActions].map((v) => v ? '1' : '0').join();

  void _onKpiActionPermissionsChanged() {
    final next = _currentKpiActionSignature();
    if (next == _kpiActionSignature || !mounted) return;
    setState(() => _kpiActionSignature = next);
  }

  @override
  void initState() {
    super.initState();
    _kpiActionSignature = _currentKpiActionSignature();
    PermissionMatrixService.instance.addListener(_onKpiActionPermissionsChanged);
    _fetchKpiRegistry();
  }

  @override
  void dispose() {
    PermissionMatrixService.instance.removeListener(_onKpiActionPermissionsChanged);
    super.dispose();
  }

  Future<void> _fetchKpiRegistry() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });
    try {
      final list = await _service.getKpiRegistry(
        search: _searchQuery,
        page: _selectedPageFilter,
        role: _selectedRoleFilter,
        status: _selectedStatusFilter,
      );
      if (mounted) {
        setState(() {
          _kpiList = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _toggleKpiStatus(KpiRegistryItem kpi, bool newStatus) async {
    final originalStatus = kpi.isEnabled;
    setState(() {
      final index = _kpiList.indexWhere((item) => item.id == kpi.id);
      if (index != -1) {
        _kpiList[index] = _kpiList[index].copyWith(isEnabled: newStatus);
      }
    });

    if (mounted) {
      showSettingsToast(context, newStatus ? '✓ KPI shown' : 'KPI hidden');
    }

    final success = await _service.toggleKpiRegistryStatus(kpi.id, newStatus);
    if (!success && mounted) {
      setState(() {
        final index = _kpiList.indexWhere((item) => item.id == kpi.id);
        if (index != -1) {
          _kpiList[index] = _kpiList[index].copyWith(isEnabled: originalStatus);
        }
      });
      showSettingsToast(context, 'Failed to update status on server.');
    }
  }

  Future<void> _toggleRoleVisibility(
      KpiRegistryItem kpi, String role, bool currentVal) async {
    final newVal = !currentVal;
    final updatedData = {
      'admin_visible': role == 'admin' ? newVal : kpi.adminVisible,
      'telecaller_visible':
          role == 'telecaller' ? newVal : kpi.telecallerVisible,
      'sales_visible': role == 'sales' ? newVal : kpi.salesVisible,
    };

    setState(() {
      final index = _kpiList.indexWhere((item) => item.id == kpi.id);
      if (index != -1) {
        _kpiList[index] = _kpiList[index].copyWith(
          adminVisible: updatedData['admin_visible'],
          telecallerVisible: updatedData['telecaller_visible'],
          salesVisible: updatedData['sales_visible'],
        );
      }
    });

    final roleLabel = role == 'admin'
        ? 'Admin'
        : role == 'telecaller'
            ? 'Telecaller'
            : 'Sales';
    try {
      await _service.updateKpiRegistryItem(kpi.id, updatedData);
      if (mounted) {
        showSettingsToast(
          context,
          newVal
              ? '✓ ${kpi.kpiLabel} visible to $roleLabel'
              : '${kpi.kpiLabel} hidden from $roleLabel',
        );
      }
    } catch (e) {
      _fetchKpiRegistry();
      if (mounted) {
        showSettingsToast(context, 'Could not update role visibility.');
      }
    }
  }

  void _openKpiConfigDialog([KpiRegistryItem? kpi]) {
    _showPkfDialog(
      context: context,
      builder: (ctx) => _KpiConfigModal(
        kpi: kpi,
        onSave: () {
          _fetchKpiRegistry();
          showSettingsToast(context, '✓ KPI saved');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final cardBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);

    final shellBg = isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface;
    final shellBorder = AppShellTokens.border(isDark);

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeaderBar(cardBg, textColor, subColor, borderColor, isDark),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
          decoration: BoxDecoration(
            color: shellBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: shellBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildFiltersBar(cardBg, textColor, subColor, borderColor, isDark),
              const SizedBox(height: 14),
              if (_isLoading)
                const SizedBox(
                  height: 220,
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_errorMessage.isNotEmpty)
                _buildErrorView(textColor, subColor)
              else
                _buildTableCard(cardBg, textColor, subColor, borderColor, isDark),
            ],
          ),
        ),
      ],
    );

    if (widget.isEmbedded) return content;

    return Container(
      color: isDark ? const Color(0xFF0B132B) : const Color(0xFFF8FAFC),
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(child: content),
    );
  }

  Widget _buildHeaderBar(Color cardBg, Color textColor, Color subColor,
      Color borderColor, bool isDark) {
    return SettingsSectionBanner(
      crumb: 'KPI Configuration',
      title: 'KPI Configuration',
      description: 'Choose which cards appear on the Dashboard, and in what order.',
      icon: Icons.grid_view_rounded,
      nextLabel: widget.nextLabel,
      onNext: widget.onNext,
    );
  }

  Widget _buildFiltersBar(Color cardBg, Color textColor, Color subColor,
      Color borderColor, bool isDark) {
    final page = _buildFilterDropdown(
      label: 'Page',
      value: _selectedPageFilter,
      options: ['All', ...kAvailablePages],
      textColor: textColor,
      borderColor: borderColor,
      isDark: isDark,
      onChanged: (val) {
        if (val != null) {
          setState(() => _selectedPageFilter = val);
          _fetchKpiRegistry();
        }
      },
    );
    final role = _buildFilterDropdown(
      label: 'Role',
      value: _selectedRoleFilter,
      options: const ['All', 'Admin', 'Telecaller', 'Sales'],
      textColor: textColor,
      borderColor: borderColor,
      isDark: isDark,
      onChanged: (val) {
        if (val != null) {
          setState(() => _selectedRoleFilter = val);
          _fetchKpiRegistry();
        }
      },
    );
    final status = _buildFilterDropdown(
      label: 'Status',
      value: _selectedStatusFilter,
      options: const ['All', 'Active', 'Inactive'],
      displayLabel: (opt) {
        if (opt == 'Active') return 'Shown';
        if (opt == 'Inactive') return 'Hidden';
        return opt;
      },
      textColor: textColor,
      borderColor: borderColor,
      isDark: isDark,
      onChanged: (val) {
        if (val != null) {
          setState(() => _selectedStatusFilter = val);
          _fetchKpiRegistry();
        }
      },
    );
    final addButton = _canAddKpi
        ? _KpiAddButton(onTap: () => _openKpiConfigDialog())
        : const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < 860;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              page,
              const SizedBox(height: 10),
              role,
              const SizedBox(height: 10),
              status,
              if (_canAddKpi) ...[
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerLeft, child: addButton),
              ],
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: page),
            const SizedBox(width: 10),
            Expanded(child: role),
            const SizedBox(width: 10),
            Expanded(child: status),
            if (_canAddKpi) ...[
              const SizedBox(width: 10),
              addButton,
            ],
          ],
        );
      },
    );
  }

  Widget _buildFilterDropdown({
    required String label,
    required String value,
    required List<String> options,
    required Color textColor,
    required Color borderColor,
    required bool isDark,
    required void Function(String?) onChanged,
    String Function(String opt)? displayLabel,
  }) {
    String shown(String opt) => displayLabel?.call(opt) ?? opt;
    return Container(
      height: 47,
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: options.contains(value) ? value : options.first,
          isExpanded: true,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: AppShellTokens.textMuted(isDark),
          ),
          borderRadius: BorderRadius.circular(9),
          dropdownColor: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
          style: AppShellTokens.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: AppShellTokens.textPrimary(isDark),
          ),
          selectedItemBuilder: (context) => options
              .map(
                (opt) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: AppShellTokens.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: AppShellTokens.textMuted(isDark),
                      ),
                    ),
                    Text(
                      shown(opt),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                  ],
                ),
              )
              .toList(),
          onChanged: onChanged,
          items: options
              .map(
                (opt) => DropdownMenuItem<String>(
                  value: opt,
                  child: Text(shown(opt)),
                ),
              )
              .toList(),
        ),
      ),
    );
  }

  Widget _buildTableCard(Color cardBg, Color textColor, Color subColor,
      Color borderColor, bool isDark) {
    if (_kpiList.isEmpty) {
      return Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.filter_alt_off_rounded, size: 40, color: subColor),
              const SizedBox(height: 8),
              Text('No KPI configurations found matching your filters.',
                  style: TextStyle(color: subColor, fontSize: 13)),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () {
                  setState(() {
                    _searchQuery = '';
                    _selectedPageFilter = 'All';
                    _selectedRoleFilter = 'All';
                    _selectedStatusFilter = 'All';
                  });
                  _fetchKpiRegistry();
                },
                child: const Text('Reset Filters'),
              ),
            ],
          ),
        ),
      );
    }

    final headingStyle = AppShellTokens.inter(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.5,
      color: AppShellTokens.textMuted(isDark),
    );
    final headerBg = isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg;
    final line = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);

    Widget cell(int flex, Widget child, {Alignment align = Alignment.centerLeft}) {
      return Expanded(
        flex: flex,
        child: Align(alignment: align, child: child),
      );
    }

    Widget rowShell({required bool header, required double minHeight, required List<Widget> cells}) {
      return Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: header ? 0 : 8),
        decoration: BoxDecoration(
          color: header ? headerBg : null,
          border: Border(bottom: BorderSide(color: line)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: cells),
      );
    }

    final table = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Column(
        children: [
          rowShell(
            header: true,
            minHeight: 40,
            cells: [
              cell(22, Text('KPI', style: headingStyle, maxLines: 1, overflow: TextOverflow.ellipsis)),
              cell(12, Text('DATA SOURCE', style: headingStyle, maxLines: 1, overflow: TextOverflow.ellipsis)),
              cell(16, Text('SHOWN ON', style: headingStyle, maxLines: 1, overflow: TextOverflow.ellipsis)),
              cell(28, Text('ROLE VISIBILITY', style: headingStyle, maxLines: 1, overflow: TextOverflow.ellipsis)),
              cell(7, Text('SHOW', style: headingStyle, maxLines: 1, overflow: TextOverflow.ellipsis), align: Alignment.center),
              cell(9, Text('ACTIONS', style: headingStyle, maxLines: 1, overflow: TextOverflow.ellipsis), align: Alignment.centerRight),
            ],
          ),
          ..._kpiList.map((kpi) {
            final tableName = kpi.entityTable.isNotEmpty
                ? kpi.entityTable
                : (kpi.dataSource.isNotEmpty ? kpi.dataSource : 'leads');
            return rowShell(
              header: false,
              minHeight: 62,
              cells: [
                cell(
                  22,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        kpi.kpiLabel,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppShellTokens.softBg(isDark),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          kpi.kpiKey,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppShellTokens.textSecondary(isDark),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                cell(
                  12,
                  Text(
                    tableName,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                  ),
                ),
                cell(
                  16,
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: kpi.pages.map((p) {
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppShellTokens.softBg(isDark),
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: Text(
                          p,
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppShellTokens.textSecondary(isDark),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                cell(
                  28,
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      _buildRoleBadge(
                        label: 'Admin',
                        isActive: kpi.adminVisible,
                        onTap: () => _toggleRoleVisibility(kpi, 'admin', kpi.adminVisible),
                      ),
                      _buildRoleBadge(
                        label: 'Telecaller',
                        isActive: kpi.telecallerVisible,
                        onTap: () => _toggleRoleVisibility(kpi, 'telecaller', kpi.telecallerVisible),
                      ),
                      _buildRoleBadge(
                        label: 'Sales',
                        isActive: kpi.salesVisible,
                        onTap: () => _toggleRoleVisibility(kpi, 'sales', kpi.salesVisible),
                      ),
                    ],
                  ),
                ),
                cell(
                  7,
                  _SettingsMiniToggle(
                    value: kpi.isEnabled,
                    onChanged: _canToggleKpi ? (val) => _toggleKpiStatus(kpi, val) : null,
                  ),
                  align: Alignment.center,
                ),
                cell(
                  9,
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_canUseKpiActions)
                        _KpiIconAction(
                          icon: Icons.edit_outlined,
                          tooltip: 'Edit KPI',
                          onTap: () => _openKpiConfigDialog(kpi),
                        ),
                      if (_canUseKpiActions) ...[
                        const SizedBox(width: 6),
                        _KpiIconAction(
                          icon: Icons.delete_outline_rounded,
                          tooltip: 'Delete KPI',
                          danger: true,
                          onTap: () async {
                            final confirm = await _showPkfDialog<bool>(
                              context: context,
                              builder: (ctx) => _PkfDialogFrame(
                                width: 520,
                                icon: Icons.delete_outline_rounded,
                                iconBg: AppShellTokens.dangerBg,
                                iconFg: AppShellTokens.danger,
                                title: 'Delete “${kpi.kpiLabel}”?',
                                subtitle: 'It will disappear from every dashboard and report that uses it.',
                                cancelLabel: 'Cancel',
                                okLabel: 'Delete KPI',
                                okColor: AppShellTokens.danger,
                                onCancel: () => Navigator.pop(ctx, false),
                                onOk: () => Navigator.pop(ctx, true),
                                body: const SizedBox.shrink(),
                              ),
                            );
                            if (confirm == true) {
                              await _service.deleteKpiRegistryItem(kpi.id);
                              _fetchKpiRegistry();
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                  align: Alignment.centerRight,
                ),
              ],
            );
          }),
        ],
      ),
    );

    // Same as the reference table: fill the card on a normal desktop width.
    // Only the narrow layout falls back to a sideways scroll, so Show and
    // Actions stay reachable instead of being clipped.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const minTableWidth = 760.0;
        final fitted = SizedBox(
          width: width.isFinite && width >= minTableWidth ? width : minTableWidth,
          child: table,
        );
        if (!width.isFinite || width < minTableWidth) {
          return Scrollbar(
            thumbVisibility: true,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: fitted,
            ),
          );
        }
        return fitted;
      },
    );
  }

  Widget _buildRoleBadge({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final isDark = ThemeManager().isDarkMode;
    final (Color bg, Color border, Color fg) = switch (label) {
      'Admin' => (const Color(0xFFFFFBEB), const Color(0xFFFCD34D), const Color(0xFFB45309)),
      'Telecaller' => (const Color(0xFFEFF6FF), const Color(0xFF93C5FD), const Color(0xFF1D4ED8)),
      _ => (const Color(0xFFECFDF5), const Color(0xFF86EFAC), const Color(0xFF047857)),
    };
    final idleBorder = AppShellTokens.border(isDark);
    final idleFg = AppShellTokens.textMuted(isDark);
    final idleBg = isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface;

    return MouseRegion(
      cursor: _canUseKpiActions ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: _canUseKpiActions ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: isActive ? bg : idleBg,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isActive ? border : idleBorder),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isActive ? '✓' : '○',
                style: AppShellTokens.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isActive ? fg : idleFg,
                ),
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isActive ? fg : idleFg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorView(Color textColor, Color subColor) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, size: 40, color: Colors.red),
          const SizedBox(height: 8),
          Text(_errorMessage, style: TextStyle(color: textColor)),
          const SizedBox(height: 10),
          ElevatedButton(
            onPressed: _fetchKpiRegistry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

/// Simple modal to add or edit KPI configurations with a searchable dropdown.
class _KpiConfigModal extends StatefulWidget {
  final KpiRegistryItem? kpi;
  final VoidCallback onSave;

  const _KpiConfigModal({this.kpi, required this.onSave});

  @override
  State<_KpiConfigModal> createState() => _KpiConfigModalState();
}

class _KpiConfigModalState extends State<_KpiConfigModal> {
  final DashboardRepository _service = DashboardRepository();
  late TextEditingController _labelController;
  late TextEditingController _keyController;
  late TextEditingController _whyController;
  final TextEditingController _templateSearchController =
      TextEditingController();

  Map<String, dynamic>? _selectedTemplate;
  late List<String> _selectedPages;
  late bool _adminVisible;
  late bool _telecallerVisible;
  late bool _salesVisible;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final k = widget.kpi;
    _labelController = TextEditingController(text: k?.kpiLabel ?? '');
    _keyController = TextEditingController(text: k?.kpiKey ?? '');
    _whyController = TextEditingController(text: k?.whyDoWeHaveIt ?? '');
    _selectedPages = k != null ? List<String>.from(k.pages) : ['Dashboard'];
    _adminVisible = k?.adminVisible ?? true;
    _telecallerVisible = k?.telecallerVisible ?? false;
    _salesVisible = k?.salesVisible ?? false;

    if (k != null) {
      _selectedTemplate = _KpiConfigScreenState.kCountSourceTemplates.firstWhere(
        (t) =>
            t['id'] == k.kpiKey ||
            t['table'] == k.entityTable ||
            t['label'] == k.kpiLabel,
        orElse: () => {
          'id': k.kpiKey,
          'label': k.kpiLabel,
          'category': 'Custom',
          'table': k.entityTable.isNotEmpty ? k.entityTable : 'leads',
          'rule': k.databaseMappingDescription.isNotEmpty
              ? k.databaseMappingDescription
              : '${k.entityTable} (custom)',
          'icon': k.icon,
          'defaultPages': k.pages,
          'why': k.whyDoWeHaveIt,
        },
      );
    } else {
      _selectedTemplate = _KpiConfigScreenState.kCountSourceTemplates.first;
      _applyTemplate(_selectedTemplate!);
    }
  }

  void _applyTemplate(Map<String, dynamic> t) {
    if (widget.kpi == null) {
      _labelController.text = t['label'] ?? '';
      _keyController.text = t['id'] ?? '';
      _whyController.text = t['why'] ?? '';
      _selectedPages = List<String>.from(t['defaultPages'] ?? ['Dashboard']);
    }
  }

  @override
  void dispose() {
    _labelController.dispose();
    _keyController.dispose();
    _whyController.dispose();
    _templateSearchController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final label = _labelController.text.trim();
    if (label.isEmpty) {
      showSettingsToast(context, 'Give the KPI a name');
      return;
    }

    setState(() => _isSaving = true);

    final payload = {
      'kpi_label': label,
      'kpi_key': _keyController.text.trim().isNotEmpty
          ? _keyController.text.trim()
          : label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_'),
      'why_do_we_have_it': _whyController.text.trim(),
      'entity_table': _selectedTemplate?['table'] ?? 'leads',
      'data_source': _selectedTemplate?['table'] ?? 'leads',
      'database_mapping_description': _selectedTemplate?['rule'] ?? 'leads',
      'pages': _selectedPages,
      'admin_visible': _adminVisible,
      'telecaller_visible': _telecallerVisible,
      'sales_visible': _salesVisible,
      'icon': _selectedTemplate?['icon'] ?? 'insights_rounded',
      'is_enabled': widget.kpi?.isEnabled ?? true,
    };

    try {
      if (widget.kpi != null) {
        await _service.updateKpiRegistryItem(widget.kpi!.id, payload);
      } else {
        await _service.createKpiRegistryItem(payload);
      }
      widget.onSave();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        showSettingsToast(context, 'Error saving KPI: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final textColor = isDark ? Colors.white : AppShellTokens.lightInk;
    final subColor = isDark ? AppShellTokens.darkMuted : AppShellTokens.lightMuted;
    final borderColor = AppShellTokens.border(isDark);
    final pages = List<String>.from(_KpiConfigScreenState.kAvailablePages);
    final joinedPages = _selectedPages.join(', ');
    if (joinedPages.isNotEmpty && !pages.contains(joinedPages)) {
      pages.insert(0, joinedPages);
    }
    final pageValue = pages.contains(joinedPages)
        ? joinedPages
        : (_selectedPages.isNotEmpty && pages.contains(_selectedPages.first)
            ? _selectedPages.first
            : pages.first);

    final nameField = _PkfField(
      label: 'Name *',
      child: _pkfTextField(
        controller: _labelController,
        isDark: isDark,
        textColor: textColor,
      ),
    );
    final keyField = _PkfField(
      label: 'Key',
      child: _pkfTextField(
        controller: _keyController,
        isDark: isDark,
        textColor: textColor,
        hint: 'auto from name',
      ),
    );

    return _PkfDialogFrame(
      width: 720,
      icon: Icons.grid_view_rounded,
      iconBg: isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg,
      iconFg: AppShellTokens.emerald,
      title: widget.kpi != null ? 'Edit KPI · ${widget.kpi!.kpiLabel}' : 'Add KPI',
      cancelLabel: 'Cancel',
      okLabel: 'Save KPI',
      okColor: AppShellTokens.emerald,
      busy: _isSaving,
      onCancel: () => Navigator.pop(context),
      onOk: _isSaving ? null : _submit,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 520) {
                return Column(
                  children: [
                    nameField,
                    const SizedBox(height: 14),
                    keyField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: nameField),
                  const SizedBox(width: 12),
                  Expanded(child: keyField),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          _PkfField(
            label: 'Data source (table or filter)',
            child: _buildSearchableTemplatePicker(textColor, subColor, borderColor, isDark),
          ),
          const SizedBox(height: 14),
          _PkfField(
            label: 'Shown on',
            child: _pkfDropdown<String>(
              key: ValueKey(pageValue),
              value: pageValue,
              isDark: isDark,
              textColor: textColor,
              items: pages,
              onChanged: (val) {
                if (val == null) return;
                setState(() {
                  if (val == joinedPages && _selectedPages.length > 1) return;
                  _selectedPages = [val];
                });
              },
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Visible to',
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? AppShellTokens.darkInk : AppShellTokens.lightInk2,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: [
              _roleCheck('Admin', _adminVisible, (v) => setState(() => _adminVisible = v)),
              _roleCheck('Telecaller', _telecallerVisible, (v) => setState(() => _telecallerVisible = v)),
              _roleCheck('Sales', _salesVisible, (v) => setState(() => _salesVisible = v)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _roleCheck(String label, bool value, ValueChanged<bool> onChanged) {
    final isDark = ThemeManager().isDarkMode;
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IgnorePointer(
            child: SizedBox(
              width: 18,
              height: 18,
              child: Checkbox(
                value: value,
                activeColor: AppShellTokens.emerald,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                side: BorderSide(color: AppShellTokens.border(isDark)),
                onChanged: (_) {},
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppShellTokens.textPrimary(isDark),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchableTemplatePicker(
      Color textColor, Color subColor, Color borderColor, bool isDark) {
    return InkWell(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (bctx) {
            String filter = '';
            return StatefulBuilder(
              builder: (ctx, setModalState) {
                final filtered = _KpiConfigScreenState.kCountSourceTemplates
                    .where((t) =>
                        (t['label']?.toString().toLowerCase() ?? '')
                            .contains(filter.toLowerCase()) ||
                        (t['category']?.toString().toLowerCase() ?? '')
                            .contains(filter.toLowerCase()) ||
                        (t['table']?.toString().toLowerCase() ?? '')
                            .contains(filter.toLowerCase()))
                    .toList();

                return Container(
                  height: 500,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Select Data Count Table & Formula',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w700)),
                          IconButton(
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () => Navigator.pop(bctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Search data source, table or formula...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 10),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8)),
                        ),
                        onChanged: (val) {
                          setModalState(() => filter = val);
                        },
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const Divider(height: 1),
                          itemBuilder: (ctx, index) {
                            final item = filtered[index];
                            final isSel = _selectedTemplate?['id'] == item['id'];

                            return ListTile(
                              leading: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF3B82F6)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Icon(Icons.table_chart_rounded,
                                    color: Color(0xFF3B82F6), size: 18),
                              ),
                              title: Text(item['label'] ?? '',
                                  style: TextStyle(
                                      fontWeight: isSel
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      fontSize: 13)),
                              subtitle: Text(
                                '${item['category']} • ${item['rule']}',
                                style: TextStyle(
                                    fontSize: 11, color: subColor),
                              ),
                              trailing: isSel
                                  ? const Icon(Icons.check_circle_rounded,
                                      color: Color(0xFF10B981), size: 18)
                                  : null,
                              onTap: () {
                                setState(() {
                                  _selectedTemplate = item;
                                  _applyTemplate(item);
                                });
                                Navigator.pop(bctx);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
      borderRadius: BorderRadius.circular(9),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightSurface,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                (_selectedTemplate?['table'] ?? 'leads').toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                ),
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: subColor),
          ],
        ),
      ),
    );
  }
}

class _KpiAddButton extends StatefulWidget {
  final VoidCallback onTap;
  const _KpiAddButton({required this.onTap});

  @override
  State<_KpiAddButton> createState() => _KpiAddButtonState();
}

class _KpiAddButtonState extends State<_KpiAddButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final bg = _hovered ? AppShellTokens.emeraldButtonHover : AppShellTokens.emerald;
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
            border: Border.all(color: bg),
            boxShadow: [
              BoxShadow(
                color: AppShellTokens.emerald.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            '+ Add KPI',
            style: AppShellTokens.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _KpiIconAction extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool danger;

  const _KpiIconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.danger = false,
  });

  @override
  State<_KpiIconAction> createState() => _KpiIconActionState();
}

class _KpiIconActionState extends State<_KpiIconAction> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = widget.danger ? const Color(0xFFDC2626) : AppShellTokens.textSecondary(isDark);
    return Tooltip(
      message: widget.tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.hoverBg(isDark)
                  : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppShellTokens.border(isDark)),
            ),
            alignment: Alignment.center,
            child: Icon(widget.icon, size: 15, color: fg),
          ),
        ),
      ),
    );
  }
}

Future<T?> _showPkfDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (ctx, anim, _) {
      return AnimatedBuilder(
        animation: anim,
        child: builder(ctx),
        builder: (context, child) {
          final t = Curves.easeOut.transform(anim.value);
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  onTap: () => Navigator.of(ctx).maybePop(),
                  child: Opacity(
                    opacity: t,
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 2, sigmaY: 2),
                      child: const ColoredBox(color: Color(0x730F172A)),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 64, 16, 16),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - t)),
                      child: Transform.scale(
                        scale: 0.98 + (0.02 * t),
                        alignment: Alignment.topCenter,
                        child: child,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

class _PkfDialogFrame extends StatelessWidget {
  const _PkfDialogFrame({
    required this.width,
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.body,
    required this.cancelLabel,
    required this.okLabel,
    required this.okColor,
    required this.onCancel,
    required this.onOk,
    this.subtitle,
    this.busy = false,
  });

  final double width;
  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String? subtitle;
  final Widget body;
  final String cancelLabel;
  final String okLabel;
  final Color okColor;
  final VoidCallback onCancel;
  final VoidCallback? onOk;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final surface = isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface;
    final line = AppShellTokens.border(isDark);
    final footerBg = isDark ? AppShellTokens.darkSoft : AppShellTokens.lightBg;

    final screen = MediaQuery.sizeOf(context).width - 32;
    return SizedBox(
      width: width < screen ? width : screen,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: Color(0x730F172A),
              blurRadius: 70,
              spreadRadius: -18,
              offset: Offset(0, 30),
            ),
          ],
        ),
        child: Material(
          color: surface,
          elevation: 0,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icon, size: 18, color: iconFg),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: AppShellTokens.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppShellTokens.textPrimary(isDark),
                              ),
                            ),
                            if (subtitle != null) ...[
                              const SizedBox(height: 3),
                              Text(
                                subtitle!,
                                style: AppShellTokens.inter(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  height: 1.45,
                                  color: AppShellTokens.textMuted(isDark),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _PkfIconX(onTap: onCancel),
                  ],
                ),
              ),
              Divider(height: 1, thickness: 1, color: line),
              if (body is! SizedBox)
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                  child: body,
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
                decoration: BoxDecoration(
                  color: footerBg,
                  border: Border(top: BorderSide(color: line)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    _PkfDialogButton(label: cancelLabel, onTap: onCancel),
                    const SizedBox(width: 10),
                    _PkfDialogButton(
                      label: okLabel,
                      filledColor: okColor,
                      onTap: busy ? null : onOk,
                      busy: busy,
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

class _PkfIconX extends StatefulWidget {
  const _PkfIconX({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_PkfIconX> createState() => _PkfIconXState();
}

class _PkfIconXState extends State<_PkfIconX> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _hover ? AppShellTokens.hoverBg(isDark) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: Text(
            '×',
            style: AppShellTokens.inter(
              fontSize: 18,
              fontWeight: FontWeight.w500,
              height: 1,
              color: AppShellTokens.textMuted(isDark),
            ),
          ),
        ),
      ),
    );
  }
}

class _PkfDialogButton extends StatefulWidget {
  const _PkfDialogButton({
    required this.label,
    required this.onTap,
    this.filledColor,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? filledColor;
  final bool busy;

  @override
  State<_PkfDialogButton> createState() => _PkfDialogButtonState();
}

class _PkfDialogButtonState extends State<_PkfDialogButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final filled = widget.filledColor;
    final enabled = widget.onTap != null;
    final bg = filled != null
        ? (enabled ? filled : filled.withValues(alpha: 0.45))
        : (_hover ? AppShellTokens.hoverBg(isDark) : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface));
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: filled ?? AppShellTokens.border(isDark)),
          ),
          child: widget.busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : Text(
                  widget.label,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: filled != null ? Colors.white : AppShellTokens.textPrimary(isDark),
                  ),
                ),
        ),
      ),
    );
  }
}

class _PkfField extends StatelessWidget {
  const _PkfField({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: AppShellTokens.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: isDark ? AppShellTokens.darkInk : AppShellTokens.lightInk2,
          ),
        ),
        const SizedBox(height: 5),
        child,
      ],
    );
  }
}

Widget _pkfTextField({
  required TextEditingController controller,
  required bool isDark,
  required Color textColor,
  String? hint,
}) {
  final line = AppShellTokens.border(isDark);
  return TextField(
    controller: controller,
    style: AppShellTokens.inter(fontSize: 13, fontWeight: FontWeight.w500, color: textColor),
    decoration: InputDecoration(
      isDense: true,
      hintText: hint,
      hintStyle: AppShellTokens.inter(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppShellTokens.textMuted(isDark),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      filled: true,
      fillColor: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightSurface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppShellTokens.emerald2),
      ),
    ),
  );
}

Widget _pkfDropdown<T>({
  Key? key,
  required T value,
  required bool isDark,
  required Color textColor,
  required List<T> items,
  required ValueChanged<T?> onChanged,
}) {
  final line = AppShellTokens.border(isDark);
  return DropdownButtonFormField<T>(
    key: key,
    initialValue: value,
    isExpanded: true,
    items: items
        .map(
          (item) => DropdownMenuItem<T>(
            value: item,
            child: Text(
              '$item',
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(fontSize: 13, fontWeight: FontWeight.w500, color: textColor),
            ),
          ),
        )
        .toList(),
    onChanged: onChanged,
    icon: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppShellTokens.textMuted(isDark)),
    dropdownColor: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
    decoration: InputDecoration(
      isDense: true,
      contentPadding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      filled: true,
      fillColor: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightSurface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: line)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: BorderSide(color: AppShellTokens.emerald2),
      ),
    ),
  );
}

class _SettingsMiniToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _SettingsMiniToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GestureDetector(
        onTap: enabled ? () => onChanged!(!value) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          width: 28,
          height: 16,
          decoration: BoxDecoration(
            color: value ? AppShellTokens.emerald2 : const Color(0xFFD1D5DB),
            borderRadius: BorderRadius.circular(999),
          ),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 2, offset: Offset(0, 1)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
