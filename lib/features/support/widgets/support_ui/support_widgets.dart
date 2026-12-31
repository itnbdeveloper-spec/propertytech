import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../../core/design_system/tokens/app_typography.dart';
import 'support_tokens.dart';

class SuHeroBanner extends StatelessWidget {
  final VoidCallback? onRaiseTicket;

  const SuHeroBanner({super.key, this.onRaiseTicket});

  @override
  Widget build(BuildContext context) {
    final narrow = CRMBreakpoints.isPhone(context);
    final title = Text(
      'Need help? We’re here.',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: CRMTypography.pageTitle.copyWith(
        fontSize: narrow ? 20 : 22,
        fontWeight: FontWeight.w700,
        color: SuTokens.ink(context),
      ),
    );
    final subtitle = Text(
      'Report a problem or ask a question — the PropKart support team usually replies within 2 working hours.',
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
      style: CRMTypography.body.copyWith(fontSize: 13, color: SuTokens.muted(context)),
    );

    final cta = onRaiseTicket == null
        ? null
        : FilledButton.icon(
            onPressed: onRaiseTicket,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Raise a ticket'),
            style: FilledButton.styleFrom(
              backgroundColor: SuTokens.green,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: narrow ? 16 : 22, vertical: narrow ? 16 : 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [SuTokens.greenBgOf(context), SuTokens.panel(context)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: const [0, 0.6],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SuTokens.line(context)),
      ),
      child: narrow
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title,
                const SizedBox(height: 4),
                subtitle,
                if (cta != null) ...[
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: cta),
                ],
              ],
            )
          : Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title,
                      const SizedBox(height: 4),
                      subtitle,
                    ],
                  ),
                ),
                if (cta != null) ...[
                  const SizedBox(width: 12),
                  cta,
                ],
              ],
            ),
    );
  }
}

class SuKpiStrip extends StatelessWidget {
  final int total;
  final int open;
  final int inProgress;
  final int complete;
  final String selected; // all | Open | In Progress | Complete
  final ValueChanged<String> onSelected;

  const SuKpiStrip({
    super.key,
    required this.total,
    required this.open,
    required this.inProgress,
    required this.complete,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      ('all', 'Total tickets', total, Icons.confirmation_number_outlined),
      ('Open', 'Open', open, Icons.fiber_new_rounded),
      ('In Progress', 'In progress', inProgress, Icons.hourglass_top_rounded),
      ('Complete', 'Complete', complete, Icons.check_circle_outline_rounded),
    ];

    final narrow = CRMBreakpoints.widthOf(context) < 900;
    if (narrow) {
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: items
            .map(
              (e) => SizedBox(
                width: (CRMBreakpoints.widthOf(context) - CRMBreakpoints.pagePadding(context) * 2 - 12) / 2,
                child: _card(context, e.$1, e.$2, e.$3, e.$4),
              ),
            )
            .toList(),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: _card(context, items[i].$1, items[i].$2, items[i].$3, items[i].$4)),
        ],
      ],
    );
  }

  Widget _card(BuildContext context, String key, String label, int value, IconData icon) {
    final on = selected == key;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelected(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: SuTokens.panel(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: on ? SuTokens.green2 : SuTokens.line(context)),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: SuTokens.greenBg.withValues(alpha: 0.9),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: SuTokens.greenBgOf(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: SuTokens.greenTextOf(context)),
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
                      style: CRMTypography.caption.copyWith(fontSize: 12, color: SuTokens.muted(context)),
                    ),
                    Text(
                      '$value',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CRMTypography.sectionTitle.copyWith(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: SuTokens.ink(context),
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

class SuContactWays extends StatelessWidget {
  final VoidCallback onWhatsApp;
  final VoidCallback onCall;
  final VoidCallback onEmail;
  final String whatsappSubtitle;
  final String phoneSubtitle;
  final String emailSubtitle;

  const SuContactWays({
    super.key,
    required this.onWhatsApp,
    required this.onCall,
    required this.onEmail,
    this.whatsappSubtitle = 'Fastest · Mon–Sat, 9:30 AM – 7 PM',
    this.phoneSubtitle = '+91 79 0000 0000',
    this.emailSubtitle = 'support@nbpropertytech.com',
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.chat_rounded, SuTokens.whatsappBg, SuTokens.whatsappFg, 'WhatsApp support', whatsappSubtitle, onWhatsApp),
      (Icons.call_rounded, SuTokens.callBg, SuTokens.callFg, 'Call us', phoneSubtitle, onCall),
      (Icons.mail_outline_rounded, SuTokens.emailBg, SuTokens.emailFg, 'Email', emailSubtitle, onEmail),
    ];

    final narrow = CRMBreakpoints.widthOf(context) < 900;
    final cards = items
        .map(
          (e) => _way(
            context,
            icon: e.$1,
            bg: e.$2,
            fg: e.$3,
            title: e.$4,
            subtitle: e.$5,
            onTap: e.$6,
          ),
        )
        .toList();

    if (narrow) {
      return Column(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            cards[i],
          ],
        ],
      );
    }

    return Row(
      children: [
        for (var i = 0; i < cards.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(child: cards[i]),
        ],
      ],
    );
  }

  Widget _way(
    BuildContext context, {
    required IconData icon,
    required Color bg,
    required Color fg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: SuTokens.panel(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: SuTokens.line(context)),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
                child: Icon(icon, color: fg, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CRMTypography.bodyMedium.copyWith(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CRMTypography.caption.copyWith(fontSize: 12, color: SuTokens.muted(context)),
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

class SuCardShell extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsetsGeometry? bodyPadding;

  const SuCardShell({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.bodyPadding,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: SuTokens.panel(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SuTokens.line(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: CRMTypography.bodyMedium.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: SuTokens.ink(context),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: CRMTypography.caption.copyWith(fontSize: 12, color: SuTokens.muted(context)),
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          Divider(height: 1, color: SuTokens.line(context)),
          Padding(
            padding: bodyPadding ?? const EdgeInsets.all(16),
            child: child,
          ),
        ],
      ),
    );
  }
}

class SuPriorityPicker extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;

  const SuPriorityPicker({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final items = [
      ('Low', 'Low · can wait', SuTokens.green),
      ('Medium', 'Medium', SuTokens.amber),
      ('High', 'High · blocking work', SuTokens.red),
    ];

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _chip(context, items[i].$1, items[i].$2, items[i].$3),
          ),
        ],
      ],
    );
  }

  Widget _chip(BuildContext context, String key, String label, Color color) {
    final on = selected == key;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => onChanged(key),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 36,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: on ? color.withValues(alpha: 0.1) : SuTokens.panel(context),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: on ? color : SuTokens.line(context)),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: CRMTypography.captionBold.copyWith(
              fontSize: 12,
              color: on ? color : SuTokens.ink2(context),
            ),
          ),
        ),
      ),
    );
  }
}

class SuTicketRow extends StatelessWidget {
  final String subject;
  final String meta;
  final String status;
  final String priority;
  final Color statusColor;
  final Color priorityColor;
  final VoidCallback onTap;

  const SuTicketRow({
    super.key,
    required this.subject,
    required this.meta,
    required this.status,
    required this.priority,
    required this.statusColor,
    required this.priorityColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: SuTokens.line(context))),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CRMTypography.bodyMedium.copyWith(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: SuTokens.ink(context),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      meta,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CRMTypography.caption.copyWith(fontSize: 12, color: SuTokens.muted(context)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      status,
                      style: CRMTypography.captionBold.copyWith(fontSize: 11, color: statusColor),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    priority,
                    style: CRMTypography.captionBold.copyWith(fontSize: 12, color: priorityColor),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SuFaqSection extends StatelessWidget {
  const SuFaqSection({super.key});

  static const _items = [
    (
      'How do I give a salesperson more leads?',
      'Go to Lead Allocation → Configure and raise their share, or assign leads by hand from the Leads page.',
    ),
    (
      'A teammate can’t log in',
      'Open Employees → Password requests, or turn on Login access for that person.',
    ),
    (
      'How do I restore a deleted property?',
      'Open the Recycle Bin, find it under Properties and click Restore. Items stay for 30 days.',
    ),
    (
      'Why do some leads show “Other area”?',
      'The area in the lead form didn’t match your list. Add it in Settings → Locations.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SuCardShell(
      title: 'Quick answers',
      bodyPadding: const EdgeInsets.fromLTRB(18, 4, 18, 8),
      child: Column(
        children: [
          for (var i = 0; i < _items.length; i++)
            _SuFaqTile(
              question: _items[i].$1,
              answer: _items[i].$2,
              showBottomBorder: i < _items.length - 1,
            ),
        ],
      ),
    );
  }
}

class _SuFaqTile extends StatefulWidget {
  final String question;
  final String answer;
  final bool showBottomBorder;

  const _SuFaqTile({
    required this.question,
    required this.answer,
    required this.showBottomBorder,
  });

  @override
  State<_SuFaqTile> createState() => _SuFaqTileState();
}

class _SuFaqTileState extends State<_SuFaqTile> {
  bool _open = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final titleColor = _open
        ? SuTokens.greenTextOf(context)
        : (_hovered ? SuTokens.ink(context) : SuTokens.ink(context));

    return Container(
      width: double.infinity,
      decoration: widget.showBottomBorder
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: SuTokens.line(context))),
            )
          : null,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    AnimatedRotation(
                      turns: _open ? 0.25 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.arrow_right_rounded,
                        size: 18,
                        color: _open
                            ? SuTokens.greenTextOf(context)
                            : (_hovered ? SuTokens.ink(context) : SuTokens.muted(context)),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        widget.question,
                        style: CRMTypography.bodyMedium.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                    ),
                  ],
                ),
                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 180),
                  sizeCurve: Curves.easeOutCubic,
                  firstCurve: Curves.easeOut,
                  secondCurve: Curves.easeOut,
                  crossFadeState:
                      _open ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                  firstChild: const SizedBox(width: double.infinity, height: 0),
                  secondChild: Padding(
                    padding: const EdgeInsets.only(top: 6, left: 22),
                    child: Text(
                      widget.answer,
                      style: CRMTypography.body.copyWith(
                        fontSize: 13,
                        color: SuTokens.ink2(context),
                        height: 1.5,
                      ),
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

/// Option item for [SuDropdown].
class SuDropdownOption<T> {
  final T value;
  final String label;

  const SuDropdownOption({
    required this.value,
    required this.label,
  });
}

/// Custom animated dropdown matching `.pkd-tr` / `.pkd-pop` from `assets/dropdown.css`
/// and `assets/dropdown.js` (`support.html`).
class SuDropdown<T> extends StatefulWidget {
  final T? value;
  final List<SuDropdownOption<T>> options;
  final ValueChanged<T>? onChanged;
  final String hintText;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final FontWeight fontWeight;
  final bool solo;
  final double minMenuWidth;
  final bool expandTrigger;

  const SuDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.hintText = 'Select',
    this.height = 40,
    this.borderRadius = 9,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
    this.fontSize = 13,
    this.fontWeight = FontWeight.w500,
    this.solo = false,
    this.minMenuWidth = 180,
    this.expandTrigger = true,
  });

  @override
  State<SuDropdown<T>> createState() => _SuDropdownState<T>();
}

class _SuDropdownState<T> extends State<SuDropdown<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _menuController;
  final TextEditingController _searchController = TextEditingController();
  OverlayEntry? _overlayEntry;
  bool _hovered = false;
  bool _isOpen = false;
  bool _openUpward = false;
  String _filterQuery = '';

  @override
  void initState() {
    super.initState();
    _menuController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      reverseDuration: const Duration(milliseconds: 110),
    );
  }

  @override
  void dispose() {
    _removeOverlayImmediate();
    _searchController.dispose();
    _menuController.dispose();
    super.dispose();
  }

  void _removeOverlayImmediate() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _toggleMenu() {
    if (widget.onChanged == null || widget.options.isEmpty) return;
    if (_isOpen) {
      _closeMenu();
    } else {
      _openMenu();
    }
  }

  void _openMenu() {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final renderBox = context.findRenderObject() as RenderBox?;
    if (overlay == null || renderBox == null || !renderBox.attached) return;

    final triggerOffset = renderBox.localToGlobal(Offset.zero);
    final triggerSize = renderBox.size;
    final screenSize = MediaQuery.sizeOf(context);
    final hasSearch = widget.options.length > 8;

    final estHeight = (hasSearch ? 44.0 : 0.0) +
        14.0 +
        widget.options.length * 36.0 +
        math.max(0, widget.options.length - 1);
    final cappedHeight = math.min(estHeight, 336.0);
    final spaceBelow = screenSize.height - (triggerOffset.dy + triggerSize.height) - 12;
    final spaceAbove = triggerOffset.dy - 12;
    final openUpward = spaceBelow < cappedHeight && spaceAbove > spaceBelow;

    final rawWidth = math.max(triggerSize.width, widget.minMenuWidth);
    final menuWidth = rawWidth.clamp(0.0, math.max(120.0, screenSize.width - 16.0)).toDouble();
    final maxLeft = math.max(8.0, screenSize.width - menuWidth - 8.0);
    final menuLeft = triggerOffset.dx.clamp(8.0, maxLeft).toDouble();

    _searchController.clear();
    _filterQuery = '';
    setState(() {
      _isOpen = true;
      _openUpward = openUpward;
    });

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final curved = CurvedAnimation(
          parent: _menuController,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        final dark = SuTokens.isDark(context);
        final popBg = dark ? const Color(0xFF131B33) : SuTokens.panel(context);
        final popBorder = dark ? const Color(0xFF24304F) : SuTokens.line(context);
        final q = _filterQuery.toLowerCase();
        final filtered = q.isEmpty
            ? widget.options
            : widget.options.where((o) => o.label.toLowerCase().contains(q)).toList();

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeMenu,
              ),
            ),
            Positioned(
              left: menuLeft,
              top: openUpward ? null : triggerOffset.dy + triggerSize.height + 6,
              bottom: openUpward ? (screenSize.height - triggerOffset.dy + 6) : null,
              width: menuWidth,
              child: AnimatedBuilder(
                animation: curved,
                builder: (ctx, child) {
                  final v = curved.value;
                  return FadeTransition(
                    opacity: curved,
                    child: Transform.translate(
                      offset: Offset(0, (1 - v) * (openUpward ? 4.0 : -4.0)),
                      child: Transform.scale(
                        scale: 0.98 + (0.02 * v),
                        alignment: openUpward ? Alignment.bottomCenter : Alignment.topCenter,
                        child: child,
                      ),
                    ),
                  );
                },
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: popBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: popBorder),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(15, 23, 42, 0.28),
                          blurRadius: 44,
                          spreadRadius: -12,
                          offset: Offset(0, 18),
                        ),
                        BoxShadow(
                          color: Color.fromRGBO(15, 23, 42, 0.06),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (hasSearch) ...[
                          Container(
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(color: popBorder),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.search_rounded, size: 15, color: SuTokens.muted(context)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextField(
                                    controller: _searchController,
                                    autofocus: true,
                                    style: CRMTypography.body.copyWith(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: SuTokens.ink(context),
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Search…',
                                      hintStyle: CRMTypography.caption.copyWith(
                                        fontSize: 13,
                                        color: SuTokens.muted(context),
                                      ),
                                      isDense: true,
                                      contentPadding: EdgeInsets.zero,
                                      border: InputBorder.none,
                                    ),
                                    onChanged: (val) {
                                      _filterQuery = val.trim();
                                      _overlayEntry?.markNeedsBuild();
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                        ],
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 290),
                          child: filtered.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                                  child: Text(
                                    'No match for “$_filterQuery”',
                                    textAlign: TextAlign.center,
                                    style: CRMTypography.caption.copyWith(
                                      fontSize: 12.5,
                                      color: SuTokens.muted(context),
                                    ),
                                  ),
                                )
                              : SingleChildScrollView(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      for (var i = 0; i < filtered.length; i++) ...[
                                        if (i > 0) const SizedBox(height: 1),
                                        _SuDropdownOptionRow(
                                          label: filtered[i].label,
                                          selected: filtered[i].value == widget.value,
                                          onTap: () => _select(filtered[i].value),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_overlayEntry!);
    _menuController.forward(from: 0);
  }

  Future<void> _closeMenu() async {
    if (!_isOpen) return;
    if (mounted) {
      setState(() => _isOpen = false);
    }
    await _menuController.reverse();
    _removeOverlayImmediate();
  }

  void _select(T val) {
    _closeMenu();
    if (val != widget.value) {
      widget.onChanged?.call(val);
    }
  }

  String? get _selectedLabel {
    for (final opt in widget.options) {
      if (opt.value == widget.value) return opt.label;
    }
    return widget.options.isNotEmpty ? widget.options.first.label : null;
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onChanged == null || widget.options.isEmpty;
    final dark = SuTokens.isDark(context);
    final hoverBorder = dark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final label = _selectedLabel;
    final bg = (!disabled && _hovered && widget.solo && !_isOpen)
        ? SuTokens.pageBg(context)
        : SuTokens.panel(context);

    final textColor = label == null
        ? SuTokens.muted(context)
        : (widget.solo && !_isOpen ? SuTokens.ink2(context) : SuTokens.ink(context));

    final trigger = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: widget.height,
      width: widget.expandTrigger ? double.infinity : null,
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(widget.borderRadius),
        border: Border.all(
          color: _isOpen
              ? SuTokens.green2
              : (_hovered && !disabled ? hoverBorder : SuTokens.line(context)),
        ),
        boxShadow: _isOpen
            ? [
                BoxShadow(
                  color: SuTokens.greenBgOf(context),
                  blurRadius: 0,
                  spreadRadius: 3,
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: widget.expandTrigger ? MainAxisSize.max : MainAxisSize.min,
        children: [
          if (widget.expandTrigger)
            Expanded(
              child: Text(
                label ?? widget.hintText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CRMTypography.body.copyWith(
                  fontSize: widget.fontSize,
                  fontWeight: widget.fontWeight,
                  color: textColor,
                ),
              ),
            )
          else
            Flexible(
              child: Text(
                label ?? widget.hintText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: CRMTypography.body.copyWith(
                  fontSize: widget.fontSize,
                  fontWeight: widget.fontWeight,
                  color: textColor,
                ),
              ),
            ),
          const SizedBox(width: 8),
          AnimatedRotation(
            turns: _isOpen ? (_openUpward ? -0.5 : 0.5) : 0.0,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: _isOpen ? SuTokens.greenTextOf(context) : SuTokens.muted(context),
            ),
          ),
        ],
      ),
    );

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: disabled ? null : _toggleMenu,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.5 : 1.0,
          child: trigger,
        ),
      ),
    );
  }
}

class _SuDropdownOptionRow extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SuDropdownOptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_SuDropdownOptionRow> createState() => _SuDropdownOptionRowState();
}

class _SuDropdownOptionRowState extends State<_SuDropdownOptionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = SuTokens.isDark(context);
    final greenBg = SuTokens.greenBgOf(context);
    final greenLine = SuTokens.greenLineOf(context);
    final hoverNeutral = dark ? const Color(0xFF1C2644) : SuTokens.pageBg(context);

    final Color bg;
    if (widget.selected && _hovered) {
      bg = Color.lerp(greenBg, greenLine, 0.3) ?? greenBg;
    } else if (widget.selected) {
      bg = greenBg;
    } else if (_hovered) {
      bg = hoverNeutral;
    } else {
      bg = Colors.transparent;
    }

    final fg = widget.selected
        ? SuTokens.greenTextOf(context)
        : (_hovered ? SuTokens.ink(context) : SuTokens.ink2(context));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: CRMTypography.body.copyWith(
                    fontSize: 13,
                    fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (widget.selected) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.check_rounded,
                  size: 15,
                  color: SuTokens.greenTextOf(context),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

InputDecoration suFieldDecoration(BuildContext context, {String? hint, Widget? prefixIcon}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: CRMTypography.caption.copyWith(color: SuTokens.muted(context)),
    prefixIcon: prefixIcon,
    filled: true,
    fillColor: SuTokens.panel(context),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: SuTokens.line(context)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: SuTokens.line(context)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: SuTokens.green),
    ),
  );
}
