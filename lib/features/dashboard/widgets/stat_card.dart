import 'package:flutter/material.dart';
import '../../../core/design_system/widgets/animated_count_roll.dart';
import 'dashboard_ui/dashboard_tokens.dart';

/// Compact KPI card aligned to Dashboard New_UI (dot + label + count-up).
class StatCard extends StatefulWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;
  final bool isCompact;
  final int animIndex;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.accentColor,
    this.onTap,
    this.isCompact = false,
    this.animIndex = 0,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final bool compact = widget.isCompact || screenWidth < 600;
    final bool isVeryNarrow = screenWidth < 360;

    return Semantics(
      button: widget.onTap != null,
      label: '${widget.title}: ${widget.value}',
      child: MouseRegion(
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            transform: Matrix4.translationValues(0, _isHovered ? -2 : 0, 0),
            constraints: BoxConstraints(
              minHeight: compact ? (isVeryNarrow ? 62 : 68) : 72,
            ),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? (isVeryNarrow ? 10 : 12) : 14,
              vertical: compact ? (isVeryNarrow ? 8 : 10) : 12,
            ),
            decoration: BoxDecoration(
              color: DashTokens.panelBg(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _isHovered
                    ? widget.accentColor.withValues(alpha: 0.45)
                    : DashTokens.line(context),
              ),
              boxShadow: DashTokens.cardShadow(context, hover: _isHovered),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: widget.accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.title.toUpperCase(),
                        style: TextStyle(
                          color: DashTokens.muted(context),
                          fontSize: compact ? (isVeryNarrow ? 8 : 9) : 9,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!compact)
                      Icon(
                        widget.icon,
                        size: 14,
                        color: widget.accentColor.withValues(alpha: 0.7),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                AnimatedCountRoll(
                  value: widget.value,
                  style: TextStyle(
                    color: DashTokens.ink(context),
                    fontSize: compact ? (isVeryNarrow ? 18 : 22) : 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                    height: 1.05,
                  ),
                ),
                if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle!,
                    style: TextStyle(
                      color: DashTokens.muted(context),
                      fontSize: compact ? 10 : 11,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
