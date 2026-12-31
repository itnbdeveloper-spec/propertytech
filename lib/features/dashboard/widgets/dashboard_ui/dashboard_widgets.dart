import 'package:flutter/material.dart';
import '../../../../core/design_system/widgets/animated_count_roll.dart';
import 'dashboard_tokens.dart';

/// Staggered fade-up entrance matching HTML `fadeUp` (`--i * 90ms`).
class DashFadeUp extends StatefulWidget {
  final Widget child;
  final int index;
  final bool enabled;

  const DashFadeUp({
    super.key,
    required this.child,
    this.index = 0,
    this.enabled = true,
  });

  @override
  State<DashFadeUp> createState() => _DashFadeUpState();
}

class _DashFadeUpState extends State<DashFadeUp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _opacity = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));

    if (!widget.enabled) {
      _c.value = 1;
      return;
    }
    Future<void>.delayed(Duration(milliseconds: widget.index * 90), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce || !widget.enabled) return widget.child;
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// Greeting block `.greet` — no date card (HTML has none).
class DashGreet extends StatelessWidget {
  final String userName;

  const DashGreet({super.key, required this.userName});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning, 👋';
    if (hour < 17) return 'Good Afternoon, 👋';
    return 'Good Evening, 👋';
  }

  @override
  Widget build(BuildContext context) {
    final name = userName.isNotEmpty ? userName : 'User';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _greeting(),
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: DashTokens.ink2(context),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          name,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: DashTokens.ink(context),
            letterSpacing: -0.2,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          "Here's what's happening with your business today.",
          style: TextStyle(
            fontSize: 13,
            color: DashTokens.muted(context),
          ),
        ),
      ],
    );
  }
}

/// Compact top KPI — HTML `.stat` (~120×68).
class DashStatCard extends StatefulWidget {
  final String label;
  final String value;
  final Color dot;
  final VoidCallback? onTap;
  final int animIndex;

  const DashStatCard({
    super.key,
    required this.label,
    required this.value,
    required this.dot,
    this.onTap,
    this.animIndex = 0,
  });

  @override
  State<DashStatCard> createState() => _DashStatCardState();
}

class _DashStatCardState extends State<DashStatCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return DashFadeUp(
      index: widget.animIndex,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 120,
            height: 68,
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            decoration: BoxDecoration(
              color: DashTokens.panelBg(context),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _hover
                    ? widget.dot.withValues(alpha: 0.45)
                    : DashTokens.line(context),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: widget.dot,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: DashTokens.ink(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                AnimatedCountRoll(
                  value: widget.value,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.05,
                    color: DashTokens.ink(context),
                    letterSpacing: -0.4,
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

/// HTML filter `.select` dropdown trigger.
class DashFilterSelect extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final double width;

  const DashFilterSelect({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.width = 150,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        width: width,
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: DashTokens.panelBg(context),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: DashTokens.line(context)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      fontSize: 7,
                      fontWeight: FontWeight.w600,
                      color: DashTokens.muted(context),
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: DashTokens.ink(context),
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 16,
              color: DashTokens.muted(context),
            ),
          ],
        ),
      ),
    );
  }
}

class DashJourneyPill {
  final String label;
  final String value;

  const DashJourneyPill({required this.label, required this.value});
}

class DashJourneyItem {
  final String tag;
  final Color theme;
  final String number;
  final String description;
  final String cta;
  final List<DashJourneyPill> pills;
  final VoidCallback? onTap;
  final bool visible;

  const DashJourneyItem({
    required this.tag,
    required this.theme,
    required this.number,
    required this.description,
    required this.cta,
    this.pills = const [],
    this.onTap,
    this.visible = true,
  });
}

/// Journey row — HTML `.journey` / `.jcard` with circular connectors.
class DashJourneyRow extends StatelessWidget {
  final String activityLabel;
  final List<DashJourneyItem> items;

  const DashJourneyRow({
    super.key,
    required this.activityLabel,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final visible = items.where((e) => e.visible).toList();
    if (visible.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'Journey',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: DashTokens.ink(context),
              ),
            ),
            const Spacer(),
            Text(
              'Activity: $activityLabel',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: DashTokens.muted(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 1100;
            if (!wide) {
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (var i = 0; i < visible.length; i++)
                    SizedBox(
                      width: constraints.maxWidth >= 900
                          ? (constraints.maxWidth - 12) / 2
                          : constraints.maxWidth,
                      child: _JourneyCard(item: visible[i], animIndex: i),
                    ),
                ],
              );
            }

            final children = <Widget>[];
            for (var i = 0; i < visible.length; i++) {
              children.add(Expanded(
                child: _JourneyCard(item: visible[i], animIndex: i),
              ));
              if (i < visible.length - 1) {
                children.add(
                  Padding(
                    padding: const EdgeInsets.only(top: 69),
                    child: Container(
                      width: 18,
                      height: 18,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: visible[i].theme, width: 1.3),
                      ),
                      child: Text(
                        '›',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          height: 1,
                          color: visible[i].theme,
                        ),
                      ),
                    ),
                  ),
                );
              }
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            );
          },
        ),
      ],
    );
  }
}

class _JourneyCard extends StatefulWidget {
  final DashJourneyItem item;
  final int animIndex;

  const _JourneyCard({required this.item, required this.animIndex});

  @override
  State<_JourneyCard> createState() => _JourneyCardState();
}

class _JourneyCardState extends State<_JourneyCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return DashFadeUp(
      index: widget.animIndex,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        cursor: item.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: item.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            decoration: BoxDecoration(
              color: DashTokens.panelBg(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: item.theme, width: 1.5),
              boxShadow: _hover ? DashTokens.cardShadow(context, hover: true) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: item.theme,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    item.tag,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 34,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      AnimatedCountRoll(
                        value: item.number,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.5,
                          height: 1,
                          color: DashTokens.ink(context),
                        ),
                      ),
                      if (item.pills.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: Wrap(
                            spacing: 4,
                            runSpacing: 4,
                            children: [
                              for (final p in item.pills)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: DashTokens.soft(context),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${p.label} · ${p.value}',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w600,
                                      color: DashTokens.ink2(context),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  item.description,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: DashTokens.ink(context),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  height: 27,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: DashTokens.line(context)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item.cta,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: item.theme,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 12, color: item.theme),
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

/// Section title with left green bar (Locality Intelligence style).
class DashSectionTitle extends StatelessWidget {
  final String title;
  final String? tag;
  final Widget? trailing;

  const DashSectionTitle({
    super.key,
    required this.title,
    this.tag,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 16,
          decoration: BoxDecoration(
            color: DashTokens.greenOf(context),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: DashTokens.ink(context),
          ),
        ),
        if (tag != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: DashTokens.greenBgOf(context),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              tag!,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: DashTokens.greenOf(context),
              ),
            ),
          ),
        ],
        if (trailing != null) ...[
          const Spacer(),
          trailing!,
        ],
      ],
    );
  }
}

/// Applied-filters chip (HTML `.chip-applied`).
class DashAppliedChip extends StatelessWidget {
  final int count;
  final VoidCallback? onClear;

  const DashAppliedChip({super.key, required this.count, this.onClear});

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: DashTokens.greenBgOf(context),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: DashTokens.greenLineOf(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Filters applied ($count)',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: DashTokens.greenOf(context),
            ),
          ),
          if (onClear != null) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: onClear,
              child: Icon(
                Icons.close_rounded,
                size: 14,
                color: DashTokens.greenOf(context),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
