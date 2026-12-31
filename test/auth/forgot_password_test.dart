import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:propkart/features/auth/widgets/forgot_password_dialog.dart';

void main() {
  testWidgets(
    'ForgotPasswordDialog shows admin-managed notice when backend returns admin_managed',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ForgotPasswordDialog(
                onRequestRecovery: (_) async => {
                  'data': {
                    'recoveryMode': 'admin_managed',
                  },
                  'message':
                      'Salesperson and Telecaller passwords are managed by your Admin.',
                },
              ),
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'sales@nbpropertytech.com',
      );
      await tester.tap(find.text('Send Code'));
      await tester.pumpAndSettle();

      expect(find.text('Administrator Approval Required'), findsOneWidget);
      expect(
        find.text(
          'Salesperson and Telecaller passwords are managed by your Admin.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ForgotPasswordDialog completes Admin 6-digit code verification and reset flow',
    (tester) async {
      String? requestedEmail;
      String? verifiedCode;
      String? resetPassword;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ForgotPasswordDialog(
                onRequestRecovery: (email) async {
                  requestedEmail = email;
                  return {
                    'data': {'recoveryMode': 'email_recovery'},
                    'message': 'Code sent to admin.',
                  };
                },
                onVerifyCode: (email, code) async {
                  verifiedCode = code;
                  return {
                    'data': {'verified': true},
                  };
                },
                onCompleteReset: (email, code, password) async {
                  resetPassword = password;
                  return {'success': true};
                },
              ),
            ),
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).first,
        'admin@nbdeveloper.com',
      );
      await tester.tap(find.text('Send Code'));
      await tester.pumpAndSettle();

      expect(requestedEmail, 'admin@nbdeveloper.com');
      expect(find.text('Verify & Reset Password'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '654321');
      await tester.enterText(fields.at(1), 'AdminNewPass99!');
      await tester.enterText(fields.at(2), 'AdminNewPass99!');
      await tester.tap(find.text('Reset Password'));
      await tester.pumpAndSettle();

      expect(verifiedCode, '654321');
      expect(resetPassword, 'AdminNewPass99!');
      expect(find.text('Password Updated'), findsOneWidget);
      expect(find.text('Back to Sign In'), findsOneWidget);
    },
  );
}
