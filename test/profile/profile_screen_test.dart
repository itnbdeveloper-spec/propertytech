import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:propkart/core/theme/theme_manager.dart';
import 'package:propkart/features/auth/models/user_model.dart';
import 'package:propkart/features/profile/screens/profile_screen.dart';
import 'package:propkart/features/shell/widgets/header/account_menu_button.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  UserModel sampleAdminUser({
    bool mfaEnabled = false,
    String? mobile = '+91 93271 42055',
    String? profilePhoto,
  }) =>
      UserModel(
        id: 'u1',
        email: 'admin@nbdeveloper.com',
        role: 'Admin',
        permissions: const [],
        fullName: 'Propkart Admin',
        mobile: mobile,
        isActive: true,
        profilePhoto: profilePhoto,
        createdAt: '2026-07-13T12:14:00.000Z',
        organizationName: 'NB PropertyTech',
        mfaEnabled: mfaEnabled,
      );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await ThemeManager().setDarkMode(false);
  });

  group('ProfileScreen', () {
    testWidgets(
      'renders complete profile.html desktop layout and all interactive flows',
      (tester) async {
        tester.view.physicalSize = const Size(1360, 1200);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? savedName;
        String? savedMobile;
        String? verifiedMfaCode;
        String? updatedPassword;
        var signOutOthersCalled = 0;
        var logoutCalled = 0;
        final routesVisited = <String>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProfileScreen(
                overrideUser: sampleAdminUser(),
                overrideSessionHours: 8,
                canAction: (_) => true,
                onSaveProfile: (name, mobile) async {
                  savedName = name;
                  savedMobile = mobile;
                },
                onStartMfaSetup: () async => (
                  secret: 'JBSWY3DPEHPK3PXP',
                  otpauthUrl:
                      'otpauth://totp/PropKart:admin@nbdeveloper.com?secret=JBSWY3DPEHPK3PXP&issuer=PropKart',
                ),
                onConfirmMfa: (code) async {
                  verifiedMfaCode = code;
                },
                onChangePassword: (pw) async {
                  updatedPassword = pw;
                },
                onSignOutOthers: () async {
                  signOutOthersCalled++;
                },
                onLogout: () => logoutCalled++,
                onNavigateRoute: (route) => routesVisited.add(route),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);

        // Header & Hero Identity
        expect(find.text('Account / Profile'), findsOneWidget);
        expect(find.text('My Profile'), findsOneWidget);
        expect(find.text('Propkart Admin'), findsAtLeastNWidgets(1));
        expect(find.text('admin@nbdeveloper.com'), findsNWidgets(2));
        expect(find.text('Active account'), findsOneWidget);
        expect(find.text('8 hours'), findsOneWidget);

        // Checklist initially 3 of 4 (MFA Off)
        expect(find.text('3 of 4'), findsOneWidget);
        expect(find.text('Two-factor authentication on'), findsOneWidget);

        // Personal Details: edit name then Cancel resets value
        final nameField = find.byType(TextField).first;
        await tester.enterText(nameField, 'Temporary Edit');
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        expect(
          tester.widget<TextField>(nameField).controller?.text,
          'Propkart Admin',
        );

        // Save updated name & mobile
        await tester.enterText(nameField, 'Propkart Lead Admin');
        final mobileField = find.byType(TextField).at(1);
        await tester.enterText(mobileField, '+91 98765 43210');
        await tester.tap(find.text('✓ Save changes'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(savedName, 'Propkart Lead Admin');
        expect(savedMobile, '+91 98765 43210');

        // Enable 2FA -> opens inline QR panel and verifies 6-digit code
        await tester.ensureVisible(find.text('Enable 2FA'));
        await tester.tap(find.text('Enable 2FA'));
        await tester.pumpAndSettle();

        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.text('Scan with your authenticator app'), findsOneWidget);

        final totpInput = find.byWidgetPredicate(
          (w) => w is TextField && w.maxLength == 6,
        );
        await tester.enterText(totpInput, '123456');
        await tester.tap(find.text('Verify'));
        await tester.pumpAndSettle();

        expect(verifiedMfaCode, '123456');
        expect(find.text('4 of 4'), findsOneWidget);
        expect(find.text('On'), findsNWidgets(2));

        // Security actions: Password dialog
        await tester.ensureVisible(find.text('Change password'));
        await tester.tap(find.text('Change password'));
        await tester.pumpAndSettle();
        final dialogInputs = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(dialogInputs.at(0), 'SecretPass99');
        await tester.enterText(dialogInputs.at(1), 'SecretPass99');
        await tester.tap(find.text('Update password'));
        await tester.pumpAndSettle();
        expect(updatedPassword, 'SecretPass99');

        // Security actions: Edit auto-logout & Sign out others
        await tester.ensureVisible(find.text('Edit'));
        await tester.tap(find.text('Edit'));
        expect(routesVisited, ['/admin/lead-allocation']);

        await tester.ensureVisible(find.text('Sign out others'));
        await tester.tap(find.text('Sign out others'));
        await tester.pumpAndSettle();
        expect(signOutOthersCalled, 1);
        expect(find.text('Signed out ✓'), findsOneWidget);

        // Log out confirmation modal
        await tester.ensureVisible(find.text('Log out'));
        await tester.tap(find.text('Log out'));
        await tester.pumpAndSettle();
        expect(find.text('Log out of PropKart?'), findsOneWidget);
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Log out'),
          ),
        );
        await tester.pumpAndSettle();
        expect(logoutCalled, 1);
      },
    );

    testWidgets(
      'renders cleanly in dark mode on narrow mobile viewport without overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: ProfileScreen(
                overrideUser: sampleAdminUser(mobile: ''),
                overrideSessionHours: 8,
                canAction: (_) => true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('2 of 4'), findsOneWidget);
        expect(find.text('Add →'), findsOneWidget);
        expect(find.text('NB PropertyTech'), findsNWidgets(2));
      },
    );

    testWidgets(
      'AccountMenuButton My Profile navigates to /profile via GoRouter',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final router = GoRouter(
          initialLocation: '/dashboard',
          routes: [
            ShellRoute(
              builder: (context, state, child) => Scaffold(
                body: Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: AccountMenuButton(
                        userName: 'Propkart Admin',
                        userRole: 'Admin',
                        userEmail: 'admin@nbdeveloper.com',
                        canAction: (_) => true,
                      ),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
              routes: [
                GoRoute(
                  path: '/dashboard',
                  builder: (_, _) => const Center(child: Text('Dashboard Home')),
                ),
                GoRoute(
                  path: '/profile',
                  builder: (_, _) => ProfileScreen(
                    overrideUser: sampleAdminUser(),
                    overrideSessionHours: 8,
                    canAction: (_) => true,
                  ),
                ),
              ],
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();

        await tester.tap(find.byType(AccountMenuButton));
        await tester.pumpAndSettle();
        await tester.tap(find.text('My profile'));
        await tester.pumpAndSettle();

        expect(find.byType(ProfileScreen), findsOneWidget);
        expect(find.text('Account / Profile'), findsOneWidget);
      },
    );

    testWidgets(
      'Sales and Telecaller request admin password change instead of direct edit, and prevent duplicate pending requests',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 1000);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        String? capturedReason;
        int requestCount = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ProfileScreen(
                overrideUser: const UserModel(
                  id: 'u-sales-1',
                  email: 'rakesh@nbpropertytech.com',
                  role: 'Sales',
                  permissions: [],
                  fullName: 'Rakesh Jadav',
                  isActive: true,
                  organizationName: 'PropKart',
                ),
                overrideSessionHours: 8,
                canAction: (_) => true,
                onRequestPasswordChange: (reason) async {
                  requestCount++;
                  capturedReason = reason;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Request your administrator to update your sign-in password'),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text('Change password'));
        await tester.tap(find.text('Change password'));
        await tester.pumpAndSettle();

        expect(find.text('Request Password Change'), findsOneWidget);
        final reasonField = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(reasonField, 'Rotating password');
        await tester.tap(find.text('Send Request'));
        await tester.pumpAndSettle();

        expect(requestCount, 1);
        expect(capturedReason, 'Rotating password');
        expect(find.text('Pending approval'), findsOneWidget);

        // Clicking again while pending must NOT submit duplicate request
        await tester.ensureVisible(find.text('Pending approval'));
        await tester.tap(find.text('Pending approval'));
        await tester.pumpAndSettle();
        expect(find.text('Password Request Pending'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(requestCount, 1);
      },
    );
  });
}
