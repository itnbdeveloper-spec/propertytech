import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/design_system/tokens/app_colors.dart';
import '../services/auth_service.dart';

/// Multi-step Forgot Password dialog supporting:
/// 1) Email lookup via `/auth/forgot-password`
/// 2) Admin-managed role notice (`Sales` / `Telecaller`) blocking self-service bypass
/// 3) 6-digit verification code + new password completion for Admin / Super Admin
class ForgotPasswordDialog extends StatefulWidget {
  final AuthService? authService;
  final Future<Map<String, dynamic>> Function(String email)? onRequestRecovery;
  final Future<Map<String, dynamic>> Function(String email, String code)?
      onVerifyCode;
  final Future<Map<String, dynamic>> Function(
    String email,
    String code,
    String password,
  )? onCompleteReset;
  final String? initialEmail;

  const ForgotPasswordDialog({
    super.key,
    this.authService,
    this.onRequestRecovery,
    this.onVerifyCode,
    this.onCompleteReset,
    this.initialEmail,
  });

  @override
  State<ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<ForgotPasswordDialog> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final TextEditingController _codeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  late final AuthService _authService;

  // 0 = email, 1 = verify code + new password, 2 = admin_managed notice, 3 = success
  int _step = 0;
  bool _isSubmitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String _submittedEmail = '';
  String _infoMessage = '';
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String _cleanError(Object error) =>
      error.toString().replaceFirst('Exception: ', '').trim();

  Future<void> _submitEmail() async {
    if (!(_emailFormKey.currentState?.validate() ?? false)) return;
    final email = _emailController.text.trim();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      final res = widget.onRequestRecovery != null
          ? await widget.onRequestRecovery!(email)
          : await _authService.forgotPassword(email);
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
      final mode = (data['recoveryMode'] ?? res['recoveryMode'] ?? '').toString();
      final serverMessage = (res['message'] ?? data['message'] ?? '').toString();

      if (!mounted) return;
      if (mode == 'admin_managed') {
        setState(() {
          _isSubmitting = false;
          _submittedEmail = email;
          _infoMessage = serverMessage.isNotEmpty
              ? serverMessage
              : 'Password resets for Salesperson and Telecaller accounts are managed by your Administrator. Please submit a request from Profile → Change Password or contact your Admin.';
          _step = 2;
        });
      } else {
        setState(() {
          _isSubmitting = false;
          _submittedEmail = email;
          _infoMessage = serverMessage.isNotEmpty
              ? serverMessage
              : 'If an eligible Admin account exists for $email, a 6-digit verification code and reset link have been sent.';
          _step = 1;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = _cleanError(e);
      });
    }
  }

  Future<void> _submitCodeAndPassword() async {
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;
    final code = _codeController.text.trim();
    final newPassword = _passwordController.text;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });
    try {
      if (widget.onVerifyCode != null) {
        await widget.onVerifyCode!(_submittedEmail, code);
      } else {
        await _authService.verifyRecoveryCode(
          email: _submittedEmail,
          code: code,
        );
      }

      if (widget.onCompleteReset != null) {
        await widget.onCompleteReset!(_submittedEmail, code, newPassword);
      } else {
        await _authService.resetPassword(
          email: _submittedEmail,
          code: code,
          password: newPassword,
        );
      }

      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _step = 3;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = _cleanError(e);
      });
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xFFFCFCFA),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintText: hint,
      hintStyle: GoogleFonts.inter(fontSize: 14, color: const Color(0xFF737773)),
      prefixIcon: Icon(icon, size: 20, color: const Color(0xFF737773)),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDCDDD8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDCDDD8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF141614), width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CRMColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: CRMColors.danger, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titleText = switch (_step) {
      0 => 'Forgot Password',
      1 => 'Verify & Reset Password',
      2 => 'Administrator Approval Required',
      _ => 'Password Updated',
    };

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      backgroundColor: Colors.white,
      title: Row(
        children: [
          if (_step == 2) ...[
            const Icon(Icons.admin_panel_settings_outlined,
                color: Color(0xFFD97706), size: 24),
            const SizedBox(width: 8),
          ] else if (_step == 3) ...[
            const Icon(Icons.check_circle_outline_rounded,
                color: Color(0xFF16A34A), size: 24),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              titleText,
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF141614),
              ),
            ),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: _buildStepBody(),
        ),
      ),
      actionsPadding: const EdgeInsets.only(bottom: 16, right: 16, left: 16),
      actions: _buildActions(context),
    );
  }

  Widget _buildStepBody() {
    if (_step == 0) {
      return Form(
        key: _emailFormKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Enter your email address below. Admin and Super Admin accounts will receive a 6-digit verification code and reset link by email.',
              style: GoogleFonts.inter(
                fontSize: 13,
                color: const Color(0xFF737773),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF141614),
              ),
              decoration: _fieldDecoration(
                hint: 'Email address',
                icon: Icons.mail_outline_rounded,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your email address';
                }
                if (!RegExp(r'^[\w\-.]+@([\w-]+\.)+[\w-]{2,10}$')
                    .hasMatch(value.trim())) {
                  return 'Please enter a valid email address';
                }
                return null;
              },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              _ErrorBanner(message: _errorMessage!),
            ],
          ],
        ),
      );
    }

    if (_step == 1) {
      return Form(
        key: _resetFormKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFBBF7D0)),
              ),
              child: Text(
                _infoMessage,
                style: GoogleFonts.inter(
                  fontSize: 12.5,
                  color: const Color(0xFF166534),
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _codeController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF141614),
                letterSpacing: 2,
              ),
              decoration: _fieldDecoration(
                hint: '6-digit email verification code',
                icon: Icons.pin_outlined,
              ).copyWith(counterText: ''),
              validator: (value) {
                final v = value?.trim() ?? '';
                if (!RegExp(r'^\d{6}$').hasMatch(v)) {
                  return 'Enter the 6-digit code from your email';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF141614),
              ),
              decoration: _fieldDecoration(
                hint: 'New password (min 8 chars, letters & numbers)',
                icon: Icons.lock_outline_rounded,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: const Color(0xFF737773),
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              validator: (value) {
                final v = value ?? '';
                if (v.length < 8 ||
                    !RegExp(r'[A-Za-z]').hasMatch(v) ||
                    !RegExp(r'\d').hasMatch(v)) {
                  return 'Min 8 characters with letters and numbers';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _confirmController,
              obscureText: _obscureConfirm,
              style: GoogleFonts.inter(
                fontSize: 14,
                color: const Color(0xFF141614),
              ),
              decoration: _fieldDecoration(
                hint: 'Confirm new password',
                icon: Icons.lock_reset_rounded,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: const Color(0xFF737773),
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (value) {
                if (value != _passwordController.text) {
                  return 'Passwords do not match';
                }
                return null;
              },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              _ErrorBanner(message: _errorMessage!),
            ],
          ],
        ),
      );
    }

    if (_step == 2) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: Text(
          _infoMessage,
          style: GoogleFonts.inter(
            fontSize: 13.5,
            color: const Color(0xFF92400E),
            height: 1.45,
          ),
        ),
      );
    }

    return Text(
      'Your password has been updated successfully. Other active sessions have been signed out for security. You can now sign in with your new password.',
      style: GoogleFonts.inter(
        fontSize: 13.5,
        color: const Color(0xFF475569),
        height: 1.45,
      ),
    );
  }

  List<Widget> _buildActions(BuildContext context) {
    if (_step == 0) {
      return [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF737773),
          ),
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF141614),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isSubmitting ? null : _submitEmail,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Send Code',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ];
    }

    if (_step == 1) {
      return [
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF737773),
          ),
          onPressed: _isSubmitting
              ? null
              : () => setState(() {
                    _step = 0;
                    _errorMessage = null;
                  }),
          child: const Text('Back'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF141614),
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: _isSubmitting ? null : _submitCodeAndPassword,
          child: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Reset Password',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ];
    }

    return [
      ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF141614),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: () => Navigator.of(context).pop(),
        child: Text(
          _step == 3 ? 'Back to Sign In' : 'Close',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
    ];
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;

  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: CRMColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: CRMColors.danger.withValues(alpha: 0.3)),
      ),
      child: Text(
        message,
        style: GoogleFonts.inter(
          fontSize: 12.5,
          color: CRMColors.danger,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
