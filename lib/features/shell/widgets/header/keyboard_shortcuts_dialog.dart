import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../../core/design_system/tokens/app_shell_tokens.dart';

/// Centered keyboard shortcuts reference modal (`.pk-keys`), opened via `?`
/// or the "Keyboard shortcuts" item in the account menu.
class KeyboardShortcutsDialog extends StatelessWidget {
  const KeyboardShortcutsDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (_) => const KeyboardShortcutsDialog(),
    );
  }

  static bool get _isApplePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.macOS ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final items = <(String, List<String>)>[
      ('Open AI search', _isApplePlatform ? ['⌘', 'K'] : ['Ctrl', 'K']),
      ('Focus search', ['/']),
      ('Show shortcuts', ['?']),
      ('Close menus and dialogs', ['Esc']),
    ];

    return Dialog(
      backgroundColor: AppShellTokens.surface(isDark),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppShellTokens.border(isDark)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppShellTokens.shortcutsDialogWidth,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Keyboard shortcuts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: AppShellTokens.textPrimary(isDark),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppShellTokens.textMuted(isDark),
                    ),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final entry in items)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: AppShellTokens.softBg(isDark),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        entry.$1,
                        style: TextStyle(
                          fontSize: 13,
                          color: AppShellTokens.textPrimary(isDark),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final k in entry.$2) ...[
                            const SizedBox(width: 4),
                            _KeyCap(label: k, isDark: isDark),
                          ],
                        ],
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

class _KeyCap extends StatelessWidget {
  final String label;
  final bool isDark;

  const _KeyCap({required this.label, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
        borderRadius: BorderRadius.circular(5),
        border: Border(
          top: BorderSide(color: AppShellTokens.border(isDark)),
          left: BorderSide(color: AppShellTokens.border(isDark)),
          right: BorderSide(color: AppShellTokens.border(isDark)),
          bottom: BorderSide(color: AppShellTokens.border(isDark), width: 2),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppShellTokens.textPrimary(isDark),
        ),
      ),
    );
  }
}
