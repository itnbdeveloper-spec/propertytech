import 'package:flutter/material.dart';

import '../../../../core/design_system/tokens/app_breakpoints.dart';
import '../../../../core/theme/theme_manager.dart';
import '../../../../core/theme/theme_presets.dart';

/// Dialog allowing Admins / Super Admins to set the organization default
/// PropKart theme preset.
class SetDefaultThemeDialog extends StatefulWidget {
  const SetDefaultThemeDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const SetDefaultThemeDialog(),
    );
  }

  @override
  State<SetDefaultThemeDialog> createState() => _SetDefaultThemeDialogState();
}

class _SetDefaultThemeDialogState extends State<SetDefaultThemeDialog> {
  late String _selectedThemeId;

  @override
  void initState() {
    super.initState();
    _selectedThemeId = ThemeManager().systemDefaultThemeId;
  }

  @override
  Widget build(BuildContext context) {
    final themeManager = ThemeManager();
    final isDark = themeManager.isDarkMode;
    final primaryColor = themeManager.primaryColor;

    return AlertDialog(
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2),
        ),
      ),
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      actionsPadding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.palette_outlined,
              color: primaryColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Set System Default Theme',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark
                        ? const Color(0xFFF8FAFC)
                        : const Color(0xFF14213D),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Select the default theme for all visitors & users',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? const Color(0xFF94A3B8)
                        : const Color(0xFF68738A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: CRMBreakpoints.adaptiveWidth(context, 440),
        child: RadioGroup<String>(
          groupValue: _selectedThemeId,
          onChanged: (val) {
            if (val != null) {
              setState(() => _selectedThemeId = val);
            }
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final theme in themeManager.availableThemes)
                InkWell(
                  onTap: () => setState(() => _selectedThemeId = theme.id),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: _selectedThemeId == theme.id
                          ? primaryColor.withValues(
                              alpha: isDark ? 0.15 : 0.08,
                            )
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _selectedThemeId == theme.id
                            ? primaryColor
                            : (isDark
                                ? const Color(0xFF334155)
                                : const Color(0xFFE8ECF2)),
                        width: _selectedThemeId == theme.id ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        Radio<String>(
                          value: theme.id,
                          activeColor: primaryColor,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      theme.name,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5,
                                        color: isDark
                                            ? const Color(0xFFF8FAFC)
                                            : const Color(0xFF14213D),
                                      ),
                                    ),
                                  ),
                                  if (themeManager.isSystemDefault(
                                    theme.id,
                                  )) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF159B73)
                                            .withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: const Text(
                                        'CURRENT DEFAULT',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF159B73),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                theme.description,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: isDark
                                      ? const Color(0xFF94A3B8)
                                      : const Color(0xFF68738A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Row(
                          children: [
                            for (int i = 0;
                                i < theme.previewColors.length.clamp(0, 4);
                                i++)
                              Container(
                                width: 14,
                                height: 14,
                                margin: const EdgeInsets.only(left: 3),
                                decoration: BoxDecoration(
                                  color: theme.previewColors[i],
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: TextStyle(
              color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF68738A),
            ),
          ),
        ),
        ElevatedButton.icon(
          onPressed: () async {
            final messenger = ScaffoldMessenger.maybeOf(context);
            final navigator = Navigator.of(context);
            await themeManager.setSystemDefaultTheme(_selectedThemeId);
            if (!mounted) return;
            navigator.pop();
            final selectedPreset = AppThemePresets.getById(_selectedThemeId);
            messenger?.showSnackBar(
              SnackBar(
                content: Text(
                  'Theme "${selectedPreset.name}" is now set as the system default!',
                ),
                backgroundColor: const Color(0xFF159B73),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
          icon: const Icon(Icons.star_rounded, size: 16),
          label: const Text(
            'Make it as Default',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryColor,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ],
    );
  }
}
