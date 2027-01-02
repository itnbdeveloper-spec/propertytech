import 'package:flutter/material.dart';

import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/theme/theme_manager.dart';
import '../../../core/theme/theme_presets.dart';
import 'settings_toast.dart';

/// Themes & Visual Styles settings section matching `settings.html#themes`.
///
/// Users pick from the 4 brand colour themes (**PropKart green**,
/// **Ocean blue**, **Sunset**, **Slate** — plus the **Upcoming for next UI**
/// teaser slot) and preview **Light** vs **Dark** mode in the bottom live
/// preview panel before clicking **Save theme** to apply across the CRM.
class SettingsThemesSection extends StatefulWidget {
  final bool isSuperAdmin;
  final bool? canChangeOverride;

  const SettingsThemesSection({
    super.key,
    this.isSuperAdmin = false,
    this.canChangeOverride,
  });

  @override
  State<SettingsThemesSection> createState() => _SettingsThemesSectionState();
}

class _SettingsThemesSectionState extends State<SettingsThemesSection> {
  late String _draftThemeId;
  late bool _draftIsDark;
  bool _dirty = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final tm = ThemeManager();
    _draftThemeId = tm.currentTheme.id;
    _draftIsDark = tm.isDarkMode;
    tm.addListener(_handleExternalThemeChange);
  }

  @override
  void dispose() {
    ThemeManager().removeListener(_handleExternalThemeChange);
    super.dispose();
  }

  void _handleExternalThemeChange() {
    if (!mounted || _dirty) return;
    final tm = ThemeManager();
    if (_draftThemeId != tm.currentTheme.id || _draftIsDark != tm.isDarkMode) {
      setState(() {
        _draftThemeId = tm.currentTheme.id;
        _draftIsDark = tm.isDarkMode;
      });
    }
  }

  bool get _canChangeTheme =>
      widget.canChangeOverride ?? RoleGuard.canAction('page.settings.themes.change');

  AppThemePreset get _draftPreset => AppThemePresets.getById(_draftThemeId);

  bool get _hasUnsavedChanges {
    final tm = ThemeManager();
    return _draftThemeId != tm.currentTheme.id || _draftIsDark != tm.isDarkMode;
  }

  void _selectTheme(AppThemePreset preset) {
    if (!_canChangeTheme) return;
    setState(() {
      _draftThemeId = preset.id;
      _dirty = _hasUnsavedChanges;
    });
  }

  void _selectMode(bool isDark) {
    if (!_canChangeTheme) return;
    setState(() {
      _draftIsDark = isDark;
      _dirty = _hasUnsavedChanges;
    });
  }

  void _resetDraft() {
    final tm = ThemeManager();
    setState(() {
      _draftThemeId = tm.currentTheme.id;
      _draftIsDark = tm.isDarkMode;
      _dirty = false;
    });
  }

  Future<void> _saveTheme() async {
    if (!_canChangeTheme || _saving) return;
    setState(() => _saving = true);
    try {
      await ThemeManager().applyThemeAndMode(_draftThemeId, _draftIsDark);
      if (!mounted) return;
      final saved = _draftPreset;
      final modeLabel = _draftIsDark ? 'Dark' : 'Light';
      setState(() {
        _dirty = false;
        _saving = false;
      });
      showSettingsToast(
        context,
        '✓ Theme saved · ${saved.name} · $modeLabel mode is now used on every page',
      );
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _makeSystemDefault() async {
    if (!widget.isSuperAdmin || _saving) return;
    setState(() => _saving = true);
    try {
      await ThemeManager().setSystemDefaultTheme(_draftThemeId);
      await ThemeManager().setDarkMode(_draftIsDark);
      if (!mounted) return;
      final saved = _draftPreset;
      setState(() {
        _dirty = false;
        _saving = false;
      });
      showSettingsToast(
        context,
        '✓ Theme "${saved.name}" is now the system default for all users',
      );
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tm = ThemeManager();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themes = tm.availableThemes;
    final draft = _draftPreset;
    final draftAccent = _draftIsDark ? draft.primaryDark : draft.primaryLight;
    final surface =
        isDark ? AppShellTokens.darkPopoverSurface : AppShellTokens.lightSurface;
    final border = AppShellTokens.border(isDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.isSuperAdmin) ...[
          _SuperAdminThemeBanner(
            isDark: isDark,
            accentColor:
                isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald,
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Brand colour',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
              const SizedBox(height: 10),
              _ThemeSwatchesGrid(
                themes: themes,
                selectedThemeId: _draftThemeId,
                appliedThemeId: tm.currentTheme.id,
                systemDefaultThemeId: tm.systemDefaultThemeId,
                previewDarkMode: _draftIsDark,
                shellIsDark: isDark,
                enabled: _canChangeTheme,
                onSelect: _selectTheme,
              ),
              const SizedBox(height: 16),
              Text(
                'Mode',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppShellTokens.textPrimary(isDark),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _ThemeModeToggle(
                    isDarkSelected: _draftIsDark,
                    shellIsDark: isDark,
                    accentColor: draftAccent,
                    enabled: _canChangeTheme,
                    onChanged: _selectMode,
                  ),
                  Text(
                    'Applies across header, sidebar, buttons, badges & highlights',
                    style: AppShellTokens.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _ThemeLivePreviewCard(
                preset: draft,
                previewDark: _draftIsDark,
                hasUnsavedChanges: _hasUnsavedChanges,
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (_hasUnsavedChanges)
                      _ThemeActionButton(
                        label: 'Reset',
                        onTap: _saving ? null : _resetDraft,
                      ),
                    if (widget.isSuperAdmin)
                      _ThemeActionButton(
                        label: tm.isSystemDefault(_draftThemeId)
                            ? 'System default'
                            : 'Make it as default',
                        onTap: (_saving || tm.isSystemDefault(_draftThemeId))
                            ? null
                            : _makeSystemDefault,
                      ),
                    _ThemeActionButton(
                      label: _saving ? 'Saving...' : 'Save theme',
                      primary: true,
                      onTap: (_canChangeTheme && !_saving) ? _saveTheme : null,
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

class _SuperAdminThemeBanner extends StatelessWidget {
  final bool isDark;
  final Color accentColor;

  const _SuperAdminThemeBanner({
    required this.isDark,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.emeraldBgDark : AppShellTokens.emeraldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? AppShellTokens.bannerBorderDark
              : AppShellTokens.emeraldLine,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.admin_panel_settings_rounded,
            size: 20,
            color: accentColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Super Administrator Theme Control',
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppShellTokens.textPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  'Select a theme and click "Make it as default" to set the default theme for your workspace.',
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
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

class _ThemeSwatchesGrid extends StatelessWidget {
  final List<AppThemePreset> themes;
  final String selectedThemeId;
  final String appliedThemeId;
  final String systemDefaultThemeId;
  final bool previewDarkMode;
  final bool shellIsDark;
  final bool enabled;
  final ValueChanged<AppThemePreset> onSelect;

  const _ThemeSwatchesGrid({
    required this.themes,
    required this.selectedThemeId,
    required this.appliedThemeId,
    required this.systemDefaultThemeId,
    required this.previewDarkMode,
    required this.shellIsDark,
    required this.enabled,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final cols = w >= 780
            ? 5
            : (w >= 460 ? 3 : 2);
        const gap = 10.0;
        final itemWidth = (w - gap * (cols - 1)) / cols;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final preset in themes)
              SizedBox(
                width: itemWidth,
                child: _ThemeSwatchCard(
                  preset: preset,
                  isSelected: preset.id == selectedThemeId,
                  isApplied: preset.id == appliedThemeId,
                  isSystemDefault: preset.id == systemDefaultThemeId,
                  previewDarkMode: previewDarkMode,
                  shellIsDark: shellIsDark,
                  onTap: enabled ? () => onSelect(preset) : null,
                ),
              ),
            SizedBox(
              width: cols == 2 ? w : itemWidth,
              child: _UpcomingUiThemeTile(shellIsDark: shellIsDark),
            ),
          ],
        );
      },
    );
  }
}

class _ThemeSwatchCard extends StatefulWidget {
  final AppThemePreset preset;
  final bool isSelected;
  final bool isApplied;
  final bool isSystemDefault;
  final bool previewDarkMode;
  final bool shellIsDark;
  final VoidCallback? onTap;

  const _ThemeSwatchCard({
    required this.preset,
    required this.isSelected,
    required this.isApplied,
    required this.isSystemDefault,
    required this.previewDarkMode,
    required this.shellIsDark,
    required this.onTap,
  });

  @override
  State<_ThemeSwatchCard> createState() => _ThemeSwatchCardState();
}

class _ThemeSwatchCardState extends State<_ThemeSwatchCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final swatchColor = widget.previewDarkMode
        ? widget.preset.primaryDark
        : widget.preset.primaryLight;
    final on = widget.isSelected;
    final line = AppShellTokens.border(widget.shellIsDark);
    final bg = widget.shellIsDark
        ? AppShellTokens.darkPopoverSurface
        : AppShellTokens.lightSurface;

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: on
                  ? swatchColor
                  : (_hovered ? swatchColor.withValues(alpha: 0.55) : line),
              width: 1.5,
            ),
            boxShadow: on
                ? [
                    BoxShadow(
                      color: swatchColor.withValues(alpha: 0.18),
                      blurRadius: 0,
                      spreadRadius: 3,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 34,
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: swatchColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Dual-dot Light & Dark indicator
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: widget.preset.accentLight,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.7),
                              width: 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: widget.preset.bannerBgDark,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.7),
                              width: 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (on)
                      const Icon(
                        Icons.check_circle_rounded,
                        size: 16,
                        color: Colors.white,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.preset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppShellTokens.textPrimary(widget.shellIsDark),
                      ),
                    ),
                  ),
                  if (widget.isSystemDefault || widget.isApplied) ...[
                    const SizedBox(width: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: widget.shellIsDark
                            ? widget.preset.accentDark
                            : widget.preset.accentLight,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        widget.isApplied ? 'Active' : 'Default',
                        style: AppShellTokens.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: widget.shellIsDark
                              ? widget.preset.primaryHoverDark
                              : widget.preset.primaryLight,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UpcomingUiThemeTile extends StatelessWidget {
  final bool shellIsDark;

  const _UpcomingUiThemeTile({required this.shellIsDark});

  @override
  Widget build(BuildContext context) {
    final border = AppShellTokens.border(shellIsDark);
    final softBg =
        shellIsDark ? AppShellTokens.darkSoft : AppShellTokens.lightBg;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: softBg.withValues(alpha: shellIsDark ? 0.6 : 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: border,
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 34,
            width: double.infinity,
            decoration: BoxDecoration(
              color: shellIsDark
                  ? AppShellTokens.darkPopoverBorder.withValues(alpha: 0.45)
                  : const Color(0xFFE5E7EB).withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.auto_awesome_outlined,
                  size: 13,
                  color: AppShellTokens.textMuted(shellIsDark),
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    'Soon',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppShellTokens.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppShellTokens.textMuted(shellIsDark),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Upcoming for next UI',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppShellTokens.textMuted(shellIsDark),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeToggle extends StatelessWidget {
  final bool isDarkSelected;
  final bool shellIsDark;
  final Color accentColor;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  const _ThemeModeToggle({
    required this.isDarkSelected,
    required this.shellIsDark,
    required this.accentColor,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final trackBg =
        shellIsDark ? AppShellTokens.darkSoft : AppShellTokens.lightSoft;
    final line = AppShellTokens.border(shellIsDark);

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _ModeSegmentButton(
            label: 'Light',
            icon: Icons.light_mode_rounded,
            selected: !isDarkSelected,
            shellIsDark: shellIsDark,
            accentColor: accentColor,
            onTap: enabled ? () => onChanged(false) : null,
          ),
          const SizedBox(width: 2),
          _ModeSegmentButton(
            label: 'Dark',
            icon: Icons.dark_mode_rounded,
            selected: isDarkSelected,
            shellIsDark: shellIsDark,
            accentColor: accentColor,
            onTap: enabled ? () => onChanged(true) : null,
          ),
        ],
      ),
    );
  }
}

class _ModeSegmentButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool shellIsDark;
  final Color accentColor;
  final VoidCallback? onTap;

  const _ModeSegmentButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.shellIsDark,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = shellIsDark
        ? AppShellTokens.darkPopoverSurface
        : AppShellTokens.lightSurface;
    final textColor = selected
        ? AppShellTokens.textPrimary(shellIsDark)
        : AppShellTokens.textMuted(shellIsDark);

    return MouseRegion(
      cursor: onTap != null ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? activeBg : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: shellIsDark ? 0.25 : 0.06,
                      ),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? accentColor : textColor,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Interactive bottom preview card mirroring `.st-preview` in `settings.html`.
class _ThemeLivePreviewCard extends StatelessWidget {
  final AppThemePreset preset;
  final bool previewDark;
  final bool hasUnsavedChanges;

  const _ThemeLivePreviewCard({
    required this.preset,
    required this.previewDark,
    required this.hasUnsavedChanges,
  });

  @override
  Widget build(BuildContext context) {
    final pbg = previewDark ? const Color(0xFF0F172A) : Colors.white;
    final pfg = previewDark ? const Color(0xFFF8FAFC) : const Color(0xFF111827);
    final muted =
        previewDark ? const Color(0xFF94A3B8) : const Color(0xFF6B7280);
    final acc = previewDark ? preset.primaryDark : preset.primaryLight;
    final accText =
        previewDark ? preset.primaryHoverDark : preset.primaryLight;
    final softBg = previewDark ? preset.accentDark : preset.accentLight;
    final cardBorder = pfg.withValues(alpha: previewDark ? 0.14 : 0.12);
    final outerBorder =
        previewDark ? const Color(0xFF2E3B5E) : AppShellTokens.lightLine;
    final modeName = previewDark ? 'Dark' : 'Light';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: pbg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: outerBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top mini CRM header (.pb)
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFF111827),
                        borderRadius: BorderRadius.circular(7),
                        border: previewDark
                            ? Border.all(
                                color: Colors.white.withValues(alpha: 0.14),
                              )
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'NB',
                        style: AppShellTokens.inter(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFFFACC15),
                        ),
                      ),
                    ),
                    Text(
                      'Properties',
                      style: AppShellTokens.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: pfg,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: softBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: previewDark
                              ? preset.borderLineDark
                              : preset.borderLineLight,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: acc,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'Active Nav',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: accText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: acc,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '+ Add Property',
                    style: AppShellTokens.inter(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // 3 KPI tiles (.k)
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 340;
              final kpis = [
                ('Available units', '171'),
                ('For rent', '149'),
                ('Added this week', '7'),
              ];

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (int i = 0; i < kpis.length; i++) ...[
                      if (i > 0) const SizedBox(height: 8),
                      _PreviewKpiBox(
                        label: kpis[i].$1,
                        value: kpis[i].$2,
                        labelColor: muted,
                        valueColor: accText,
                        borderColor: cardBorder,
                      ),
                    ],
                  ],
                );
              }

              return Row(
                children: [
                  for (int i = 0; i < kpis.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _PreviewKpiBox(
                        label: kpis[i].$1,
                        value: kpis[i].$2,
                        labelColor: muted,
                        valueColor: accText,
                        borderColor: cardBorder,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${preset.name} · $modeName',
                  style: AppShellTokens.inter(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: pfg.withValues(alpha: 0.72),
                  ),
                ),
                if (hasUnsavedChanges)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: softBg,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Preview · Save to apply',
                      style: AppShellTokens.inter(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: accText,
                      ),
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

class _PreviewKpiBox extends StatelessWidget {
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final Color borderColor;

  const _PreviewKpiBox({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: AppShellTokens.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeActionButton extends StatefulWidget {
  final String label;
  final bool primary;
  final VoidCallback? onTap;

  const _ThemeActionButton({
    required this.label,
    this.primary = false,
    required this.onTap,
  });

  @override
  State<_ThemeActionButton> createState() => _ThemeActionButtonState();
}

class _ThemeActionButtonState extends State<_ThemeActionButton> {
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
            ? (isDark ? const Color(0xFF1E293B) : AppShellTokens.lightBg)
            : (isDark
                ? AppShellTokens.surface(true)
                : AppShellTokens.lightSurface));
    final fg =
        widget.primary ? Colors.white : AppShellTokens.textPrimary(isDark);

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: disabled ? 0.5 : 1.0,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(
                color: widget.primary
                    ? AppShellTokens.emerald
                    : AppShellTokens.border(isDark),
              ),
            ),
            child: Center(
              widthFactor: 1,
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
