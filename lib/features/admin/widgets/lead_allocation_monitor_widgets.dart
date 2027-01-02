import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import 'lead_allocation_config_widgets.dart';

Color laBoxBg(bool isDark) =>
    isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg;

Color laEmeraldBg(bool isDark) =>
    isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;

Color laEmeraldText(bool isDark) =>
    isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;

Color laEmeraldBorder(bool isDark) =>
    isDark ? AppShellTokens.bannerBorderDark : AppShellTokens.emeraldLine;

/// Displays a floating pill toast matching `.toast` in the HTML reference.
void showLaToast(
  BuildContext context,
  String message, {
  bool isError = false,
  IconData? icon,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      behavior: SnackBarBehavior.floating,
      elevation: 6,
      backgroundColor: isError ? const Color(0xFF991B1B) : const Color(0xFF111827),
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(milliseconds: 2400),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon ?? (isError ? Icons.error_outline_rounded : Icons.check_circle_rounded),
            size: 18,
            color: isError ? const Color(0xFFFCA5A5) : const Color(0xFF34D399),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              message,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Staggered entrance animation matching `.pg > * { animation: pg-in .28s ease both }`.
class LaEntranceItem extends StatefulWidget {
  final int index;
  final Widget child;

  const LaEntranceItem({
    super.key,
    required this.index,
    required this.child,
  });

  @override
  State<LaEntranceItem> createState() => _LaEntranceItemState();
}

class _LaEntranceItemState extends State<LaEntranceItem> {
  bool _visible = false;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    final delayMs = (widget.index * 35).clamp(0, 175);
    if (delayMs == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _visible = true);
      });
    } else {
      _delayTimer = Timer(Duration(milliseconds: delayMs), () {
        if (mounted) setState(() => _visible = true);
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      opacity: _visible ? 1.0 : 0.0,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        offset: _visible ? Offset.zero : const Offset(0, 0.02),
        child: widget.child,
      ),
    );
  }
}

/// Capsule status & switch pill matching `.la-eng` in `lead-allocation.html`.
class LaEnginePill extends StatelessWidget {
  final bool isEngineOn;
  final ValueChanged<bool> onToggle;
  final bool compact;

  const LaEnginePill({
    super.key,
    required this.isEngineOn,
    required this.onToggle,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dotColor = isEngineOn
        ? const Color(0xFF22C55E)
        : (isDark ? const Color(0xFF6B7280) : const Color(0xFF9CA3AF));
    final haloColor = isEngineOn
        ? (isDark
            ? const Color(0xFF22C55E).withValues(alpha: 0.25)
            : const Color(0xFFDCFCE7))
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFF3F4F6));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      height: compact ? 34 : 40,
      padding: EdgeInsets.fromLTRB(compact ? 10 : 14, 0, compact ? 6 : 8, 0),
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isEngineOn
              ? AppShellTokens.emerald.withValues(alpha: isDark ? 0.55 : 0.35)
              : AppShellTokens.border(isDark),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: haloColor,
                  blurRadius: 0,
                  spreadRadius: 4,
                ),
              ],
            ),
          ),
          SizedBox(width: compact ? 6 : 10),
          Flexible(
            child: Text(
              isEngineOn
                  ? 'Allocation Engine: Active'
                  : 'Allocation Engine: Paused',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: compact ? 11 : 13,
                fontWeight: FontWeight.w600,
                color: isEngineOn
                    ? laEmeraldText(isDark)
                    : AppShellTokens.textSecondary(isDark),
              ),
            ),
          ),
          SizedBox(width: compact ? 6 : 10),
          LcToggleSwitch(
            value: isEngineOn,
            activeColor: AppShellTokens.emerald,
            isDark: isDark,
            scale: compact ? 0.88 : 1.0,
            semanticsLabel: 'Turn Allocation Engine on or off',
            onChanged: onToggle,
          ),
        ],
      ),
    );
  }
}

/// Top 3-card summary strip matching `.la-k` in `lead-allocation.html`.
class LaKpiStrip extends StatelessWidget {
  final bool isEngineOn;
  final bool isSalesMode;
  final bool isBothOff;
  final Map<String, dynamic> queue;
  final int recentCount;

  const LaKpiStrip({
    super.key,
    required this.isEngineOn,
    required this.isSalesMode,
    required this.isBothOff,
    required this.queue,
    required this.recentCount,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final waiting = (queue['waitingLeads'] as num?)?.toInt() ?? 0;
    final longest = (queue['longestWaitingMinutes'] as num?)?.toInt() ?? 0;
    final over5 = (queue['waitingOver5Minutes'] as num?)?.toInt() ?? 0;
    final oldCount = (queue['unallocatedOldUntouchedCount'] as num?)?.toInt() ?? 0;

    final cards = [
      _LaKpiData(
        icon: Icons.bolt_rounded,
        iconBg: isEngineOn
            ? laEmeraldBg(isDark)
            : (isDark ? const Color(0xFF332917) : const Color(0xFFFFFBEB)),
        iconColor: isEngineOn
            ? AppShellTokens.emerald
            : const Color(0xFFD97706),
        label: 'Auto-assign',
        value: isEngineOn ? 'Running' : 'Paused',
        sub: !isEngineOn
            ? 'New leads wait in manual queue'
            : (isBothOff
                ? 'Waiting for manual assignment'
                : (isSalesMode ? 'Direct to Salesperson' : 'Telecaller First')),
      ),
      _LaKpiData(
        icon: Icons.schedule_rounded,
        iconBg: waiting > 0
            ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF))
            : laEmeraldBg(isDark),
        iconColor: waiting > 0
            ? const Color(0xFF2563EB)
            : AppShellTokens.emerald,
        label: 'Leads waiting',
        value: '$waiting',
        sub: waiting == 0
            ? 'Nobody waiting · longest wait ${longest}m'
            : 'Longest wait ${longest}m · >5m: $over5',
      ),
      _LaKpiData(
        icon: Icons.task_alt_rounded,
        iconBg: oldCount > 0
            ? (isDark ? const Color(0xFF332917) : const Color(0xFFFFFBEB))
            : laEmeraldBg(isDark),
        iconColor: oldCount > 0
            ? const Color(0xFFD97706)
            : AppShellTokens.emerald,
        label: 'Recent activity',
        value: '$recentCount',
        sub: '$oldCount old untouched awaiting allocation',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        if (w >= 760) {
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                Expanded(child: _LaKpiCard(data: cards[i], isDark: isDark)),
                if (i < cards.length - 1) const SizedBox(width: 12),
              ],
            ],
          );
        }
        return Column(
          children: [
            for (var i = 0; i < cards.length; i++) ...[
              _LaKpiCard(data: cards[i], isDark: isDark),
              if (i < cards.length - 1) const SizedBox(height: 10),
            ],
          ],
        );
      },
    );
  }
}

class _LaKpiData {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String sub;

  const _LaKpiData({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.sub,
  });
}

class _LaKpiCard extends StatelessWidget {
  final _LaKpiData data;
  final bool isDark;

  const _LaKpiCard({required this.data, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: data.iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(data.icon, size: 20, color: data.iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.label,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: AppShellTokens.textSecondary(isDark),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  data.value,
                  style: AppShellTokens.inter(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: AppShellTokens.textPrimary(isDark),
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data.sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12,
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
}

/// Queue depth & latency mini pills matching real-time SLA counters.
class LaQueueLatencyChip extends StatelessWidget {
  final String label;
  final String value;
  final Color accentColor;

  const LaQueueLatencyChip({
    super.key,
    required this.label,
    required this.value,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accentColor.withValues(alpha: isDark ? 0.35 : 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: accentColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$label: ',
            style: AppShellTokens.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: isDark
                  ? AppShellTokens.textSecondary(isDark)
                  : accentColor.withValues(alpha: 0.9),
            ),
          ),
          Text(
            value,
            style: AppShellTokens.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white : accentColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Outer bordered card shell matching `.la-card` & `.la-ch`.
class LaSectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? headerTrailing;
  final Widget child;
  final EdgeInsetsGeometry bodyPadding;

  const LaSectionCard({
    super.key,
    required this.title,
    this.subtitle,
    this.headerTrailing,
    required this.child,
    this.bodyPadding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNarrow = MediaQuery.sizeOf(context).width < 640;

    return Container(
      decoration: BoxDecoration(
        color: AppShellTokens.surface(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isNarrow ? 16 : 20,
              vertical: isNarrow ? 14 : 16,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AppShellTokens.border(isDark)),
              ),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isNarrow ? double.infinity : 680,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppShellTokens.inter(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: AppShellTokens.inter(
                            fontSize: 12.5,
                            color: AppShellTokens.textSecondary(isDark),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ?headerTrailing,
              ],
            ),
          ),
          Padding(
            padding: bodyPadding,
            child: child,
          ),
        ],
      ),
    );
  }
}

enum LaWorkloadLevel { light, ok, heavy, paused }

/// Pill tag matching `.la-tag` (`Light`, `Balanced`, `Heavy`, `Paused`).
class LaWorkloadTag extends StatelessWidget {
  final LaWorkloadLevel level;

  const LaWorkloadTag({super.key, required this.level});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    late final Color bg;
    late final Color fg;
    late final String label;

    switch (level) {
      case LaWorkloadLevel.ok:
        bg = laEmeraldBg(isDark);
        fg = laEmeraldText(isDark);
        label = 'Balanced';
        break;
      case LaWorkloadLevel.heavy:
        bg = isDark ? const Color(0xFF422006) : const Color(0xFFFFFBEB);
        fg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
        label = 'Heavy';
        break;
      case LaWorkloadLevel.paused:
        bg = AppShellTokens.softBg(isDark);
        fg = AppShellTokens.textMuted(isDark);
        label = 'Paused';
        break;
      case LaWorkloadLevel.light:
        bg = AppShellTokens.softBg(isDark);
        fg = AppShellTokens.textSecondary(isDark);
        label = 'Light';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: fg,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Team balance summary banner matching `.la-alert` & `.la-alert.okk`.
class LaBalanceAlertBanner extends StatelessWidget {
  final List<String> heavyNames;
  final List<String> lightNames;
  final bool hasActiveMembers;

  const LaBalanceAlertBanner({
    super.key,
    required this.heavyNames,
    required this.lightNames,
    required this.hasActiveMembers,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!hasActiveMembers) return const SizedBox.shrink();

    final isImbalanced = heavyNames.isNotEmpty && lightNames.isNotEmpty;
    final bg = isImbalanced
        ? (isDark ? const Color(0xFF3A280A) : const Color(0xFFFFFBEB))
        : laEmeraldBg(isDark);
    final borderColor = isImbalanced
        ? (isDark ? const Color(0xFF78350F) : const Color(0xFFFDE68A))
        : (isDark
            ? AppShellTokens.emerald.withValues(alpha: 0.45)
            : laEmeraldBorder(isDark));
    final textColor = isImbalanced
        ? (isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E))
        : laEmeraldText(isDark);

    final lightShort = lightNames.map((n) => n.split(' ').first).toList();
    final message = isImbalanced
        ? '${heavyNames.join(', ')} ${heavyNames.length > 1 ? 'have' : 'has'} higher workload while ${lightShort.join(' and ')} ${lightShort.length > 1 ? 'have' : 'has'} lighter load.'
        : 'Team workload is balanced across active members.';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Icon(
            isImbalanced ? Icons.warning_amber_rounded : Icons.check_circle_rounded,
            size: 18,
            color: textColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: AppShellTokens.inter(
                fontSize: 13,
                fontWeight: isImbalanced ? FontWeight.w500 : FontWeight.w600,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Salesperson / Telecaller workload card matching `.la-pc` in `lead-allocation.html`.
class LaWorkloadMemberCard extends StatefulWidget {
  final String name;
  final String status;
  final bool isHeartbeatFresh;
  final bool isManuallyPaused;
  final bool isSalesMode;
  final int workload;
  final int capacity;
  final int listingCount;
  final int reqCount;
  final int totalAssigned;
  final int newLeads;
  final int cnrCount;
  final int callbacksCount;
  final int salesTransfers;
  final double fairShare;
  final double maxScale;
  final LaWorkloadLevel level;
  final List<String> configuredCampaigns;
  final bool accountActive;
  final bool isConfigEnabled;
  final Widget? telecallerTimerFooter;
  final VoidCallback onTapDetails;

  const LaWorkloadMemberCard({
    super.key,
    required this.name,
    required this.status,
    required this.isHeartbeatFresh,
    required this.isManuallyPaused,
    required this.isSalesMode,
    required this.workload,
    required this.capacity,
    required this.listingCount,
    required this.reqCount,
    required this.totalAssigned,
    required this.newLeads,
    required this.cnrCount,
    required this.callbacksCount,
    required this.salesTransfers,
    required this.fairShare,
    required this.maxScale,
    required this.level,
    this.configuredCampaigns = const [],
    this.accountActive = true,
    this.isConfigEnabled = true,
    this.telecallerTimerFooter,
    required this.onTapDetails,
  });

  @override
  State<LaWorkloadMemberCard> createState() => _LaWorkloadMemberCardState();
}

class _LaWorkloadMemberCardState extends State<LaWorkloadMemberCard> {
  bool _hovered = false;
  bool _linkHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = widget.status == 'ACTIVE';
    final isOut = widget.status == 'LOGGED_OUT' || widget.status == 'INACTIVE';

    final cardBg = isOut
        ? (isDark ? AppShellTokens.softBg(isDark) : AppShellTokens.lightBg)
        : AppShellTokens.surface(isDark);

    final borderColor = _hovered
        ? AppShellTokens.emerald.withValues(alpha: 0.5)
        : (isActive
            ? (isDark ? const Color(0xFFB45309) : const Color(0xFFFCD34D))
            : AppShellTokens.border(isDark));

    late final Color statusBg;
    late final Color statusBorder;
    late final Color statusFg;
    late final String statusLabel;

    if (isActive && widget.isHeartbeatFresh) {
      statusBg = isDark ? const Color(0xFF064E3B) : const Color(0xFFECFDF5);
      statusBorder = isDark ? const Color(0xFF059669) : const Color(0xFFA7F3D0);
      statusFg = isDark ? const Color(0xFF34D399) : const Color(0xFF047857);
      statusLabel = 'ACTIVE';
    } else if (isActive) {
      statusBg = isDark ? const Color(0xFF422006) : const Color(0xFFFFFBEB);
      statusBorder = isDark ? const Color(0xFFB45309) : const Color(0xFFFCD34D);
      statusFg = isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309);
      statusLabel = 'ACTIVE';
    } else if (widget.status == 'BREAK') {
      statusBg = isDark ? const Color(0xFF1E3A8A) : const Color(0xFFEFF6FF);
      statusBorder = isDark ? const Color(0xFF3B82F6) : const Color(0xFFBFDBFE);
      statusFg = isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
      statusLabel = 'BREAK';
    } else {
      statusBg = AppShellTokens.softBg(isDark);
      statusBorder = AppShellTokens.border(isDark);
      statusFg = AppShellTokens.textSecondary(isDark);
      statusLabel = widget.status.replaceAll('_', ' ');
    }

    final safeMax = widget.maxScale > 0 ? widget.maxScale : 4.0;
    final ratio = (widget.workload / safeMax).clamp(0.0, 1.0);
    final fairRatio = (widget.fairShare / safeMax).clamp(0.0, 1.0);
    final barColor = widget.level == LaWorkloadLevel.heavy
        ? const Color(0xFFF59E0B)
        : const Color(0xFF10B981);

    final subtitle = widget.isSalesMode
        ? (widget.totalAssigned > 0
            ? '${widget.totalAssigned} total assigned'
            : (isActive ? 'Live heartbeat' : 'Offline'))
        : (isActive
            ? (widget.isHeartbeatFresh ? 'Heartbeat: Live' : 'Heartbeat: Stale')
            : (widget.isManuallyPaused ? 'Paused by staff' : 'Offline'));

    final avatarAccent = lcAvatarColor(widget.name);
    final avatarBg = isDark
        ? avatarAccent.withValues(alpha: 0.22)
        : avatarAccent.withValues(alpha: 0.14);
    final avatarFg = isDark
        ? Color.lerp(avatarAccent, Colors.white, 0.35)!
        : Color.lerp(avatarAccent, Colors.black, 0.28)!;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTapDetails,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: widget.isManuallyPaused ? 0.62 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor, width: isActive ? 1.2 : 1.0),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: const Color(0xFF0F172A).withValues(alpha: isDark ? 0.35 : 0.08),
                        blurRadius: 20,
                        spreadRadius: -6,
                        offset: const Offset(0, 8),
                      ),
                    ]
                  : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // .hd
                Row(
                  children: [
                    CircleAvatar(
                      radius: 17,
                      backgroundColor: avatarBg,
                      child: Text(
                        lcInitials(widget.name),
                        style: AppShellTokens.inter(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: avatarFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          Text(
                            subtitle,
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
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: statusBorder),
                      ),
                      child: Text(
                        statusLabel,
                        style: AppShellTokens.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                          color: statusFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),

                // .la-al
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: isOut
                        ? AppShellTokens.surface(isDark)
                        : laBoxBg(isDark),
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
                        child: Icon(
                          Icons.assignment_outlined,
                          size: 16,
                          color: AppShellTokens.emerald,
                        ),
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.isSalesMode ? 'Allocated leads' : 'Active Workload',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppShellTokens.inter(
                                fontSize: 11,
                                color: AppShellTokens.textSecondary(isDark),
                              ),
                            ),
                            const SizedBox(height: 1),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  '${widget.workload}',
                                  style: AppShellTokens.inter(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                    color: laEmeraldText(isDark),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    widget.isSalesMode
                                        ? '(${widget.listingCount} Listing • ${widget.reqCount} Req)'
                                        : 'of ${widget.capacity} · New ${widget.newLeads} · CNR ${widget.cnrCount} · CB ${widget.callbacksCount}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppShellTokens.inter(
                                      fontSize: 10.5,
                                      color: AppShellTokens.textSecondary(isDark),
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
                ),

                if (widget.configuredCampaigns.isNotEmpty ||
                    !widget.accountActive ||
                    !widget.isConfigEnabled) ...[
                  const SizedBox(height: 9),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final camp in widget.configuredCampaigns)
                        LcBadge(
                          label: camp,
                          tone: widget.isConfigEnabled
                              ? LcBadgeTone.blue
                              : LcBadgeTone.gray,
                          height: 20,
                          fontSize: 10.5,
                        ),
                      if (!widget.isConfigEnabled)
                        const LcBadge(
                          label: 'Paused in Configure',
                          tone: LcBadgeTone.amber,
                          height: 20,
                          fontSize: 10.5,
                        ),
                      if (!widget.accountActive)
                        const LcBadge(
                          label: 'Account Inactive',
                          tone: LcBadgeTone.amber,
                          height: 20,
                          fontSize: 10.5,
                        ),
                    ],
                  ),
                ],

                if (widget.telecallerTimerFooter != null) ...[
                  const SizedBox(height: 9),
                  widget.telecallerTimerFooter!,
                ],

                const SizedBox(height: 11),

                // .la-load / .la-bar with fair share marker
                LayoutBuilder(
                  builder: (context, barBox) {
                    final totalW = barBox.maxWidth;
                    final fillW = (totalW * ratio).clamp(0.0, totalW);
                    final markerLeft = (totalW * fairRatio).clamp(2.0, totalW - 2.0);
                    return SizedBox(
                      height: 14,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.centerLeft,
                        children: [
                          Container(
                            height: 7,
                            width: totalW,
                            decoration: BoxDecoration(
                              color: AppShellTokens.softBg(isDark),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOutCubic,
                            height: 7,
                            width: fillW,
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          if (isActive)
                            Positioned(
                              left: markerLeft - 1,
                              top: 0,
                              bottom: 0,
                              child: Tooltip(
                                message: 'Fair share ≈ ${widget.fairShare.round()} leads',
                                child: Container(
                                  width: 2,
                                  decoration: BoxDecoration(
                                    color: AppShellTokens.textPrimary(isDark),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: 9),

                // .ft footer
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      LaWorkloadTag(level: widget.level),
                      if (!widget.isSalesMode)
                        Text(
                          'Sales: ${widget.salesTransfers}',
                          style: AppShellTokens.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: laEmeraldText(isDark),
                          ),
                        ),
                      MouseRegion(
                        onEnter: (_) => setState(() => _linkHovered = true),
                        onExit: (_) => setState(() => _linkHovered = false),
                        child: GestureDetector(
                          onTap: widget.onTapDetails,
                          child: Text(
                            'View details ›',
                            style: AppShellTokens.inter(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _linkHovered
                                  ? AppShellTokens.emerald
                                  : AppShellTokens.textSecondary(isDark),
                            ),
                          ),
                        ),
                      ),
                    ],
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

/// Recent Assignment row matching `.la-rec li` + prominent `View Details` & `Reassign`.
class LaAssignmentRow extends StatefulWidget {
  final String leadName;
  final String movement;
  final String assigneeName;
  final String subtitle;
  final String? badgeLabel;
  final bool isPeer;
  final bool isOld;
  final String timeLabel;
  final bool showDivider;
  final VoidCallback onViewDetails;
  final VoidCallback onReassign;

  const LaAssignmentRow({
    super.key,
    required this.leadName,
    required this.movement,
    required this.assigneeName,
    required this.subtitle,
    this.badgeLabel,
    required this.isPeer,
    required this.isOld,
    required this.timeLabel,
    required this.showDivider,
    required this.onViewDetails,
    required this.onReassign,
  });

  @override
  State<LaAssignmentRow> createState() => _LaAssignmentRowState();
}

class _LaAssignmentRowState extends State<LaAssignmentRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 540;
        return MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onViewDetails,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              padding: EdgeInsets.symmetric(
                horizontal: isCompact ? 14 : 20,
                vertical: 12,
              ),
              decoration: BoxDecoration(
                color: _hovered
                    ? AppShellTokens.hoverBg(isDark)
                    : Colors.transparent,
                border: widget.showDivider
                    ? Border(
                        bottom: BorderSide(color: AppShellTokens.border(isDark)),
                      )
                    : null,
              ),
              child: isCompact
                  ? _buildCompact(context, isDark)
                  : _buildWide(context, isDark),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWide(BuildContext context, bool isDark) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: lcAvatarColor(widget.assigneeName),
          child: Text(
            lcInitials(widget.assigneeName),
            style: AppShellTokens.inter(
              fontSize: 11,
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
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  Text(
                    widget.leadName,
                    style: AppShellTokens.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppShellTokens.textPrimary(isDark),
                    ),
                  ),
                  Text(
                    '→',
                    style: AppShellTokens.inter(
                      fontSize: 13,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                  ),
                  Text(
                    widget.movement,
                    style: AppShellTokens.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: laEmeraldText(isDark),
                    ),
                  ),
                  if (widget.badgeLabel != null)
                    LcBadge(
                      label: widget.badgeLabel!,
                      tone: widget.isPeer ? LcBadgeTone.blue : LcBadgeTone.amber,
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                widget.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 12,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        if (widget.timeLabel.isNotEmpty) ...[
          Text(
            widget.timeLabel,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              color: AppShellTokens.textMuted(isDark),
            ),
          ),
          const SizedBox(width: 10),
        ],
        LaActionButton(
          label: 'View Details',
          icon: Icons.visibility_outlined,
          small: true,
          onTap: widget.onViewDetails,
        ),
        const SizedBox(width: 6),
        LaActionButton(
          label: 'Reassign',
          small: true,
          onTap: widget.onReassign,
        ),
      ],
    );
  }

  Widget _buildCompact(BuildContext context, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 15,
              backgroundColor: lcAvatarColor(widget.assigneeName),
              child: Text(
                lcInitials(widget.assigneeName),
                style: AppShellTokens.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    runSpacing: 2,
                    children: [
                      Text(
                        widget.leadName,
                        style: AppShellTokens.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      Text(
                        '→ ${widget.movement}',
                        style: AppShellTokens.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: laEmeraldText(isDark),
                        ),
                      ),
                    ],
                  ),
                  if (widget.badgeLabel != null) ...[
                    const SizedBox(height: 4),
                    LcBadge(
                      label: widget.badgeLabel!,
                      tone: widget.isPeer ? LcBadgeTone.blue : LcBadgeTone.amber,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          widget.subtitle,
          style: AppShellTokens.inter(
            fontSize: 11.5,
            color: AppShellTokens.textSecondary(isDark),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            LaActionButton(
              label: 'View Details',
              icon: Icons.visibility_outlined,
              small: true,
              onTap: widget.onViewDetails,
            ),
            LaActionButton(
              label: 'Reassign',
              small: true,
              onTap: widget.onReassign,
            ),
          ],
        ),
      ],
    );
  }
}

/// Action button matching `.b` / `.b.sm` / `.b.pri` with overflow-safe text.
class LaActionButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final bool primary;
  final bool small;
  final Color? foregroundColor;
  final VoidCallback? onTap;

  const LaActionButton({
    super.key,
    required this.label,
    this.icon,
    this.primary = false,
    this.small = false,
    this.foregroundColor,
    required this.onTap,
  });

  @override
  State<LaActionButton> createState() => _LaActionButtonState();
}

class _LaActionButtonState extends State<LaActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disabled = widget.onTap == null;
    final primaryBg = AppShellTokens.emerald;
    final bg = widget.primary
        ? (_hovered && !disabled ? AppShellTokens.emeraldButtonHover : primaryBg)
        : (_hovered && !disabled
            ? AppShellTokens.hoverBg(isDark)
            : AppShellTokens.surface(isDark));
    final fg = widget.primary
        ? Colors.white
        : (widget.foregroundColor ?? AppShellTokens.textPrimary(isDark));

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: disabled ? null : widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.6 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: widget.small ? 30 : 38,
            padding: EdgeInsets.symmetric(horizontal: widget.small ? 10 : 14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.small ? 7 : 9),
              border: Border.all(
                color: widget.primary ? primaryBg : AppShellTokens.border(isDark),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: widget.small ? 14 : 15,
                    color: fg,
                  ),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: widget.small ? 11.5 : 13,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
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

/// Option row inside `More options` card matching `.la-opt`.
class LaOptionRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final Widget action;
  final bool showDivider;

  const LaOptionRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNarrow = MediaQuery.sizeOf(context).width < 480;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isNarrow ? 14 : 20,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        border: showDivider
            ? Border(bottom: BorderSide(color: AppShellTokens.border(isDark)))
            : null,
      ),
      child: isNarrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 17, color: iconColor),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: AppShellTokens.inter(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppShellTokens.textPrimary(isDark),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: AppShellTokens.inter(
                              fontSize: 12,
                              color: AppShellTokens.textSecondary(isDark),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Align(alignment: Alignment.centerRight, child: action),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 18, color: iconColor),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppShellTokens.inter(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppShellTokens.inter(
                          fontSize: 12,
                          color: AppShellTokens.textSecondary(isDark),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                action,
              ],
            ),
    );
  }
}
