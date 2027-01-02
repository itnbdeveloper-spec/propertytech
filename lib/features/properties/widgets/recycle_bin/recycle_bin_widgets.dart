import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'recycle_bin_tokens.dart';

/// Badge pill matching `.bdg` / `.bdg.mono` in `assets/pages.css`.
class RbBadge extends StatelessWidget {
  final String label;
  final Color? background;
  final Color? foreground;
  final Color? borderColor;
  final bool mono;

  const RbBadge({
    super.key,
    required this.label,
    this.background,
    this.foreground,
    this.borderColor,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = background ?? RbTokens.panelBg(context);
    final fg = foreground ?? RbTokens.ink2(context);
    final hasBorder = borderColor != null || mono;

    return Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: hasBorder
            ? Border.all(color: borderColor ?? RbTokens.line(context))
            : null,
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RbTokens.text(
            fontSize: mono ? 11.0 : 11.5,
            fontWeight: FontWeight.w600,
            color: fg,
            letterSpacing: mono ? 0.2 : 0,
            mono: mono,
          ),
        ),
      ),
    );
  }
}

/// Segmented Properties / Leads toggle matching `#rbKind.seg2` in `assets/pages.css`
/// and `recycle-bin.html` (active segment uses crisp dark ink label + solid emerald count pill).
class RbKindSegment extends StatelessWidget {
  final String selected; // 'prop' | 'lead'
  final int propertyCount;
  final int leadCount;
  final ValueChanged<String> onChanged;

  const RbKindSegment({
    super.key,
    required this.selected,
    required this.propertyCount,
    required this.leadCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: RbTokens.soft(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: RbTokens.line(context)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _KindSegmentButton(
              label: 'Properties',
              count: propertyCount,
              active: selected == 'prop',
              onTap: () => onChanged('prop'),
            ),
            _KindSegmentButton(
              label: 'Leads',
              count: leadCount,
              active: selected == 'lead',
              onTap: () => onChanged('lead'),
            ),
          ],
        ),
      ),
    );
  }
}

class _KindSegmentButton extends StatefulWidget {
  final String label;
  final int count;
  final bool active;
  final VoidCallback onTap;

  const _KindSegmentButton({
    required this.label,
    required this.count,
    required this.active,
    required this.onTap,
  });

  @override
  State<_KindSegmentButton> createState() => _KindSegmentButtonState();
}

class _KindSegmentButtonState extends State<_KindSegmentButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.active;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on
                ? RbTokens.panelBg(context)
                : (_hovered
                    ? RbTokens.panelBg(context).withValues(alpha: 0.45)
                    : Colors.transparent),
            borderRadius: BorderRadius.circular(7),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.label,
                style: RbTokens.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: on
                      ? RbTokens.ink(context)
                      : (_hovered ? RbTokens.ink2(context) : RbTokens.muted(context)),
                ),
              ),
              const SizedBox(width: 6),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: on ? RbTokens.green : (RbTokens.isDark(context) ? const Color(0xFF283552) : const Color(0xFFE5E7EB)),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${widget.count}',
                  style: RbTokens.text(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: on ? Colors.white : RbTokens.ink2(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rent / Re-sale / All pill chips matching `#rbType .chip` (`border-radius: 999px`,
/// solid `#047857` active state with white text, subtle hover bg when inactive).
class RbTypeChips extends StatelessWidget {
  final String selected; // Rent | Re-sale | <custom> | All
  final List<String> types;
  final ValueChanged<String> onChanged;

  const RbTypeChips({
    super.key,
    required this.selected,
    this.types = const ['Rent', 'Re-sale', 'All'],
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: types.map((t) {
        return _TypeChip(
          label: t,
          active: selected == t,
          onTap: () => onChanged(t),
        );
      }).toList(),
    );
  }
}

class _TypeChip extends StatefulWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _TypeChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  State<_TypeChip> createState() => _TypeChipState();
}

class _TypeChipState extends State<_TypeChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.active;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: on
                ? RbTokens.green
                : (_hovered ? RbTokens.pageBg(context) : RbTokens.panelBg(context)),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: on ? RbTokens.green : RbTokens.line(context),
            ),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              style: RbTokens.text(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: on ? Colors.white : RbTokens.ink(context),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Top green restore-window banner matching `.rb-banner` in `recycle-bin.html`.
class RbInfoBanner extends StatelessWidget {
  final int autoDeleteDays;
  final String countLabel;

  const RbInfoBanner({
    super.key,
    required this.autoDeleteDays,
    required this.countLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: RbTokens.greenBgOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RbTokens.greenLineOf(context)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: RbTokens.panelBg(context),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: RbTokens.greenLineOf(context)),
            ),
            child: Icon(Icons.replay_rounded, color: RbTokens.greenTextOf(context), size: 19),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Restore anything within $autoDeleteDays days',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: RbTokens.text(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: RbTokens.greenDeepOf(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'After that, items are deleted for good. Restored items go back to Properties or Leads.',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: RbTokens.text(
                    fontSize: 12.5,
                    color: RbTokens.greenTextOf(context),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Container(
              height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: RbTokens.panelBg(context),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: RbTokens.greenLineOf(context)),
              ),
              child: Center(
                widthFactor: 1,
                child: Text(
                  countLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RbTokens.text(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: RbTokens.greenTextOf(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lead-kind selector cards (`.rb-lk`) with hover highlight and active halo.
class RbLeadKindCards extends StatelessWidget {
  final String selected; // list | req
  final int listingCount;
  final int requirementCount;
  final String listingSubtitle;
  final String requirementSubtitle;
  final ValueChanged<String> onChanged;

  const RbLeadKindCards({
    super.key,
    required this.selected,
    required this.listingCount,
    required this.requirementCount,
    required this.listingSubtitle,
    required this.requirementSubtitle,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 680;
        final cards = [
          _LeadKindCardButton(
            icon: Icons.home_rounded,
            title: 'Property listing leads',
            count: listingCount,
            subtitle: listingSubtitle,
            active: selected == 'list',
            onTap: () => onChanged('list'),
          ),
          _LeadKindCardButton(
            icon: Icons.vpn_key_rounded,
            title: 'Requirement leads',
            count: requirementCount,
            subtitle: requirementSubtitle,
            active: selected == 'req',
            onTap: () => onChanged('req'),
          ),
        ];

        if (narrow) {
          return Column(
            children: [
              cards[0],
              const SizedBox(height: 12),
              cards[1],
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 12),
            Expanded(child: cards[1]),
          ],
        );
      },
    );
  }
}

class _LeadKindCardButton extends StatefulWidget {
  final IconData icon;
  final String title;
  final int count;
  final String subtitle;
  final bool active;
  final VoidCallback onTap;

  const _LeadKindCardButton({
    required this.icon,
    required this.title,
    required this.count,
    required this.subtitle,
    required this.active,
    required this.onTap,
  });

  @override
  State<_LeadKindCardButton> createState() => _LeadKindCardButtonState();
}

class _LeadKindCardButtonState extends State<_LeadKindCardButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.active;
    final borderColor = on
        ? RbTokens.green
        : (_hovered ? RbTokens.greenLineOf(context) : RbTokens.line(context));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOutCubic,
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: on ? RbTokens.greenBgOf(context) : RbTokens.panelBg(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor, width: 1.5),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: RbTokens.green.withValues(alpha: 0.08),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: on ? RbTokens.green : RbTokens.soft(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  widget.icon,
                  size: 18,
                  color: on ? Colors.white : RbTokens.ink2(context),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: RbTokens.text(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: on ? RbTokens.greenTextOf(context) : RbTokens.ink(context),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                          decoration: BoxDecoration(
                            color: on
                                ? RbTokens.green
                                : (RbTokens.isDark(context)
                                    ? const Color(0xFF283552)
                                    : const Color(0xFFE5E7EB)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '${widget.count}',
                            style: RbTokens.text(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: on ? Colors.white : RbTokens.ink2(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: RbTokens.text(
                        fontSize: 12,
                        color: RbTokens.muted(context),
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

/// One deleted item row matching `.rb-item` and `.rb-item.gone` exit fade in `recycle-bin.html`.
class RbItemRow extends StatefulWidget {
  final bool selected;
  final bool exiting;
  final bool exitingDelete;
  final ValueChanged<bool?>? onSelected;
  final IconData thumbIcon;
  final List<Widget> tags;
  final String title;
  final List<InlineSpan> metaSpans;
  final List<({String prefix, String value, bool bold})>? metaItems;
  final String? secondaryMetaLine;
  final String price;
  final String priceHint;
  final VoidCallback? onRestore;
  final VoidCallback? onDeleteForever;
  final bool canRestore;
  final bool canDeleteForever;
  final String restoreLabel;
  final String deleteLabel;

  const RbItemRow({
    super.key,
    required this.selected,
    this.exiting = false,
    this.exitingDelete = false,
    required this.onSelected,
    required this.thumbIcon,
    required this.tags,
    required this.title,
    this.metaSpans = const [],
    this.metaItems,
    this.secondaryMetaLine,
    required this.price,
    required this.priceHint,
    required this.onRestore,
    required this.onDeleteForever,
    required this.canRestore,
    required this.canDeleteForever,
    this.restoreLabel = 'Restore',
    this.deleteLabel = 'Delete forever',
  });

  @override
  State<RbItemRow> createState() => _RbItemRowState();
}

class _RbItemRowState extends State<RbItemRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 900;

    final rowBg = widget.exiting
        ? (widget.exitingDelete ? RbTokens.redBgOf(context) : RbTokens.greenSoftOf(context))
        : (widget.selected
            ? RbTokens.greenBgOf(context).withValues(alpha: 0.45)
            : (_hovered ? RbTokens.pageBg(context) : RbTokens.panelBg(context)));

    final mid = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 6, runSpacing: 4, children: widget.tags),
        const SizedBox(height: 5),
        Text(
          widget.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: RbTokens.text(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: RbTokens.ink(context),
          ),
        ),
        const SizedBox(height: 4),
        if (widget.metaItems != null && widget.metaItems!.isNotEmpty)
          Wrap(
            spacing: 14,
            runSpacing: 4,
            children: widget.metaItems!.map((item) {
              return Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: item.prefix,
                      style: RbTokens.text(fontSize: 12, color: RbTokens.muted(context)),
                    ),
                    TextSpan(
                      text: item.value,
                      style: RbTokens.text(
                        fontSize: 12,
                        color: item.bold ? RbTokens.ink(context) : RbTokens.muted(context),
                        fontWeight: item.bold ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          )
        else
          Text.rich(
            TextSpan(children: widget.metaSpans),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        if (widget.secondaryMetaLine != null && widget.secondaryMetaLine!.trim().isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            widget.secondaryMetaLine!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: RbTokens.text(
              fontSize: 12,
              color: RbTokens.muted(context),
            ),
          ),
        ],
      ],
    );

    final priceCol = Column(
      crossAxisAlignment: narrow ? CrossAxisAlignment.start : CrossAxisAlignment.end,
      children: [
        Text(
          widget.price,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RbTokens.text(
            fontSize: narrow ? 17 : 19,
            fontWeight: FontWeight.w700,
            color: RbTokens.ink(context),
          ),
        ),
        Text(
          widget.priceHint,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: RbTokens.text(
            fontSize: 11,
            color: RbTokens.muted(context),
          ),
        ),
      ],
    );

    final thumb = Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: RbTokens.soft(context),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(widget.thumbIcon, size: 22, color: RbTokens.muted(context)),
    );

    final checkbox = widget.onSelected == null
        ? null
        : SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: widget.selected,
              onChanged: widget.exiting ? null : widget.onSelected,
              activeColor: RbTokens.green,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            ),
          );

    Widget content;
    if (narrow) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (checkbox != null) ...[
                Padding(padding: const EdgeInsets.only(top: 4), child: checkbox),
                const SizedBox(width: 10),
              ],
              thumb,
              const SizedBox(width: 12),
              Expanded(child: mid),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: priceCol),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  if (widget.canRestore)
                    RbActionButton(
                      label: widget.restoreLabel,
                      icon: Icons.replay_rounded,
                      filledGreen: true,
                      onPressed: widget.exiting ? null : widget.onRestore,
                    ),
                  if (widget.canDeleteForever)
                    RbActionButton(
                      label: widget.deleteLabel,
                      danger: true,
                      onPressed: widget.exiting ? null : widget.onDeleteForever,
                    ),
                ],
              ),
            ],
          ),
        ],
      );
    } else {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (checkbox != null) ...[
            checkbox,
            const SizedBox(width: 14),
          ],
          thumb,
          const SizedBox(width: 14),
          Expanded(child: mid),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 96, maxWidth: 230),
              child: priceCol,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 132,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.canRestore)
                  RbActionButton(
                    label: widget.restoreLabel,
                    icon: Icons.replay_rounded,
                    filledGreen: true,
                    fullWidth: true,
                    onPressed: widget.exiting ? null : widget.onRestore,
                  ),
                if (widget.canRestore && widget.canDeleteForever) const SizedBox(height: 7),
                if (widget.canDeleteForever)
                  RbActionButton(
                    label: widget.deleteLabel,
                    danger: true,
                    fullWidth: true,
                    onPressed: widget.exiting ? null : widget.onDeleteForever,
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
        opacity: widget.exiting ? 0.0 : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: double.infinity,
          padding: EdgeInsets.symmetric(horizontal: narrow ? 14 : 18, vertical: 14),
          decoration: BoxDecoration(
            color: rowBg,
            border: Border(top: BorderSide(color: RbTokens.line(context))),
          ),
          child: content,
        ),
      ),
    );
  }
}

/// Compact `.b.sm` button matching `recycle-bin.html` & `assets/pages.css`.
class RbActionButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool filledGreen;
  final bool danger;
  final bool fullWidth;
  final double height;

  const RbActionButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
    this.filledGreen = false,
    this.danger = false,
    this.fullWidth = false,
    this.height = 30,
  });

  @override
  State<RbActionButton> createState() => _RbActionButtonState();
}

class _RbActionButtonState extends State<RbActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    final Color bg;
    final Color fg;
    final Color border;

    if (widget.danger) {
      bg = _hovered ? RbTokens.redBgOf(context) : RbTokens.panelBg(context);
      fg = RbTokens.redTextOf(context);
      border = RbTokens.redLineOf(context);
    } else if (widget.filledGreen) {
      bg = _hovered
          ? (RbTokens.isDark(context) ? const Color(0xFF154033) : const Color(0xFFD1FAE5))
          : RbTokens.greenBgOf(context);
      fg = RbTokens.greenTextOf(context);
      border = RbTokens.greenLineOf(context);
    } else {
      bg = _hovered ? RbTokens.pageBg(context) : RbTokens.panelBg(context);
      fg = RbTokens.ink(context);
      border = RbTokens.line(context);
    }

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: disabled ? null : widget.onPressed,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.5 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: widget.fullWidth ? double.infinity : null,
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 11),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisSize: widget.fullWidth ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, size: 14, color: fg),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RbTokens.text(
                      fontSize: 12,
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

/// Empty list state matching `.empty` in `assets/pages.css` and `recycle-bin.html`.
class RbEmptyState extends StatelessWidget {
  final String noun;
  final String typeLabel;

  const RbEmptyState({
    super.key,
    required this.noun,
    required this.typeLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: RbTokens.line(context))),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: RbTokens.greenBgOf(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(Icons.check_rounded, color: RbTokens.greenTextOf(context), size: 22),
            ),
            const SizedBox(height: 8),
            Text(
              'Nothing here',
              style: RbTokens.text(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: RbTokens.ink(context),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Deleted $noun ($typeLabel) will show up here for 30 days.',
              textAlign: TextAlign.center,
              style: RbTokens.text(
                fontSize: 13,
                color: RbTokens.muted(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Right-hand sidebar panel matching `.panel.rb-s` and uppercase `.sec-t`.
class RbSidePanel extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final Widget child;
  final bool danger;

  const RbSidePanel({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: danger ? RbTokens.redBgOf(context) : RbTokens.panelBg(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: danger ? RbTokens.redLineOf(context) : RbTokens.line(context),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: RbTokens.text(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: danger ? RbTokens.redTextOf(context) : RbTokens.muted(context),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

/// Dashed horizontal divider matching `border-bottom: 1px dashed var(--line)`.
class RbDashedDivider extends StatelessWidget {
  final Color color;

  const RbDashedDivider({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(
        painter: _DashedLinePainter(color),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;
  _DashedLinePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashSpace = 3.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0.5), Offset((x + dashWidth).clamp(0, size.width), 0.5), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Floating bottom bulk toolbar matching `.pkf-bulk` in `assets/fixes.css` and `assets/fixes.js`,
/// sliding up smoothly with spring curve when 1+ rows are checked.
class RbFloatingBulkBar extends StatelessWidget {
  final int count;
  final VoidCallback onClear;
  final VoidCallback? onRestore;
  final VoidCallback? onDelete;

  const RbFloatingBulkBar({
    super.key,
    required this.count,
    required this.onClear,
    this.onRestore,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final visible = count > 0;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 2.0),
        duration: const Duration(milliseconds: 280),
        curve: visible ? Curves.easeOutBack : Curves.easeIn,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: visible ? 1.0 : 0.0,
          child: Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width - 32),
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            decoration: BoxDecoration(
              color: RbTokens.bulkBg,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.55),
                  blurRadius: 40,
                  offset: const Offset(0, 18),
                ),
              ],
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.only(right: 12),
                    margin: const EdgeInsets.only(right: 4),
                    decoration: const BoxDecoration(
                      border: Border(right: BorderSide(color: RbTokens.bulkDivider)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          constraints: const BoxConstraints(minWidth: 24),
                          height: 24,
                          padding: const EdgeInsets.symmetric(horizontal: 7),
                          decoration: BoxDecoration(
                            color: RbTokens.green2,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$count',
                            style: RbTokens.text(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'item${count == 1 ? '' : 's'} selected',
                          style: RbTokens.text(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onRestore != null)
                    _BulkBarButton(
                      icon: Icons.replay_rounded,
                      label: 'Restore selected',
                      color: const Color(0xFFE5E7EB),
                      hoverBg: RbTokens.bulkHover,
                      hoverColor: Colors.white,
                      onTap: onRestore!,
                    ),
                  if (onDelete != null)
                    _BulkBarButton(
                      icon: Icons.delete_outline_rounded,
                      label: 'Delete forever',
                      color: RbTokens.bulkRedFg,
                      hoverBg: RbTokens.bulkRedHover,
                      hoverColor: Colors.white,
                      onTap: onDelete!,
                    ),
                  _BulkBarButton(
                    icon: Icons.close_rounded,
                    label: 'Clear',
                    color: const Color(0xFF9CA3AF),
                    hoverBg: RbTokens.bulkHover,
                    hoverColor: Colors.white,
                    onTap: onClear,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BulkBarButton extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color;
  final Color hoverBg;
  final Color hoverColor;
  final VoidCallback onTap;

  const _BulkBarButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.hoverBg,
    required this.hoverColor,
    required this.onTap,
  });

  @override
  State<_BulkBarButton> createState() => _BulkBarButtonState();
}

class _BulkBarButtonState extends State<_BulkBarButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final fg = _hovered ? widget.hoverColor : widget.color;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: _hovered ? widget.hoverBg : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 15, color: fg),
              const SizedBox(width: 7),
              Text(
                widget.label,
                style: RbTokens.text(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal dialog matching `PKF.dialog` (`.pkf-ov` + `.pkf-dlg` + `pkfIn` entrance animation)
/// with blurred backdrop, danger icon header, item list preview or typed `DELETE` confirmation.
Future<bool> showRbDangerDialog({
  required BuildContext context,
  required String title,
  required String subtitle,
  required String confirmLabel,
  List<({String name, String id})> items = const [],
  String? warningBanner,
  bool requireDeleteTyped = false,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: const Color(0xFF0F172A).withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 220),
    transitionBuilder: (ctx, anim, secondary, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 2.0 * anim.value, sigmaY: 2.0 * anim.value),
        child: FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.98, end: 1.0).animate(curved),
              child: child,
            ),
          ),
        ),
      );
    },
    pageBuilder: (ctx, _, _) => _RbDangerDialog(
      title: title,
      subtitle: subtitle,
      confirmLabel: confirmLabel,
      items: items,
      warningBanner: warningBanner,
      requireDeleteTyped: requireDeleteTyped,
    ),
  );
  return result == true;
}

class _RbDangerDialog extends StatefulWidget {
  final String title;
  final String subtitle;
  final String confirmLabel;
  final List<({String name, String id})> items;
  final String? warningBanner;
  final bool requireDeleteTyped;

  const _RbDangerDialog({
    required this.title,
    required this.subtitle,
    required this.confirmLabel,
    required this.items,
    required this.warningBanner,
    required this.requireDeleteTyped,
  });

  @override
  State<_RbDangerDialog> createState() => _RbDangerDialogState();
}

class _RbDangerDialogState extends State<_RbDangerDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final typedOk = !widget.requireDeleteTyped ||
        _controller.text.trim().toUpperCase() == 'DELETE';
    final maxW = (MediaQuery.sizeOf(context).width - 32).clamp(280.0, 520.0);

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: maxW,
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          decoration: BoxDecoration(
            color: RbTokens.panelBg(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: RbTokens.line(context)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0F172A).withValues(alpha: 0.45),
                blurRadius: 70,
                spreadRadius: -18,
                offset: const Offset(0, 30),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header (.pkf-dh)
              Container(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: RbTokens.line(context))),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: RbTokens.redBgOf(context),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: RbTokens.redTextOf(context),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title,
                            style: RbTokens.text(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: RbTokens.ink(context),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.subtitle,
                            style: RbTokens.text(
                              fontSize: 12.5,
                              color: RbTokens.muted(context),
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => Navigator.of(context).pop(false),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: RbTokens.line(context)),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.close_rounded,
                          size: 17,
                          color: RbTokens.muted(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Body (.pkf-db)
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.warningBanner != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: RbTokens.redBgOf(context),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: RbTokens.redLineOf(context)),
                        ),
                        child: Text(
                          widget.warningBanner!,
                          style: RbTokens.text(
                            fontSize: 12.5,
                            color: RbTokens.isDark(context)
                                ? RbTokens.redLine
                                : RbTokens.redDeep,
                            height: 1.5,
                          ),
                        ),
                      ),
                    if (widget.items.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: RbTokens.line(context)),
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: widget.items.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              color: RbTokens.line(context),
                            ),
                            itemBuilder: (_, idx) {
                              final it = widget.items[idx];
                              return Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        it.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: RbTokens.text(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: RbTokens.ink(context),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      it.id,
                                      style: RbTokens.text(
                                        fontSize: 12,
                                        color: RbTokens.muted(context),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    if (widget.requireDeleteTyped) ...[
                      const SizedBox(height: 14),
                      Text.rich(
                        TextSpan(
                          style: RbTokens.text(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: RbTokens.ink2(context),
                          ),
                          children: const [
                            TextSpan(text: 'Type '),
                            TextSpan(
                              text: 'DELETE',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            TextSpan(text: ' to confirm'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 5),
                      SizedBox(
                        height: 40,
                        child: TextField(
                          controller: _controller,
                          autofocus: true,
                          style: RbTokens.text(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: RbTokens.ink(context),
                          ),
                          decoration: InputDecoration(
                            hintText: 'DELETE',
                            hintStyle: RbTokens.text(
                              fontSize: 13,
                              color: RbTokens.muted2(context),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                            filled: true,
                            fillColor: RbTokens.panelBg(context),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(color: RbTokens.line(context)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(color: RbTokens.line(context)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide(color: RbTokens.green2, width: 1.5),
                            ),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Footer (.pkf-df)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                decoration: BoxDecoration(
                  color: RbTokens.pageBg(context),
                  border: Border(top: BorderSide(color: RbTokens.line(context))),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    RbActionButton(
                      label: 'Cancel',
                      height: 38,
                      onPressed: () => Navigator.of(context).pop(false),
                    ),
                    const SizedBox(width: 10),
                    _SolidDangerButton(
                      label: widget.confirmLabel,
                      enabled: typedOk,
                      onTap: () => Navigator.of(context).pop(true),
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

class _SolidDangerButton extends StatefulWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  const _SolidDangerButton({
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_SolidDangerButton> createState() => _SolidDangerButtonState();
}

class _SolidDangerButtonState extends State<_SolidDangerButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: widget.enabled ? 1.0 : 0.45,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: _hovered && widget.enabled ? const Color(0xFFB91C1C) : RbTokens.red,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Center(
              widthFactor: 1,
              child: Text(
                widget.label,
                style: RbTokens.text(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Option descriptor for [RbDropdown].
class RbDropdownOption<T> {
  final T value;
  final String label;

  const RbDropdownOption({
    required this.value,
    required this.label,
  });
}

/// Custom animated dropdown matching `.pkd-tr` / `.pkd-pop` from `assets/dropdown.css`
/// and `assets/dropdown.js` (emerald focus halo, 180deg rotating chevron, 14px card,
/// slide+scale+fade entrance, active green row + checkmark).
class RbDropdown<T> extends StatefulWidget {
  final T value;
  final List<RbDropdownOption<T>> options;
  final ValueChanged<T>? onChanged;
  final Widget? leading;
  final double height;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final double fontSize;
  final double minMenuWidth;
  final bool matchTriggerWidth;

  const RbDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.leading,
    this.height = 38,
    this.borderRadius = 9,
    this.padding = const EdgeInsets.symmetric(horizontal: 10),
    this.fontSize = 13.5,
    this.minMenuWidth = 140,
    this.matchTriggerWidth = true,
  });

  @override
  State<RbDropdown<T>> createState() => _RbDropdownState<T>();
}

class _RbDropdownState<T> extends State<RbDropdown<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _menuController;
  OverlayEntry? _overlayEntry;
  bool _hovered = false;
  bool _isOpen = false;
  bool _openUpward = false;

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

    final estHeight = 14.0 +
        widget.options.length * 36.0 +
        math.max(0, widget.options.length - 1);
    final cappedHeight = math.min(estHeight, 302.0);
    final spaceBelow = screenSize.height - (triggerOffset.dy + triggerSize.height) - 12;
    final spaceAbove = triggerOffset.dy - 12;
    final openUpward = spaceBelow < cappedHeight && spaceAbove > spaceBelow;

    final rawWidth = widget.matchTriggerWidth
        ? triggerSize.width
        : math.max(triggerSize.width, widget.minMenuWidth);
    final menuWidth = rawWidth.clamp(0.0, math.max(120.0, screenSize.width - 16.0)).toDouble();
    final maxLeft = math.max(8.0, screenSize.width - menuWidth - 8.0);
    final menuLeft = triggerOffset.dx.clamp(8.0, maxLeft).toDouble();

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
        final dark = RbTokens.isDark(context);
        final popBg = dark ? const Color(0xFF131B33) : RbTokens.panelBg(context);
        final popBorder = dark ? const Color(0xFF24304F) : RbTokens.line(context);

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
              bottom: openUpward
                  ? (screenSize.height - triggerOffset.dy + 6)
                  : null,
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
                        alignment: openUpward
                            ? Alignment.bottomCenter
                            : Alignment.topCenter,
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
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 290),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < widget.options.length; i++) ...[
                              if (i > 0) const SizedBox(height: 1),
                              _RbDropdownOptionRow(
                                label: widget.options[i].label,
                                selected: widget.options[i].value == widget.value,
                                onTap: () => _select(widget.options[i].value),
                              ),
                            ],
                          ],
                        ),
                      ),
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

  String get _selectedLabel {
    for (final opt in widget.options) {
      if (opt.value == widget.value) return opt.label;
    }
    return widget.options.isNotEmpty ? widget.options.first.label : '';
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onChanged == null;
    final dark = RbTokens.isDark(context);
    final normalBorder = RbTokens.line(context);
    final hoverBorder = dark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final bg = (!disabled && _hovered && widget.leading == null && !_isOpen)
        ? RbTokens.pageBg(context)
        : RbTokens.panelBg(context);

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: disabled ? null : _toggleMenu,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.5 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: widget.height,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: _isOpen
                    ? RbTokens.green2
                    : (_hovered && !disabled ? hoverBorder : normalBorder),
              ),
              boxShadow: _isOpen
                  ? [
                      BoxShadow(
                        color: RbTokens.greenBgOf(context),
                        blurRadius: 0,
                        spreadRadius: 3,
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.leading != null) ...[
                  Flexible(child: widget.leading!),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    _selectedLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: RbTokens.text(
                      fontSize: widget.fontSize,
                      fontWeight: FontWeight.w600,
                      color: RbTokens.ink(context),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                AnimatedRotation(
                  turns: _isOpen ? (_openUpward ? -0.5 : 0.5) : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 17,
                    color: _isOpen
                        ? RbTokens.greenTextOf(context)
                        : RbTokens.muted(context),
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

class _RbDropdownOptionRow extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RbDropdownOptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_RbDropdownOptionRow> createState() => _RbDropdownOptionRowState();
}

class _RbDropdownOptionRowState extends State<_RbDropdownOptionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final dark = RbTokens.isDark(context);
    final greenBg = RbTokens.greenBgOf(context);
    final greenLine = RbTokens.greenLineOf(context);
    final hoverNeutral = dark ? const Color(0xFF1C2644) : RbTokens.pageBg(context);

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

    final Color fg = widget.selected
        ? RbTokens.greenTextOf(context)
        : (_hovered ? RbTokens.ink(context) : RbTokens.ink2(context));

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
                  style: RbTokens.text(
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
                  color: RbTokens.greenTextOf(context),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
