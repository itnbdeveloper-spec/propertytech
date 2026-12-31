import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

/// Inline animated dual-month date range picker with left preset sidebar,
/// matching the PropKart reference design.
class CrmInlineDateRangePicker extends StatefulWidget {
  final bool isOpen;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final void Function(DateTime start, DateTime end) onApply;
  final VoidCallback onCancel;
  final VoidCallback onClear;

  const CrmInlineDateRangePicker({
    super.key,
    required this.isOpen,
    this.initialStartDate,
    this.initialEndDate,
    required this.onApply,
    required this.onCancel,
    required this.onClear,
  });

  /// Shows the dual-month date range picker as a floating popover anchored
  /// directly below [anchorContext], scoped to the current page/route.
  /// When [layerLink] is provided, the popover follows the anchor widget as the
  /// user scrolls.
  static Future<void> showPopover({
    required BuildContext anchorContext,
    LayerLink? layerLink,
    DateTime? initialStartDate,
    DateTime? initialEndDate,
    required void Function(DateTime start, DateTime end) onApply,
    required VoidCallback onClear,
  }) async {
    final overlay = Overlay.maybeOf(anchorContext);
    final box = anchorContext.findRenderObject() as RenderBox?;
    if (overlay == null || box == null || !box.hasSize) return;

    final offset = box.localToGlobal(Offset.zero);
    final size = box.size;
    final screen = MediaQuery.sizeOf(anchorContext);
    final overlayBox = overlay.context.findRenderObject() as RenderBox?;
    final overlayOriginX = overlayBox?.localToGlobal(Offset.zero).dx ?? 0.0;
    final overlayWidth = overlayBox?.size.width ?? screen.width;
    final popoverWidth = (overlayWidth - 24).clamp(320.0, 660.0);
    final preferredLeft = offset.dx + (size.width / 2) - (popoverWidth / 2);
    final minLeft = overlayOriginX + 12.0;
    final maxLeft = (overlayOriginX + overlayWidth - popoverWidth - 12.0)
        .clamp(minLeft, overlayOriginX + overlayWidth);
    final clampedLeft = preferredLeft.clamp(minLeft, maxLeft);
    final followerDx = clampedLeft - preferredLeft;
    const estimatedHeight = 405.0;
    final spaceBelow = (screen.height - (offset.dy + size.height + 6) - 12.0)
        .clamp(0.0, screen.height);
    final spaceAbove = (offset.dy - 6.0 - 12.0).clamp(0.0, screen.height);
    final openAbove = spaceBelow < estimatedHeight && spaceAbove > spaceBelow;
    final top = (offset.dy + size.height + 6)
        .clamp(12.0, (screen.height - 405.0).clamp(12.0, screen.height));

    final routerDelegate = GoRouter.maybeOf(anchorContext)?.routerDelegate;
    late OverlayEntry entry;
    void close() {
      routerDelegate?.removeListener(close);
      if (entry.mounted) entry.remove();
    }

    routerDelegate?.addListener(close);

    Widget buildPickerBody() {
      return Material(
        color: Colors.transparent,
        child: SizedBox(
          width: popoverWidth,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.96, end: 1.0),
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            builder: (context, scale, child) => Opacity(
              opacity: ((scale - 0.96) / 0.04).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: scale,
                alignment:
                    openAbove ? Alignment.bottomCenter : Alignment.topCenter,
                child: child,
              ),
            ),
            child: CrmInlineDateRangePicker(
              isOpen: true,
              initialStartDate: initialStartDate,
              initialEndDate: initialEndDate,
              onApply: (s, e) {
                close();
                onApply(s, e);
              },
              onCancel: close,
              onClear: () {
                close();
                onClear();
              },
            ),
          ),
        ),
      );
    }

    entry = OverlayEntry(
      builder: (ctx) {
        if (!anchorContext.mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) => close());
          return const SizedBox.shrink();
        }
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: close,
                child: const SizedBox.expand(),
              ),
            ),
            if (layerLink != null)
              CompositedTransformFollower(
                link: layerLink,
                showWhenUnlinked: false,
                targetAnchor:
                    openAbove ? Alignment.topCenter : Alignment.bottomCenter,
                followerAnchor:
                    openAbove ? Alignment.bottomCenter : Alignment.topCenter,
                offset: Offset(followerDx, openAbove ? -6 : 6),
                child: buildPickerBody(),
              )
            else
              Positioned(
                left: clampedLeft,
                top: top,
                width: popoverWidth,
                child: buildPickerBody(),
              ),
          ],
        );
      },
    );
    overlay.insert(entry);
  }

  @override
  State<CrmInlineDateRangePicker> createState() =>
      _CrmInlineDateRangePickerState();
}

class _CrmInlineDateRangePickerState extends State<CrmInlineDateRangePicker> {
  static const Color _kGreen = Color(0xFF10B981);
  static const Color _kGreenDark = Color(0xFF047857);
  static const Color _kGreenBg = Color(0xFFECFDF5);

  late DateTime _startDate;
  late DateTime _endDate;
  late DateTime _leftMonth;
  bool _pickingEnd = false;
  String? _activePreset = 'Today';

  static const _presets = <String>[
    'Today',
    'Yesterday',
    'Last 7 days',
    'Last 30 days',
    'This month',
    'Last month',
    'This quarter',
    'Last 90 days',
    'This year',
  ];

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  @override
  void didUpdateWidget(covariant CrmInlineDateRangePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOpen && !oldWidget.isOpen) {
      _syncFromWidget();
    }
  }

  void _syncFromWidget() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _startDate = widget.initialStartDate != null
        ? DateTime(widget.initialStartDate!.year, widget.initialStartDate!.month,
            widget.initialStartDate!.day)
        : today;
    _endDate = widget.initialEndDate != null
        ? DateTime(widget.initialEndDate!.year, widget.initialEndDate!.month,
            widget.initialEndDate!.day)
        : today;
    if (_endDate.isBefore(_startDate)) {
      final tmp = _startDate;
      _startDate = _endDate;
      _endDate = tmp;
    }
    _leftMonth = DateTime(_endDate.year, _endDate.month - 1, 1);
    _pickingEnd = false;
    _activePreset = _detectPreset(_startDate, _endDate, today);
  }

  String? _detectPreset(DateTime s, DateTime e, DateTime today) {
    if (s == today && e == today) return 'Today';
    final yest = today.subtract(const Duration(days: 1));
    if (s == yest && e == yest) return 'Yesterday';
    if (s == today.subtract(const Duration(days: 6)) && e == today) {
      return 'Last 7 days';
    }
    if (s == today.subtract(const Duration(days: 29)) && e == today) {
      return 'Last 30 days';
    }
    if (s == DateTime(today.year, today.month, 1) && e == today) {
      return 'This month';
    }
    return null;
  }

  void _selectPreset(String preset) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    late DateTime s;
    late DateTime e;
    switch (preset) {
      case 'Today':
        s = today;
        e = today;
        break;
      case 'Yesterday':
        s = today.subtract(const Duration(days: 1));
        e = s;
        break;
      case 'Last 7 days':
        s = today.subtract(const Duration(days: 6));
        e = today;
        break;
      case 'Last 30 days':
        s = today.subtract(const Duration(days: 29));
        e = today;
        break;
      case 'This month':
        s = DateTime(today.year, today.month, 1);
        e = today;
        break;
      case 'Last month':
        s = DateTime(today.year, today.month - 1, 1);
        e = DateTime(today.year, today.month, 0);
        break;
      case 'This quarter':
        final qStartMonth = ((today.month - 1) ~/ 3) * 3 + 1;
        s = DateTime(today.year, qStartMonth, 1);
        e = today;
        break;
      case 'Last 90 days':
        s = today.subtract(const Duration(days: 89));
        e = today;
        break;
      case 'This year':
        s = DateTime(today.year, 1, 1);
        e = today;
        break;
      default:
        s = today;
        e = today;
    }
    setState(() {
      _startDate = s;
      _endDate = e;
      _activePreset = preset;
      _pickingEnd = false;
      _leftMonth = DateTime(e.year, e.month - 1, 1);
    });
  }

  void _onDayTap(DateTime day) {
    setState(() {
      _activePreset = null;
      if (!_pickingEnd) {
        _startDate = day;
        _endDate = day;
        _pickingEnd = true;
      } else {
        if (day.isBefore(_startDate)) {
          _endDate = _startDate;
          _startDate = day;
        } else {
          _endDate = day;
        }
        _pickingEnd = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final panelBg = isDark ? const Color(0xFF111827) : Colors.white;
    final borderCol = isDark ? const Color(0xFF1F2937) : const Color(0xFFE5E7EB);
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280);

    final dayCount = _endDate.difference(_startDate).inDays + 1;
    final dfFull = DateFormat('d MMM yyyy');
    final dfShort = DateFormat('d');
    final sameMonthYear =
        _startDate.month == _endDate.month && _startDate.year == _endDate.year;
    final selectedSummary = sameMonthYear
        ? 'Selected: ${dfShort.format(_startDate)}–${dfFull.format(_endDate)}'
        : 'Selected: ${DateFormat('d MMM').format(_startDate)} – ${dfFull.format(_endDate)}';

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: widget.isOpen
          ? Container(
              width: double.infinity,
                decoration: BoxDecoration(
                  color: panelBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 580;
                    final rightMonth =
                        DateTime(_leftMonth.year, _leftMonth.month + 1, 1);

                    final presetsList = Container(
                      width: compact ? double.infinity : 150,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        border: Border(
                          right: compact
                              ? BorderSide.none
                              : BorderSide(color: borderCol),
                          bottom: compact
                              ? BorderSide(color: borderCol)
                              : BorderSide.none,
                        ),
                      ),
                      child: compact
                          ? Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _presets.map((p) {
                                final active = _activePreset == p;
                                return InkWell(
                                  onTap: () => _selectPreset(p),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? _kGreenBg
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      p,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: active
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: active ? _kGreenDark : ink,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: _presets.map((p) {
                                final active = _activePreset == p;
                                return InkWell(
                                  onTap: () => _selectPreset(p),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? _kGreenBg
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      p,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: active
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                        color: active ? _kGreenDark : ink,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                    );

                    final calendarPanel = Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Top Start Date -> End Date + N days pill
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              _DateReadoutBox(
                                label: 'START DATE',
                                value: dfFull.format(_startDate),
                                borderColor: borderCol,
                                ink: ink,
                                muted: muted,
                              ),
                              Icon(Icons.arrow_forward_rounded,
                                  size: 16, color: muted),
                              _DateReadoutBox(
                                label: 'END DATE',
                                value: dfFull.format(_endDate),
                                borderColor: borderCol,
                                ink: ink,
                                muted: muted,
                              ),
                              if (!compact) const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _kGreenBg,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$dayCount ${dayCount == 1 ? 'day' : 'days'}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _kGreenDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Divider(height: 1, color: borderCol),
                          const SizedBox(height: 8),
                          // Month navigation + calendars
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _MonthNavBtn(
                                icon: Icons.chevron_left_rounded,
                                borderColor: borderCol,
                                ink: ink,
                                onTap: () {
                                  setState(() {
                                    _leftMonth = DateTime(_leftMonth.year,
                                        _leftMonth.month - 1, 1);
                                  });
                                },
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: _MonthGrid(
                                  month: _leftMonth,
                                  startDate: _startDate,
                                  endDate: _endDate,
                                  ink: ink,
                                  muted: muted,
                                  onDayTap: _onDayTap,
                                ),
                              ),
                              if (!compact) ...[
                                const SizedBox(width: 20),
                                Expanded(
                                  child: _MonthGrid(
                                    month: rightMonth,
                                    startDate: _startDate,
                                    endDate: _endDate,
                                    ink: ink,
                                    muted: muted,
                                    onDayTap: _onDayTap,
                                  ),
                                ),
                              ],
                              const SizedBox(width: 8),
                              _MonthNavBtn(
                                icon: Icons.chevron_right_rounded,
                                borderColor: borderCol,
                                ink: ink,
                                onTap: () {
                                  setState(() {
                                    _leftMonth = DateTime(_leftMonth.year,
                                        _leftMonth.month + 1, 1);
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Divider(height: 1, color: borderCol),
                          const SizedBox(height: 8),
                          // Footer
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  selectedSummary,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: muted,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  widget.onClear();
                                },
                                style: TextButton.styleFrom(
                                  foregroundColor: muted,
                                  textStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                child: const Text('Clear'),
                              ),
                              const SizedBox(width: 6),
                              TextButton(
                                onPressed: widget.onCancel,
                                style: TextButton.styleFrom(
                                  backgroundColor: isDark
                                      ? const Color(0xFF1F2937)
                                      : const Color(0xFFF3F4F6),
                                  foregroundColor: ink,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                child: const Text('Cancel'),
                              ),
                              const SizedBox(width: 8),
                              ElevatedButton(
                                onPressed: () =>
                                    widget.onApply(_startDate, _endDate),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _kGreen,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 9),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                child: const Text('Apply'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );

                    return compact
                        ? Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [presetsList, calendarPanel],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              presetsList,
                              Expanded(child: calendarPanel),
                            ],
                          );
                  },
                ),
              )
          : const SizedBox.shrink(),
    );
  }
}

class _DateReadoutBox extends StatelessWidget {
  final String label;
  final String value;
  final Color borderColor;
  final Color ink;
  final Color muted;

  const _DateReadoutBox({
    required this.label,
    required this.value,
    required this.borderColor,
    required this.ink,
    required this.muted,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 136),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.4,
              color: muted,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthNavBtn extends StatelessWidget {
  final IconData icon;
  final Color borderColor;
  final Color ink;
  final VoidCallback onTap;

  const _MonthNavBtn({
    required this.icon,
    required this.borderColor,
    required this.ink,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: borderColor),
        ),
        child: Icon(icon, size: 18, color: ink),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime startDate;
  final DateTime endDate;
  final Color ink;
  final Color muted;
  final ValueChanged<DateTime> onDayTap;

  const _MonthGrid({
    required this.month,
    required this.startDate,
    required this.endDate,
    required this.ink,
    required this.muted,
    required this.onDayTap,
  });

  @override
  Widget build(BuildContext context) {
    final title = DateFormat('MMMM yyyy').format(month);
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingEmpty = firstDay.weekday % 7; // Sunday = 0
    const weekdays = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

    final cells = <Widget>[];
    for (int i = 0; i < leadingEmpty; i++) {
      cells.add(const SizedBox(height: 28));
    }
    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(month.year, month.month, day);
      final isEndpoint = date == startDate || date == endDate;
      final inRange = !date.isBefore(startDate) && !date.isAfter(endDate);
      cells.add(
        InkWell(
          onTap: () => onDayTap(date),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 28,
            decoration: BoxDecoration(
              color: isEndpoint
                  ? const Color(0xFF10B981)
                  : (inRange
                      ? const Color(0xFFECFDF5)
                      : Colors.transparent),
              shape: isEndpoint ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isEndpoint ? null : BorderRadius.circular(6),
            ),
            alignment: Alignment.center,
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isEndpoint ? FontWeight.w700 : FontWeight.w500,
                color: isEndpoint
                    ? Colors.white
                    : (inRange ? const Color(0xFF047857) : ink),
              ),
            ),
          ),
        ),
      );
    }
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox(height: 28));
    }

    final weekRows = <Widget>[];
    for (int i = 0; i < cells.length; i += 7) {
      weekRows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            children: [
              for (int j = 0; j < 7; j++) Expanded(child: cells[i + j]),
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: ink,
            ),
          ),
        ),
        Row(
          children: weekdays
              .map(
                (w) => Expanded(
                  child: Center(
                    child: Text(
                      w,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: muted,
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 6),
        ...weekRows,
      ],
    );
  }
}

/// Wraps a Custom Range trigger chip in a [CompositedTransformTarget] so
/// [CrmInlineDateRangePicker.showPopover] stays anchored beneath it on scroll.
class CrmCustomRangeAnchor extends StatefulWidget {
  final Widget Function(BuildContext context, LayerLink link) builder;

  const CrmCustomRangeAnchor({
    super.key,
    required this.builder,
  });

  @override
  State<CrmCustomRangeAnchor> createState() => _CrmCustomRangeAnchorState();
}

class _CrmCustomRangeAnchorState extends State<CrmCustomRangeAnchor> {
  final LayerLink _layerLink = LayerLink();

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _layerLink,
      child: Builder(
        builder: (ctx) => widget.builder(ctx, _layerLink),
      ),
    );
  }
}
