import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import 'settings_profile_security_sections.dart';

/// Run Match Criteria panel matching `settings.html#match`.
///
/// Visual only. Threshold changes still go through the callbacks the settings
/// screen already uses to persist the team score.
class SettingsMatchCriteriaSection extends StatelessWidget {
  final int currentScore;
  final bool canSave;
  final String? nextLabel;
  final VoidCallback? onNext;
  final ValueChanged<double> onSliderChanged;
  final ValueChanged<double> onSliderChangeEnd;
  final ValueChanged<int> onPreset;
  final VoidCallback onApply;
  final VoidCallback onReset;

  const SettingsMatchCriteriaSection({
    super.key,
    required this.currentScore,
    required this.canSave,
    required this.onSliderChanged,
    required this.onSliderChangeEnd,
    required this.onPreset,
    required this.onApply,
    required this.onReset,
    this.nextLabel,
    this.onNext,
  });

  static const _weights = <(String, String, int)>[
    (
      'Budget & price range',
      'Exact 30 · within ±15% 20 · within ±25% 10',
      30,
    ),
    (
      'Configuration (BHK / RK)',
      'Exact 25 · one BHK off 12',
      25,
    ),
    (
      'Locality & target area',
      'Exact area or “All areas” 25 · same city 10',
      25,
    ),
    (
      'Listing type (rent / sale)',
      'Rent matches rent, sale matches sale',
      10,
    ),
    (
      'Property type & category',
      'Residential, commercial, apartment, villa…',
      10,
    ),
  ];

  static const _presets = <(int, String, String)>[
    (20, 'Loose', 'Any one check matches'),
    (40, 'Flexible', 'Some checks match'),
    (60, 'Balanced', 'Default · price + BHK'),
    (80, 'Strict', 'Price + BHK + area'),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final score = currentScore.clamp(10, 100);
    final sliderValue =
        ((score / 5).round() * 5).clamp(10, 100).toDouble();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Run Match Criteria',
          title: 'Run Match Criteria',
          description:
              'What “Run matches” checks when pairing a lead with properties.',
          icon: Icons.bolt_rounded,
          nextLabel: nextLabel,
          onNext: onNext,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark
                ? AppShellTokens.surface(true)
                : AppShellTokens.lightSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _MatchHero(score: score, line: _modeLine(score), green: green),
              const SizedBox(height: 14),
              IgnorePointer(
                ignoring: !canSave,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: canSave ? 1 : 0.5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SliderTheme(
                        data: _greenSliderTheme(context, green),
                        child: Slider(
                          value: sliderValue,
                          min: 10,
                          max: 100,
                          divisions: 18,
                          onChanged: onSliderChanged,
                          onChangeEnd: onSliderChangeEnd,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (final label in const [
                            '10% Loose',
                            '40% Flexible',
                            '60% Balanced',
                            '80% Strict',
                            '100% Exact',
                          ])
                            Flexible(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppShellTokens.inter(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: AppShellTokens.textMuted(isDark),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (!canSave) ...[
                const SizedBox(height: 12),
                Text(
                  'Changing the match criteria is disabled by Super Admin.',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Quick presets',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth < 640 ? 2 : 4;
                  const gap = 8.0;
                  final tileWidth =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final preset in _presets)
                        SizedBox(
                          width: tileWidth,
                          child: _MatchPresetButton(
                            percent: preset.$1,
                            name: preset.$2,
                            detail: preset.$3,
                            selected: score == preset.$1,
                            enabled: canSave,
                            onTap: () => onPreset(preset.$1),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              Text(
                'How a property is scored (100 points)',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
              const SizedBox(height: 8),
              for (var i = 0; i < _weights.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _WeightBar(
                  title: _weights[i].$1,
                  detail: _weights[i].$2,
                  points: _weights[i].$3,
                ),
              ],
              const SizedBox(height: 14),
              _SimulationNote(score: score),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HtmlActionButton(
                      label: 'Reset to default (60%)',
                      onTap: canSave ? onReset : null,
                    ),
                    const SizedBox(width: 8),
                    _HtmlActionButton(
                      label: 'Apply to team',
                      primary: true,
                      onTap: canSave ? onApply : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _modeLine(int v) {
    const mode = <int, String>{
      10: 'Loose · almost anything qualifies',
      20: 'Loose · any one check matches',
      30: 'Loose · one strong check',
      40: 'Flexible · partial matches are fine',
      50: 'Flexible · about half the score',
      60: 'Balanced · 2 or more checks must match (e.g. price + BHK)',
      70: 'Balanced+ · price, BHK and part of area',
      80: 'Strict · price + BHK + area must match',
      90: 'Strict · nearly everything must match',
      100: 'Exact · every check must match',
    };
    final key = ((v / 10).round() * 10).clamp(10, 100);
    return mode[key] ?? mode[60]!;
  }
}

/// Upload Limits panel matching `settings.html#uploads`.
class SettingsUploadLimitsSection extends StatelessWidget {
  final int imageCount;
  final int videoCount;
  final bool canSave;
  final bool saving;
  final String? nextLabel;
  final VoidCallback? onNext;
  final ValueChanged<double> onImagesChanged;
  final ValueChanged<double> onVideosChanged;
  final VoidCallback onReset;
  final VoidCallback? onSave;

  const SettingsUploadLimitsSection({
    super.key,
    required this.imageCount,
    required this.videoCount,
    required this.canSave,
    required this.saving,
    required this.onImagesChanged,
    required this.onVideosChanged,
    required this.onReset,
    required this.onSave,
    this.nextLabel,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsSectionBanner(
          crumb: 'Upload Limits',
          title: 'Upload Limits',
          description:
              'Photo, video and document limits for properties and the Library.',
          icon: Icons.image_outlined,
          nextLabel: nextLabel,
          onNext: onNext,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark
                ? AppShellTokens.surface(true)
                : AppShellTokens.lightSurface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppShellTokens.border(isDark)),
                ),
                child: Text.rich(
                  TextSpan(
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      height: 1.5,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                    children: [
                      const TextSpan(text: 'These limits apply in '),
                      TextSpan(
                        text: 'Add property',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      const TextSpan(text: ' after you save.'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _LimitRow(
                title: 'Photos per property',
                subtitle: 'Default 30',
                value: imageCount,
                min: 0,
                max: 100,
                divisions: 100,
                enabled: canSave,
                green: green,
                onChanged: onImagesChanged,
              ),
              const SizedBox(height: 10),
              _LimitRow(
                title: 'Videos per property',
                subtitle: 'Default 5',
                value: videoCount,
                min: 0,
                max: 20,
                divisions: 20,
                enabled: canSave,
                green: green,
                onChanged: onVideosChanged,
              ),
              if (!canSave) ...[
                const SizedBox(height: 12),
                Text(
                  'Updating upload limits is disabled by Super Admin.',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _HtmlActionButton(
                      label: 'Reset to default',
                      onTap: canSave && !saving ? onReset : null,
                    ),
                    const SizedBox(width: 8),
                    _HtmlActionButton(
                      label: saving ? 'Saving...' : 'Save changes',
                      primary: true,
                      onTap: canSave && !saving ? onSave : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MatchHero extends StatelessWidget {
  final int score;
  final String line;
  final Color green;

  const _MatchHero({
    required this.score,
    required this.line,
    required this.green,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
    final border = isDark ? AppShellTokens.bannerBorderDark : AppShellTokens.emeraldLine;

    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Team minimum match score',
          style: AppShellTokens.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeOutCubic,
          child: Text(
            '$score%',
            key: ValueKey<int>(score),
            style: AppShellTokens.inter(
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: green,
            ),
          ),
        ),
        Text(
          line,
          style: AppShellTokens.inter(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: AppShellTokens.textSecondary(isDark),
          ),
        ),
      ],
    );

    final badge = Container(
      height: 22,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'Applies to the whole team',
        style: AppShellTokens.inter(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: green,
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copy,
                const SizedBox(height: 10),
                badge,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: copy),
              const SizedBox(width: 12),
              badge,
            ],
          );
        },
      ),
    );
  }
}

class _MatchPresetButton extends StatefulWidget {
  final int percent;
  final String name;
  final String detail;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  const _MatchPresetButton({
    required this.percent,
    required this.name,
    required this.detail,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  @override
  State<_MatchPresetButton> createState() => _MatchPresetButtonState();
}

class _MatchPresetButtonState extends State<_MatchPresetButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final selectedBg = isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg;
    final selectedBorder =
        isDark ? AppShellTokens.bannerBorderDark : AppShellTokens.emerald;
    final idleBg = isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface;

    return MouseRegion(
      cursor: widget.enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.enabled ? widget.onTap : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 140),
          opacity: widget.enabled ? 1 : 0.5,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: widget.selected
                  ? selectedBg
                  : (_hovered && widget.enabled
                      ? AppShellTokens.hoverBg(isDark)
                      : idleBg),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: widget.selected
                    ? selectedBorder
                    : AppShellTokens.border(isDark),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.percent}%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                Text(
                  widget.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                Text(
                  widget.detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: widget.selected ? green : AppShellTokens.textMuted(isDark),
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

class _WeightBar extends StatelessWidget {
  final String title;
  final String detail;
  final int points;

  const _WeightBar({
    required this.title,
    required this.detail,
    required this.points,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fill = isDark ? AppShellTokens.emerald2 : AppShellTokens.emerald2;
    final fraction = (points / 30).clamp(0.0, 1.0);

    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppShellTokens.inter(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
        Text(
          detail,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppShellTokens.inter(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
      ],
    );

    final track = ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: fraction,
        minHeight: 8,
        backgroundColor: AppShellTokens.softBg(isDark),
        color: fill,
      ),
    );

    final pts = Text(
      '$points pts',
      textAlign: TextAlign.right,
      style: AppShellTokens.inter(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppShellTokens.textPrimary(isDark),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label,
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(child: track),
                  const SizedBox(width: 12),
                  pts,
                ],
              ),
            ],
          );
        }
        return Row(
          children: [
            SizedBox(width: 200, child: label),
            const SizedBox(width: 12),
            Expanded(child: track),
            const SizedBox(width: 12),
            SizedBox(width: 70, child: pts),
          ],
        );
      },
    );
  }
}

class _SimulationNote extends StatelessWidget {
  final int score;

  const _SimulationNote({required this.score});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AppShellTokens.textPrimary(isDark);
    final muted = AppShellTokens.textMuted(isDark);
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    const red = Color(0xFFDC2626);
    final base = AppShellTokens.inter(
      fontSize: 12,
      height: 1.5,
      color: muted,
    );
    final boldInk = base.copyWith(fontWeight: FontWeight.w700, color: ink);

    final spans = score > 80
        ? <InlineSpan>[
            const TextSpan(
              text:
                  'Example: a property that matches budget (30) + BHK (25) + area (25) = ',
            ),
            TextSpan(text: '80%', style: boldInk),
            const TextSpan(text: ' will be '),
            TextSpan(
              text: 'left out',
              style: base.copyWith(fontWeight: FontWeight.w700, color: red),
            ),
            TextSpan(text: ' at $score%.'),
          ]
        : <InlineSpan>[
            const TextSpan(
              text: 'Example: a property that matches budget (30) + BHK (25) = ',
            ),
            TextSpan(text: '55%', style: boldInk),
            const TextSpan(text: ' will be '),
            TextSpan(
              text: 55 >= score ? 'shown' : 'left out',
              style: base.copyWith(
                fontWeight: FontWeight.w700,
                color: 55 >= score ? green : red,
              ),
            ),
            TextSpan(text: ' at $score%.'),
          ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Text.rich(TextSpan(style: base, children: spans)),
    );
  }
}

class _LimitRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final int value;
  final double min;
  final double max;
  final int divisions;
  final bool enabled;
  final Color green;
  final ValueChanged<double> onChanged;

  const _LimitRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.enabled,
    required this.green,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppShellTokens.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: AppShellTokens.textPrimary(isDark),
          ),
        ),
        Text(
          subtitle,
          style: AppShellTokens.inter(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppShellTokens.textMuted(isDark),
          ),
        ),
      ],
    );

    final slider = SliderTheme(
      data: _greenSliderTheme(context, green),
      child: Slider(
        value: value.toDouble().clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: enabled ? onChanged : null,
      ),
    );

    final output = AnimatedSwitcher(
      duration: const Duration(milliseconds: 160),
      child: Text(
        '$value',
        key: ValueKey<int>(value),
        textAlign: TextAlign.right,
        style: AppShellTokens.inter(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: AppShellTokens.textPrimary(isDark),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 560) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: label),
                    output,
                  ],
                ),
                slider,
              ],
            );
          }
          return Row(
            children: [
              SizedBox(width: 200, child: label),
              Expanded(child: slider),
              SizedBox(width: 50, child: output),
            ],
          );
        },
      ),
    );
  }
}

SliderThemeData _greenSliderTheme(BuildContext context, Color green) {
  return SliderTheme.of(context).copyWith(
    activeTrackColor: green,
    inactiveTrackColor: green.withValues(alpha: 0.18),
    thumbColor: green,
    overlayColor: green.withValues(alpha: 0.16),
    thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
    overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
    trackHeight: 6,
    showValueIndicator: ShowValueIndicator.never,
  );
}

class _HtmlActionButton extends StatefulWidget {
  final String label;
  final bool primary;
  final VoidCallback? onTap;

  const _HtmlActionButton({
    required this.label,
    this.primary = false,
    required this.onTap,
  });

  @override
  State<_HtmlActionButton> createState() => _HtmlActionButtonState();
}

class _HtmlActionButtonState extends State<_HtmlActionButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disabled = widget.onTap == null;
    final bg = widget.primary
        ? (_hovered && !disabled
            ? AppShellTokens.emeraldButtonHover
            : AppShellTokens.emerald)
        : (_hovered && !disabled
            ? AppShellTokens.hoverBg(isDark)
            : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface));
    final fg = widget.primary ? Colors.white : AppShellTokens.textPrimary(isDark);

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.5 : 1,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: widget.primary ? bg : AppShellTokens.border(isDark),
              ),
              boxShadow: widget.primary && !disabled
                  ? [
                      BoxShadow(
                        color: AppShellTokens.emerald.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                widget.label,
                style: AppShellTokens.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
