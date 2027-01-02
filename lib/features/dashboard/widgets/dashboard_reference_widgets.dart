import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/design_system/widgets/crm_inline_date_range_picker.dart';
import '../../../core/theme/theme_manager.dart';
import '../../requirements/models/requirement_model.dart';
import '../../requirements/repository/requirements_repository.dart';
import '../models/kpi_models.dart';

class DashFilterOption {
  final String value;
  final String title;
  final String subtitle;

  const DashFilterOption({
    required this.value,
    required this.title,
    required this.subtitle,
  });
}

/// Reference `.card.filters` (`#dashFilters`) from `index.html` with
/// `.select` triggers and `.fpop.opt` overlay popovers matching image 2.
class DashFilterBar extends StatefulWidget {
  final KpiFilterParams filters;
  final String dateRangeText;
  final bool isLoading;
  final List<String> listingTypes;
  final ValueChanged<String> onBusinessChanged;
  final ValueChanged<String> onDatePresetChanged;
  final void Function(DateTime start, DateTime end) onCustomRangeApplied;
  final ValueChanged<String> onLeadTypeChanged;
  final VoidCallback onResetAll;

  const DashFilterBar({
    super.key,
    required this.filters,
    required this.dateRangeText,
    required this.isLoading,
    this.listingTypes = const ['Rent', 'Re-sale'],
    required this.onBusinessChanged,
    required this.onDatePresetChanged,
    required this.onCustomRangeApplied,
    required this.onLeadTypeChanged,
    required this.onResetAll,
  });

  @override
  State<DashFilterBar> createState() => _DashFilterBarState();
}

class _DashFilterBarState extends State<DashFilterBar> {
  final LayerLink _periodLink = LayerLink();
  final LayerLink _bizLink = LayerLink();
  final LayerLink _typeLink = LayerLink();
  final GlobalKey _periodKey = GlobalKey();
  final GlobalKey _bizKey = GlobalKey();
  final GlobalKey _typeKey = GlobalKey();

  String? _openMenu; // 'period', 'biz', 'type'
  OverlayEntry? _overlayEntry;

  @override
  void dispose() {
    _closeMenu(notify: false);
    super.dispose();
  }

  void _closeMenu({bool notify = true}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (notify && mounted && _openMenu != null) {
      setState(() => _openMenu = null);
    } else {
      _openMenu = null;
    }
  }

  void _openOptionsPopover({
    required String menuId,
    required LayerLink link,
    required GlobalKey anchorKey,
    required String title,
    required String selectedValue,
    required List<DashFilterOption> options,
    required ValueChanged<String> onSelect,
  }) {
    if (_openMenu == menuId) {
      _closeMenu();
      return;
    }
    _closeMenu(notify: false);

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    setState(() => _openMenu = menuId);
    final isDark = ThemeManager().isDarkMode;

    _overlayEntry = OverlayEntry(
      builder: (ctx) => Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _closeMenu,
              child: const SizedBox.expand(),
            ),
          ),
          CompositedTransformFollower(
            link: link,
            showWhenUnlinked: false,
            targetAnchor: Alignment.bottomLeft,
            followerAnchor: Alignment.topLeft,
            offset: const Offset(0, 8),
            child: Material(
              color: Colors.transparent,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.94, end: 1.0),
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                builder: (context, t, child) => Opacity(
                  opacity: ((t - 0.94) / 0.06).clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, -6 * (1 - ((t - 0.94) / 0.06))),
                    child: child,
                  ),
                ),
                child: Container(
                  width: 256,
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF334155)
                          : const Color(0xFFE5E7EB),
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x47111827),
                        blurRadius: 50,
                        offset: Offset(0, 22),
                      ),
                    ],
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 340),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 4, 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.white
                                        : const Color(0xFF111827),
                                  ),
                                ),
                              ),
                              InkWell(
                                onTap: _closeMenu,
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                    color: isDark
                                        ? const Color(0xFF94A3B8)
                                        : const Color(0xFF374151),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: options.map((opt) {
                                final isSelected = selectedValue == opt.value ||
                                    (opt.value == 'Custom' &&
                                        selectedValue.startsWith('Custom'));
                                return InkWell(
                                  onTap: () {
                                    _closeMenu();
                                    onSelect(opt.value);
                                  },
                                  borderRadius: BorderRadius.circular(9),
                                  child: Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? (isDark
                                              ? const Color(0xFF064E3B)
                                                  .withValues(alpha: 0.45)
                                              : const Color(0xFFECFDF5))
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                opt.title,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: isSelected
                                                      ? (isDark
                                                          ? const Color(
                                                              0xFF34D399)
                                                          : const Color(
                                                              0xFF047857))
                                                      : (isDark
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF111827)),
                                                ),
                                              ),
                                              const SizedBox(height: 1),
                                              Text(
                                                opt.subtitle,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: isDark
                                                      ? const Color(0xFF94A3B8)
                                                      : const Color(0xFF6B7280),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isSelected)
                                          const Icon(
                                            Icons.check_rounded,
                                            size: 18,
                                            color: Color(0xFF10B981),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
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
    overlay.insert(_overlayEntry!);
  }

  String _periodLabel() {
    if (widget.filters.dateFilter.startsWith('Custom') &&
        widget.dateRangeText.isNotEmpty) {
      return widget.dateRangeText;
    }
    return widget.filters.dateFilter;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final borderCol =
        isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB);

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'FILTER DASHBOARD',
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // 1. Period
              CompositedTransformTarget(
                link: _periodLink,
                child: _DashSelectTrigger(
                  key: _periodKey,
                  label: 'Period',
                  value: _periodLabel(),
                  width: 175,
                  isOpen: _openMenu == 'period',
                  isDark: isDark,
                  onTap: () => _openOptionsPopover(
                    menuId: 'period',
                    link: _periodLink,
                    anchorKey: _periodKey,
                    title: 'Select Period',
                    selectedValue: widget.filters.dateFilter,
                    options: const [
                      DashFilterOption(
                        value: 'Today',
                        title: 'Today',
                        subtitle: "Today's activity",
                      ),
                      DashFilterOption(
                        value: 'Weekly',
                        title: 'Weekly',
                        subtitle: 'Last 7 days',
                      ),
                      DashFilterOption(
                        value: 'Monthly',
                        title: 'Monthly',
                        subtitle: 'Current month',
                      ),
                      DashFilterOption(
                        value: 'Yearly',
                        title: 'Yearly',
                        subtitle: 'Current year',
                      ),
                      DashFilterOption(
                        value: 'Custom',
                        title: 'Custom range',
                        subtitle: 'Choose start & end dates',
                      ),
                    ],
                    onSelect: (val) {
                      if (val == 'Custom') {
                        final ctx = _periodKey.currentContext ?? context;
                        CrmInlineDateRangePicker.showPopover(
                          anchorContext: ctx,
                          layerLink: _periodLink,
                          initialStartDate: widget.filters.startDate != null
                              ? DateTime.tryParse(widget.filters.startDate!)
                              : null,
                          initialEndDate: widget.filters.endDate != null
                              ? DateTime.tryParse(widget.filters.endDate!)
                              : null,
                          onApply: widget.onCustomRangeApplied,
                          onClear: () => widget.onDatePresetChanged('Weekly'),
                        );
                      } else {
                        widget.onDatePresetChanged(val);
                      }
                    },
                  ),
                ),
              ),

              // 2. Business
              CompositedTransformTarget(
                link: _bizLink,
                child: _DashSelectTrigger(
                  key: _bizKey,
                  label: 'Property Type',
                  value: widget.filters.businessType == 'Both'
                      ? 'All'
                      : widget.filters.businessType,
                  width: 146,
                  isOpen: _openMenu == 'biz',
                  isDark: isDark,
                  onTap: () {
                    final seen = <String>{};
                    final bizOptions = <DashFilterOption>[];
                    for (final raw in widget.listingTypes) {
                      final name = raw.trim();
                      final lower = name.toLowerCase();
                      if (name.isEmpty ||
                          lower == 'all' ||
                          lower == 'both' ||
                          seen.contains(lower)) {
                        continue;
                      }
                      seen.add(lower);
                      final String subtitle;
                      if (lower == 'rent') {
                        subtitle = 'Rental properties';
                      } else if (lower == 're-sale' || lower == 'resale') {
                        subtitle = 'Resale properties';
                      } else {
                        subtitle = '$name properties';
                      }
                      bizOptions.add(
                        DashFilterOption(
                          value: name,
                          title: name,
                          subtitle: subtitle,
                        ),
                      );
                    }
                    final activeBiz = widget.filters.businessType.trim();
                    final activeBizLower = activeBiz.toLowerCase();
                    if (activeBiz.isNotEmpty &&
                        activeBizLower != 'all' &&
                        activeBizLower != 'both' &&
                        !seen.contains(activeBizLower)) {
                      seen.add(activeBizLower);
                      bizOptions.add(
                        DashFilterOption(
                          value: activeBiz,
                          title: activeBiz,
                          subtitle: '$activeBiz properties',
                        ),
                      );
                    }
                    if (bizOptions.isEmpty) {
                      bizOptions.addAll(const [
                        DashFilterOption(
                          value: 'Rent',
                          title: 'Rent',
                          subtitle: 'Rental properties',
                        ),
                        DashFilterOption(
                          value: 'Re-sale',
                          title: 'Re-sale',
                          subtitle: 'Resale properties',
                        ),
                      ]);
                    }
                    bizOptions.add(
                      const DashFilterOption(
                        value: 'All',
                        title: 'All',
                        subtitle: 'All property types',
                      ),
                    );
                    _openOptionsPopover(
                      menuId: 'biz',
                      link: _bizLink,
                      anchorKey: _bizKey,
                      title: 'Select Property Type',
                      selectedValue: widget.filters.businessType == 'Both'
                          ? 'All'
                          : widget.filters.businessType,
                      options: bizOptions,
                      onSelect: widget.onBusinessChanged,
                    );
                  },
                ),
              ),

              // 3. Lead Type (Matches image 2)
              CompositedTransformTarget(
                link: _typeLink,
                child: _DashSelectTrigger(
                  key: _typeKey,
                  label: 'Lead Type',
                  value: widget.filters.leadType,
                  width: 146,
                  isOpen: _openMenu == 'type',
                  isDark: isDark,
                  onTap: () => _openOptionsPopover(
                    menuId: 'type',
                    link: _typeLink,
                    anchorKey: _typeKey,
                    title: 'Select Lead Type',
                    selectedValue: widget.filters.leadType,
                    options: const [
                      DashFilterOption(
                        value: 'Both',
                        title: 'Both',
                        subtitle: 'Listing + Requirement',
                      ),
                      DashFilterOption(
                        value: 'Listing',
                        title: 'Listing',
                        subtitle: 'Property owner / seller leads',
                      ),
                      DashFilterOption(
                        value: 'Requirement',
                        title: 'Requirement',
                        subtitle: 'Buyer / tenant enquiries',
                      ),
                    ],
                    onSelect: widget.onLeadTypeChanged,
                  ),
                ),
              ),

              if (widget.dateRangeText.isNotEmpty)
                Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF064E3B).withValues(alpha: 0.35)
                        : const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF059669).withValues(alpha: 0.45)
                          : const Color(0xFFA7F3D0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_today_rounded,
                        size: 13,
                        color: Color(0xFF047857),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.dateRangeText,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFF34D399)
                              : const Color(0xFF047857),
                        ),
                      ),
                    ],
                  ),
                ),

              // Filters applied chip
              Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF064E3B).withValues(alpha: 0.35)
                      : const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF059669).withValues(alpha: 0.45)
                        : const Color(0xFFA7F3D0),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Filters applied',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF047857),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: isDark
                          ? const Color(0xFF34D399)
                          : const Color(0xFF047857),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: widget.onResetAll,
                      borderRadius: BorderRadius.circular(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: isDark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF047857),
                      ),
                    ),
                  ],
                ),
              ),

              if (widget.isLoading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFF10B981),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DashSelectTrigger extends StatelessWidget {
  final String label;
  final String value;
  final double width;
  final bool isOpen;
  final bool isDark;
  final VoidCallback onTap;

  const _DashSelectTrigger({
    super.key,
    required this.label,
    required this.value,
    required this.width,
    required this.isOpen,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: width,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isOpen
                ? const Color(0xFF10B981)
                : (isDark
                    ? const Color(0xFF334155)
                    : const Color(0xFFE5E7EB)),
            width: isOpen ? 1.5 : 1,
          ),
          boxShadow: isOpen
              ? [
                  BoxShadow(
                    color: const Color(0xFF10B981).withValues(alpha: 0.14),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.1,
                      color: isDark
                          ? const Color(0xFF94A3B8)
                          : const Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.15,
                      color: isDark ? Colors.white : const Color(0xFF111827),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            AnimatedRotation(
              turns: isOpen ? 0.5 : 0.0,
              duration: const Duration(milliseconds: 140),
              child: Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: isDark
                    ? const Color(0xFF94A3B8)
                    : const Color(0xFF374151),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact `.stats` strip from `index.html` (Available Inventory, Total Leads, Telecallers).
class DashCompactStatsStrip extends StatelessWidget {
  final int availableInventory;
  final int totalLeads;
  final int? telecallersCount;
  final bool showInventory;
  final bool showTotalLeads;
  final VoidCallback onInventoryTap;
  final VoidCallback onTotalLeadsTap;
  final VoidCallback? onTelecallersTap;

  const DashCompactStatsStrip({
    super.key,
    required this.availableInventory,
    required this.totalLeads,
    this.telecallersCount,
    this.showInventory = true,
    this.showTotalLeads = true,
    required this.onInventoryTap,
    required this.onTotalLeadsTap,
    this.onTelecallersTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final items = <Widget>[];

    if (showInventory) {
      items.add(
        DashFadeUp(
          delay: Duration(milliseconds: items.length * 90),
          duration: const Duration(milliseconds: 500),
          curve: Curves.ease,
          child: _buildStatTile(
            context,
            label: 'Available Inventory',
            value: availableInventory,
            countDelay: Duration(milliseconds: items.length * 90 + 150),
            dotColor: const Color(0xFF10B981),
            isDark: isDark,
            onTap: onInventoryTap,
          ),
        ),
      );
    }
    if (showTotalLeads) {
      items.add(
        DashFadeUp(
          delay: Duration(milliseconds: items.length * 90),
          duration: const Duration(milliseconds: 500),
          curve: Curves.ease,
          child: _buildStatTile(
            context,
            label: 'Total Leads',
            value: totalLeads,
            countDelay: Duration(milliseconds: items.length * 90 + 150),
            dotColor: const Color(0xFF6366F1),
            isDark: isDark,
            onTap: onTotalLeadsTap,
          ),
        ),
      );
    }
    if (telecallersCount != null && onTelecallersTap != null) {
      items.add(
        DashFadeUp(
          delay: Duration(milliseconds: items.length * 90),
          duration: const Duration(milliseconds: 500),
          curve: Curves.ease,
          child: _buildStatTile(
            context,
            label: 'Telecallers',
            value: telecallersCount!,
            countDelay: Duration(milliseconds: items.length * 90 + 150),
            dotColor: const Color(0xFF06B6D4),
            isDark: isDark,
            onTap: onTelecallersTap!,
          ),
        ),
      );
    }

    if (items.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items,
    );
  }

  Widget _buildStatTile(
    BuildContext context, {
    required String label,
    required int value,
    required Duration countDelay,
    required Color dotColor,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        constraints: const BoxConstraints(minWidth: 148),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF374151),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            DashCountUpText(
              target: value,
              delay: countDelay,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                height: 1.1,
                color: isDark ? Colors.white : const Color(0xFF111827),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 5-stage Lead Conversion Journey row (`.journey`) from `index.html`.
class DashLeadConversionJourney extends StatelessWidget {
  final String activityLabel;
  final int totalLeads;
  final bool showTelecallers;
  final int newAllocated;
  final int oldAllocated;
  final int telecallersCount;
  final int assignedToSales;
  final int followupsTotal;
  final int followupsToday;
  final int followupsDue;
  final int dealsWon;
  final int dealsRejected;
  final VoidCallback onLeadsTap;
  final VoidCallback onTelecallersTap;
  final VoidCallback onSalesTap;
  final VoidCallback onFollowupsTap;
  final VoidCallback onDealsTap;

  const DashLeadConversionJourney({
    super.key,
    required this.activityLabel,
    required this.totalLeads,
    required this.showTelecallers,
    required this.newAllocated,
    required this.oldAllocated,
    required this.telecallersCount,
    required this.assignedToSales,
    required this.followupsTotal,
    required this.followupsToday,
    required this.followupsDue,
    required this.dealsWon,
    required this.dealsRejected,
    required this.onLeadsTap,
    required this.onTelecallersTap,
    required this.onSalesTap,
    required this.onFollowupsTap,
    required this.onDealsTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;

    final cards = <({Widget card, Color plusColor})>[
      (
        plusColor: const Color(0xFF10B981),
        card: _JourneyCard(
          tag: '01 Leads',
          tagColor: const Color(0xFF1D4ED8),
          borderColor:
              isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB),
          linkColor: const Color(0xFF1D4ED8),
          mainCount: '$totalLeads',
          subtitle: 'All-time leads',
          ctaLabel: 'View details',
          onTap: onLeadsTap,
        ),
      ),
      if (showTelecallers)
        (
          plusColor: const Color(0xFF10B981),
          card: _JourneyCard(
            tag: '02 Telecallers',
            tagColor: const Color(0xFF10B981),
            borderColor: const Color(0xFFA7F3D0),
            linkColor: const Color(0xFF047857),
            mainCount: '${newAllocated + oldAllocated}',
            pills: [
              _JourneyPill(label: 'New - $newAllocated'),
              _JourneyPill(label: 'Old - $oldAllocated'),
            ],
            subtitle:
                '${newAllocated + oldAllocated} allocated · $telecallersCount telecallers',
            ctaLabel: 'View details',
            onTap: onTelecallersTap,
          ),
        ),
      (
        plusColor: const Color(0xFF8B5CF6),
        card: _JourneyCard(
          tag: showTelecallers ? '03 Sales' : '02 Sales',
          tagColor: const Color(0xFF8B5CF6),
          borderColor: const Color(0xFFDDD6FE),
          linkColor: const Color(0xFF7C3AED),
          mainCount: '$assignedToSales',
          inlineLinkLabel: 'View sales journey →',
          subtitle: 'Interested leads to sales',
          ctaLabel: 'View details',
          onTap: onSalesTap,
        ),
      ),
      (
        plusColor: const Color(0xFF10B981),
        card: _JourneyCard(
          tag: showTelecallers ? '04 Follow-ups' : '03 Follow-ups',
          tagColor: const Color(0xFFF59E0B),
          borderColor: const Color(0xFFFDE68A),
          linkColor: const Color(0xFFD97706),
          mainCount: '$followupsTotal',
          pills: [
            _JourneyPill(
              label: 'Today - $followupsToday',
              bg: const Color(0xFFFFFBEB),
              fg: const Color(0xFFD97706),
            ),
            _JourneyPill(
              label: 'Due - $followupsDue',
              bg: const Color(0xFFFEF2F2),
              fg: const Color(0xFFDC2626),
            ),
          ],
          subtitle: 'Scheduled follow-ups & callbacks',
          ctaLabel: 'View follow-ups',
          onTap: onFollowupsTap,
        ),
      ),
      (
        plusColor: const Color(0xFF10B981),
        card: _JourneyCard(
          tag: showTelecallers ? '05 Deals' : '04 Deals',
          tagColor: const Color(0xFF10B981),
          borderColor: const Color(0xFFA7F3D0),
          linkColor: const Color(0xFF047857),
          pills: [
            _JourneyPill(
              label: 'Won - $dealsWon',
              bg: const Color(0xFFECFDF5),
              fg: const Color(0xFF047857),
            ),
            _JourneyPill(
              label: 'Rejected - $dealsRejected',
              bg: const Color(0xFFFEF2F2),
              fg: const Color(0xFFDC2626),
            ),
          ],
          subtitle: 'Won and rejected deals',
          ctaLabel: 'View deal details',
          onTap: onDealsTap,
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: showTelecallers
                    ? (isDark
                        ? const Color(0xFF1E3A8A).withValues(alpha: 0.35)
                        : const Color(0xFFEFF6FF))
                    : (isDark
                        ? const Color(0xFF064E3B).withValues(alpha: 0.35)
                        : const Color(0xFFECFDF5)),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: showTelecallers
                      ? (isDark
                          ? const Color(0xFF3B82F6).withValues(alpha: 0.45)
                          : const Color(0xFFBFDBFE))
                      : (isDark
                          ? const Color(0xFF059669).withValues(alpha: 0.45)
                          : const Color(0xFFA7F3D0)),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: showTelecallers
                          ? const Color(0xFF2563EB)
                          : const Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    showTelecallers
                        ? 'Telecaller routing'
                        : 'Direct to salesperson',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: showTelecallers
                          ? (isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB))
                          : (isDark
                              ? const Color(0xFF34D399)
                              : const Color(0xFF047857)),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              'Activity: $activityLabel',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color:
                    isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 1020) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    Expanded(
                      child: DashFadeUp(
                        delay: Duration(milliseconds: i * 110),
                        duration: const Duration(milliseconds: 600),
                        curve: const Cubic(0.2, 0.7, 0.2, 1.0),
                        child: cards[i].card,
                      ),
                    ),
                    if (i < cards.length - 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 66),
                        child: Container(
                          width: 24,
                          alignment: Alignment.center,
                          child: Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: cards[i + 1].plusColor,
                                width: 1.4,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 13,
                              color: cards[i + 1].plusColor,
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              );
            }

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (int i = 0; i < cards.length; i++)
                  SizedBox(
                    width: ((constraints.maxWidth - 12) / 2).clamp(220, 420),
                    child: DashFadeUp(
                      delay: Duration(milliseconds: i * 110),
                      duration: const Duration(milliseconds: 600),
                      curve: const Cubic(0.2, 0.7, 0.2, 1.0),
                      child: cards[i].card,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _JourneyPill {
  final String label;
  final Color? bg;
  final Color? fg;

  const _JourneyPill({required this.label, this.bg, this.fg});
}

class _JourneyCard extends StatelessWidget {
  final String tag;
  final Color tagColor;
  final Color borderColor;
  final Color linkColor;
  final String? mainCount;
  final String? inlineLinkLabel;
  final List<_JourneyPill> pills;
  final String subtitle;
  final String ctaLabel;
  final VoidCallback onTap;

  const _JourneyCard({
    required this.tag,
    required this.tagColor,
    required this.borderColor,
    required this.linkColor,
    this.mainCount,
    this.inlineLinkLabel,
    this.pills = const [],
    required this.subtitle,
    required this.ctaLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: tagColor,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              tag,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Row(
              children: [
                if (mainCount != null)
                  DashCountUpText(
                    target: int.tryParse(mainCount!.replaceAll(',', '').trim()) ?? 0,
                    delay: Duration(
                      milliseconds: (int.tryParse(tag.substring(0, 2)) ?? 1) * 110 + 40,
                    ),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      height: 1.0,
                      color: isDark ? Colors.white : const Color(0xFF111827),
                    ),
                  ),
                if (mainCount != null && inlineLinkLabel != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: InkWell(
                      onTap: onTap,
                      child: Text(
                        inlineLinkLabel!,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: linkColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                if (mainCount != null && pills.isNotEmpty)
                  const SizedBox(width: 8),
                if (pills.isNotEmpty)
                  Expanded(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: pills
                          .map(
                            (p) => Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: p.bg ??
                                    (isDark
                                        ? const Color(0xFF334155)
                                        : const Color(0xFFF3F4F6)),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                p.label,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.fg ??
                                      (isDark
                                          ? const Color(0xFFE2E8F0)
                                          : const Color(0xFF374151)),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'DETAILS',
            style: TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.3,
              color:
                  isDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : const Color(0xFF111827),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 28,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF334155)
                      : const Color(0xFFE5E7EB),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    ctaLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: linkColor,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.arrow_forward_rounded, size: 12, color: linkColor),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


/// Bottom card matching Image 3 ("Recent Status Changes").
class DashRecentStatusChangesCard extends StatefulWidget {
  const DashRecentStatusChangesCard({super.key});

  @override
  State<DashRecentStatusChangesCard> createState() =>
      _DashRecentStatusChangesCardState();
}

class _DashRecentStatusChangesCardState
    extends State<DashRecentStatusChangesCard> {
  bool _loading = true;
  List<RequirementModel> _recentLeads = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await RequirementsRepository().getRequirements(
        refreshFromServer: false,
      );
      final sorted = [...list]
        ..sort((a, b) => (b.salesAssignedAt ?? b.createdAt)
            .compareTo(a.salesAssignedAt ?? a.createdAt));
      if (!mounted) return;
      setState(() {
        _recentLeads = sorted.take(4).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 60) return '${diff.inMinutes.clamp(1, 59)}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  ({String from, String to, Color toBg, Color toFg}) _transitionStyle(
    String status,
  ) {
    final s = status.trim().toLowerCase();
    if (s.contains('won') || s == 'closed') {
      return (
        from: 'Negotiation',
        to: 'Won',
        toBg: const Color(0xFFECFDF5),
        toFg: const Color(0xFF047857),
      );
    }
    if (s.contains('not interest') || s.contains('lost') || s.contains('reject')) {
      return (
        from: 'Contacted',
        to: 'Not interested',
        toBg: const Color(0xFFFEF2F2),
        toFg: const Color(0xFFDC2626),
      );
    }
    if (s.contains('visit')) {
      return (
        from: 'Follow-up',
        to: 'Site visit done',
        toBg: const Color(0xFFF3E8FF),
        toFg: const Color(0xFF7C3AED),
      );
    }
    if (s.contains('interest')) {
      return (
        from: 'Contacted',
        to: 'Interested',
        toBg: const Color(0xFFECFDF5),
        toFg: const Color(0xFF059669),
      );
    }
    if (s.contains('follow')) {
      return (
        from: 'Assigned',
        to: 'Follow-up',
        toBg: const Color(0xFFFFFBEB),
        toFg: const Color(0xFFD97706),
      );
    }
    return (
      from: 'New',
      to: status.trim().isEmpty ? 'Assigned' : status.trim(),
      toBg: const Color(0xFFEFF6FF),
      toFg: const Color(0xFF2563EB),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = ThemeManager().isDarkMode;
    final bg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final border = isDark ? const Color(0xFF334155) : const Color(0xFFE5E7EB);
    final titleColor = isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0F172A);
    final subColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    const avatarPalette = [
      (Color(0xFFDBEAFE), Color(0xFF2563EB)),
      (Color(0xFFEDE9FE), Color(0xFF7C3AED)),
      (Color(0xFFFEF3C7), Color(0xFFD97706)),
      (Color(0xFFD1FAE5), Color(0xFF059669)),
    ];

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent Status Changes',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: titleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Latest updates your team made on leads',
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/requirements'),
                  child: const Text(
                    'View all leads →',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF059669),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: border),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
          else if (_recentLeads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No recent lead status changes yet.',
                  style: TextStyle(fontSize: 12.5, color: subColor),
                ),
              ),
            )
          else
            ...List.generate(_recentLeads.length, (i) {
              final r = _recentLeads[i];
              final pal = avatarPalette[i % avatarPalette.length];
              final initials = r.clientName.trim().isNotEmpty
                  ? r.clientName
                      .trim()
                      .split(RegExp(r'\s+'))
                      .take(2)
                      .map((e) => e[0].toUpperCase())
                      .join()
                  : 'PK';
              final tr = _transitionStyle(r.status);
              final actor = (r.assigneeName ?? '').trim().isNotEmpty
                  ? r.assigneeName!.trim()
                  : ((r.creatorName ?? '').trim().isNotEmpty
                      ? r.creatorName!.trim()
                      : 'Admin');

              return InkWell(
                onTap: () => context.go('/requirements?leadId=${r.id}'),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: i == 0
                        ? null
                        : Border(
                            top: BorderSide(
                              color: border.withValues(alpha: 0.7),
                            ),
                          ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: pal.$1,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: pal.$2,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.clientName,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: titleColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'by $actor',
                              style: TextStyle(fontSize: 11.5, color: subColor),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 5,
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _statusPill(
                              tr.from,
                              const Color(0xFFEFF6FF),
                              const Color(0xFF2563EB),
                            ),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 13,
                              color: subColor,
                            ),
                            _statusPill(tr.to, tr.toBg, tr.toFg),
                          ],
                        ),
                      ),
                      Text(
                        _timeAgo(r.salesAssignedAt ?? r.createdAt),
                        style: TextStyle(fontSize: 12, color: subColor),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _statusPill(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: fg.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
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


/// Matches `@keyframes fadeUp` in `index.html`: fades from 0 -> 1 and slides up 14px.
class DashFadeUp extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final double offsetY;

  const DashFadeUp({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 550),
    this.curve = const Cubic(0.2, 0.7, 0.2, 1.0),
    this.offsetY = 14.0,
  });

  @override
  State<DashFadeUp> createState() => _DashFadeUpState();
}

class _DashFadeUpState extends State<DashFadeUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = CurvedAnimation(parent: _ctrl, curve: widget.curve);
    if (widget.delay == Duration.zero) {
      _ctrl.forward();
    } else {
      _timer = Timer(widget.delay, () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final v = _anim.value;
        return Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, widget.offsetY * (1.0 - v)),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// Matches `count(el, delay)` in `index.html`: eases from 0 -> target with `1 - (1 - t)^3`.
class DashCountUpText extends StatefulWidget {
  final int target;
  final Duration delay;
  final Duration duration;
  final TextStyle style;
  final String prefix;

  const DashCountUpText({
    super.key,
    required this.target,
    required this.style,
    this.delay = const Duration(milliseconds: 150),
    this.duration = const Duration(milliseconds: 1400),
    this.prefix = '',
  });

  @override
  State<DashCountUpText> createState() => _DashCountUpTextState();
}

class _DashCountUpTextState extends State<DashCountUpText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _anim;
  Timer? _timer;
  int _from = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    if (widget.target != 0) {
      _timer = Timer(widget.delay, () {
        if (mounted) _ctrl.forward(from: 0);
      });
    }
  }

  @override
  void didUpdateWidget(covariant DashCountUpText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.target != widget.target) {
      _timer?.cancel();
      _from = oldWidget.target;
      _ctrl.duration = const Duration(milliseconds: 700);
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,##,###', 'en_IN');
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false || widget.target == 0) {
      return Text('${widget.prefix}${fmt.format(widget.target)}', style: widget.style);
    }
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final current = (_from + (widget.target - _from) * _anim.value).round();
        return Text(
          '${widget.prefix}${fmt.format(current)}',
          style: widget.style,
        );
      },
    );
  }
}
