import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pub_semver/pub_semver.dart';

import 'core/constants/app_constants.dart';
import 'core/network/sync_manager.dart';
import 'core/security/role_guard.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'modules/config/services/config_service.dart';
import 'modules/legal/presentation/legal_acceptance_popup.dart';
import 'modules/legal/services/legal_service.dart';
import 'modules/version/presentation/update_dialogs.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _introController;
  late AnimationController _floatController;
  late AnimationController _progressController;

  String _clientVersion = AppConstants.appVersion;
  String _loadingMessage = 'Fetching properties...';
  bool _showRetryButton = false;
  bool _skipped = false;
  Completer<void>? _skipCompleter;
  late DateTime _startTime;

  final ConfigService _configService = ConfigService();
  final LegalService _legalService = LegalService();

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now();
    _setupAnimations();
    _startInitializationSequence();
  }

  void _setupAnimations() {
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..forward();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3400),
    )..repeat(reverse: true);

    _progressController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..forward();
  }

  @override
  void dispose() {
    _introController.dispose();
    _floatController.dispose();
    _progressController.dispose();
    super.dispose();
  }

  void _onSkipPressed() {
    if (_skipped) return;
    setState(() {
      _skipped = true;
    });
    _progressController.value = 1.0;
    if (_skipCompleter != null && !_skipCompleter!.isCompleted) {
      _skipCompleter!.complete();
    }
  }

  Future<void> _startInitializationSequence() async {
    setState(() {
      _showRetryButton = false;
      _loadingMessage = 'Fetching properties...';
    });

    // 1. Resolve dynamic client version safely
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final pVersion = packageInfo.version.trim();
      String resolvedVersion = AppConstants.appVersion;
      if (pVersion.isNotEmpty && pVersion != '1.0.0') {
        try {
          final pSemver = Version.parse(pVersion);
          final cSemver = Version.parse(AppConstants.appVersion);
          resolvedVersion =
              pSemver > cSemver ? pVersion : AppConstants.appVersion;
        } catch (_) {
          resolvedVersion = AppConstants.appVersion;
        }
      }
      if (mounted) {
        setState(() {
          _clientVersion = resolvedVersion;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _clientVersion = AppConstants.appVersion;
        });
      }
    }

    if (mounted) {
      setState(() {
        _loadingMessage = 'Loading configuration...';
      });
    }

    try {
      // 2. Fetch remote configuration (or load offline cache fallback)
      final config = await _configService.fetchAppConfig();

      // 3. Check for maintenance mode
      if (config.maintenanceMode) {
        if (mounted) {
          setState(() {
            _loadingMessage = config.maintenanceMessage;
          });
          _showMaintenanceDialog(config.maintenanceMessage);
        }
        return;
      }

      // 4. Evaluate version status
      if (config.versionStatus == 'forceUpdate') {
        if (mounted) {
          _showForceUpdateDialog(
            config.androidLink,
            config.iosLink,
            version: config.maxVersion,
            releaseNotes: config.releaseNotes,
          );
        }
        return;
      } else if (config.versionStatus == 'softUpdate') {
        if (mounted) {
          await _showSoftUpdateDialog(
            config.androidLink,
            config.iosLink,
            version: config.maxVersion,
            releaseNotes: config.releaseNotes,
          );
        }
      }

      // 5. Check Authentication state
      if (mounted) {
        setState(() {
          _loadingMessage = 'Checking authentication...';
        });
      }

      if (!mounted) return;
      final authBloc = context.read<AuthBloc>();
      var authState = authBloc.state;
      if (authState is AuthInitial || authState is AuthLoading) {
        authState = await authBloc.stream.firstWhere(
          (state) => state is! AuthInitial && state is! AuthLoading,
        );
      }
      if (!mounted) return;

      if (authState is Authenticated) {
        final userId = authState.user.id;

        if (mounted) {
          setState(() {
            _loadingMessage = 'Verifying workspace...';
          });
        }

        // Check legal compliance
        final acceptance = await _legalService.checkUserAcceptance(userId);

        final latestTerms = config.latestTermsVersion;
        final latestPrivacy = config.latestPrivacyVersion;
        final acceptedTerms = acceptance['accepted_terms_version'] ?? 0;
        final acceptedPrivacy = acceptance['accepted_privacy_version'] ?? 0;

        if (acceptedTerms < latestTerms || acceptedPrivacy < latestPrivacy) {
          if (mounted) {
            _showLegalAcceptancePopup(
              userId: userId,
              latestTerms: latestTerms,
              latestPrivacy: latestPrivacy,
            );
          }
          return;
        }

        // 6. Perform background synchronization
        if (mounted) {
          setState(() {
            _loadingMessage = 'Fetching properties...';
          });
        }

        final hasCache = await SyncManager().hasLocalCache();
        if (hasCache || SyncManager().isSyncCompleted) {
          SyncManager().performStartupSync().catchError((e) {
            // Log background refresh failures but proceed
          });
          _navigateToHome();
        } else {
          try {
            await SyncManager().performStartupSync();
            _navigateToHome();
          } catch (_) {
            _navigateToHome();
          }
        }
      } else {
        _navigateToGetStarted();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadingMessage = 'An error occurred during initialization.';
          _showRetryButton = true;
        });
      }
    }
  }

  Future<void> _navigateToHome() async {
    if (!mounted) return;
    await _ensureMinSplashDelay();
    if (!mounted) return;

    final from = GoRouterState.of(context).uri.queryParameters['from'];
    final sanitizedFrom = RoleGuard.sanitizeRedirectPath(from);
    if (sanitizedFrom != null) {
      context.go(sanitizedFrom);
      return;
    }

    if (kIsWeb) {
      final baseFrom = Uri.base.queryParameters['from'];
      final sanitizedBaseFrom = RoleGuard.sanitizeRedirectPath(baseFrom);
      if (sanitizedBaseFrom != null) {
        context.go(sanitizedBaseFrom);
        return;
      }

      final fragment = Uri.base.fragment;
      if (fragment.isNotEmpty &&
          !fragment.contains('/splash') &&
          !fragment.contains('/login') &&
          !fragment.contains('/get-started') &&
          !fragment.contains('/landing')) {
        final sanitizedFragment = RoleGuard.sanitizeRedirectPath(fragment);
        if (sanitizedFragment != null) {
          context.go(sanitizedFragment);
          return;
        }
      }
    }
    context.go('/dashboard');
  }

  Future<void> _navigateToGetStarted() async {
    if (!mounted) return;
    await _ensureMinSplashDelay();
    if (!mounted) return;
    final from = GoRouterState.of(context).uri.queryParameters['from'];
    if (from != null && from.isNotEmpty) {
      context.go('/get-started?from=${Uri.encodeComponent(from)}');
    } else {
      context.go('/get-started');
    }
  }

  Future<void> _ensureMinSplashDelay() async {
    try {
      if (Platform.environment.containsKey('FLUTTER_TEST')) {
        return;
      }
    } catch (_) {}

    if (_skipped) return;

    final from = GoRouterState.of(context).uri.queryParameters['from'];
    final isRedirect = from != null && from.isNotEmpty;
    if (isRedirect) return;

    final elapsed = DateTime.now().difference(_startTime);
    const minDuration = Duration(milliseconds: 2800);
    if (elapsed < minDuration) {
      _skipCompleter = Completer<void>();
      await Future.any([
        Future.delayed(minDuration - elapsed),
        _skipCompleter!.future,
      ]);
    }
  }

  void _showMaintenanceDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: AppColors.darkSlate,
          title: Row(
            children: [
              Icon(Icons.build_rounded, color: AppColors.brandGreenHighlight),
              const SizedBox(width: AppSpacing.s),
              const Text('Maintenance Mode', style: TextStyle(color: Colors.white)),
            ],
          ),
          content: Text(message, style: TextStyle(color: AppColors.textMuted)),
        ),
      ),
    );
  }

  void _showForceUpdateDialog(String androidLink, String iosLink,
      {String? version, String? releaseNotes}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: UpdateDialog(
          isForceUpdate: true,
          androidLink: androidLink,
          iosLink: iosLink,
          newVersion: version,
          releaseNotes: releaseNotes,
          onDismiss: () {},
        ),
      ),
    );
  }

  Future<void> _showSoftUpdateDialog(String androidLink, String iosLink,
      {String? version, String? releaseNotes}) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => UpdateDialog(
        isForceUpdate: false,
        androidLink: androidLink,
        iosLink: iosLink,
        newVersion: version,
        releaseNotes: releaseNotes,
        onDismiss: () {
          Navigator.of(context).pop();
        },
      ),
    );
  }

  void _showLegalAcceptancePopup({
    required String userId,
    required int latestTerms,
    required int latestPrivacy,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: LegalAcceptancePopup(
          userId: userId,
          latestTermsVersion: latestTerms,
          latestPrivacyVersion: latestPrivacy,
          clientVersion: _clientVersion,
          onAccepted: () {
            Navigator.of(context).pop();
            _startInitializationSequence();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isCompact = size.width < 600;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      body: Stack(
        children: [
          // Centered 1440x900 PropKart Splash Stage scaled responsively
          Positioned.fill(
            child: FittedBox(
              fit: BoxFit.contain,
              alignment: Alignment.center,
              child: SizedBox(
                width: 1440,
                height: 900,
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _introController,
                    _floatController,
                    _progressController,
                  ]),
                  builder: (context, _) {
                    return _buildStage();
                  },
                ),
              ),
            ),
          ),

          // Skip Pill Button pinned to viewport top-right
          if (!_showRetryButton)
            Positioned(
              top: isCompact ? 20 : 38,
              right: isCompact ? 20 : 48,
              child: SafeArea(
                child: Material(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    onTap: _onSkipPressed,
                    borderRadius: BorderRadius.circular(22),
                    hoverColor: const Color(0xFFF2FAF6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFDCE8E2)),
                      ),
                      child: const Text(
                        'Skip',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF324F45),
                          height: 1.2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Retry UI if initialization fails
          if (_showRetryButton)
            Positioned(
              bottom: 64,
              left: 32,
              right: 32,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFDCE8E2)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1C493B).withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _loadingMessage,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Color(0xFF4C625A),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF047857),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Retry Connection'),
                        onPressed: _startInitializationSequence,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  double _interval(double begin, double end, [Curve curve = Curves.easeOut]) {
    final t = ((_introController.value - begin) / (end - begin)).clamp(0.0, 1.0);
    return curve.transform(t);
  }

  Widget _buildStage() {
    final routesOpacity = _interval(0.05, 0.35);

    final leadsTileT = _interval(0.18, 0.50, Curves.easeOutCubic);
    final propsTileT = _interval(0.24, 0.56, Curves.easeOutCubic);
    final floatOffset = -4.0 * Curves.easeInOut.transform(_floatController.value);
    final floatOffsetAlt =
        -4.0 * Curves.easeInOut.transform(((_floatController.value + 0.5) % 1.0));

    final logoOpacity = _interval(0.08, 0.32, Curves.easeOut);
    final logoMotion = _interval(0.08, 0.42, Curves.easeOutBack);
    final logoScale = 0.86 + 0.14 * logoMotion;
    final logoY = 14.9 * (1.0 - logoMotion);

    final skylineReveal = _interval(0.42, 0.78, Curves.easeOutCubic);

    const segments = 16;
    final progress = _progressController.value;
    final filled = (progress * segments).floor();

    return Stack(
      children: [
        // ── Property Signal Diagram (1008x310 at 216, 144) ──
        Positioned(
          left: 216,
          top: 144,
          width: 1008,
          height: 310,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Signal routes SVG painter
              Positioned(
                left: -3.5,
                top: 0,
                width: 1015,
                height: 310,
                child: Opacity(
                  opacity: routesOpacity,
                  child: CustomPaint(
                    size: const Size(1015, 310),
                    painter: _SignalRoutesPainter(),
                  ),
                ),
              ),

              // LEADS Tile (148, 102)
              Positioned(
                left: 148 - 28 * (1.0 - leadsTileT),
                top: 102 + (leadsTileT >= 1.0 ? floatOffset : 0.0),
                width: 154,
                height: 103,
                child: Opacity(
                  opacity: leadsTileT,
                  child: _buildLeadsTile(),
                ),
              ),

              // PROPERTIES Tile (710, 133)
              Positioned(
                left: 710 + 28 * (1.0 - propsTileT),
                top: 133 + (propsTileT >= 1.0 ? floatOffsetAlt : 0.0),
                width: 154,
                height: 103,
                child: Opacity(
                  opacity: propsTileT,
                  child: _buildPropertiesTile(skylineReveal),
                ),
              ),

              // Brand Beacon (394, 37)
              Positioned(
                left: 394,
                top: 37,
                width: 220,
                height: 220,
                child: _buildBrandBeacon(logoOpacity, logoScale, logoY),
              ),
            ],
          ),
        ),

        // ── PropKart CRM Lockup (545, 462) ──
        Positioned(
          left: 0,
          right: 0,
          top: 462,
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                RichText(
                  text: const TextSpan(
                    style: TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -3.8,
                      height: 1.05,
                    ),
                    children: [
                      TextSpan(
                        text: 'Prop',
                        style: TextStyle(color: Color(0xFF151B38)),
                      ),
                      TextSpan(
                        text: 'Kart',
                        style: TextStyle(color: Color(0xFF047857)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Transform.translate(
                  offset: const Offset(0, 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE4F4EC),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: const Text(
                      'CRM',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.5,
                        color: Color(0xFF047857),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Tagline (top 556) ──
        const Positioned(
          left: 0,
          right: 0,
          top: 556,
          child: Text(
            'Leads, properties and your sales team \u2014 in one place.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w400,
              letterSpacing: -0.1,
              color: Color(0xFF465953),
            ),
          ),
        ),

        // ── 16-Segment Loading Bar (603, 634) ──
        Positioned(
          left: 603,
          top: 634,
          width: 234,
          height: 7,
          child: Row(
            children: List.generate(segments, (i) {
              final isDone = i < filled;
              final isNext = i == filled && progress < 1.0;
              return Container(
                width: 9,
                height: 7,
                margin: EdgeInsets.only(right: i < segments - 1 ? 6 : 0),
                decoration: BoxDecoration(
                  color: isDone
                      ? const Color(0xFF047857)
                      : isNext
                          ? const Color(0xFF83C6AD)
                          : const Color(0xFFDFEDE6),
                  borderRadius: BorderRadius.circular(3),
                ),
              );
            }),
          ),
        ),

        // ── Status Text (top 659) ──
        Positioned(
          left: 0,
          right: 0,
          top: 659,
          child: Text(
            _loadingMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.05,
              color: Color(0xFF4C625A),
            ),
          ),
        ),

        // ── Footer Divider & NB Property Tech ──
        Positioned(
          left: 704,
          top: 817,
          width: 32,
          height: 1,
          child: Container(color: const Color(0xFFC4DBD0)),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 836,
          child: Text(
            'NB Property Tech',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              letterSpacing: 0.15,
              color: Color(0xFF51665E),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLeadsTile() {
    final dot1 = _interval(0.36, 0.52, Curves.easeOutBack);
    final dot2 = _interval(0.41, 0.57, Curves.easeOutBack);
    final dot3 = _interval(0.46, 0.62, Curves.easeOutBack);
    final bar1 = _interval(0.45, 0.72, Curves.easeOutCubic);
    final bar2 = _interval(0.52, 0.78, Curves.easeOutCubic);
    final labelOpacity = _interval(0.55, 0.76);

    Widget dot(double left, double t, Color color) {
      return Positioned(
        left: left,
        top: 21,
        width: 12,
        height: 12,
        child: Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.4 + 0.6 * t,
            child: Container(
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD5E7DE)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1C493B).withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          dot(21, dot1, const Color(0xFF047857)),
          dot(40, dot2, const Color(0xFF339171)),
          dot(59, dot3, const Color(0xFF83C6AD)),
          Positioned(
            left: 21,
            top: 48,
            width: 107 * bar1,
            height: 4,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE2F0EA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Positioned(
            left: 21,
            top: 59,
            width: 74 * bar2,
            height: 4,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE2F0EA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Positioned(
            left: 21,
            top: 77,
            child: Opacity(
              opacity: labelOpacity,
              child: const Text(
                'LEADS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.8,
                  color: Color(0xFF395B50),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPropertiesTile(double skylineReveal) {
    final bar = _interval(0.58, 0.85, Curves.easeOutCubic);
    final labelOpacity = _interval(0.62, 0.84);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFD5E7DE)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1C493B).withValues(alpha: 0.07),
            blurRadius: 12,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            left: 17,
            top: 13,
            width: 118,
            height: 34,
            child: ClipRect(
              child: Align(
                alignment: Alignment.bottomCenter,
                heightFactor: skylineReveal.clamp(0.0, 1.0),
                child: CustomPaint(
                  size: const Size(118, 34),
                  painter: _PropertiesSkylinePainter(),
                ),
              ),
            ),
          ),
          Positioned(
            left: 21,
            top: 55,
            width: 107 * bar,
            height: 4,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFE2F0EA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Positioned(
            left: 21,
            top: 77,
            child: Opacity(
              opacity: labelOpacity,
              child: const Text(
                'PROPERTIES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.8,
                  color: Color(0xFF395B50),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandBeacon(
    double logoOpacity,
    double logoScale,
    double logoY,
  ) {
    Widget port(double left, double top) {
      return Positioned(
        left: left,
        top: top,
        width: 14,
        height: 14,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: const Color(0xFFA7D5C1), width: 1.5),
          ),
          child: Center(
            child: Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFF047857),
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            color: const Color(0xFFE6F4ED),
            borderRadius: BorderRadius.circular(52),
            border: Border.all(color: const Color(0xFFCFEBDE)),
          ),
          child: Center(
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                color: const Color(0xFFF2FAF6),
                borderRadius: BorderRadius.circular(43),
                border: Border.all(color: const Color(0xFFCDEBDD)),
              ),
              child: Center(
                child: Container(
                  width: 144,
                  height: 144,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(34),
                    border: Border.all(color: const Color(0xFFD5E8DE)),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF145C44).withValues(alpha: 0.13),
                        blurRadius: 16,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Center(
                    child: Opacity(
                      opacity: logoOpacity,
                      child: Transform.translate(
                        offset: Offset(0, logoY),
                        child: Transform.scale(
                          scale: logoScale,
                          child: Hero(
                            tag: 'app_logo',
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(23),
                              child: Container(
                                width: 94,
                                height: 94,
                                color: Colors.black,
                                child: Image.asset(
                                  'assets/branding/nb_gold_monogram.png',
                                  width: 94,
                                  height: 94,
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.high,
                                  errorBuilder: (_, _, _) => Image.asset(
                                    'assets/branding/app_icon.png',
                                    width: 94,
                                    height: 94,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        port(-7, 103),
        port(213, 103),
        port(103, -7),
        port(103, 213),
      ],
    );
  }
}

class _SignalRoutesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Route 1
    final p1 = Path()
      ..moveTo(3.5, 159)
      ..lineTo(185.5, 159)
      ..cubicTo(198.167, 159, 209.167, 154.333, 218.5, 145)
      ..lineTo(264.5, 99)
      ..cubicTo(273.833, 89.6667, 284.833, 85, 297.5, 85)
      ..lineTo(410.5, 85)
      ..cubicTo(423.833, 85, 435.167, 89.6667, 444.5, 99)
      ..lineTo(480.5, 135);
    canvas.drawPath(p1, stroke(const Color(0xFFBBDCCD)));

    // Route 2
    final p2 = Path()
      ..moveTo(3.5, 184)
      ..lineTo(216.5, 184)
      ..cubicTo(227.833, 184, 238.833, 180.333, 249.5, 173)
      ..lineTo(285.5, 148)
      ..cubicTo(297.5, 139.333, 310.5, 135, 324.5, 135)
      ..lineTo(440.5, 135);
    canvas.drawPath(p2, stroke(const Color(0xFF80BEA6)));

    // Route 3
    final p3 = Path()
      ..moveTo(83.5, 244)
      ..lineTo(213.5, 244)
      ..cubicTo(228.167, 244, 240.833, 238.667, 251.5, 228)
      ..lineTo(278.5, 201)
      ..cubicTo(288.5, 191, 300.167, 186, 313.5, 186)
      ..lineTo(441.5, 186);
    canvas.drawPath(p3, stroke(const Color(0xFFD0E7DD)));

    // Route 4
    final p4 = Path()
      ..moveTo(574.5, 135)
      ..lineTo(690.5, 135)
      ..cubicTo(703.833, 135, 716.5, 130.667, 728.5, 122)
      ..lineTo(768.5, 93)
      ..cubicTo(779.833, 84.3333, 792.5, 80, 806.5, 80)
      ..lineTo(971.5, 80);
    canvas.drawPath(p4, stroke(const Color(0xFFD0E7DD)));

    // Route 5
    final p5 = Path()
      ..moveTo(573.5, 172)
      ..lineTo(680.5, 172)
      ..cubicTo(693.833, 172, 705.5, 176.667, 715.5, 186)
      ..lineTo(749.5, 217)
      ..cubicTo(760.167, 227, 773.167, 232, 788.5, 232)
      ..lineTo(1011.5, 232);
    canvas.drawPath(p5, stroke(const Color(0xFF80BEA6)));

    // Route 6
    final p6 = Path()
      ..moveTo(537.5, 195)
      ..lineTo(574.5, 230)
      ..cubicTo(584.5, 240, 596.833, 245, 611.5, 245)
      ..lineTo(713.5, 245)
      ..cubicTo(727.5, 245, 739.167, 249.667, 748.5, 259)
      ..lineTo(775.5, 286)
      ..cubicTo(784.833, 294.667, 796.833, 299, 811.5, 299)
      ..lineTo(971.5, 299);
    canvas.drawPath(p6, stroke(const Color(0xFFBBDCCD)));

    // Terminal dots
    final fillPaint = Paint()..color = const Color(0xFFF9FAFB);
    final ringPaint = Paint()
      ..color = const Color(0xFF7DBCA3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    const terminals = <(double, double, double)>[
      (3.5, 159, 2.5),
      (3.5, 184, 3.0),
      (83.5, 244, 2.5),
      (971.5, 80, 2.5),
      (1011.5, 232, 3.0),
      (971.5, 299, 2.5),
      (358.5, 85, 3.0),
      (637.5, 245, 3.0),
      (239.5, 235, 2.5),
      (750.5, 106, 2.5),
    ];

    for (final (cx, cy, r) in terminals) {
      canvas.drawCircle(Offset(cx, cy), r, fillPaint);
      canvas.drawCircle(Offset(cx, cy), r, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _PropertiesSkylinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()
      ..color = const Color(0xFF71AC97)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bldgPaint = Paint()
      ..color = const Color(0xFF047857)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final winPaint = Paint()
      ..color = const Color(0xFF339171)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.12
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Skyline base
    canvas.drawLine(
      const Offset(3.639, 30.5568),
      const Offset(114.477, 30.5568),
      basePaint,
    );

    // House 1
    final h1 = Path()
      ..moveTo(11.556, 30.5568)
      ..lineTo(11.556, 20.5286)
      ..lineTo(18.9452, 14.7228)
      ..lineTo(26.3344, 20.5286)
      ..lineTo(26.3344, 30.5568);
    canvas.drawPath(h1, bldgPaint);

    // Tower 1
    final t1 = Path()
      ..moveTo(30.029, 30.5568)
      ..lineTo(30.029, 11.556)
      ..lineTo(40.585, 11.556)
      ..lineTo(40.585, 30.5568);
    canvas.drawPath(t1, bldgPaint);

    // Tower 2
    final t2 = Path()
      ..moveTo(43.224, 30.5568)
      ..lineTo(43.224, 17.3618)
      ..lineTo(50.0854, 17.3618)
      ..lineTo(50.0854, 6.8058)
      ..lineTo(57.4746, 6.8058)
      ..lineTo(57.4746, 17.3618);
    canvas.drawPath(t2, bldgPaint);

    // Tower 3
    final t3 = Path()
      ..moveTo(77.531, 30.5568)
      ..lineTo(77.531, 8.917)
      ..lineTo(83.8646, 4.1668)
      ..lineTo(90.1982, 8.917)
      ..lineTo(90.1982, 30.5568);
    canvas.drawPath(t3, bldgPaint);

    // House 2
    final h2 = Path()
      ..moveTo(93.365, 30.5568)
      ..lineTo(93.365, 18.9452)
      ..lineTo(100.226, 13.6672)
      ..lineTo(107.088, 18.9452)
      ..lineTo(107.088, 30.5568);
    canvas.drawPath(h2, bldgPaint);

    // Windows
    const windows = <(double, double, double)>[
      (32.668, 15.2506, 34.7792),
      (35.8348, 15.2506, 37.946),
      (32.668, 19.473, 34.7792),
      (35.8348, 19.473, 37.946),
      (32.668, 23.6954, 34.7792),
      (35.8348, 23.6954, 37.946),
      (80.17, 12.6116, 82.2812),
      (85.448, 12.6116, 87.5592),
      (80.17, 17.3618, 82.2812),
      (85.448, 17.3618, 87.5592),
      (80.17, 22.112, 82.2812),
      (85.448, 22.112, 87.5592),
      (52.7244, 10.5004, 54.8356),
      (52.7244, 14.195, 54.8356),
      (17.8896, 23.1676, 20.0008),
      (99.1708, 22.6398, 101.282),
    ];
    for (final (x1, y, x2) in windows) {
      canvas.drawLine(Offset(x1, y), Offset(x2, y), winPaint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
