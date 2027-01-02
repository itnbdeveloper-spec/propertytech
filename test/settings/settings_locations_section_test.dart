import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/security/permission_matrix_service.dart';
import 'package:propkart/features/settings/screens/location_config_screen.dart';
import 'package:propkart/features/settings/widgets/settings_profile_security_sections.dart';

Widget _wrapLocations({
  double width = 960,
  bool dark = false,
  VoidCallback? onNext,
}) {
  return MediaQuery(
    data: MediaQueryData(size: Size(width, 900)),
    child: MaterialApp(
      theme: dark
          ? ThemeData.dark(useMaterial3: true)
          : ThemeData.light(useMaterial3: true),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: SizedBox(
              width: width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SettingsSectionBanner(
                    crumb: 'Locations',
                    title: 'Locations',
                    description:
                        'Cities and areas offered in property, lead and filter forms.',
                    icon: Icons.location_on_outlined,
                    nextLabel: 'Next: Run Match Criteria →',
                    onNext: onNext ?? () {},
                  ),
                  const SizedBox(height: 14),
                  const LocationConfigScreen(isEmbedded: true),
                ],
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

  setUpAll(() {
    PermissionMatrixService.instance;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Settings Locations embedded section', () {
    testWidgets('renders banner header and embedded 3-tab Locations card on desktop',
        (tester) async {
      await tester.pumpWidget(_wrapLocations(width: 960));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Locations'), findsOneWidget);
      expect(
        find.text('Cities and areas offered in property, lead and filter forms.'),
        findsOneWidget,
      );
      expect(find.text('Next: Run Match Criteria →'), findsOneWidget);

      expect(find.text('Cities'), findsOneWidget);
      expect(find.text('Areas / Micro-markets'), findsOneWidget);
      expect(find.text('Zones & Aliases'), findsOneWidget);

      // Switch tabs seamlessly without Scaffold/TabBarView sizing crashes
      await tester.tap(find.text('Areas / Micro-markets'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      await tester.tap(find.text('Zones & Aliases'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
    });

    testWidgets('renders cleanly in dark mode on narrow mobile 360px without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(360, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(_wrapLocations(width: 360, dark: true));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('Locations'), findsOneWidget);
      expect(find.text('Cities'), findsOneWidget);
      expect(find.text('Areas / Micro-markets'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
