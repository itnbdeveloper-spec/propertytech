import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_constants.dart';
import '../../../core/api/cloudinary_uploader.dart';
import '../../../core/api/dio_client.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/design_system/widgets/dialogs.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/storage/secure_storage.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/models/user_model.dart';
import '../../auth/repository/auth_repository.dart';
import '../../auth/services/auth_service.dart';
import 'settings_toast.dart';

/// Emerald section banner matching `.st-hd` in `settings.html`.
class SettingsSectionBanner extends StatelessWidget {
  final String crumb;
  final String title;
  final String description;
  final IconData icon;
  final String? nextLabel;
  final VoidCallback? onNext;

  const SettingsSectionBanner({
    super.key,
    required this.crumb,
    required this.title,
    required this.description,
    required this.icon,
    this.nextLabel,
    this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppShellTokens.emeraldBgDark2 : AppShellTokens.bannerBgLight;
    final border = isDark ? AppShellTokens.bannerBorderDark : AppShellTokens.emeraldLine;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 520;
        final iconBox = Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: border),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 20, color: green),
        );

        final textBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text.rich(
              TextSpan(
                style: AppShellTokens.inter(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppShellTokens.textMuted(isDark),
                ),
                children: [
                  const TextSpan(text: 'Settings / '),
                  TextSpan(
                    text: crumb,
                    style: TextStyle(color: green, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 1),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            Text(
              description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 12.5,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
          ],
        );

        final nextBtn = (nextLabel != null && onNext != null)
            ? _SettingsSmallButton(
                label: nextLabel!,
                foregroundColor: green,
                onTap: onNext!,
              )
            : null;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        iconBox,
                        const SizedBox(width: 14),
                        Expanded(child: textBlock),
                      ],
                    ),
                    if (nextBtn != null) ...[
                      const SizedBox(height: 10),
                      nextBtn,
                    ],
                  ],
                )
              : Row(
                  children: [
                    iconBox,
                    const SizedBox(width: 14),
                    Expanded(child: textBlock),
                    if (nextBtn != null) ...[
                      const SizedBox(width: 12),
                      nextBtn,
                    ],
                  ],
                ),
        );
      },
    );
  }
}

/// Settings -> Profile section matching `settings.html#profile` while keeping Email
/// and Role read-only and reusing real PropKart photo, profile save, password
/// change / employee password request, and session flows.
class SettingsProfileSection extends StatefulWidget {
  final UserModel? overrideUser;
  final int? overrideSessionHours;
  final bool initialHasPendingPasswordRequest;
  final bool Function(String action)? canAction;
  final Future<void> Function(String fullName, String mobile)? onSaveProfile;
  final Future<void> Function(String newPassword)? onChangePassword;
  final Future<void> Function(String? reason)? onRequestPasswordChange;
  final VoidCallback? onOpenSecuritySection;

  const SettingsProfileSection({
    super.key,
    this.overrideUser,
    this.overrideSessionHours,
    this.initialHasPendingPasswordRequest = false,
    this.canAction,
    this.onSaveProfile,
    this.onChangePassword,
    this.onRequestPasswordChange,
    this.onOpenSecuritySection,
  });

  @override
  State<SettingsProfileSection> createState() => _SettingsProfileSectionState();
}

class _SettingsProfileSectionState extends State<SettingsProfileSection> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final AuthService _authService = AuthService();

  String? _lastUserId;
  UserModel? _localUserOverride;
  int _autoLogoutHours = 8;
  bool _isUploadingPhoto = false;
  bool _isSaving = false;
  bool _hasPendingPasswordRequest = false;

  @override
  void initState() {
    super.initState();
    _localUserOverride = widget.overrideUser;
    _autoLogoutHours = widget.overrideSessionHours ?? 8;
    _hasPendingPasswordRequest = widget.initialHasPendingPasswordRequest;
    if (widget.overrideUser == null && widget.overrideSessionHours == null) {
      _loadAutoLogoutHours();
    }
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _mobileController.dispose();
    super.dispose();
  }

  Future<void> _loadAutoLogoutHours() async {
    try {
      final h = await SecureStorage().getSessionExpirationHours();
      if (mounted && h > 0) setState(() => _autoLogoutHours = h);
    } catch (_) {}
  }

  Future<void> _fetchPasswordRequestStatus() async {
    try {
      final res = await _authService.getPasswordChangeRequestStatus();
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
      if (mounted) {
        setState(() => _hasPendingPasswordRequest = data['hasPending'] == true);
      }
    } catch (_) {}
  }

  void _syncUser(UserModel user) {
    if (_lastUserId != user.id) {
      _lastUserId = user.id;
      _fullNameController.text = user.fullName;
      _mobileController.text = user.mobile ?? '';
      if (widget.overrideUser == null) {
        final roleLower = user.role.toLowerCase();
        if (roleLower == 'sales' || roleLower == 'telecaller') {
          _fetchPasswordRequestStatus();
        }
      }
    } else if (widget.overrideUser == null && !_isSaving) {
      if (_fullNameController.text != user.fullName) {
        _fullNameController.text = user.fullName;
      }
      if (_mobileController.text != (user.mobile ?? '')) {
        _mobileController.text = user.mobile ?? '';
      }
    }
  }

  bool _canEditField(String actionKey) {
    if (widget.canAction != null) return widget.canAction!(actionKey);
    return RoleGuard.canAction(actionKey);
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    final text = message.startsWith('✓') || message.startsWith('⏳') || isError
        ? message
        : '✓ $message';
    showSettingsToast(context, text);
  }

  Future<void> _pickAndUploadPhoto(UserModel user) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
    if (pickedFile == null) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final fileExt = pickedFile.name.contains('.')
          ? pickedFile.name.split('.').last.toLowerCase()
          : 'jpg';
      const allowed = {'png', 'jpg', 'jpeg', 'webp'};
      if (!allowed.contains(fileExt)) {
        throw Exception('Please choose a JPG, PNG or WebP image.');
      }
      final mimeType = switch (fileExt) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };

      final bytes = await pickedFile.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        throw Exception('That image is over 5 MB. Please choose a smaller one.');
      }

      String? publicUrl;
      final filename =
          pickedFile.name.isNotEmpty ? pickedFile.name : 'profile_photo.$fileExt';
      try {
        publicUrl = await CloudinaryUploader.upload(
          bytes: bytes,
          filename: filename,
          mimeType: mimeType,
          resourceType: 'image',
          folder: 'profiles',
          fallbackEndpoint: '/users/upload-profile',
        );
      } catch (e) {
        if (kDebugMode) debugPrint('Cloudinary upload fallback: $e');
      }

      if (publicUrl == null || publicUrl.isEmpty) {
        final multipartFile = MultipartFile.fromBytes(
          bytes,
          filename: filename,
          contentType: MediaType.parse(mimeType),
        );
        final formData = FormData.fromMap({'file': multipartFile});
        final response =
            await DioClient.dio.post('/users/upload-profile', data: formData);
        final data = response.data?['data'];
        if (data is Map) {
          publicUrl = (data['url'] ?? data['publicUrl'])?.toString();
        }
      }

      if (publicUrl == null || publicUrl.isEmpty) {
        throw Exception('Upload succeeded but failed to retrieve image URL.');
      }

      try {
        await DioClient.dio
            .put('/users/${user.id}', data: {'profile_photo': publicUrl});
      } catch (_) {
        await DioClient.dio
            .patch('/auth/me', data: {'profile_photo': publicUrl});
      }

      if (!mounted) return;
      context.read<AuthBloc>().add(AuthCheckStatus());
      _showToast('✓ Photo updated');
    } catch (e) {
      var msg = 'Failed to upload photo.';
      if (e is DioException) {
        msg = e.response?.data?['message']?.toString() ?? e.message ?? msg;
      } else {
        msg = e.toString().replaceAll('Exception: ', '');
      }
      _showToast(msg, isError: true);
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _removePhoto(UserModel user) async {
    final confirm = await CRMDialogs.showDeleteConfirmation(
      context,
      title: 'Remove Profile Photo',
      content: 'Remove your profile picture and restore the default avatar?',
    );
    if (confirm != true) return;

    setState(() => _isUploadingPhoto = true);
    try {
      try {
        await DioClient.dio
            .put('/users/${user.id}', data: {'profile_photo': null});
      } catch (_) {
        await DioClient.dio.patch('/auth/me', data: {'profile_photo': null});
      }
      if (!mounted) return;
      context.read<AuthBloc>().add(AuthCheckStatus());
      _showToast('Photo removed');
    } catch (_) {
      _showToast('Failed to remove profile photo.', isError: true);
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _saveProfile(UserModel user) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final nextName = _fullNameController.text.trim();
    final nextMobile = _mobileController.text.trim();

    setState(() => _isSaving = true);
    try {
      if (widget.onSaveProfile != null) {
        await widget.onSaveProfile!(nextName, nextMobile);
        if (_localUserOverride != null) {
          _localUserOverride = _localUserOverride!.copyWith(
            fullName: nextName,
            mobile: nextMobile,
          );
        }
      } else {
        try {
          await DioClient.dio.put(
            '/users/${user.id}',
            data: {'full_name': nextName, 'mobile': nextMobile},
          );
        } catch (_) {
          await DioClient.dio.patch(
            '/auth/me',
            data: {'fullName': nextName, 'mobile': nextMobile},
          );
        }
        if (mounted) {
          context.read<AuthBloc>().add(AuthCheckStatus());
        }
      }
      _showToast('✓ Profile saved');
    } catch (e) {
      var msg = 'Failed to save profile.';
      if (e is DioException) {
        msg = e.response?.data?['message']?.toString() ?? e.message ?? msg;
      }
      _showToast(msg, isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _handlePasswordAction(UserModel user) async {
    await _handleSettingsPasswordFlow(
      context: context,
      user: user,
      hasPendingRequest: _hasPendingPasswordRequest,
      onChangePassword: widget.onChangePassword ??
          (pass) => _authService.changeOwnPassword(password: pass),
      onRequestPasswordChange: widget.onRequestPasswordChange ??
          (reason) => _authService.submitPasswordChangeRequest(reason: reason),
      onRequestSubmitted: () {
        if (mounted) setState(() => _hasPendingPasswordRequest = true);
        _showToast('Password change request sent to your administrator.');
      },
      onPasswordUpdated: () => _showToast('✓ Password changed'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final UserModel? user;
    if (_localUserOverride != null) {
      user = _localUserOverride;
    } else {
      final authState = context.watch<AuthBloc>().state;
      user = authState is Authenticated ? authState.user : null;
    }

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }
    _syncUser(user);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roleLower = user.role.toLowerCase();
    final isEmployeeManaged = roleLower == 'sales' || roleLower == 'telecaller';
    final canEditName = _canEditField('page.settings.profile.name');
    final canEditMobile = _canEditField('page.settings.profile.mobile');
    final roleDisplay = user.role.isNotEmpty ? '${user.role} · PropKart' : 'Member · PropKart';
    final orgName = (user.organizationName?.trim().isNotEmpty == true)
        ? user.organizationName!.trim()
        : 'PropKart';
    final initials = user.fullName.trim().isNotEmpty
        ? user.fullName.trim()[0].toUpperCase()
        : (user.email.isNotEmpty ? user.email[0].toUpperCase() : 'U');
    final hasPhoto = user.profilePhoto != null && user.profilePhoto!.isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // .st-cover + .st-prof overlapping avatar & header info
            Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 76,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0E3B33) : const Color(0xFF065F46),
                      gradient: isDark
                          ? const LinearGradient(
                              colors: [Color(0xFF0E3B33), Color(0xFF0F2D3F)],
                            )
                          : null,
                    ),
                    child: CustomPaint(
                      painter: _CoverPatternPainter(),
                      size: const Size(double.infinity, 76),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 38, 18, 16),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 480;
                      final avatar = Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF047857),
                          border: Border.all(
                            color: isDark ? AppShellTokens.surface(true) : Colors.white,
                            width: 4,
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        alignment: Alignment.center,
                        child: hasPhoto
                            ? Image.network(
                                user!.profilePhoto!,
                                fit: BoxFit.cover,
                                width: 88,
                                height: 88,
                                errorBuilder: (_, _, _) => Text(
                                  initials,
                                  style: AppShellTokens.inter(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : Text(
                                initials,
                                style: AppShellTokens.inter(
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                      );

                      final nameCol = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              Text(
                                user!.fullName.isNotEmpty ? user.fullName : user.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppShellTokens.inter(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppShellTokens.textPrimary(isDark),
                                ),
                              ),
                              Container(
                                height: 22,
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppShellTokens.emeraldBgDark2
                                      : AppShellTokens.emeraldBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: Text(
                                    user.role.isNotEmpty ? user.role : 'Member',
                                    style: AppShellTokens.inter(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppShellTokens.emeraldLightText
                                          : AppShellTokens.emerald,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppShellTokens.inter(
                              fontSize: 12.5,
                              color: AppShellTokens.textMuted(isDark),
                            ),
                          ),
                        ],
                      );

                      final photoButtons = Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _SettingsSmallButton(
                            label: _isUploadingPhoto ? 'Uploading…' : 'Change photo',
                            onTap: _isUploadingPhoto
                                ? null
                                : () => _pickAndUploadPhoto(user!),
                          ),
                          if (hasPhoto && widget.overrideUser == null)
                            _SettingsSmallButton(
                              label: 'Remove',
                              foregroundColor: isDark
                                  ? AppShellTokens.dangerLightText
                                  : AppShellTokens.danger,
                              onTap: _isUploadingPhoto
                                  ? null
                                  : () => _removePhoto(user!),
                            ),
                        ],
                      );

                      if (narrow) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            avatar,
                            const SizedBox(height: 10),
                            nameCol,
                            const SizedBox(height: 10),
                            photoButtons,
                          ],
                        );
                      }

                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          avatar,
                          const SizedBox(width: 16),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: nameCol,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: photoButtons,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),

            // .st-form (2-column fields; Email & Role locked read-only)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final oneCol = constraints.maxWidth < 560;
                  final nameField = _SettingsInputBox(
                    label: 'Full name',
                    controller: _fullNameController,
                    readOnly: !canEditName,
                    hint: 'Enter full name',
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'Full name is required' : null,
                  );
                  final emailField = _SettingsLockedBox(
                    label: 'Email',
                    value: user!.email,
                    hintNote: 'Managed by $orgName support',
                  );
                  final mobileField = _SettingsInputBox(
                    label: 'Mobile',
                    controller: _mobileController,
                    readOnly: !canEditMobile,
                    hint: 'Add a mobile number',
                    keyboardType: TextInputType.phone,
                  );
                  final roleField = _SettingsLockedBox(
                    label: 'Role',
                    value: roleDisplay,
                  );

                  if (oneCol) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        nameField,
                        const SizedBox(height: 11),
                        emailField,
                        const SizedBox(height: 11),
                        mobileField,
                        const SizedBox(height: 11),
                        roleField,
                      ],
                    );
                  }

                  return Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: nameField),
                          const SizedBox(width: 11),
                          Expanded(child: emailField),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: mobileField),
                          const SizedBox(width: 11),
                          Expanded(child: roleField),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),

            // .st-row (Password & sign-in)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: _SettingsActionRow(
                icon: Icons.lock_outline_rounded,
                title: 'Password & sign-in',
                subtitle: isEmployeeManaged
                    ? (_hasPendingPasswordRequest
                        ? 'Password change request pending administrator approval · auto-logout $_autoLogoutHours hours'
                        : 'Managed by your Admin · sessions log out after $_autoLogoutHours hours')
                    : 'Sessions log out automatically after $_autoLogoutHours hours',
                linkLabel: (!isEmployeeManaged && widget.onOpenSecuritySection != null)
                    ? 'Manage in Security & sessions'
                    : null,
                onLinkTap: widget.onOpenSecuritySection,
                actionLabel: isEmployeeManaged
                    ? (_hasPendingPasswordRequest ? 'Pending approval' : 'Request password change')
                    : 'Change password',
                actionForegroundColor: isEmployeeManaged && _hasPendingPasswordRequest
                    ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706))
                    : null,
                onAction: () => _handlePasswordAction(user!),
              ),
            ),

            // .st-act
            Padding(
              padding: const EdgeInsets.all(18),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  _SettingsButton(
                    label: 'Cancel',
                    onTap: _isSaving
                        ? null
                        : () {
                            _fullNameController.text = user!.fullName;
                            _mobileController.text = user.mobile ?? '';
                            _formKey.currentState?.validate();
                          },
                  ),
                  _SettingsButton(
                    label: _isSaving ? 'Saving…' : 'Save profile',
                    primary: true,
                    onTap: (_isSaving || (!canEditName && !canEditMobile))
                        ? null
                        : () => _saveProfile(user!),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Settings -> Security & sessions section matching `settings.html#security`:
/// - Admin / Super Admin: Change password, Auto-logout after, employee password rotation,
///   Signed-in devices, Log out all other devices, Save.
/// - Sales / Telecaller: Password change request send option ONLY + Log out all other devices.
class SettingsSecuritySection extends StatefulWidget {
  final UserModel? overrideUser;
  final int? overrideAutoLogoutHours;
  final bool initialHasPendingPasswordRequest;
  final Future<void> Function(String newPassword)? onChangePassword;
  final Future<void> Function(String? reason)? onRequestPasswordChange;
  final Future<void> Function()? onSignOutOthers;
  final Future<void> Function(int hours)? onSaveAutoLogoutHours;

  const SettingsSecuritySection({
    super.key,
    this.overrideUser,
    this.overrideAutoLogoutHours,
    this.initialHasPendingPasswordRequest = false,
    this.onChangePassword,
    this.onRequestPasswordChange,
    this.onSignOutOthers,
    this.onSaveAutoLogoutHours,
  });

  @override
  State<SettingsSecuritySection> createState() => _SettingsSecuritySectionState();
}

class _SettingsSecuritySectionState extends State<SettingsSecuritySection> {
  final AuthService _authService = AuthService();

  int _autoLogoutHours = 8;
  bool _hasPendingPasswordRequest = false;
  bool _isLoggingOutOthers = false;
  bool _signedOutOthersDone = false;
  bool _isSavingSecurity = false;
  String? _lastUserId;

  @override
  void initState() {
    super.initState();
    _autoLogoutHours = widget.overrideAutoLogoutHours ?? 8;
    _hasPendingPasswordRequest = widget.initialHasPendingPasswordRequest;
    if (widget.overrideUser == null && widget.overrideAutoLogoutHours == null) {
      _loadAutoLogoutHours();
    }
  }

  Future<void> _loadAutoLogoutHours() async {
    try {
      final local = await SecureStorage().getSessionExpirationHours();
      if (mounted && {4, 8, 12, 24}.contains(local)) {
        setState(() => _autoLogoutHours = local);
      }
      final roleLower = RoleGuard.currentUser?.role.toLowerCase() ?? '';
      if (roleLower == 'admin' || roleLower == 'super admin') {
        final res = await DioClient.dio.get(ApiConstants.adminTokenExpiration);
        final data = res.data is Map ? res.data['data'] ?? res.data : null;
        final serverHours = data is Map
            ? int.tryParse(data['hours']?.toString() ?? '') ??
                int.tryParse(data['tokenExpirationHours']?.toString() ?? '')
            : null;
        if (mounted && serverHours != null && {4, 8, 12, 24}.contains(serverHours)) {
          setState(() => _autoLogoutHours = serverHours);
          await SecureStorage().saveSessionExpirationHours(serverHours);
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchPasswordRequestStatus() async {
    try {
      final res = await _authService.getPasswordChangeRequestStatus();
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
      if (mounted) {
        setState(() => _hasPendingPasswordRequest = data['hasPending'] == true);
      }
    } catch (_) {}
  }

  void _syncUser(UserModel user) {
    if (_lastUserId == user.id) return;
    _lastUserId = user.id;
    final roleLower = user.role.toLowerCase();
    if (widget.overrideUser == null && (roleLower == 'sales' || roleLower == 'telecaller')) {
      _fetchPasswordRequestStatus();
    }
  }

  void _showToast(String message, {bool isError = false}) {
    if (!mounted) return;
    final text = message.startsWith('✓') || message.startsWith('⏳') || isError
        ? message
        : '✓ $message';
    showSettingsToast(context, text);
  }

  Future<void> _handlePasswordAction(UserModel user) async {
    await _handleSettingsPasswordFlow(
      context: context,
      user: user,
      hasPendingRequest: _hasPendingPasswordRequest,
      onChangePassword: widget.onChangePassword ??
          (pass) => _authService.changeOwnPassword(password: pass),
      onRequestPasswordChange: widget.onRequestPasswordChange ??
          (reason) => _authService.submitPasswordChangeRequest(reason: reason),
      onRequestSubmitted: () {
        if (mounted) setState(() => _hasPendingPasswordRequest = true);
        _showToast('Password change request sent to your administrator.');
      },
      onPasswordUpdated: () => _showToast('✓ Password changed'),
    );
  }

  Future<void> _handleSignOutOthers() async {
    setState(() => _isLoggingOutOthers = true);
    try {
      if (widget.onSignOutOthers != null) {
        await widget.onSignOutOthers!();
      } else {
        await AuthRepository().logoutOthers();
      }
      if (!mounted) return;
      setState(() => _signedOutOthersDone = true);
      _showToast('✓ All other devices logged out');
    } catch (e) {
      _showToast(
        e.toString().replaceAll('Exception: ', ''),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _isLoggingOutOthers = false);
    }
  }

  Future<void> _saveSecuritySettings() async {
    setState(() => _isSavingSecurity = true);
    try {
      if (widget.onSaveAutoLogoutHours != null) {
        await widget.onSaveAutoLogoutHours!(_autoLogoutHours);
      } else {
        await DioClient.dio.post(
          ApiConstants.adminTokenExpiration,
          data: {'hours': _autoLogoutHours},
        );
        await SecureStorage().saveSessionExpirationHours(_autoLogoutHours);
      }
      _showToast('✓ Security settings saved');
    } catch (e) {
      var msg = 'Failed to save security settings.';
      if (e is DioException) {
        msg = e.response?.data?['message']?.toString() ?? e.message ?? msg;
      }
      _showToast(msg, isError: true);
    } finally {
      if (mounted) setState(() => _isSavingSecurity = false);
    }
  }

  String get _currentDeviceLabel {
    if (kIsWeb) return 'Web browser · PropKart Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'PropKart Android app',
      TargetPlatform.iOS => 'PropKart iOS app',
      TargetPlatform.windows => 'PropKart Desktop · Windows',
      TargetPlatform.macOS => 'PropKart Desktop · macOS',
      _ => 'Active session',
    };
  }

  @override
  Widget build(BuildContext context) {
    final UserModel? user;
    if (widget.overrideUser != null) {
      user = widget.overrideUser;
    } else {
      final authState = context.watch<AuthBloc>().state;
      user = authState is Authenticated ? authState.user : null;
    }

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }
    _syncUser(user);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final roleLower = user.role.toLowerCase();
    final isAdminOrSuper = roleLower == 'admin' || roleLower == 'super admin';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top row:
          // - Admin / Super Admin -> 2-column grid: [Password (left)] + [Auto-logout after (right)]
          // - Sales / Telecaller  -> ONLY Password change request option
          if (isAdminOrSuper)
            LayoutBuilder(
              builder: (context, constraints) {
                final oneCol = constraints.maxWidth < 640;
                final passwordCard = _SettingsActionRow(
                  icon: Icons.lock_outline_rounded,
                  title: 'Password',
                  subtitle: 'Manage sign-in password',
                  actionLabel: 'Change password',
                  onAction: () => _handlePasswordAction(user!),
                );
                final autoLogoutDd = _SettingsDropdownField<int>(
                  label: 'Auto-logout after',
                  value: _autoLogoutHours,
                  borderRadius: 11,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  options: const [
                    _SettingsDdOption(value: 4, label: '4 hours'),
                    _SettingsDdOption(value: 8, label: '8 hours'),
                    _SettingsDdOption(value: 12, label: '12 hours'),
                    _SettingsDdOption(value: 24, label: '24 hours'),
                  ],
                  onChanged: (v) => setState(() => _autoLogoutHours = v),
                );

                if (oneCol) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      passwordCard,
                      const SizedBox(height: 12),
                      autoLogoutDd,
                    ],
                  );
                }

                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 60),
                        child: passwordCard,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 60),
                        child: autoLogoutDd,
                      ),
                    ),
                  ],
                );
              },
            )
          else
            _SettingsActionRow(
              icon: Icons.lock_outline_rounded,
              title: 'Password change request',
              subtitle: _hasPendingPasswordRequest
                  ? 'Your password change request is pending approval by your Admin'
                  : 'Request your Admin to update your sign-in password',
              actionLabel: _hasPendingPasswordRequest
                  ? 'Pending approval'
                  : 'Request password change',
              actionForegroundColor: _hasPendingPasswordRequest
                  ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706))
                  : null,
              onAction: () => _handlePasswordAction(user!),
            ),

          const SizedBox(height: 14),
          Text(
            'Signed-in devices',
            style: AppShellTokens.inter(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppShellTokens.textPrimary(isDark),
            ),
          ),
          const SizedBox(height: 8),

          // Active current session row (.st-dev)
          _SettingsDeviceRow(
            icon: kIsWeb ? Icons.laptop_mac_rounded : Icons.smartphone_rounded,
            deviceTitle: _currentDeviceLabel,
            subtitle: '${user.email} · active now',
            isCurrentDevice: true,
          ),

          const SizedBox(height: 14),
          // Actions (.st-act): Log out all other devices (ALL roles) + Save (Admin/SuperAdmin)
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              _SettingsButton(
                label: _isLoggingOutOthers
                    ? 'Logging out…'
                    : (_signedOutOthersDone
                        ? 'All other devices logged out ✓'
                        : 'Log out all other devices'),
                foregroundColor: _signedOutOthersDone
                    ? (isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald)
                    : null,
                onTap: _isLoggingOutOthers ? null : _handleSignOutOthers,
              ),
              if (isAdminOrSuper)
                _SettingsButton(
                  label: _isSavingSecurity ? 'Saving…' : 'Save',
                  primary: true,
                  onTap: _isSavingSecurity ? null : _saveSecuritySettings,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Password dialogs (preserving role-gated admin update vs employee request)
// ---------------------------------------------------------------------------

Future<void> _handleSettingsPasswordFlow({
  required BuildContext context,
  required UserModel user,
  required bool hasPendingRequest,
  required Future<void> Function(String newPassword) onChangePassword,
  required Future<void> Function(String? reason) onRequestPasswordChange,
  required VoidCallback onRequestSubmitted,
  required VoidCallback onPasswordUpdated,
}) async {
  final roleLower = user.role.toLowerCase();
  final isEmployeeManaged = roleLower == 'sales' || roleLower == 'telecaller';

  if (isEmployeeManaged) {
    if (hasPendingRequest) {
      await showDialog<void>(
        context: context,
        builder: (dialogCtx) {
          final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
          return AlertDialog(
            backgroundColor: isDark
                ? AppShellTokens.darkPopoverSurface
                : AppShellTokens.lightSurface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: Text(
              'Password Request Pending',
              style: AppShellTokens.inter(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            content: Text(
              'A password change request is already pending for your account. Your administrator has been notified and will update your password shortly.',
              style: AppShellTokens.inter(
                fontSize: 13,
                color: AppShellTokens.textSecondary(isDark),
              ),
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppShellTokens.emerald,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(dialogCtx).pop(),
                child: const Text('OK'),
              ),
            ],
          );
        },
      );
      return;
    }

    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _SettingsRequestPasswordDialog(
        email: user.email,
        onSubmit: onRequestPasswordChange,
      ),
    );
    if (submitted == true) {
      onRequestSubmitted();
    }
    return;
  }

  final updated = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SettingsChangePasswordDialog(
      email: user.email,
      onSubmit: onChangePassword,
    ),
  );
  if (updated == true) {
    onPasswordUpdated();
  }
}

class _SettingsChangePasswordDialog extends StatefulWidget {
  final String email;
  final Future<void> Function(String password) onSubmit;

  const _SettingsChangePasswordDialog({
    required this.email,
    required this.onSubmit,
  });

  @override
  State<_SettingsChangePasswordDialog> createState() =>
      _SettingsChangePasswordDialogState();
}

class _SettingsChangePasswordDialogState
    extends State<_SettingsChangePasswordDialog> {
  final TextEditingController _newController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark
          ? AppShellTokens.darkPopoverSurface
          : AppShellTokens.lightSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(
        'Change password',
        style: AppShellTokens.inter(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppShellTokens.textPrimary(isDark),
        ),
      ),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Update the password for ${widget.email}. At least 8 characters with letters and a number.',
                style: AppShellTokens.inter(
                  fontSize: 12.5,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'New password',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Confirm new password',
                  errorText: _error,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppShellTokens.emerald,
            foregroundColor: Colors.white,
          ),
          onPressed: _saving
              ? null
              : () async {
                  final pass = _newController.text;
                  final confirm = _confirmController.text;
                  if (pass.length < 8 ||
                      !RegExp(r'[A-Za-z]').hasMatch(pass) ||
                      !RegExp(r'\d').hasMatch(pass)) {
                    setState(() =>
                        _error = 'Needs 8+ characters with letters and numbers');
                    return;
                  }
                  if (pass != confirm) {
                    setState(() => _error = 'Passwords do not match');
                    return;
                  }
                  setState(() {
                    _saving = true;
                    _error = null;
                  });
                  try {
                    final nav = Navigator.of(context);
                    await widget.onSubmit(pass);
                    if (mounted) nav.pop(true);
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _saving = false;
                        _error = e.toString().replaceAll('Exception: ', '');
                      });
                    }
                  }
                },
          child: const Text('Update password'),
        ),
      ],
    );
  }
}

class _SettingsRequestPasswordDialog extends StatefulWidget {
  final String email;
  final Future<void> Function(String? reason) onSubmit;

  const _SettingsRequestPasswordDialog({
    required this.email,
    required this.onSubmit,
  });

  @override
  State<_SettingsRequestPasswordDialog> createState() =>
      _SettingsRequestPasswordDialogState();
}

class _SettingsRequestPasswordDialogState
    extends State<_SettingsRequestPasswordDialog> {
  final TextEditingController _reasonController = TextEditingController();
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AlertDialog(
      backgroundColor: isDark
          ? AppShellTokens.darkPopoverSurface
          : AppShellTokens.lightSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      title: Text(
        'Request password change',
        style: AppShellTokens.inter(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: AppShellTokens.textPrimary(isDark),
        ),
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Password updates for your role are managed by your Administrator. Submit a request for ${widget.email}.',
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reasonController,
                maxLines: 3,
                maxLength: 240,
                decoration: InputDecoration(
                  labelText: 'Reason (optional)',
                  hintText: 'e.g., Rotating account credentials',
                  errorText: _error,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppShellTokens.emerald,
            foregroundColor: Colors.white,
          ),
          onPressed: _submitting
              ? null
              : () async {
                  setState(() {
                    _submitting = true;
                    _error = null;
                  });
                  try {
                    final nav = Navigator.of(context);
                    final reason = _reasonController.text.trim();
                    await widget.onSubmit(reason.isEmpty ? null : reason);
                    if (mounted) nav.pop(true);
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _submitting = false;
                        _error = e.toString().replaceAll('Exception: ', '');
                      });
                    }
                  }
                },
          child: const Text('Send Request'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Internal UI primitives matching settings.html & assets/dropdown.css
// ---------------------------------------------------------------------------

class _SettingsInputBox extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final bool readOnly;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _SettingsInputBox({
    required this.label,
    required this.controller,
    required this.hint,
    this.readOnly = false,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = AppShellTokens.border(isDark);
    final fill = readOnly
        ? (isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg)
        : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface);

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                label,
                style: AppShellTokens.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
              if (readOnly) ...[
                const SizedBox(width: 5),
                Icon(Icons.lock_outline_rounded, size: 11, color: AppShellTokens.textMuted(isDark)),
              ],
            ],
          ),
          const SizedBox(height: 2),
          TextFormField(
            controller: controller,
            readOnly: readOnly,
            keyboardType: keyboardType,
            validator: validator,
            style: AppShellTokens.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: readOnly
                  ? AppShellTokens.textSecondary(isDark)
                  : AppShellTokens.textPrimary(isDark),
            ),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: AppShellTokens.inter(
                fontSize: 13.5,
                color: AppShellTokens.textMuted(isDark),
              ),
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsLockedBox extends StatelessWidget {
  final String label;
  final String value;
  final String? hintNote;

  const _SettingsLockedBox({
    required this.label,
    required this.value,
    this.hintNote,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: isDark ? AppShellTokens.darkInputFill : AppShellTokens.lightBg,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppShellTokens.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppShellTokens.textMuted(isDark),
                  ),
                ),
              ),
              Icon(Icons.lock_outline_rounded, size: 12, color: AppShellTokens.textMuted(isDark)),
              const SizedBox(width: 3),
              Text(
                'Locked',
                style: AppShellTokens.inter(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppShellTokens.inter(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppShellTokens.textPrimary(isDark),
            ),
          ),
          if (hintNote != null) ...[
            const SizedBox(height: 1),
            Text(
              hintNote!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppShellTokens.inter(
                fontSize: 10.5,
                color: AppShellTokens.textMuted(isDark),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? linkLabel;
  final VoidCallback? onLinkTap;
  final String actionLabel;
  final Color? actionForegroundColor;
  final VoidCallback onAction;

  const _SettingsActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.linkLabel,
    this.onLinkTap,
    required this.actionLabel,
    this.actionForegroundColor,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final violetBg = isDark ? const Color(0xFF221F45) : const Color(0xFFF5F3FF);
    final violetFg = isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED);
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;

    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 300;
        final iconBox = Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: violetBg,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 17, color: violetFg),
        );

        final textBlock = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppShellTokens.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppShellTokens.textPrimary(isDark),
              ),
            ),
            const SizedBox(height: 1),
            Text.rich(
              TextSpan(
                style: AppShellTokens.inter(
                  fontSize: 12,
                  color: AppShellTokens.textMuted(isDark),
                ),
                children: [
                  TextSpan(text: subtitle),
                  if (linkLabel != null && onLinkTap != null) ...[
                    const TextSpan(text: ' · '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: GestureDetector(
                        onTap: onLinkTap,
                        child: Text(
                          linkLabel!,
                          style: AppShellTokens.inter(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: green,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        );

        final btn = _SettingsSmallButton(
          label: actionLabel,
          foregroundColor: actionForegroundColor,
          onTap: onAction,
        );

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        iconBox,
                        const SizedBox(width: 12),
                        Expanded(child: textBlock),
                      ],
                    ),
                    const SizedBox(height: 10),
                    btn,
                  ],
                )
              : Row(
                  children: [
                    iconBox,
                    const SizedBox(width: 12),
                    Expanded(child: textBlock),
                    const SizedBox(width: 12),
                    btn,
                  ],
                ),
        );
      },
    );
  }
}

class _SettingsDeviceRow extends StatelessWidget {
  final IconData icon;
  final String deviceTitle;
  final String subtitle;
  final bool isCurrentDevice;

  const _SettingsDeviceRow({
    required this.icon,
    required this.deviceTitle,
    required this.subtitle,
    this.isCurrentDevice = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final violetBg = isDark ? const Color(0xFF221F45) : const Color(0xFFF5F3FF);
    final violetFg = isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: AppShellTokens.border(isDark)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: violetBg,
              borderRadius: BorderRadius.circular(9),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: violetFg),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      deviceTitle,
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                    if (isCurrentDevice)
                      Container(
                        height: 20,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppShellTokens.emeraldBgDark2
                              : AppShellTokens.emeraldBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            'This device',
                            style: AppShellTokens.inter(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppShellTokens.emeraldLightText
                                  : AppShellTokens.emerald,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 12,
                    color: AppShellTokens.textMuted(isDark),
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

class _SettingsDdOption<T> {
  final T value;
  final String label;

  const _SettingsDdOption({required this.value, required this.label});
}

/// Custom animated `.fld.sel` + `.pkd-pop` dropdown matching `settings.html` and `dropdown.css`.
class _SettingsDropdownField<T> extends StatefulWidget {
  final String label;
  final T value;
  final List<_SettingsDdOption<T>> options;
  final ValueChanged<T> onChanged;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const _SettingsDropdownField({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.borderRadius = 9,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 8),
  });

  @override
  State<_SettingsDropdownField<T>> createState() =>
      _SettingsDropdownFieldState<T>();
}

class _SettingsDropdownFieldState<T> extends State<_SettingsDropdownField<T>>
    with SingleTickerProviderStateMixin {
  late final AnimationController _menuController;
  OverlayEntry? _overlayEntry;
  bool _hovered = false;
  bool _isOpen = false;
  bool _openUpward = false;

  @override
  void initState() {
    super.initState();
    _menuController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 140),
      reverseDuration: const Duration(milliseconds: 110),
    );
  }

  @override
  void dispose() {
    _removeOverlayImmediate();
    _menuController.dispose();
    super.dispose();
  }

  void _removeOverlayImmediate() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  void _toggle() {
    if (_isOpen) {
      _close();
    } else {
      _open();
    }
  }

  void _open() {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final box = context.findRenderObject() as RenderBox?;
    if (overlay == null || box == null || !box.attached) return;

    final offset = box.localToGlobal(Offset.zero);
    final size = box.size;
    final screen = MediaQuery.sizeOf(context);
    final estHeight = 14.0 + widget.options.length * 36.0;
    final below = screen.height - (offset.dy + size.height) - 12;
    final above = offset.dy - 12;
    final openUpward = below < estHeight && above > below;
    final menuWidth = math.max(size.width, 160.0).clamp(0.0, screen.width - 16.0).toDouble();
    final maxLeft = math.max(8.0, screen.width - menuWidth - 8.0);
    final left = offset.dx.clamp(8.0, maxLeft).toDouble();

    setState(() {
      _isOpen = true;
      _openUpward = openUpward;
    });

    _overlayEntry = OverlayEntry(
      builder: (_) {
        final curved = CurvedAnimation(
          parent: _menuController,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeIn,
        );
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final popBg = isDark ? const Color(0xFF131B33) : AppShellTokens.lightSurface;
        final popBorder = isDark ? const Color(0xFF24304F) : AppShellTokens.lightLine;

        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _close,
              ),
            ),
            Positioned(
              left: left,
              top: openUpward ? null : offset.dy + size.height + 6,
              bottom: openUpward ? (screen.height - offset.dy + 6) : null,
              width: menuWidth,
              child: AnimatedBuilder(
                animation: curved,
                builder: (_, child) {
                  final v = curved.value;
                  return FadeTransition(
                    opacity: curved,
                    child: Transform.translate(
                      offset: Offset(0, (1 - v) * (openUpward ? 4.0 : -4.0)),
                      child: Transform.scale(
                        scale: 0.98 + (0.02 * v),
                        alignment: openUpward ? Alignment.bottomCenter : Alignment.topCenter,
                        child: child,
                      ),
                    ),
                  );
                },
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: popBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: popBorder),
                      boxShadow: const [
                        BoxShadow(
                          color: Color.fromRGBO(15, 23, 42, 0.28),
                          blurRadius: 44,
                          spreadRadius: -12,
                          offset: Offset(0, 18),
                        ),
                        BoxShadow(
                          color: Color.fromRGBO(15, 23, 42, 0.06),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < widget.options.length; i++) ...[
                          if (i > 0) const SizedBox(height: 1),
                          _SettingsDdOptionRow(
                            label: widget.options[i].label,
                            selected: widget.options[i].value == widget.value,
                            onTap: () {
                              _close();
                              widget.onChanged(widget.options[i].value);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    overlay.insert(_overlayEntry!);
    _menuController.forward(from: 0);
  }

  Future<void> _close() async {
    if (!_isOpen) return;
    if (mounted) setState(() => _isOpen = false);
    await _menuController.reverse();
    _removeOverlayImmediate();
  }

  String get _selectedLabel {
    for (final opt in widget.options) {
      if (opt.value == widget.value) return opt.label;
    }
    return widget.options.isNotEmpty ? widget.options.first.label : '';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final focusHalo = isDark ? AppShellTokens.emeraldBgDark2 : AppShellTokens.emeraldBg;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _toggle,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: widget.padding,
          decoration: BoxDecoration(
            color: isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface,
            borderRadius: BorderRadius.circular(widget.borderRadius),
            border: Border.all(
              color: _isOpen
                  ? AppShellTokens.emerald2
                  : (_hovered
                      ? (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1))
                      : AppShellTokens.border(isDark)),
            ),
            boxShadow: _isOpen
                ? [BoxShadow(color: focusHalo, blurRadius: 0, spreadRadius: 3)]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppShellTokens.inter(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppShellTokens.textMuted(isDark),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _selectedLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppShellTokens.inter(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppShellTokens.textPrimary(isDark),
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _isOpen ? (_openUpward ? -0.5 : 0.5) : 0.0,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: _isOpen ? green : AppShellTokens.textMuted(isDark),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsDdOptionRow extends StatefulWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SettingsDdOptionRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  State<_SettingsDdOptionRow> createState() => _SettingsDdOptionRowState();
}

class _SettingsDdOptionRowState extends State<_SettingsDdOptionRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final green = isDark ? AppShellTokens.emeraldLightText : AppShellTokens.emerald;
    final greenBg = isDark ? AppShellTokens.emeraldBgDark2 : AppShellTokens.emeraldBg;
    final hoverNeutral = isDark ? const Color(0xFF1C2644) : AppShellTokens.lightBg;

    final bg = widget.selected
        ? greenBg
        : (_hovered ? hoverNeutral : Colors.transparent);
    final fg = widget.selected
        ? green
        : (_hovered ? AppShellTokens.textPrimary(isDark) : AppShellTokens.textSecondary(isDark));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 100),
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              if (widget.selected) ...[
                const SizedBox(width: 8),
                Icon(Icons.check_rounded, size: 15, color: green),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSmallButton extends StatefulWidget {
  final String label;
  final Color? foregroundColor;
  final VoidCallback? onTap;

  const _SettingsSmallButton({
    required this.label,
    this.foregroundColor,
    required this.onTap,
  });

  @override
  State<_SettingsSmallButton> createState() => _SettingsSmallButtonState();
}

class _SettingsSmallButtonState extends State<_SettingsSmallButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disabled = widget.onTap == null;
    final fg = widget.foregroundColor ?? AppShellTokens.textPrimary(isDark);

    return MouseRegion(
      cursor: disabled ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: _hovered && !disabled
                ? (isDark ? const Color(0xFF1E293B) : AppShellTokens.lightBg)
                : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: AppShellTokens.border(isDark)),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              style: AppShellTokens.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsButton extends StatefulWidget {
  final String label;
  final bool primary;
  final Color? foregroundColor;
  final VoidCallback? onTap;

  const _SettingsButton({
    required this.label,
    this.primary = false,
    this.foregroundColor,
    required this.onTap,
  });

  @override
  State<_SettingsButton> createState() => _SettingsButtonState();
}

class _SettingsButtonState extends State<_SettingsButton> {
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
            : (isDark ? AppShellTokens.surface(true) : AppShellTokens.lightSurface));
    final fg = widget.primary
        ? Colors.white
        : (widget.foregroundColor ?? AppShellTokens.textPrimary(isDark));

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

class _CoverPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    const step = 30.0;
    final startX = math.max(0.0, size.width - 250);
    for (var x = startX; x <= size.width + 60; x += step) {
      canvas.drawLine(Offset(x, size.height), Offset(x + 60, 0), paint);
      canvas.drawLine(Offset(x - 30, 0), Offset(x + 30, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
