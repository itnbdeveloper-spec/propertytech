import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/design_system/mobile/mobile.dart';
import '../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/role_guard.dart';
import '../bloc/lead_allocation_monitor_bloc.dart';
import '../widgets/lead_allocation_config_widgets.dart';
import '../widgets/lead_allocation_monitor_widgets.dart';
import '../widgets/telecaller_detail_dialog.dart';

class LeadAllocationMonitorScreen extends StatelessWidget {
  final LeadAllocationMonitorBloc? bloc;

  const LeadAllocationMonitorScreen({super.key, this.bloc});

  @override
  Widget build(BuildContext context) {
    if (bloc != null) {
      return BlocProvider<LeadAllocationMonitorBloc>.value(
        value: bloc!,
        child: const _LeadAllocationMonitorView(),
      );
    }
    return BlocProvider(
      create: (_) =>
          LeadAllocationMonitorBloc()..add(LeadAllocationMonitorRequested()),
      child: const _LeadAllocationMonitorView(),
    );
  }
}

class _LeadAllocationMonitorView extends StatefulWidget {
  const _LeadAllocationMonitorView();

  @override
  State<_LeadAllocationMonitorView> createState() =>
      _LeadAllocationMonitorViewState();
}

class _LeadAllocationMonitorViewState extends State<_LeadAllocationMonitorView>
    with WidgetsBindingObserver {
  Timer? _tickerTimer;
  Timer? _pollTimer;
  bool _showAllHistory = false;

  static bool get _canConfigure =>
      RoleGuard.canAction('page.lead_allocation.configure');

  static String _formatDuration(int seconds) {
    if (seconds <= 0) return '0m';
    final hours = seconds ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    if (hours > 0) {
      return '${hours}h ${mins}m';
    }
    return '${mins}m';
  }

  static String _formatCountdown(int seconds) {
    final s = seconds < 0 ? 0 : seconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final rem = s % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${rem.toString().padLeft(2, '0')}';
  }

  @override
  void initState() {
    super.initState();
    try {
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}
    _startTimers();
  }

  void _startTimers() {
    _tickerTimer?.cancel();
    _pollTimer?.cancel();

    _tickerTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });

    _pollTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) {
        context
            .read<LeadAllocationMonitorBloc>()
            .add(const LeadAllocationMonitorRequested(silent: true));
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _tickerTimer?.cancel();
      _tickerTimer = null;
      _pollTimer?.cancel();
      _pollTimer = null;
    } else if (state == AppLifecycleState.resumed) {
      _startTimers();
      if (mounted) {
        context
            .read<LeadAllocationMonitorBloc>()
            .add(const LeadAllocationMonitorRequested(silent: true));
      }
    }
  }

  @override
  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    _tickerTimer?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _openConfigure(BuildContext context) async {
    await context.push('/admin/lead-allocation/configure');
    if (context.mounted) {
      context
          .read<LeadAllocationMonitorBloc>()
          .add(LeadAllocationMonitorRequested());
    }
  }

  Future<void> _handleEngineToggle(BuildContext context, bool nextValue) async {
    if (nextValue) {
      context
          .read<LeadAllocationMonitorBloc>()
          .add(const ToggleAllocationEngineRequested(enabled: true));
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await _showAnimatedDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppShellTokens.surface(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF450A0A)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.pause_circle_outline_rounded,
                size: 20,
                color: Color(0xFFDC2626),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Turn Allocation Engine off?',
                style: AppShellTokens.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'New leads will wait in the queue until someone assigns them manually or you re-enable auto-allocation.',
          style: AppShellTokens.inter(
            fontSize: 13.5,
            height: 1.45,
            color: AppShellTokens.textSecondary(isDark),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Turn off',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context
          .read<LeadAllocationMonitorBloc>()
          .add(const ToggleAllocationEngineRequested(enabled: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<LeadAllocationMonitorBloc, LeadAllocationMonitorState>(
      listener: (context, state) {
        if (state.error != null) {
          showLaToast(context, state.error!, isError: true);
        } else if (state.info != null) {
          showLaToast(context, state.info!);
        }
      },
      builder: (context, state) {
        if (state.loading && state.data.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final queue = Map<String, dynamic>.from(state.data['queue'] ?? {});
        final telecallers = List<dynamic>.from(state.data['telecallers'] ?? []);
        final history =
            List<dynamic>.from(state.data['recentAssignments'] ?? []);
        final rawRole = (state.data['targetRole'] ?? 'Telecaller')
            .toString()
            .trim()
            .toLowerCase();
        final isBothOff = rawRole == 'none' || rawRole == 'off';
        final isSalesMode = rawRole == 'sales';
        final isEngineOn = state.data['engineEnabled'] ?? true;

        if (CRMBreakpoints.isPhone(context)) {
          return MobileScreenScaffold(
            title: 'Lead Allocation',
            onRefresh: () async {
              context
                  .read<LeadAllocationMonitorBloc>()
                  .add(LeadAllocationMonitorRequested());
            },
            body: _buildScrollBody(
              context,
              state: state,
              queue: queue,
              telecallers: telecallers,
              history: history,
              isSalesMode: isSalesMode,
              isBothOff: isBothOff,
              isEngineOn: isEngineOn,
              isDark: isDark,
              isPhone: true,
            ),
          );
        }

        return Container(
          color: isDark
              ? AppShellTokens.darkSidebarBg
              : AppShellTokens.lightBg,
          child: RefreshIndicator(
            onRefresh: () async {
              context
                  .read<LeadAllocationMonitorBloc>()
                  .add(LeadAllocationMonitorRequested());
            },
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 32),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1320),
                    child: _buildScrollBody(
                      context,
                      state: state,
                      queue: queue,
                      telecallers: telecallers,
                      history: history,
                      isSalesMode: isSalesMode,
                      isBothOff: isBothOff,
                      isEngineOn: isEngineOn,
                      isDark: isDark,
                      isPhone: false,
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

  Widget _buildScrollBody(
    BuildContext context, {
    required LeadAllocationMonitorState state,
    required Map<String, dynamic> queue,
    required List<dynamic> telecallers,
    required List<dynamic> history,
    required bool isSalesMode,
    required bool isBothOff,
    required bool isEngineOn,
    required bool isDark,
    required bool isPhone,
  }) {
    final oldCount =
        (queue['unallocatedOldUntouchedCount'] as num?)?.toInt() ?? 0;

    return Padding(
      padding: isPhone ? const EdgeInsets.all(12) : EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header (.la-head) with Allocation Engine Pill, Recover Stale Leads & Configure
          LaEntranceItem(
            index: 0,
            child: _buildHeader(
              context,
              isEngineOn: isEngineOn,
              isDark: isDark,
              isPhone: isPhone,
            ),
          ),
          if (state.error != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF450A0A)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF991B1B)
                      : const Color(0xFFFECACA),
                ),
              ),
              child: Text(
                state.error!,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: isDark
                      ? const Color(0xFFFCA5A5)
                      : const Color(0xFFB91C1C),
                ),
              ),
            ),
          ],
          SizedBox(height: isPhone ? 12 : 16),

          // 2. KPI Summary Cards (.la-k)
          LaEntranceItem(
            index: 1,
            child: LaKpiStrip(
              isEngineOn: isEngineOn,
              isSalesMode: isSalesMode,
              isBothOff: isBothOff,
              queue: queue,
              recentCount: history.length,
            ),
          ),
          const SizedBox(height: 16),

          // 3. Old Untouched Leads Allocation Banner (kept intact & prominent)
          LaEntranceItem(
            index: 2,
            child: _buildOldUntouchedBanner(
              context,
              oldCount: oldCount,
              isSalesMode: isSalesMode,
              isDark: isDark,
              isCompact: isPhone,
            ),
          ),
          const SizedBox(height: 16),

          // NOTE: Session & Token Expiration card has been intentionally removed from this page.

          // 4. Workload & Status Section (.la-card + .la-alert + .la-sc)
          LaEntranceItem(
            index: 3,
            child: _buildWorkloadSection(
              context,
              state: state,
              telecallers: telecallers,
              isSalesMode: isSalesMode,
              isBothOff: isBothOff,
              isDark: isDark,
              isPhone: isPhone,
            ),
          ),
          const SizedBox(height: 16),

          // 5. Bottom Grid (.la-grid): Recent Assignments + More options
          LaEntranceItem(
            index: 4,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = !isPhone && constraints.maxWidth >= 980;
                final recentCard = _buildRecentAssignmentsCard(
                  context,
                  history: history,
                  telecallers: telecallers,
                  isSalesMode: isSalesMode,
                  isDark: isDark,
                );
                final moreOptionsCard = _buildMoreOptionsCard(
                  context,
                  oldCount: oldCount,
                  isSalesMode: isSalesMode,
                  isDark: isDark,
                );

                if (wide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: recentCard),
                      const SizedBox(width: 16),
                      Expanded(flex: 2, child: moreOptionsCard),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    recentCard,
                    const SizedBox(height: 16),
                    moreOptionsCard,
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context, {
    required bool isEngineOn,
    required bool isDark,
    required bool isPhone,
  }) {
    final controls = Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        LaEnginePill(
          isEngineOn: isEngineOn,
          compact: isPhone,
          onToggle: (val) => _handleEngineToggle(context, val),
        ),
        LaActionButton(
          label: 'Recover Stale Leads',
          icon: Icons.timer_off_outlined,
          small: isPhone,
          foregroundColor:
              isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          onTap: () => _confirmRecoverStaleLeads(context),
        ),
        LaActionButton(
          label: 'Configure',
          icon: Icons.tune_rounded,
          small: isPhone,
          onTap: _canConfigure ? () => _openConfigure(context) : null,
        ),
        if (!isPhone)
          Tooltip(
            message: 'Refresh Monitor',
            child: InkWell(
              onTap: () {
                context
                    .read<LeadAllocationMonitorBloc>()
                    .add(LeadAllocationMonitorRequested());
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppShellTokens.surface(isDark),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppShellTokens.border(isDark)),
                ),
                child: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
            ),
          ),
      ],
    );

    if (isPhone) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppShellTokens.surface(isDark),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppShellTokens.border(isDark)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lead Allocation Monitoring',
              style: AppShellTokens.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Live visibility into lead distribution, queue depth, workload, and assignment history.',
              style: AppShellTokens.inter(
                fontSize: 12,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
            const SizedBox(height: 12),
            controls,
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        final stackHeader = box.maxWidth < 880;
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Lead Allocation Monitoring',
              style: AppShellTokens.inter(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.35,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Decide how new leads are distributed. PropKart monitors queue depth, team workload, and reassignment history.',
              style: AppShellTokens.inter(
                fontSize: 13,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
          ],
        );

        if (stackHeader) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              const SizedBox(height: 12),
              controls,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 16),
            controls,
          ],
        );
      },
    );
  }

  Widget _buildOldUntouchedBanner(
    BuildContext context, {
    required int oldCount,
    required bool isSalesMode,
    required bool isDark,
    required bool isCompact,
  }) {
    final bg = isDark
        ? const Color(0xFF064E3B).withValues(alpha: 0.25)
        : const Color(0xFFF0FDF4);
    final borderColor =
        isDark ? const Color(0xFF047857) : const Color(0xFFBBF7D0);
    final titleColor =
        isDark ? const Color(0xFF6EE7B7) : const Color(0xFF14532D);
    final subColor =
        isDark ? const Color(0xFFD1FAE5) : const Color(0xFF166534);

    return Container(
      padding: EdgeInsets.all(isCompact ? 14 : 16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: isCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppShellTokens.emerald.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.archive_outlined,
                        color: AppShellTokens.emerald,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Old Untouched Leads Allocation',
                            style: AppShellTokens.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$oldCount leads created before auto-allocation was enabled are currently waiting. Allocate them in batches to currently active ${isSalesMode ? "salespersons" : "telecallers"}.',
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              color: subColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppShellTokens.emerald,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () => _confirmAllocateOldLeads(
                      context,
                      oldCount,
                      isSalesMode: isSalesMode,
                    ),
                    icon: const Icon(Icons.auto_mode, size: 16),
                    label: Text(
                      'Allocate Leads ($oldCount)',
                      style: AppShellTokens.inter(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppShellTokens.emerald.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.archive_outlined,
                    color: AppShellTokens.emerald,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Old Untouched Leads Allocation',
                        style: AppShellTokens.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '$oldCount historical leads waiting for allocation to active ${isSalesMode ? "salespersons" : "telecallers"}.',
                        style: AppShellTokens.inter(
                          fontSize: 12.5,
                          color: subColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                LaActionButton(
                  label: 'Allocate Leads',
                  icon: Icons.auto_mode,
                  primary: true,
                  onTap: () => _confirmAllocateOldLeads(
                    context,
                    oldCount,
                    isSalesMode: isSalesMode,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildWorkloadSection(
    BuildContext context, {
    required LeadAllocationMonitorState state,
    required List<dynamic> telecallers,
    required bool isSalesMode,
    required bool isBothOff,
    required bool isDark,
    required bool isPhone,
  }) {
    if (isBothOff) {
      return LaSectionCard(
        title: 'Sales Team Workload & Status',
        subtitle: 'Auto-allocation routing is currently paused.',
        bodyPadding: EdgeInsets.all(isPhone ? 12 : 18),
        child: _buildDisabledAllocationMessage(context),
      );
    }

    final parsedMembers = [
      for (final raw in telecallers)
        if (raw is Map) Map<String, dynamic>.from(raw),
    ];

    int workloadOf(Map<String, dynamic> m) =>
        (m['currentWorkload'] as num?)?.toInt() ??
        int.tryParse(m['currentWorkload']?.toString() ?? '0') ??
        0;

    final activeMembers = parsedMembers
        .where((m) =>
            (m['status']?.toString() ?? '') == 'ACTIVE' &&
            m['isManuallyOff'] != true)
        .toList();

    final int totalActiveLoad =
        activeMembers.fold<int>(0, (sum, m) => sum + workloadOf(m));
    final double fairShare =
        activeMembers.isNotEmpty ? totalActiveLoad / activeMembers.length : 0.0;

    int maxLoad = 4;
    for (final m in parsedMembers) {
      final w = workloadOf(m);
      if (w > maxLoad) maxLoad = w;
    }
    final double maxScale = math.max(maxLoad.toDouble(), fairShare * 1.6);

    final sortedMembers = List<Map<String, dynamic>>.from(parsedMembers)
      ..sort((a, b) => workloadOf(a).compareTo(workloadOf(b)));

    final heavyNames = <String>[];
    final lightNames = <String>[];
    for (final m in activeMembers) {
      final w = workloadOf(m);
      final n = (m['name'] ?? 'Staff').toString();
      if (fairShare > 0 && w > fairShare * 1.5) {
        heavyNames.add(n);
      } else if (fairShare > 0 && w < fairShare * 0.5) {
        lightNames.add(n);
      }
    }

    final roleNoun = isSalesMode ? 'Sales Team' : 'Telecallers';
    final singleNoun = isSalesMode ? 'salesperson' : 'telecaller';

    return LaSectionCard(
      title: '$roleNoun Workload & Status (${sortedMembers.length})',
      subtitle:
          'Sorted by lowest workload first · round-robin gives the next lead to the least busy active $singleNoun${fairShare > 0 ? ' · fair share ≈ ${fairShare.round()} each' : ''}',
      headerTrailing: Wrap(
        spacing: 6,
        runSpacing: 4,
        children: const [
          LaWorkloadTag(level: LaWorkloadLevel.light),
          LaWorkloadTag(level: LaWorkloadLevel.ok),
          LaWorkloadTag(level: LaWorkloadLevel.heavy),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LaBalanceAlertBanner(
            heavyNames: heavyNames,
            lightNames: lightNames,
            hasActiveMembers: activeMembers.isNotEmpty,
          ),
          if (sortedMembers.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
              child: Text(
                'No active ${isSalesMode ? "salespersons" : "telecallers"} found.',
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
            )
          else
            Padding(
              padding: EdgeInsets.fromLTRB(
                isPhone ? 12 : 18,
                0,
                isPhone ? 12 : 18,
                18,
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final cols = w >= 920
                      ? 4
                      : (w >= 680 ? 3 : (w >= 460 ? 2 : 1));
                  const gap = 12.0;
                  final cardWidth = (w - (gap * (cols - 1))) / cols;

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final t in sortedMembers)
                        SizedBox(
                          width: cardWidth,
                          child: _buildMemberCardWidget(
                            context,
                            t: t,
                            allTelecallers: telecallers,
                            state: state,
                            isSalesMode: isSalesMode,
                            isDark: isDark,
                            fairShare: fairShare,
                            maxScale: maxScale,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMemberCardWidget(
    BuildContext context, {
    required Map<String, dynamic> t,
    required List<dynamic> allTelecallers,
    required LeadAllocationMonitorState state,
    required bool isSalesMode,
    required bool isDark,
    required double fairShare,
    required double maxScale,
  }) {
    final name = (t['name'] ?? 'Staff').toString();
    final status = (t['status'] ?? 'INACTIVE').toString();
    final isFresh = t['heartbeatFresh'] == true;
    final isManuallyOff = t['isManuallyOff'] == true;
    final isPaused = status != 'ACTIVE' || isManuallyOff;

    final workload = (t['currentWorkload'] as num?)?.toInt() ??
        int.tryParse(t['currentWorkload']?.toString() ?? '0') ??
        0;
    final capacity = (t['maxCapacity'] as num?)?.toInt() ??
        int.tryParse(t['maxCapacity']?.toString() ?? '10') ??
        10;
    final listingCount = (t['propertyListingCount'] as num?)?.toInt() ?? 0;
    final reqCount = (t['requirementCount'] as num?)?.toInt() ?? 0;
    final totalAssigned =
        (t['totalAssigned'] as num?)?.toInt() ?? (t['allocatedLeads'] as num?)?.toInt() ?? 0;
    final newLeads = (t['newLeads'] as num?)?.toInt() ?? 0;
    final cnrCount = (t['cnr'] as num?)?.toInt() ?? 0;
    final callbacksCount = (t['callbacks'] as num?)?.toInt() ?? 0;
    final salesTransfers = (t['salesTransfers'] as num?)?.toInt() ?? 0;

    late final LaWorkloadLevel level;
    if (isPaused) {
      level = LaWorkloadLevel.paused;
    } else if (fairShare > 0 && workload > fairShare * 1.5) {
      level = LaWorkloadLevel.heavy;
    } else if (fairShare > 0 && workload < fairShare * 0.5) {
      level = LaWorkloadLevel.light;
    } else {
      level = LaWorkloadLevel.ok;
    }

    Widget? timerFooter;
    if (!isSalesMode) {
      final isOff = status == 'INACTIVE';
      final isManualBreak =
          (status == 'BREAK' && isManuallyOff) ||
          (status == 'LOGGED_OUT' && isManuallyOff);
      final backendRemainingSeconds =
          (t['remainingOffSeconds'] as num?)?.toInt() ?? 21600;
      final fetchedAt =
          DateTime.tryParse(state.data['_fetchedAt']?.toString() ?? '') ??
              DateTime.now();
      final elapsed = DateTime.now().difference(fetchedAt).inSeconds;
      final liveRemaining = isOff
          ? (backendRemainingSeconds - elapsed).clamp(0, 21600)
          : backendRemainingSeconds.clamp(0, 21600);
      final isLimitExpired = t['limitReached'] == true || liveRemaining <= 0;
      final formatted = _formatCountdown(liveRemaining);

      final Color counterColor = isLimitExpired
          ? const Color(0xFFDC2626)
          : (isManualBreak
              ? (isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8))
              : (isOff
                  ? (isDark
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFFB45309))
                  : AppShellTokens.textSecondary(isDark)));

      timerFooter = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: laBoxBg(isDark),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppShellTokens.border(isDark)),
        ),
        child: Column(
          children: [
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 6,
                runSpacing: 2,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'OFF-Time Counter',
                    style: AppShellTokens.inter(
                      fontSize: 11,
                      color: AppShellTokens.textSecondary(isDark),
                    ),
                  ),
                  Text(
                    isLimitExpired
                        ? '00:00:00 (Limit Reached)'
                        : (isManualBreak
                            ? '$formatted (Paused)'
                            : (isOff
                                ? '$formatted left'
                                : '$formatted (Stopped)')),
                    style: AppShellTokens.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: counterColor,
                    ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 3),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 6,
                runSpacing: 2,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '24h Allowance Left',
                    style: AppShellTokens.inter(
                      fontSize: 11,
                      color: AppShellTokens.textSecondary(isDark),
                    ),
                  ),
                  Text(
                    isLimitExpired
                        ? '0m (6h Expired)'
                        : '${_formatDuration(liveRemaining)} / 6h',
                    style: AppShellTokens.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isLimitExpired
                          ? const Color(0xFFDC2626)
                          : (liveRemaining < 3600
                              ? const Color(0xFFD97706)
                              : laEmeraldText(isDark)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final configuredCampaigns = (t['configuredCampaigns'] as List?)
            ?.map((e) => e.toString())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    final accountActive = t['accountActive'] != false;
    final isConfigEnabled = t['isConfigEnabled'] != false;

    return LaWorkloadMemberCard(
      name: name,
      status: status,
      isHeartbeatFresh: isFresh,
      isManuallyPaused: isManuallyOff,
      isSalesMode: isSalesMode,
      workload: workload,
      capacity: capacity,
      listingCount: listingCount,
      reqCount: reqCount,
      totalAssigned: totalAssigned,
      newLeads: newLeads,
      cnrCount: cnrCount,
      callbacksCount: callbacksCount,
      salesTransfers: salesTransfers,
      fairShare: fairShare,
      maxScale: maxScale,
      level: level,
      configuredCampaigns: configuredCampaigns,
      accountActive: accountActive,
      isConfigEnabled: isConfigEnabled,
      telecallerTimerFooter: timerFooter,
      onTapDetails: () {
        TelecallerDetailDialog.show(
          context,
          telecallerId: t['id']?.toString() ?? '',
          telecallerName: name,
          allTelecallers: allTelecallers,
          isSales: isSalesMode,
          onLeadReassigned: () {
            context
                .read<LeadAllocationMonitorBloc>()
                .add(LeadAllocationMonitorRequested());
          },
        );
      },
    );
  }

  Widget _buildRecentAssignmentsCard(
    BuildContext context, {
    required List<dynamic> history,
    required List<dynamic> telecallers,
    required bool isSalesMode,
    required bool isDark,
  }) {
    final visibleHistory =
        _showAllHistory || history.length <= 5 ? history : history.take(5).toList();

    return LaSectionCard(
      title: isSalesMode
          ? 'Recent Sales Assignments & Reassignments (${history.length})'
          : 'Recent Telecaller Assignments & Reassignments (${history.length})',
      subtitle: 'Newest first · click any row or View Details to inspect complete lead info',
      headerTrailing: history.length > 5
          ? LaActionButton(
              label: _showAllHistory ? 'Show less' : 'Show all ${history.length}',
              small: true,
              onTap: () => setState(() => _showAllHistory = !_showAllHistory),
            )
          : null,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: history.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Center(
                  child: Text(
                    'No recent assignments recorded.',
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      color: AppShellTokens.textSecondary(isDark),
                    ),
                  ),
                ),
              )
            : Column(
                children: [
                  for (var i = 0; i < visibleHistory.length; i++)
                    Builder(
                      builder: (context) {
                        final h = Map<String, dynamic>.from(
                          visibleHistory[i] as Map,
                        );
                        final leadId =
                            (h['lead_id'] ?? h['leadId'])?.toString() ?? '';
                        final type =
                            h['assignment_type']?.toString() ?? 'ASSIGNMENT';
                        final destId = h['to_telecaller_id']?.toString() ?? '';
                        final destName =
                            (h['to_telecaller_name'] ??
                                        h['assignedToName'] ??
                                        destId)
                                    ?.toString() ??
                                '';
                        final leadName = (h['lead_name'] != null &&
                                h['lead_name'].toString().isNotEmpty)
                            ? h['lead_name'].toString()
                            : (h['clientName']?.toString().isNotEmpty == true
                                ? h['clientName'].toString()
                                : (h['lead_phone']?.toString().isNotEmpty ==
                                        true
                                    ? h['lead_phone'].toString()
                                    : 'Lead'));
                        final rawDate =
                            (h['assigned_at'] ?? h['createdAt'])?.toString() ??
                                '';
                        final date = rawDate
                            .split('.')
                            .first
                            .replaceFirst('T', ' ');
                        final isOld = type == 'OLD_UNTOUCHED_ALLOCATION';
                        final fromName = (h['from_telecaller_name'] ??
                                    h['fromTelecallerName'])
                                ?.toString() ??
                            '';
                        final isPeer = type == 'PEER_TRANSFER' ||
                            type == 'TELECALLER_TRANSFER' ||
                            fromName.isNotEmpty;
                        final movement = fromName.isNotEmpty
                            ? '$fromName → $destName'
                            : destName;
                        final phone = h['lead_phone']?.toString() ?? '';
                        final campaign =
                            (h['lead_campaign']?.toString().isNotEmpty == true)
                                ? h['lead_campaign'].toString()
                                : (h['lead_source']?.toString().isNotEmpty ==
                                        true
                                    ? h['lead_source'].toString()
                                    : 'Meta Ads');
                        final reason = h['reason']?.toString() ?? '';

                        final subtitle = isPeer
                            ? 'Moved between ${isSalesMode ? "salespersons" : "telecallers"}${phone.isNotEmpty ? " · $phone" : ""}${reason.isNotEmpty ? " · $reason" : ""}'
                            : '$campaign${phone.isNotEmpty ? " · $phone" : ""}${date.isNotEmpty ? " · $date" : ""}';

                        final String? badgeLabel = isPeer
                            ? (isSalesMode
                                ? 'Sales transfer'
                                : 'Telecaller transfer')
                            : (isOld ? 'Old Untouched' : null);

                        return LaAssignmentRow(
                          leadName: leadName,
                          movement: movement,
                          assigneeName: destName.isNotEmpty ? destName : 'Agent',
                          subtitle: subtitle,
                          badgeLabel: badgeLabel,
                          isPeer: isPeer,
                          isOld: isOld,
                          timeLabel: date,
                          showDivider: i < visibleHistory.length - 1,
                          onViewDetails: () => _showLeadDetailsDialog(
                            context,
                            h,
                            telecallers: telecallers,
                            isSalesMode: isSalesMode,
                          ),
                          onReassign: () => _reassign(
                            context,
                            leadId,
                            telecallers,
                            isSalesMode: isSalesMode,
                          ),
                        );
                      },
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildMoreOptionsCard(
    BuildContext context, {
    required int oldCount,
    required bool isSalesMode,
    required bool isDark,
  }) {
    return LaSectionCard(
      title: 'More options',
      subtitle: 'Queue recovery and historical lead backlog controls',
      child: Column(
        children: [
          LaOptionRow(
            icon: Icons.archive_outlined,
            iconBg: laEmeraldBg(isDark),
            iconColor: AppShellTokens.emerald,
            title: 'Old Untouched Leads',
            subtitle: oldCount > 0
                ? '$oldCount historical leads ready for active ${isSalesMode ? "salespersons" : "telecallers"}'
                : 'None right now — all old leads have an owner',
            showDivider: true,
            action: LaActionButton(
              label: 'Allocate Leads',
              small: true,
              primary: oldCount > 0,
              onTap: () => _confirmAllocateOldLeads(
                context,
                oldCount,
                isSalesMode: isSalesMode,
              ),
            ),
          ),
          LaOptionRow(
            icon: Icons.timer_off_outlined,
            iconBg: isDark ? const Color(0xFF422006) : const Color(0xFFFFFBEB),
            iconColor:
                isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
            title: 'Recover Stale Leads',
            subtitle:
                'Reclaim untouched assigned leads past timeout back into the queue',
            showDivider: false,
            action: LaActionButton(
              label: 'Recover',
              small: true,
              foregroundColor:
                  isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
              onTap: () => _confirmRecoverStaleLeads(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDisabledAllocationMessage(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    const messageText =
        'Both auto-allocation toggles (Salesperson and Telecaller) are currently disabled in Lead Allocation Configure Settings. Please turn on at least one allocation mode to resume lead distribution.';

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF422006) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFFB45309) : const Color(0xFFFDE68A),
        ),
      ),
      child: isPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B)
                            .withValues(alpha: isDark ? 0.2 : 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.pause_circle_outline_rounded,
                        color: Color(0xFFD97706),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Allocation Disabled',
                        style: AppShellTokens.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFBBF24)
                              : const Color(0xFFB45309),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  messageText,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    height: 1.45,
                    color: isDark
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 12),
                LaActionButton(
                  label: 'Configure Settings',
                  icon: Icons.tune_rounded,
                  primary: true,
                  onTap: _canConfigure ? () => _openConfigure(context) : null,
                ),
              ],
            )
          : Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B)
                        .withValues(alpha: isDark ? 0.2 : 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.pause_circle_outline_rounded,
                    color: Color(0xFFD97706),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    messageText,
                    style: AppShellTokens.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      height: 1.45,
                      color: isDark
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFF92400E),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                LaActionButton(
                  label: 'Configure Settings',
                  icon: Icons.tune_rounded,
                  primary: true,
                  onTap: _canConfigure ? () => _openConfigure(context) : null,
                ),
              ],
            ),
    );
  }

  static Future<T?> _showAnimatedDialog<T>({
    required BuildContext context,
    required WidgetBuilder builder,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, _, _) => builder(ctx),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  static Future<void> _reassign(
    BuildContext context,
    String leadId,
    List<dynamic> telecallers, {
    bool isSalesMode = false,
  }) async {
    if (leadId.isEmpty) {
      showLaToast(context, 'Lead ID is unavailable for reassignment.', isError: true);
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    String? selectedTelecaller =
        telecallers.isNotEmpty ? telecallers.first['id']?.toString() : null;
    final reasonCtrl = TextEditingController(text: 'Admin reassignment');

    try {
      final ok = await _showAnimatedDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setModalState) => AlertDialog(
            backgroundColor: AppShellTokens.surface(isDark),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: laEmeraldBg(isDark),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.swap_horiz_rounded,
                    size: 20,
                    color: AppShellTokens.emerald,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    isSalesMode
                        ? 'Reassign Lead to Salesperson'
                        : 'Reassign Lead to Telecaller',
                    style: AppShellTokens.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppShellTokens.textPrimary(isDark),
                    ),
                  ),
                ),
              ],
            ),
            content: SizedBox(
              width: CRMBreakpoints.adaptiveWidth(context, 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Lead ID: $leadId',
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      color: AppShellTokens.textSecondary(isDark),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isSalesMode
                        ? 'Select Destination Salesperson'
                        : 'Select Destination Telecaller',
                    style: AppShellTokens.inter(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppShellTokens.textPrimary(isDark),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: selectedTelecaller,
                    isExpanded: true,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      for (final t in telecallers)
                        DropdownMenuItem<String>(
                          value: t['id']?.toString(),
                          child: Text(
                            '${t['name']} (${t['status']} · load ${t['currentWorkload']}/${t['maxCapacity']})',
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(fontSize: 13),
                          ),
                        ),
                    ],
                    onChanged: (val) =>
                        setModalState(() => selectedTelecaller = val),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: reasonCtrl,
                    decoration: InputDecoration(
                      labelText: 'Reason for reassignment',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppShellTokens.emerald,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                onPressed: selectedTelecaller == null
                    ? null
                    : () => Navigator.pop(ctx, true),
                child: const Text('Reassign'),
              ),
            ],
          ),
        ),
      );

      if (ok == true && selectedTelecaller != null && context.mounted) {
        context.read<LeadAllocationMonitorBloc>().add(
              LeadReassignRequested(
                leadId: leadId,
                toTelecallerId: selectedTelecaller!,
                reason: reasonCtrl.text.trim(),
                overrideEligibility: true,
              ),
            );
      }
    } finally {
      reasonCtrl.dispose();
    }
  }

  static Future<void> _confirmRecoverStaleLeads(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeoutCtrl = TextEditingController(text: '30');

    try {
      final confirmed = await _showAnimatedDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppShellTokens.surface(isDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF422006)
                      : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.timer_off_outlined,
                  size: 20,
                  color: Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Recover Stale Assigned Leads',
                  style: AppShellTokens.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: CRMBreakpoints.adaptiveWidth(context, 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This will safely reclaim assigned leads that have had no calls, activity, or updates past the timeout, returning them to the queue for reallocation.',
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    height: 1.45,
                    color: AppShellTokens.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: timeoutCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Stale Timeout (Minutes)',
                    hintText: 'e.g. 30',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Run Recovery'),
            ),
          ],
        ),
      );

      if (confirmed == true && context.mounted) {
        final timeout = int.tryParse(timeoutCtrl.text.trim()) ?? 30;
        context
            .read<LeadAllocationMonitorBloc>()
            .add(RecoverStaleLeadsRequested(timeoutMinutes: timeout));
      }
    } finally {
      timeoutCtrl.dispose();
    }
  }

  static Future<void> _confirmAllocateOldLeads(
    BuildContext context,
    dynamic unallocatedCount, {
    bool isSalesMode = false,
  }) async {
    final count = (unallocatedCount is int)
        ? unallocatedCount
        : int.tryParse(unallocatedCount.toString()) ?? 0;
    if (count <= 0) {
      showLaToast(
        context,
        'No old untouched leads available to allocate.',
      );
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final limitCtrl = TextEditingController(text: '25');

    try {
      final confirmed = await _showAnimatedDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: AppShellTokens.surface(isDark),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: laEmeraldBg(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.archive_outlined,
                  size: 20,
                  color: AppShellTokens.emerald,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Allocate Old Untouched Leads',
                  style: AppShellTokens.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: CRMBreakpoints.adaptiveWidth(context, 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'There are $count old untouched leads waiting for allocation.',
                  style: AppShellTokens.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  isSalesMode
                      ? 'The allocation engine will distribute these leads directly to currently active salespersons according to their campaign and category assignments.'
                      : 'The allocation engine will distribute these leads in a round-robin manner to currently active telecallers with capacity.',
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    height: 1.45,
                    color: AppShellTokens.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: limitCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Batch size limit',
                    hintText: 'e.g. 25',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppShellTokens.emerald,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Allocate Now'),
            ),
          ],
        ),
      );

      if (confirmed == true && context.mounted) {
        final limit = int.tryParse(limitCtrl.text.trim()) ?? 25;
        context
            .read<LeadAllocationMonitorBloc>()
            .add(AllocateOldLeadsRequested(limit: limit));
      }
    } finally {
      limitCtrl.dispose();
    }
  }

  static void _showLeadDetailsDialog(
    BuildContext context,
    Map<String, dynamic> h, {
    List<dynamic> telecallers = const [],
    bool isSalesMode = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final leadId = (h['lead_id'] ?? h['leadId'])?.toString() ?? '';
    final lead = (h['lead'] is Map)
        ? Map<String, dynamic>.from(h['lead'] as Map)
        : <String, dynamic>{};

    dynamic rawData = lead['raw_json'];
    if (rawData is String && rawData.isNotEmpty) {
      try {
        rawData = jsonDecode(rawData);
      } catch (_) {}
    }
    final raw = (rawData is Map)
        ? Map<String, dynamic>.from(rawData)
        : <String, dynamic>{};

    final leadName = (h['lead_name'] != null &&
            h['lead_name'].toString().isNotEmpty &&
            h['lead_name'] != 'Lead')
        ? h['lead_name'].toString()
        : (raw['full_name'] ??
                raw['Full Name'] ??
                raw['name'] ??
                raw['Name'] ??
                raw['Client Name'] ??
                raw['client_name'] ??
                raw['Customer Name'] ??
                raw['customer_name'] ??
                h['clientName'] ??
                h['lead_name'] ??
                'Lead')
            .toString();

    final phone = (h['lead_phone'] != null &&
            h['lead_phone'].toString().isNotEmpty)
        ? h['lead_phone'].toString()
        : (lead['sanitized_phone'] ??
                raw['phone_number'] ??
                raw['phone'] ??
                '')
            .toString();
    final email =
        (lead['sanitized_email'] ?? raw['email'] ?? '').toString();
    final campaign = (h['lead_campaign'] != null &&
            h['lead_campaign'].toString().isNotEmpty)
        ? h['lead_campaign'].toString()
        : (lead['campaign_name'] ??
                raw['Campaign Name'] ??
                raw['campaign_name'] ??
                '')
            .toString();
    final source =
        (h['lead_source'] ?? lead['source'] ?? 'Meta Ads').toString();
    final fromName =
        (h['from_telecaller_name'] ?? h['fromTelecallerName'])?.toString() ?? '';
    final assigneeName = (h['to_telecaller_name'] ??
            h['assignedToName'] ??
            h['to_telecaller_id'] ??
            '')
        .toString();
    final assignmentType = (h['assignment_type'] ?? 'ASSIGNMENT').toString();
    final rawAssignedAt = (h['assigned_at'] ?? h['createdAt'])?.toString() ?? '';
    final assignedAt =
        rawAssignedAt.split('.').first.replaceFirst('T', ' ');
    final receivedAt = (lead['received_at'] ?? lead['created_at'] ?? '')
        .toString()
        .split('.')
        .first
        .replaceFirst('T', ' ');
    final allocationStatus = (lead['allocation_status'] ??
            (isSalesMode ? 'ASSIGNED_TO_SALES' : 'ASSIGNED_TO_TELECALLER'))
        .toString();
    final callAttempts =
        (lead['call_attempt_count'] ?? h['call_attempt_count'] ?? 0).toString();
    final isOld = lead['is_old_untouched'] == true ||
        assignmentType == 'OLD_UNTOUCHED_ALLOCATION';
    final isPeer = assignmentType == 'PEER_TRANSFER' ||
        assignmentType == 'TELECALLER_TRANSFER' ||
        fromName.isNotEmpty;

    _showAnimatedDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppShellTokens.surface(isDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titlePadding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
        contentPadding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        title: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: laBoxBg(isDark),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: lcAvatarColor(leadName),
                child: Text(
                  lcInitials(leadName),
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      leadName,
                      style: AppShellTokens.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      leadId.isNotEmpty ? 'Lead ID: $leadId' : 'Lead Details',
                      style: AppShellTokens.inter(
                        fontSize: 11.5,
                        color: AppShellTokens.textSecondary(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              LcBadge(
                label: isOld
                    ? 'Old Untouched'
                    : (isPeer
                        ? (isSalesMode ? 'Sales Transfer' : 'Telecaller Transfer')
                        : 'Active Lead'),
                tone: isOld
                    ? LcBadgeTone.amber
                    : (isPeer ? LcBadgeTone.blue : LcBadgeTone.green),
              ),
            ],
          ),
        ),
        content: SizedBox(
          width: CRMBreakpoints.adaptiveWidth(context, 560),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // .la-dk quick summary row
                LayoutBuilder(
                  builder: (context, kpiBox) {
                    final compact = kpiBox.maxWidth < 420;
                    final cards = [
                      _detailMiniCard(
                        icon: Icons.phone_outlined,
                        label: 'Phone',
                        value: phone.isNotEmpty ? phone : 'N/A',
                        isDark: isDark,
                      ),
                      _detailMiniCard(
                        icon: Icons.call_outlined,
                        label: 'Call Attempts',
                        value: callAttempts,
                        isDark: isDark,
                      ),
                      _detailMiniCard(
                        icon: Icons.campaign_outlined,
                        label: 'Source',
                        value: source,
                        isDark: isDark,
                      ),
                    ];
                    if (compact) {
                      return Column(
                        children: [
                          for (var i = 0; i < cards.length; i++) ...[
                            cards[i],
                            if (i < cards.length - 1) const SizedBox(height: 8),
                          ],
                        ],
                      );
                    }
                    return Row(
                      children: [
                        for (var i = 0; i < cards.length; i++) ...[
                          Expanded(child: cards[i]),
                          if (i < cards.length - 1) const SizedBox(width: 8),
                        ],
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),

                _sectionHeader('Client & Contact Information', isDark),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: laBoxBg(isDark),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppShellTokens.border(isDark)),
                  ),
                  child: Column(
                    children: [
                      _detailRow('Client Name', leadName, isDark),
                      _detailRow(
                        'Phone Number',
                        phone.isNotEmpty ? phone : 'N/A',
                        isDark,
                      ),
                      if (email.isNotEmpty)
                        _detailRow('Email Address', email, isDark),
                      if (campaign.isNotEmpty)
                        _detailRow('Campaign', campaign, isDark),
                      _detailRow('Lead Source', source, isDark),
                      _detailRow('Allocation Status', allocationStatus, isDark),
                      if (receivedAt.isNotEmpty)
                        _detailRow('Received At', receivedAt, isDark),
                    ],
                  ),
                ),

                const SizedBox(height: 16),
                _sectionHeader('Assignment Details', isDark),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: laBoxBg(isDark),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppShellTokens.border(isDark)),
                  ),
                  child: Column(
                    children: [
                      if (fromName.isNotEmpty)
                        _detailRow('Previous Assignee', fromName, isDark),
                      _detailRow(
                        isSalesMode
                            ? 'Assigned Salesperson'
                            : 'Assigned Telecaller',
                        assigneeName.isNotEmpty ? assigneeName : 'N/A',
                        isDark,
                      ),
                      _detailRow('Assignment Type', assignmentType, isDark),
                      if (assignedAt.isNotEmpty)
                        _detailRow('Assigned At', assignedAt, isDark),
                      if (h['reason'] != null &&
                          h['reason'].toString().trim().isNotEmpty)
                        _detailRow('Reason', h['reason'].toString(), isDark),
                    ],
                  ),
                ),

                if (raw.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _sectionHeader('Lead Form & Question Responses', isDark),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: laBoxBg(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppShellTokens.border(isDark)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final entry in raw.entries)
                          if (!_isInternalMetaKey(entry.key) &&
                              entry.value != null &&
                              entry.value.toString().trim().isNotEmpty)
                            _detailRow(
                              _cleanKeyLabel(entry.key),
                              entry.value.toString(),
                              isDark,
                            ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          if (leadId.isNotEmpty && telecallers.isNotEmpty)
            LaActionButton(
              label: 'Reassign Lead',
              icon: Icons.swap_horiz_rounded,
              small: true,
              onTap: () {
                Navigator.pop(ctx);
                _reassign(
                  context,
                  leadId,
                  telecallers,
                  isSalesMode: isSalesMode,
                );
              },
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Close',
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: laEmeraldText(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _detailMiniCard({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: laBoxBg(isDark),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: laEmeraldBg(isDark),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 15, color: AppShellTokens.emerald),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    color: AppShellTokens.textSecondary(isDark),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Widget _sectionHeader(String title, bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: AppShellTokens.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppShellTokens.textPrimary(isDark),
        ),
      ),
    );
  }

  static Widget _detailRow(String label, String value, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 145,
            child: Text(
              label,
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: AppShellTokens.inter(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static bool _isInternalMetaKey(String key) {
    final k = key.toLowerCase();
    return k == 'full_name' ||
        k == 'phone_number' ||
        k == 'email' ||
        k == 'client name';
  }

  static String _cleanKeyLabel(String key) {
    return key.replaceAll('_', ' ').replaceAll('?', '').trim();
  }
}
