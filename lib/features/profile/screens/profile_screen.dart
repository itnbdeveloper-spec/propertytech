import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/cloudinary_uploader.dart';
import '../../../core/api/dio_client.dart';
import '../../../core/design_system/tokens/app_colors.dart';
import '../../../core/design_system/tokens/app_shell_tokens.dart';
import '../../../core/design_system/widgets/dialogs.dart';
import '../../../core/security/role_guard.dart';
import '../../../core/storage/secure_storage.dart';
import '../../../core/utils/dates.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/models/user_model.dart';
import '../../auth/repository/auth_repository.dart';
import '../../auth/services/auth_service.dart';
import '../widgets/profile_hero_card.dart';
import '../widgets/profile_personal_details_card.dart';
import '../widgets/profile_security_card.dart';
import '../widgets/profile_sidebar_cards.dart';

/// Complete My Profile screen (`/profile`) matching `profile.html`,
/// `assets/pages.css`, and `assets/dark-fix.css` while preserving all
/// PropKart auth, photo upload, RBAC, MFA, and session behaviors.
class ProfileScreen extends StatefulWidget {
  final UserModel? overrideUser;
  final String? overrideAdminName;
  final String? overrideAdminEmail;
  final String? overrideAdminRole;
  final int? overrideSessionHours;
  final Future<void> Function(String fullName, String mobile)? onSaveProfile;
  final Future<String?> Function()? onUploadPhoto;
  final Future<void> Function()? onRemovePhoto;
  final Future<({String secret, String otpauthUrl})> Function()?
      onStartMfaSetup;
  final Future<void> Function(String code)? onConfirmMfa;
  final Future<void> Function(String password)? onDisableMfa;
  final Future<void> Function(String newPassword)? onChangePassword;
  final Future<void> Function(String? reason)? onRequestPasswordChange;
  final bool initialHasPendingPasswordRequest;
  final Future<void> Function()? onSignOutOthers;
  final VoidCallback? onLogout;
  final ValueChanged<String>? onNavigateRoute;
  final bool Function(String action)? canAction;

  const ProfileScreen({
    super.key,
    this.overrideUser,
    this.overrideAdminName,
    this.overrideAdminEmail,
    this.overrideAdminRole,
    this.overrideSessionHours,
    this.onSaveProfile,
    this.onUploadPhoto,
    this.onRemovePhoto,
    this.onStartMfaSetup,
    this.onConfirmMfa,
    this.onDisableMfa,
    this.onChangePassword,
    this.onRequestPasswordChange,
    this.initialHasPendingPasswordRequest = false,
    this.onSignOutOthers,
    this.onLogout,
    this.onNavigateRoute,
    this.canAction,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final GlobalKey _securityCardKey = GlobalKey();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  final FocusNode _mobileFocusNode = FocusNode();
  final AuthService _authService = AuthService();

  late final AnimationController _enterController;

  bool _isUploadingPhoto = false;
  bool _isSavingDetails = false;
  bool _justSaved = false;
  bool _isLoadingAdminInfo = false;

  String? _loadedAdminName;
  String? _loadedAdminEmail;
  String? _loadedAdminRole;
  String? _loadedCreatedAt;
  String? _lastUserId;
  bool _isHealing = false;

  int _autoLogoutHours = 8;
  String? _photoMessage;
  bool _photoMessageIsError = false;
  UserModel? _localUserOverride;

  // Inline 2FA setup state
  bool _showQrPanel = false;
  bool _mfaLoading = false;
  String? _mfaSecret;
  String? _mfaOtpAuthUrl;
  String? _mfaError;
  bool _hasPendingPasswordRequest = false;

  Timer? _savedResetTimer;
  Timer? _photoMsgTimer;

  @override
  void initState() {
    super.initState();
    _enterController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _autoLogoutHours = widget.overrideSessionHours ?? 8;
    _localUserOverride = widget.overrideUser;
    _hasPendingPasswordRequest = widget.initialHasPendingPasswordRequest;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        _enterController.value = 1.0;
      } else {
        _enterController.forward();
      }
      if (widget.overrideSessionHours == null && widget.overrideUser == null) {
        _loadAutoLogoutHours();
      }
    });
  }

  @override
  void dispose() {
    _savedResetTimer?.cancel();
    _photoMsgTimer?.cancel();
    _enterController.dispose();
    _fullNameController.dispose();
    _mobileController.dispose();
    _mobileFocusNode.dispose();
    super.dispose();
  }

  Future<void> _loadAutoLogoutHours() async {
    try {
      final hours = await SecureStorage().getSessionExpirationHours();
      if (mounted && hours != _autoLogoutHours) {
        setState(() => _autoLogoutHours = hours);
      }
    } catch (_) {}
  }

  String _formatCreatedDate(String? rawDate) {
    final dateStr =
        (rawDate != null && rawDate.isNotEmpty) ? rawDate : _loadedCreatedAt;
    return CRMDatesHelper.formatToIST(dateStr);
  }

  void _syncUserData(UserModel user) {
    if (_lastUserId != user.id) {
      _lastUserId = user.id;
      _fullNameController.text = user.fullName;
      _mobileController.text = user.mobile ?? '';

      _loadedAdminName = widget.overrideAdminName ?? user.adminName;
      _loadedAdminEmail = widget.overrideAdminEmail ?? user.adminEmail;
      _loadedAdminRole = widget.overrideAdminRole ?? user.adminRole;
      _loadedCreatedAt = user.createdAt;

      if (widget.overrideUser == null) {
        _fetchUserExtraDetails(user);
        final roleLower = user.role.toLowerCase();
        if (roleLower == 'sales' || roleLower == 'telecaller') {
          _fetchPasswordChangeRequestStatus();
        }
      }
    } else if (widget.overrideUser == null) {
      if (_fullNameController.text != user.fullName && !_isSavingDetails) {
        _fullNameController.text = user.fullName;
      }
      if (_mobileController.text != (user.mobile ?? '') && !_isSavingDetails) {
        _mobileController.text = user.mobile ?? '';
      }
      if (widget.overrideAdminName == null &&
          _loadedAdminName != user.adminName) {
        _loadedAdminName = user.adminName;
      }
      if (widget.overrideAdminEmail == null &&
          _loadedAdminEmail != user.adminEmail) {
        _loadedAdminEmail = user.adminEmail;
      }
      if (widget.overrideAdminRole == null &&
          _loadedAdminRole != user.adminRole) {
        _loadedAdminRole = user.adminRole;
      }
      if (_loadedCreatedAt != user.createdAt) {
        _loadedCreatedAt = user.createdAt;
      }
    }

    if (widget.overrideUser == null) {
      final isEmployee = user.role == 'Sales' || user.role == 'Telecaller';
      final hasSalesOrTelecallerCreator =
          _loadedAdminRole == 'Sales' || _loadedAdminRole == 'Telecaller';
      if (((user.role == 'Admin' && _loadedAdminRole == 'Sales') ||
              (isEmployee && hasSalesOrTelecallerCreator)) &&
          !_isHealing) {
        _isHealing = true;
        _healDatabaseHierarchy(user);
      }
    }
  }

  Future<void> _healDatabaseHierarchy(UserModel user) async {
    try {
      await DioClient.dio.put('/users/${user.id}', data: {'admin_id': null});
      if (mounted) {
        context.read<AuthBloc>().add(AuthCheckStatus());
      }
    } catch (_) {}
  }

  Future<void> _fetchUserExtraDetails(UserModel user) async {
    if (_isLoadingAdminInfo) return;
    setState(() => _isLoadingAdminInfo = true);

    try {
      final meRes = await DioClient.dio.get('/auth/me');
      if (meRes.data != null && meRes.data['data'] != null) {
        final userData = meRes.data['data']['user'] ?? meRes.data['data'];
        if (userData is Map) {
          final serverCreatedAt = userData['created_at']?.toString() ??
              userData['createdAt']?.toString();
          if (serverCreatedAt != null && serverCreatedAt.isNotEmpty) {
            _loadedCreatedAt = serverCreatedAt;
          }
          if (userData['admin'] is Map) {
            final adm = userData['admin'] as Map;
            _loadedAdminName =
                adm['full_name']?.toString() ?? adm['fullName']?.toString();
            _loadedAdminEmail = adm['email']?.toString();
            _loadedAdminRole =
                adm['role']?.toString() ?? adm['roleName']?.toString();
          }
        }
      }
    } catch (_) {}

    try {
      if (_loadedCreatedAt == null || _loadedCreatedAt!.isEmpty) {
        final response = await DioClient.dio.get('/users');
        if (response.data != null && response.data['data'] != null) {
          final usersList = response.data['data']['users'] as List? ?? [];
          final selfMatch = usersList.firstWhere(
            (u) => u['id']?.toString() == user.id,
            orElse: () => null,
          );
          if (selfMatch != null && selfMatch['created_at'] != null) {
            _loadedCreatedAt = selfMatch['created_at']?.toString();
          }
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoadingAdminInfo = false);
    }
  }

  void _setPhotoStatus(String message, {bool isError = false}) {
    _photoMsgTimer?.cancel();
    setState(() {
      _photoMessage = message;
      _photoMessageIsError = isError;
    });
    if (!isError) {
      _photoMsgTimer = Timer(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() => _photoMessage = null);
        }
      });
    }
  }

  Future<void> _pickAndUploadPhoto(UserModel user) async {
    if (widget.onUploadPhoto != null) {
      setState(() => _isUploadingPhoto = true);
      try {
        final url = await widget.onUploadPhoto!();
        if (!mounted) return;
        if (url != null && url.isNotEmpty && _localUserOverride != null) {
          _localUserOverride = _localUserOverride!.copyWith(profilePhoto: url);
        }
        _setPhotoStatus('Photo updated');
      } catch (e) {
        if (mounted) {
          _setPhotoStatus(
            e.toString().replaceAll('Exception: ', ''),
            isError: true,
          );
        }
      } finally {
        if (mounted) setState(() => _isUploadingPhoto = false);
      }
      return;
    }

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
      const allowedExts = {'png', 'jpg', 'jpeg', 'webp'};
      if (!allowedExts.contains(fileExt)) {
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
      final filename = pickedFile.name.isNotEmpty
          ? pickedFile.name
          : 'profile_photo.$fileExt';

      try {
        publicUrl = await CloudinaryUploader.upload(
          bytes: bytes,
          filename: filename,
          mimeType: mimeType,
          resourceType: 'image',
          folder: 'profiles',
          fallbackEndpoint: '/users/upload-profile',
        );
      } catch (cloudErr) {
        if (kDebugMode) {
          debugPrint('Cloudinary upload fallback: $cloudErr');
        }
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
      _setPhotoStatus('Photo updated');
    } catch (e) {
      var errorMsg = 'Failed to upload photo.';
      if (e is DioException) {
        errorMsg = e.response?.data?['message']?.toString() ??
            e.message ??
            errorMsg;
      } else if (e is Exception) {
        errorMsg = e.toString().replaceAll('Exception: ', '');
      }
      if (mounted) {
        _setPhotoStatus(errorMsg, isError: true);
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _deletePhoto(UserModel user) async {
    if (widget.onRemovePhoto != null) {
      setState(() => _isUploadingPhoto = true);
      try {
        await widget.onRemovePhoto!();
        if (!mounted) return;
        if (_localUserOverride != null) {
          _localUserOverride = UserModel(
            id: _localUserOverride!.id,
            email: _localUserOverride!.email,
            token: _localUserOverride!.token,
            role: _localUserOverride!.role,
            permissions: _localUserOverride!.permissions,
            fullName: _localUserOverride!.fullName,
            mobile: _localUserOverride!.mobile,
            isActive: _localUserOverride!.isActive,
            profilePhoto: null,
            createdAt: _localUserOverride!.createdAt,
            adminId: _localUserOverride!.adminId,
            organizationId: _localUserOverride!.organizationId,
            organizationName: _localUserOverride!.organizationName,
            campaignEnabled: _localUserOverride!.campaignEnabled,
            adminName: _localUserOverride!.adminName,
            adminEmail: _localUserOverride!.adminEmail,
            adminRole: _localUserOverride!.adminRole,
            mfaEnabled: _localUserOverride!.mfaEnabled,
          );
        }
        _setPhotoStatus('Photo removed');
      } finally {
        if (mounted) setState(() => _isUploadingPhoto = false);
      }
      return;
    }

    final confirm = await CRMDialogs.showDeleteConfirmation(
      context,
      title: 'Remove Profile Photo',
      content:
          'Are you sure you want to remove your profile picture? Default avatar will be restored.',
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
      _setPhotoStatus('Photo removed');
    } catch (_) {
      if (mounted) {
        _setPhotoStatus('Failed to remove profile picture.', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  void _cancelProfileChanges(UserModel user) {
    _fullNameController.text = user.fullName;
    _mobileController.text = user.mobile ?? '';
    _formKey.currentState?.validate();
  }

  Future<void> _saveProfileDetails(UserModel user) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final nextName = _fullNameController.text.trim();
    final nextMobile = _mobileController.text.trim();

    setState(() => _isSavingDetails = true);
    try {
      if (widget.onSaveProfile != null) {
        await widget.onSaveProfile!(nextName, nextMobile);
        if (!mounted) return;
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

      if (!mounted) return;
      _savedResetTimer?.cancel();
      setState(() => _justSaved = true);
      _savedResetTimer = Timer(const Duration(milliseconds: 1300), () {
        if (mounted) setState(() => _justSaved = false);
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Profile details saved successfully!'),
          backgroundColor: CRMColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      var errorMsg = 'Failed to update profile details.';
      if (e is DioException) {
        errorMsg = e.response?.data?['message']?.toString() ??
            e.message ??
            errorMsg;
      }
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(errorMsg),
            backgroundColor: CRMColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingDetails = false);
    }
  }

  Future<void> _startMfaSetup(UserModel user) async {
    setState(() {
      _mfaLoading = true;
      _mfaError = null;
    });
    try {
      if (widget.onStartMfaSetup != null) {
        final setup = await widget.onStartMfaSetup!();
        if (!mounted) return;
        setState(() {
          _mfaLoading = false;
          _mfaSecret = setup.secret;
          _mfaOtpAuthUrl = setup.otpauthUrl;
          _showQrPanel = true;
        });
        return;
      }

      final res = await _authService.setupMfa();
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : <String, dynamic>{};
      final secret = data['secret']?.toString() ?? '';
      final otpauthUrl = data['otpauthUrl']?.toString() ?? '';
      if (!mounted) return;
      if (secret.isEmpty) {
        setState(() {
          _mfaLoading = false;
          _mfaError = 'Failed to generate MFA secret key.';
        });
        return;
      }
      setState(() {
        _mfaLoading = false;
        _mfaSecret = secret;
        _mfaOtpAuthUrl = otpauthUrl;
        _showQrPanel = true;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _mfaLoading = false;
          _mfaError = e.toString().replaceAll('Exception: ', '');
        });
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text('Failed to initiate 2FA setup: $_mfaError'),
            backgroundColor: CRMColors.danger,
          ),
        );
      }
    }
  }

  Future<void> _verifyMfa(String code) async {
    setState(() {
      _mfaLoading = true;
      _mfaError = null;
    });
    try {
      if (widget.onConfirmMfa != null) {
        await widget.onConfirmMfa!(code);
        if (!mounted) return;
        if (_localUserOverride != null) {
          _localUserOverride = _localUserOverride!.copyWith(mfaEnabled: true);
        }
      } else {
        await _authService.confirmMfa(code);
        if (!mounted) return;
        context.read<AuthBloc>().add(AuthCheckStatus());
      }
      setState(() {
        _mfaLoading = false;
        _showQrPanel = false;
        _mfaError = null;
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Two-Factor Authentication is now enabled!'),
          backgroundColor: CRMColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _mfaLoading = false;
          _mfaError = e.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  Future<void> _showDisableMfaDialog() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => _DisableMfaDialog(
        onSubmit: (pw) async {
          if (widget.onDisableMfa != null) {
            await widget.onDisableMfa!(pw);
            if (_localUserOverride != null) {
              _localUserOverride =
                  _localUserOverride!.copyWith(mfaEnabled: false);
            }
          } else {
            await _authService.disableMfa(pw);
            if (mounted) {
              context.read<AuthBloc>().add(AuthCheckStatus());
            }
          }
          if (mounted) setState(() {});
        },
      ),
    );
  }

  Future<void> _fetchPasswordChangeRequestStatus() async {
    try {
      final res = await _authService.getPasswordChangeRequestStatus();
      final data = res['data'] is Map<String, dynamic>
          ? res['data'] as Map<String, dynamic>
          : res;
      if (mounted) {
        setState(() {
          _hasPendingPasswordRequest = data['hasPending'] == true;
        });
      }
    } catch (_) {}
  }

  Future<void> _showChangePasswordDialog(UserModel user) async {
    final roleLower = user.role.toLowerCase();
    final isEmployeeManaged = roleLower == 'sales' || roleLower == 'telecaller';

    if (isEmployeeManaged) {
      if (_hasPendingPasswordRequest) {
        await showDialog<void>(
          context: context,
          builder: (dialogCtx) {
            final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
            return AlertDialog(
              backgroundColor: isDark
                  ? AppShellTokens.darkPopoverSurface
                  : AppShellTokens.lightSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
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
                    backgroundColor: const Color(0xFF16A34A),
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
        builder: (dialogCtx) => _RequestPasswordChangeDialog(
          email: user.email,
          onSubmit: (reason) async {
            if (widget.onRequestPasswordChange != null) {
              await widget.onRequestPasswordChange!(reason);
            } else {
              await _authService.submitPasswordChangeRequest(reason: reason);
            }
          },
        ),
      );
      if (submitted == true && mounted) {
        setState(() => _hasPendingPasswordRequest = true);
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Password change request sent to your administrator.'),
            backgroundColor: CRMColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => _ChangePasswordDialog(
        email: user.email,
        onSubmit: (pass) async {
          if (widget.onChangePassword != null) {
            await widget.onChangePassword!(pass);
          } else {
            await _authService.changeOwnPassword(password: pass);
          }
        },
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Password updated successfully'),
          backgroundColor: CRMColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _signOutOtherSessions() async {
    if (widget.onSignOutOthers != null) {
      await widget.onSignOutOthers!();
      return;
    }
    try {
      await AuthRepository().logoutOthers();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Signed out of all other devices.'),
            backgroundColor: CRMColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceAll('Exception: ', ''),
            ),
            backgroundColor: CRMColors.danger,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      rethrow;
    }
  }

  Future<void> _showLogoutConfirmDialog() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        final isDark = Theme.of(dialogCtx).brightness == Brightness.dark;
        return AlertDialog(
          backgroundColor: isDark
              ? AppShellTokens.darkPopoverSurface
              : AppShellTokens.lightSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: Text(
            'Log out of PropKart?',
            style: AppShellTokens.inter(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppShellTokens.textPrimary(isDark),
            ),
          ),
          content: Text(
            'You’ll need your email and password to sign back in.',
            style: AppShellTokens.inter(
              fontSize: 13,
              color: AppShellTokens.textSecondary(isDark),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: AppShellTokens.border(isDark)),
                foregroundColor: AppShellTokens.textPrimary(isDark),
              ),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppShellTokens.danger,
                foregroundColor: Colors.white,
              ),
              child: const Text('Log out'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      if (widget.onLogout != null) {
        widget.onLogout!();
      } else {
        RoleGuard.currentUser = null;
        context.read<AuthBloc>().add(LogoutRequested());
      }
    }
  }

  void _navigateTo(String route) {
    if (widget.onNavigateRoute != null) {
      widget.onNavigateRoute!(route);
      return;
    }
    GoRouter.maybeOf(context)?.go(route);
  }

  Widget _staggerSection({required int index, required Widget child}) {
    final start = (index * 0.1).clamp(0.0, 0.5);
    final curve = CurvedAnimation(
      parent: _enterController,
      curve: Interval(start, 1.0, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      builder: (context, inner) {
        return Opacity(
          opacity: curve.value,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - curve.value)),
            child: inner,
          ),
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final UserModel? resolvedUser;
    if (_localUserOverride != null) {
      resolvedUser = _localUserOverride;
    } else {
      final authState = context.watch<AuthBloc>().state;
      resolvedUser = authState is Authenticated ? authState.user : null;
    }

    if (resolvedUser == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final user = resolvedUser;
    _syncUserData(user);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final formattedJoined = _formatCreatedDate(user.createdAt);
    final orgName = (user.organizationName?.trim().isNotEmpty == true)
        ? user.organizationName!
        : 'NB PropertyTech';
    final roleLower = user.role.toLowerCase();
    final isAdminOrSuper = roleLower == 'admin' || roleLower == 'super admin';
    final managedByLabel = isAdminOrSuper
        ? orgName
        : (_loadedAdminName?.trim().isNotEmpty == true
              ? _loadedAdminName!
              : orgName);

    return AppShellTokens.applyHeaderTypography(
      context,
      LayoutBuilder(
        builder: (context, constraints) {
          final isCompactGrid = constraints.maxWidth < 1200;
          final isMobile = constraints.maxWidth < 768;
          final padding = isMobile
              ? const EdgeInsets.fromLTRB(14, 16, 14, 24)
              : const EdgeInsets.fromLTRB(24, 20, 24, 28);

          final personalCard = ProfilePersonalDetailsCard(
            formKey: _formKey,
            user: user,
            fullNameController: _fullNameController,
            mobileController: _mobileController,
            mobileFocusNode: _mobileFocusNode,
            formattedCreatedDate: formattedJoined,
            managedByLabel: managedByLabel,
            isSaving: _isSavingDetails,
            justSaved: _justSaved,
            canAction: widget.canAction,
            onCancel: () => _cancelProfileChanges(user),
            onSave: () => _saveProfileDetails(user),
          );

          final securityCard = ProfileSecurityCard(
            key: _securityCardKey,
            user: user,
            autoLogoutHours: _autoLogoutHours,
            showQrPanel: _showQrPanel,
            mfaSecret: _mfaSecret,
            mfaOtpAuthUrl: _mfaOtpAuthUrl,
            mfaLoading: _mfaLoading,
            mfaError: _mfaError,
            onStartMfaSetup: () => _startMfaSetup(user),
            onVerifyMfa: _verifyMfa,
            onDisableMfa: _showDisableMfaDialog,
            onChangePassword: () => _showChangePasswordDialog(user),
            canEditAutoLogout: RoleGuard.isAdmin(user.role),
            onEditAutoLogout: () => _navigateTo(
              RoleGuard.isAdmin(user.role)
                  ? '/admin/lead-allocation'
                  : '/settings',
            ),
            onSignOutOthers: _signOutOtherSessions,
            hasPendingPasswordRequest: _hasPendingPasswordRequest,
          );

          final orgCard = ProfileOrganisationCard(
            user: user,
            loadedAdminName: _loadedAdminName,
            loadedAdminEmail: _loadedAdminEmail,
            loadedAdminRole: _loadedAdminRole,
            isLoadingAdminInfo: _isLoadingAdminInfo,
          );

          final checklistCard = ProfileChecklistCard(
            user: user,
            onAddMobile: () => _mobileFocusNode.requestFocus(),
            onEnableTwoFactor: () {
              final secContext = _securityCardKey.currentContext;
              if (secContext != null) {
                Scrollable.ensureVisible(
                  secContext,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                );
              }
              if (!user.mfaEnabled) {
                _startMfaSetup(user);
              }
            },
          );

          return SingleChildScrollView(
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // .pg-head
                _staggerSection(
                  index: 0,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Account / Profile',
                              style: AppShellTokens.inter(
                                fontSize: 12,
                                color: AppShellTokens.textMuted(isDark),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'My Profile',
                              style: AppShellTokens.inter(
                                fontSize: isMobile ? 22 : 26,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                                color: AppShellTokens.textPrimary(isDark),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _LogoutHeaderButton(
                        isDark: isDark,
                        onTap: _showLogoutConfirmDialog,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // .pf-hero
                _staggerSection(
                  index: 1,
                  child: ProfileHeroCard(
                    user: user,
                    formattedCreatedDate: formattedJoined,
                    organisationName: orgName,
                    autoLogoutHours: _autoLogoutHours,
                    isUploadingPhoto: _isUploadingPhoto,
                    photoMessage: _photoMessage,
                    photoMessageIsError: _photoMessageIsError,
                    onUploadPhoto: () => _pickAndUploadPhoto(user),
                    onRemovePhoto: () => _deletePhoto(user),
                  ),
                ),

                const SizedBox(height: 18),

                // .pf-grid
                _staggerSection(
                  index: 2,
                  child: isCompactGrid
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            personalCard,
                            const SizedBox(height: 14),
                            securityCard,
                            const SizedBox(height: 14),
                            orgCard,
                            const SizedBox(height: 14),
                            checklistCard,
                          ],
                        )
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  personalCard,
                                  const SizedBox(height: 14),
                                  securityCard,
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            SizedBox(
                              width: 400,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  orgCard,
                                  const SizedBox(height: 14),
                                  checklistCard,
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _LogoutHeaderButton extends StatefulWidget {
  final bool isDark;
  final VoidCallback onTap;

  const _LogoutHeaderButton({
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_LogoutHeaderButton> createState() => _LogoutHeaderButtonState();
}

class _LogoutHeaderButtonState extends State<_LogoutHeaderButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final fg = widget.isDark
        ? AppShellTokens.dangerLightText
        : AppShellTokens.danger;
    final borderColor = widget.isDark
        ? const Color(0xFF7F1D1D)
        : const Color(0xFFFECACA);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          borderRadius: BorderRadius.circular(9),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: _hovered
                  ? AppShellTokens.hoverBg(widget.isDark)
                  : (widget.isDark
                        ? AppShellTokens.surface(true)
                        : AppShellTokens.lightSurface),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.logout_rounded, size: 15, color: fg),
                const SizedBox(width: 7),
                Text(
                  'Log out',
                  style: AppShellTokens.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DisableMfaDialog extends StatefulWidget {
  final Future<void> Function(String password) onSubmit;

  const _DisableMfaDialog({required this.onSubmit});

  @override
  State<_DisableMfaDialog> createState() => _DisableMfaDialogState();
}

class _DisableMfaDialogState extends State<_DisableMfaDialog> {
  final TextEditingController _passwordController = TextEditingController();
  bool _isDisabling = false;
  String? _errorText;

  @override
  void dispose() {
    _passwordController.dispose();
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
        'Disable Two-Factor Authentication',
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
                'Enter your account password to disable 2FA.',
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: 'Current account password',
                  errorText: _errorText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isDisabling ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppShellTokens.danger,
            foregroundColor: Colors.white,
          ),
          onPressed: _isDisabling
              ? null
              : () async {
                  final pw = _passwordController.text;
                  if (pw.isEmpty) {
                    setState(() => _errorText = 'Password is required');
                    return;
                  }
                  setState(() {
                    _isDisabling = true;
                    _errorText = null;
                  });
                  try {
                    final nav = Navigator.of(context);
                    await widget.onSubmit(pw);
                    if (mounted) nav.pop();
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _isDisabling = false;
                        _errorText = e.toString().replaceAll('Exception: ', '');
                      });
                    }
                  }
                },
          child: const Text('Disable 2FA'),
        ),
      ],
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  final String email;
  final Future<void> Function(String password) onSubmit;

  const _ChangePasswordDialog({
    required this.email,
    required this.onSubmit,
  });

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _newPassController = TextEditingController();
  final TextEditingController _confirmPassController = TextEditingController();
  bool _isSaving = false;
  String? _errorText;

  @override
  void dispose() {
    _newPassController.dispose();
    _confirmPassController.dispose();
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
        'Change Password',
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
                'Choose a new password for ${widget.email}.',
                style: AppShellTokens.inter(
                  fontSize: 13,
                  color: AppShellTokens.textSecondary(isDark),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPassController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'New password',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPassController,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Confirm new password',
                  errorText: _errorText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
            foregroundColor: Colors.white,
          ),
          onPressed: _isSaving
              ? null
              : () async {
                  final pass = _newPassController.text;
                  final confirm = _confirmPassController.text;
                  if (pass.length < 8 ||
                      !RegExp(r'[A-Za-z]').hasMatch(pass) ||
                      !RegExp(r'\d').hasMatch(pass)) {
                    setState(
                      () => _errorText =
                          'Password must be at least 8 characters and include letters and numbers',
                    );
                    return;
                  }
                  if (pass != confirm) {
                    setState(() => _errorText = 'Passwords do not match');
                    return;
                  }
                  setState(() {
                    _isSaving = true;
                    _errorText = null;
                  });
                  try {
                    final nav = Navigator.of(context);
                    await widget.onSubmit(pass);
                    if (mounted) nav.pop(true);
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _isSaving = false;
                        _errorText = e.toString().replaceAll('Exception: ', '');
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

class _RequestPasswordChangeDialog extends StatefulWidget {
  final String email;
  final Future<void> Function(String? reason) onSubmit;

  const _RequestPasswordChangeDialog({
    required this.email,
    required this.onSubmit,
  });

  @override
  State<_RequestPasswordChangeDialog> createState() =>
      _RequestPasswordChangeDialogState();
}

class _RequestPasswordChangeDialogState
    extends State<_RequestPasswordChangeDialog> {
  final TextEditingController _reasonController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorText;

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
        'Request Password Change',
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
                'Password updates for your role are managed by your Administrator. Submit a request for ${widget.email}, and your admin will update your password.',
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
                  errorText: _errorText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF16A34A),
            foregroundColor: Colors.white,
          ),
          onPressed: _isSubmitting
              ? null
              : () async {
                  setState(() {
                    _isSubmitting = true;
                    _errorText = null;
                  });
                  try {
                    final nav = Navigator.of(context);
                    final reason = _reasonController.text.trim();
                    await widget.onSubmit(reason.isEmpty ? null : reason);
                    if (mounted) nav.pop(true);
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _isSubmitting = false;
                        _errorText = e.toString().replaceAll('Exception: ', '');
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
