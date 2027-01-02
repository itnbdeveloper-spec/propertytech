import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/features/auth/models/user_model.dart';
import 'package:propkart/features/settings/widgets/settings_profile_security_sections.dart';

UserModel _user(String role) => UserModel(
      id: 'u-$role',
      email: '${role.toLowerCase().replaceAll(' ', '')}@nbdeveloper.com',
      role: role,
      permissions: const [],
      fullName: 'Propkart $role',
      mobile: '+91 9876543210',
      organizationName: 'NB Prop Tech',
    );

Widget _wrap(Widget child, {bool dark = false}) {
  return MaterialApp(
    theme: dark ? ThemeData.dark(useMaterial3: true) : ThemeData.light(useMaterial3: true),
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Settings Profile section', () {
    testWidgets('locks email and role read-only and saves full name & mobile', (tester) async {
      String? savedName;
      String? savedMobile;

      await tester.pumpWidget(
        _wrap(
          SettingsProfileSection(
            overrideUser: _user('Admin'),
            overrideSessionHours: 8,
            canAction: (_) => true,
            onSaveProfile: (name, mobile) async {
              savedName = name;
              savedMobile = mobile;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Only 2 editable TextFormFields (Full name & Mobile); Email & Role are locked.
      expect(find.byType(TextFormField), findsNWidgets(2));
      expect(find.text('Locked'), findsNWidgets(2));
      expect(find.text('Admin · PropKart'), findsOneWidget);
      expect(find.text('admin@nbdeveloper.com'), findsNWidgets(2));

      await tester.enterText(find.byType(TextFormField).first, 'Updated Name');
      await tester.enterText(find.byType(TextFormField).last, '9999900000');
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();

      expect(savedName, 'Updated Name');
      expect(savedMobile, '9999900000');
    });

    testWidgets('shows Request password change for Sales/Telecaller in Profile', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SettingsProfileSection(
            overrideUser: _user('Sales'),
            overrideSessionHours: 8,
            canAction: (_) => true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Request password change'), findsOneWidget);
      expect(find.text('Change password'), findsNothing);
    });
  });

  group('Settings Security & sessions section', () {
    testWidgets('Admin/Super Admin see full controls, animated dropdowns, and Log out all other devices', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      int? savedHours;
      var loggedOutOthers = 0;
      String? changedPw;

      await tester.pumpWidget(
        _wrap(
          SettingsSecuritySection(
            overrideUser: _user('Admin'),
            overrideAutoLogoutHours: 8,
            onChangePassword: (pw) async => changedPw = pw,
            onSaveAutoLogoutHours: (h) async => savedHours = h,
            onSignOutOthers: () async => loggedOutOthers++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Change password'), findsOneWidget);
      expect(find.text('Auto-logout after'), findsOneWidget);
      expect(find.text('Employees must change password every'), findsNothing);
      expect(find.text('Signed-in devices'), findsOneWidget);
      expect(find.text('Log out all other devices'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);

      // Geometry check: Password (left) and Auto-logout after (right) sit side-by-side in 2-col row
      final pwRect = tester.getRect(find.text('Password'));
      final autoRect = tester.getRect(find.text('Auto-logout after'));
      expect((pwRect.top - autoRect.top).abs(), lessThan(18.0));
      expect(autoRect.left, greaterThan(pwRect.right));

      // Animated Auto-logout dropdown updates to 12 hours and saves cleanly
      await tester.tap(find.text('8 hours'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('12 hours'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(savedHours, 12);

      // Log out all other devices works
      await tester.tap(find.text('Log out all other devices'));
      await tester.pumpAndSettle();
      expect(loggedOutOthers, 1);
      expect(find.text('All other devices logged out ✓'), findsOneWidget);

      // Direct password change dialog works for Admin
      await tester.tap(find.text('Change password'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'SecretPass99');
      await tester.enterText(find.byType(TextField).at(1), 'SecretPass99');
      await tester.tap(find.text('Update password'));
      await tester.pumpAndSettle();
      expect(changedPw, 'SecretPass99');
    });

    testWidgets('Sales & Telecaller see ONLY password change request + Log out all other devices', (tester) async {
      for (final role in ['Sales', 'Telecaller']) {
        var requestSent = false;
        var loggedOutOthers = false;

        await tester.pumpWidget(
          _wrap(
            SettingsSecuritySection(
              key: ValueKey(role),
              overrideUser: _user(role),
              onRequestPasswordChange: (_) async => requestSent = true,
              onSignOutOthers: () async => loggedOutOthers = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Password change request'), findsOneWidget);
        expect(find.text('Request password change'), findsOneWidget);
        expect(find.text('Log out all other devices'), findsOneWidget);

        // Admin-only items must NOT appear
        expect(find.text('Auto-logout after'), findsNothing);
        expect(find.text('Employees must change password every'), findsNothing);
        expect(find.text('Change password'), findsNothing);
        expect(find.text('Save'), findsNothing);

        // Send password change request flow
        await tester.tap(find.text('Request password change'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Send Request'));
        await tester.pumpAndSettle();
        expect(requestSent, isTrue);
        expect(find.text('Pending approval'), findsOneWidget);

        // Log out all other devices flow works for Sales & Telecaller
        await tester.tap(find.text('Log out all other devices'));
        await tester.pumpAndSettle();
        expect(loggedOutOthers, isTrue);
      }
    });
  });
}
