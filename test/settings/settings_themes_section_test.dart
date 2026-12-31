import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/design_system/tokens/app_colors.dart';
import 'package:propkart/core/design_system/tokens/app_shell_tokens.dart';
import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/core/theme/theme_presets.dart';
import 'package:propkart/features/settings/widgets/settings_themes_section.dart';

Widget _wrapThemes({
  bool isSuperAdmin = false,
  bool dark = false,
  double width = 960,
}) {
  return MediaQuery(
    data: MediaQueryData(size: Size(width, 900)),
    child: MaterialApp(
      theme: dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: SettingsThemesSection(
                isSuperAdmin: isSuperAdmin,
                canChangeOverride: true,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeManager().applyThemeAndMode(AppThemePresets.propkartGreen.id, false);
    await ThemeManager().setSystemDefaultTheme(AppThemePresets.propkartGreen.id);
  });

  group('SettingsThemesSection', () {
    testWidgets('shows 4 PropKart themes + Upcoming for next UI card', (tester) async {
      await tester.pumpWidget(_wrapThemes());
      await tester.pumpAndSettle();

      expect(find.text('Brand colour'), findsOneWidget);
      expect(find.text('PropKart green'), findsOneWidget);
      expect(find.text('Ocean blue'), findsOneWidget);
      expect(find.text('Sunset'), findsOneWidget);
      expect(find.text('Slate'), findsOneWidget);
      expect(find.text('Upcoming for next UI'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('PropKart green · Light'), findsOneWidget);
      expect(find.text('+ Add Property'), findsOneWidget);
    });

    testWidgets('live preview updates in draft mode and only applies on Save theme',
        (tester) async {
      await tester.pumpWidget(_wrapThemes());
      await tester.pumpAndSettle();

      // Initially PropKart green · Light is saved.
      expect(ThemeManager().currentTheme.id, AppThemePresets.propkartGreen.id);
      expect(ThemeManager().isDarkMode, isFalse);

      // Select Ocean blue and switch Mode to Dark in preview.
      await tester.tap(find.text('Ocean blue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();

      // Preview caption updates immediately, while global ThemeManager stays untouched.
      expect(find.text('Ocean blue · Dark'), findsOneWidget);
      expect(find.text('Preview · Save to apply'), findsOneWidget);
      expect(ThemeManager().currentTheme.id, AppThemePresets.propkartGreen.id);
      expect(ThemeManager().isDarkMode, isFalse);

      // Save theme applies Ocean blue + Dark globally across tokens.
      await tester.tap(find.text('Save theme'));
      await tester.pumpAndSettle();

      expect(ThemeManager().currentTheme.id, AppThemePresets.oceanBlue.id);
      expect(ThemeManager().isDarkMode, isTrue);
      expect(AppShellTokens.emerald, const Color(0xFF1D4ED8));
      expect(CRMColors.primary, AppThemePresets.oceanBlue.primaryDark);
      expect(find.text('Preview · Save to apply'), findsNothing);
    });

    testWidgets('Reset restores draft back to currently saved theme & mode',
        (tester) async {
      await ThemeManager().applyThemeAndMode(AppThemePresets.sunset.id, false);
      await tester.pumpWidget(_wrapThemes());
      await tester.pumpAndSettle();

      expect(find.text('Sunset · Light'), findsOneWidget);

      await tester.tap(find.text('Slate'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dark'));
      await tester.pumpAndSettle();
      expect(find.text('Slate · Dark'), findsOneWidget);

      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();

      expect(find.text('Sunset · Light'), findsOneWidget);
      expect(ThemeManager().currentTheme.id, AppThemePresets.sunset.id);
      expect(ThemeManager().isDarkMode, isFalse);
    });

    testWidgets('Super Admin Make it as default sets system default and mobile 360px has no overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapThemes(isSuperAdmin: true, width: 360));
      await tester.pumpAndSettle();

      expect(find.text('Super Administrator Theme Control'), findsOneWidget);

      await tester.tap(find.text('Sunset'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Make it as default'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it as default'));
      await tester.pumpAndSettle();

      expect(ThemeManager().systemDefaultThemeId, AppThemePresets.sunset.id);
      expect(AppShellTokens.emerald, const Color(0xFFEA580C));
      expect(tester.takeException(), isNull);
    });
  });
}
