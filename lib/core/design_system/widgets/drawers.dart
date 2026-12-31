import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_shell_tokens.dart';
import '../tokens/app_spacing.dart';
import '../tokens/app_typography.dart';
import '../tokens/app_shadows.dart';
import '../tokens/app_motion.dart';
import '../../../../features/properties/models/property_model.dart';
import '../../../../features/properties/screens/add_edit_property_screen.dart';
import '../../../../features/properties/widgets/properties_ui/properties_tokens.dart';
import '../../../../features/properties/widgets/properties_ui/properties_share_dialog.dart';
import '../../../../features/properties/widgets/properties_ui/property_detail_view.dart';
import '../../../../features/properties/widgets/properties_ui/property_match_leads_modal.dart';
import '../../utils/budget_formatter.dart';
import 'cards.dart';
import 'buttons.dart';
import 'crm_network_image.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'crm_embedded_video_player.dart';
import '../../../../features/auth/bloc/auth_bloc.dart';
import '../../../../features/auth/models/user_model.dart' as auth_model;
import '../../../../features/users/repository/users_repository.dart';
import '../../../../features/users/models/user_model.dart';
import '../../../../features/properties/repository/properties_repository.dart';
import '../../../../features/properties/bloc/properties_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../utils/file_downloader.dart';
import '../../../../core/api/dio_client.dart';
import 'dart:io' show Platform;
import 'package:archive/archive.dart';
import '../../services/media/gallery_media_saver.dart';
import '../../services/platform_notifier/platform_notifier.dart';
import '../../services/notification_center.dart';
import '../../navigation/app_router.dart';

Future<void> showCRMPropertyDrawer(BuildContext context, PropertyModel property) async {
  await showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Property Details barrier',
    barrierColor: CRMColors.overlayOf(context),
    transitionDuration: CRMMotion.dialog,
    pageBuilder: (context, anim1, anim2) {
      return Center(
        child: Material(
          color: Colors.transparent,
          child: BuildPropertyDetailWidget(property: property, showHeaderClose: true),
        ),
      );
    },
    transitionBuilder: (context, anim1, anim2, child) {
      return FadeTransition(
        opacity: anim1,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.95, end: 1.0).animate(anim1),
          child: child,
        ),
      );
    },
  );
}

class BuildPropertyDetailWidget extends StatefulWidget {
  final PropertyModel property;
  final bool showHeaderClose;
  final VoidCallback? onClose;

  const BuildPropertyDetailWidget({
    super.key,
    required this.property,
    this.showHeaderClose = true,
    this.onClose,
  });

  @override
  State<BuildPropertyDetailWidget> createState() => _BuildPropertyDetailWidgetState();
}

class _BuildPropertyDetailWidgetState extends State<BuildPropertyDetailWidget> {
  late PropertyModel _property;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _overviewKey = GlobalKey();
  final GlobalKey _specsKey = GlobalKey();
  final GlobalKey _locationKey = GlobalKey();
  final GlobalKey _amenitiesKey = GlobalKey();
  final GlobalKey _contactsKey = GlobalKey();
  final GlobalKey _investKey = GlobalKey();
  final GlobalKey _similarKey = GlobalKey();
  final GlobalKey _leftColumnKey = GlobalKey();
  final GlobalKey _rightCardKey = GlobalKey();
  final GlobalKey _gridRowKey = GlobalKey();
  final GlobalKey _scrollRootKey = GlobalKey();
  final GlobalKey _tabsAnchorKey = GlobalKey();

  bool _isAgreedToContact = true;
  bool _hasClickedContact = false;
  bool _isShortlisted = false;
  Set<String> _shortlistedPropertyIds = {};

  bool _isMobileRevealed = false;
  String? _salesPersonMobile;
  String? _creatorName;
  bool _isLoadingSalesPersonMobile = true;
  bool _isDownloadingImages = false;
  String _activeTabId = 'ov';
  bool _isTabsPinned = false;

  @override
  void initState() {
    super.initState();
    _property = widget.property;
    _scrollController.addListener(_onScrollSpy);
    _fetchSalesPersonMobile();
    _loadShortlistState();
    _refreshPropertyDetails();
  }

  @override
  void didUpdateWidget(covariant BuildPropertyDetailWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.property.id != widget.property.id || oldWidget.property != widget.property) {
      _property = widget.property;
    }
  }

  Future<void> _refreshPropertyDetails() async {
    if (AppShellTokens.isTestEnvironment) return;
    final id = _property.id;
    if (id.isEmpty || id.startsWith('temp_')) return;
    try {
      final fresh = await PropertiesRepository().getPropertyById(id, refreshFromServer: true);
      if (fresh != null && mounted) {
        setState(() => _property = fresh);
      }
    } catch (_) {}
  }

  Future<void> _loadShortlistState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('shortlisted_properties') ?? [];
      if (mounted) {
        setState(() {
          _shortlistedPropertyIds = list.toSet();
          _isShortlisted = list.contains(_property.id);
        });
      }
    } catch (_) {}
  }

  Future<void> _toggleShortlist() async {
    setState(() {
      _isShortlisted = !_isShortlisted;
      if (_isShortlisted) {
        _shortlistedPropertyIds.add(_property.id);
      } else {
        _shortlistedPropertyIds.remove(_property.id);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = (prefs.getStringList('shortlisted_properties') ?? []).toSet();
      if (_isShortlisted) {
        list.add(_property.id);
      } else {
        list.remove(_property.id);
      }
      await prefs.setStringList('shortlisted_properties', list.toList());
      if (mounted) {
        setState(() {
          _shortlistedPropertyIds = list;
        });
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_isShortlisted ? 'Property added to Shortlist!' : 'Removed from Shortlist.'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildDownloadImagesHeaderButton(BuildContext context) {
    final imagesCount = _property.images.length;
    return Tooltip(
      message: imagesCount > 0 ? 'Download all ${imagesCount} property images' : 'No images available to download',
      child: InkWell(
        onTap: _isDownloadingImages ? null : () => _downloadAllPropertyImages(context),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: CRMColors.primaryOf(context).withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: CRMColors.primaryOf(context).withOpacity(0.3),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isDownloadingImages)
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: CRMColors.primaryOf(context),
                  ),
                )
              else
                Icon(
                  Icons.download_rounded,
                  size: 18,
                  color: CRMColors.primaryOf(context),
                ),
              const SizedBox(width: 6),
              Text(
                _isDownloadingImages ? 'Downloading...' : 'Images Download',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: CRMColors.primaryOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _downloadAllPropertyImages(BuildContext context) async {
    if (_isDownloadingImages) return;

    final images = _property.images.where((s) => s.trim().isNotEmpty).toList();
    if (images.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No images available for this property.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
      return;
    }

    final scaffoldMessenger = ScaffoldMessenger.maybeOf(context);

    if (!kIsWeb && Platform.isAndroid) {
      try {
        await PlatformNotifier.requestPermission();
      } catch (_) {}
    }

    if (!mounted) return;
    setState(() {
      _isDownloadingImages = true;
    });

    scaffoldMessenger?.hideCurrentSnackBar();
    scaffoldMessenger?.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Downloading ${images.length} image${images.length == 1 ? '' : 's'}...',
                style: const TextStyle(fontSize: 13, color: Colors.white),
              ),
            ),
          ],
        ),
        duration: const Duration(minutes: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );

    final code = _property.propertyCode.isNotEmpty ? _property.propertyCode : 'property';
    final List<Map<String, dynamic>> downloadedImages = [];
    final archive = Archive();

    try {
      for (int i = 0; i < images.length; i++) {
        final imgUrl = images[i].trim();
        if (imgUrl.isEmpty) continue;
        final ext = imgUrl.split('.').last.split('?').first.toLowerCase();
        final validExt = (ext.length > 4 || ext.isEmpty || !['jpg', 'jpeg', 'png', 'webp'].contains(ext))
            ? 'jpg'
            : ext;
        final filename = '${code}_image_${i + 1}.${validExt}';

        try {
          final response = await DioClient.dio.get<List<int>>(
            imgUrl,
            options: Options(responseType: ResponseType.bytes),
          );
          if (response.data != null && response.data!.isNotEmpty) {
            final bytes = Uint8List.fromList(response.data!);
            downloadedImages.add({
              'bytes': bytes,
              'fileName': filename,
            });
            archive.addFile(ArchiveFile(filename, bytes.length, bytes));
          }
        } catch (e) {
          debugPrint('Failed downloading image $i: $e');
        }
      }

      scaffoldMessenger?.hideCurrentSnackBar();

      if (downloadedImages.isEmpty) {
        final activeContext = mounted ? context : AppRouter.rootNavigatorKey.currentContext;
        if (activeContext != null) {
          ScaffoldMessenger.maybeOf(activeContext)?.showSnackBar(
            const SnackBar(
              content: Text('Failed to download property images.'),
              backgroundColor: CRMColors.danger,
              duration: Duration(seconds: 3),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      final zipEncoder = ZipEncoder();
      final zipEncoded = zipEncoder.encode(archive);
      final zipBytes = zipEncoded != null ? Uint8List.fromList(zipEncoded) : null;
      final zipFilename = '${code}_images.zip';

      int totalCount = downloadedImages.length;

      if (kIsWeb) {
        if (zipBytes != null) {
          await FileDownloader.download(zipBytes, zipFilename);
        }
      } else if (Platform.isAndroid) {
        if (zipBytes != null) {
          await GalleryMediaSaver.saveZipToDownloads(
            bytes: zipBytes,
            fileName: zipFilename,
          );
        }

        final albumName = 'PropKart - ${code}';
        final galleryCount = await GalleryMediaSaver.saveImagesToGallery(
          images: downloadedImages,
          albumName: albumName,
        );
        if (galleryCount > 0) {
          totalCount = galleryCount;
        }
      } else {
        if (zipBytes != null) {
          await GalleryMediaSaver.saveZipToDownloads(
            bytes: zipBytes,
            fileName: zipFilename,
          );
        }
        final savedCount = await GalleryMediaSaver.saveImagesToGallery(
          images: downloadedImages,
          albumName: code,
        );
        if (savedCount > 0) {
          totalCount = savedCount;
        }
      }

      final notificationTitle = 'Images Downloaded';
      final successNotificationText = '$totalCount ${totalCount == 1 ? 'image' : 'images'} downloaded successfully! All images downloaded successfully.';

      // 1. Android System Notification (Notification bar / shade)
      if (!kIsWeb && Platform.isAndroid) {
        try {
          PlatformNotifier.showNotification(
            title: notificationTitle,
            body: '$totalCount ${totalCount == 1 ? 'image' : 'images'} downloaded successfully!',
            data: {'type': 'images_downloaded'},
          );
        } catch (e) {
          debugPrint('Error showing Android platform notification: $e');
        }
      }

      // 2. In-App Notification Center
      try {
        NotificationCenter.addNotification(
          id: 'images_downloaded_${DateTime.now().millisecondsSinceEpoch}',
          title: notificationTitle,
          message: successNotificationText,
          type: 'general',
          route: '/properties',
          notifyToast: false,
        );
      } catch (_) {}

      // 3. In-App Floating SnackBar
      final activeContext = mounted ? context : AppRouter.rootNavigatorKey.currentContext;
      if (activeContext != null) {
        final messenger = ScaffoldMessenger.maybeOf(activeContext);
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    successNotificationText,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: CRMColors.success,
            duration: const Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDownloadingImages = false;
        });
      } else {
        _isDownloadingImages = false;
      }
    }
  }

  Widget _buildShortlistedHeaderIconButton(BuildContext context) {
    return Tooltip(
      message: 'View Shortlisted Properties',
      child: InkWell(
        onTap: () {
          if (widget.showHeaderClose && Navigator.canPop(context)) {
            Navigator.pop(context);
          }
          context.go('/search?categoryTab=Shortlisted');
        },
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: CRMColors.backgroundOf(context),
                shape: BoxShape.circle,
                border: Border.all(
                  color: _shortlistedPropertyIds.isNotEmpty
                      ? Colors.red
                      : CRMColors.borderOf(context).withOpacity(0.6),
                ),
              ),
              child: Icon(
                _shortlistedPropertyIds.isNotEmpty
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: _shortlistedPropertyIds.isNotEmpty
                    ? Colors.red
                    : CRMColors.textMutedOf(context),
                size: 20,
              ),
            ),
            if (_shortlistedPropertyIds.isNotEmpty)
              Positioned(
                top: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 18,
                    minHeight: 18,
                  ),
                  child: Text(
                    '${_shortlistedPropertyIds.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Actual creator (Admin / Sales / Telecaller) of the property from the server; false when unavailable.
  Future<bool> _fetchPropertyCreator() async {
    final id = _property.id;
    if (id.isEmpty || id.startsWith('temp_')) return false;
    try {
      final response = await DioClient.dio.get('/properties/$id/creator');
      final data = response.data is Map ? response.data['data'] : null;
      final creator = data is Map ? data['creator'] : null;
      if (creator is! Map) return false;
      final name = (creator['name'] ?? '').toString().trim();
      final mobile = (creator['mobile'] ?? '').toString().trim();
      if (name.isEmpty && mobile.isEmpty) return false;
      if (mounted) {
        setState(() {
          _creatorName = name.isEmpty ? null : name;
          _salesPersonMobile = mobile.isEmpty ? null : mobile;
          _isLoadingSalesPersonMobile = false;
        });
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _fetchSalesPersonMobile() async {
    if (await _fetchPropertyCreator()) return;
    try {
      final users = await UsersRepository().getUsers();
      final targetId = _property.adminId ?? _property.createdBy;
      final targetName = _property.createdByName.toLowerCase().trim();

      final matchedUser = users.firstWhere(
        (u) =>
            u.id == targetId ||
            (targetName.isNotEmpty &&
                u.fullName.toLowerCase().trim() == targetName) ||
            (u.adminId == targetId),
        orElse: () => users.firstWhere(
          (u) =>
              targetName.isNotEmpty &&
              u.fullName.toLowerCase().trim().contains(targetName),
          orElse: () => const UserModel(
            id: '',
            roleId: '',
            roleName: '',
            fullName: '',
            email: '',
            isActive: true,
          ),
        ),
      );

      if (mounted) {
        setState(() {
          if (matchedUser.mobile != null && matchedUser.mobile!.isNotEmpty) {
            _salesPersonMobile = matchedUser.mobile;
          } else {
            _salesPersonMobile = null;
          }
          _isLoadingSalesPersonMobile = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingSalesPersonMobile = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollSpy);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScrollSpy() {
    if (!mounted) return;
    bool nextPinned = _isTabsPinned;
    final rootBox = _scrollRootKey.currentContext?.findRenderObject() as RenderBox?;
    final tabsBox = _tabsAnchorKey.currentContext?.findRenderObject() as RenderBox?;
    if (rootBox != null && rootBox.hasSize && tabsBox != null && tabsBox.hasSize) {
      final dy = tabsBox.localToGlobal(Offset.zero, ancestor: rootBox).dy;
      nextPinned = dy <= 0;
    }

    final sections = <({String id, GlobalKey key})>[
      (id: 'ov', key: _overviewKey),
      (id: 'spec', key: _specsKey),
      (id: 'loc', key: _locationKey),
      (id: 'amen', key: _amenitiesKey),
      (id: 'keys', key: _contactsKey),
      (id: 'exp', key: _investKey),
      (id: 'sim', key: _similarKey),
    ];
    String nextId = _activeTabId;
    for (final sec in sections) {
      final ctx = sec.key.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top <= 240) {
        nextId = sec.id;
      }
    }
    if (nextId != _activeTabId || nextPinned != _isTabsPinned) {
      setState(() {
        _activeTabId = nextId;
        _isTabsPinned = nextPinned;
      });
    }
  }

  void _scrollToSectionById(String id) {
    final map = {
      'ov': _overviewKey,
      'spec': _specsKey,
      'loc': _locationKey,
      'amen': _amenitiesKey,
      'keys': _contactsKey,
      'exp': _investKey,
      'sim': _similarKey,
    };
    final key = map[id];
    if (key != null) {
      setState(() => _activeTabId = id);
      _scrollToSection(key);
    }
  }

  void _scrollToSection(GlobalKey key) {
    final context = key.currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _openImageViewer(int initialIndex) {
    if (_property.images.isEmpty) return;
    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (_) => CRMImageZoomViewer(
        images: _property.images,
        initialIndex: initialIndex,
        downloadFileNamePrefix:
            _property.propertyCode.isNotEmpty ? _property.propertyCode : 'property',
      ),
    );
  }

  void _openVideoModal() {
    if (_property.videos.isEmpty) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(24),
        child: SizedBox(
          width: 760,
          height: 440,
          child: Stack(
            children: [
              CRMVideoSlider(videos: _property.videos),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleEditProperty(
    BuildContext context, {
    int initialStep = 0,
    String? highlightFieldKey,
  }) async {
    PropertiesBloc? bloc;
    PropertyMetadataModel? metadata;
    try {
      bloc = context.read<PropertiesBloc>();
      final st = bloc.state;
      if (st is PropertiesLoaded && st.metadata != null) {
        metadata = st.metadata;
      }
    } catch (_) {}

    if (metadata == null) {
      try {
        final repo = PropertiesRepository();
        var loaded = await repo.getPropertyMetadata();
        if (loaded.categories.isEmpty && loaded.cities.isEmpty) {
          loaded = await repo.getPropertyMetadata(forceRefresh: true);
        }
        metadata = loaded;
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Unable to load property form metadata: $e')),
          );
        }
        return;
      }
    }

    if (!context.mounted) return;
    final resolvedMeta = metadata;
    final listingTab = _property.listingTypeName.toLowerCase() == 'rent'
        ? 'Rent'
        : 'Re-sale';

    await Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: CRMMotion.fast,
        reverseTransitionDuration: CRMMotion.press,
        pageBuilder: (_, _, _) {
          final screen = AddEditPropertyScreen(
            metadata: resolvedMeta,
            property: _property,
            activeTab: 'All Listings',
            activeListingTab: listingTab,
            initialStep: initialStep,
            highlightFieldKey: highlightFieldKey,
          );
          if (bloc != null) {
            return BlocProvider.value(value: bloc, child: screen);
          }
          return BlocProvider(
            create: (_) => PropertiesBloc(),
            child: screen,
          );
        },
      ),
    );
    if (mounted) {
      _refreshPropertyDetails();
    }
  }

  Future<void> _copyText(String value, String toast) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(toast), duration: const Duration(seconds: 2)),
      );
    }
  }

  Future<void> _launchPhone(String mobile) async {
    final clean = mobile.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No mobile number available.')),
        );
      }
      return;
    }
    final uri = Uri.parse('tel:+91$clean');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (_) {}
  }

  Future<void> _launchWhatsApp(String mobile, String message) async {
    final clean = mobile.replaceAll(RegExp(r'\D'), '');
    if (clean.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No mobile number available.')),
        );
      }
      return;
    }
    final targetNum = clean.length == 10
        ? '91$clean'
        : (clean.startsWith('91') ? clean : '91$clean');
    final encoded = Uri.encodeComponent(message);
    final uri = Uri.parse('https://wa.me/$targetNum?text=$encoded');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _openGoogleMaps() async {
    final query = (_property.latitude != null && _property.longitude != null)
        ? '${_property.latitude},${_property.longitude}'
        : '${_property.title} ${_property.areaName} ${_property.cityName}';
    final uri = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(query)}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Widget _buildRightContactSellerCard(BuildContext context, PropertyModel property, auth_model.UserModel? currentUser) {
    final sellerName = (_creatorName != null && _creatorName!.isNotEmpty)
        ? _creatorName!
        : property.createdByName.isNotEmpty
            ? property.createdByName
            : (property.ownerName.isNotEmpty ? property.ownerName : 'NB PROPERTYTECH');
    final parts = sellerName.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : (sellerName.length >= 2 ? sellerName.substring(0, 2).toUpperCase() : 'NP');

    final displayMobile = _salesPersonMobile;
    final dark = PvTokens.isDark(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Amber Tip Banner (.pd-tip)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: dark ? PvTokens.amberBgDark : PvTokens.amberBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: dark
                  ? PvTokens.amber.withValues(alpha: 0.35)
                  : PvTokens.amberBorder,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.bolt_rounded,
                  color: dark ? const Color(0xFFFBBF24) : PvTokens.amberInk,
                  size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Great choice! Nice neighbourhood around',
                  style: TextStyle(
                    color: dark ? const Color(0xFFFCD34D) : PvTokens.amberInk,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Contact Sales Person Card (.pd-card.pd-sales)
        PdSectionCard(
          title: 'Contact Sales Person',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF4C1D35)
                              : const Color(0xFFFCE7F3),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            initials,
                            style: TextStyle(
                              color: dark
                                  ? const Color(0xFFF9A8D4)
                                  : const Color(0xFFBE185D),
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: PvTokens.panelBg(context),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sellerName,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.ink(context),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'PropKart Expert Pro',
                          style: TextStyle(
                            fontSize: 12,
                            color: PvTokens.muted(context),
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 250),
                          child: _isMobileRevealed
                              ? InkWell(
                                  key: const ValueKey('revealed_mobile'),
                                  onTap: () => _launchPhone(displayMobile ?? ''),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.phone_rounded,
                                          size: 12,
                                          color: PvTokens.emeraldPillText(context)),
                                      const SizedBox(width: 4),
                                      Text(
                                        displayMobile ?? 'No Mobile Added',
                                        style: TextStyle(
                                          color: PvTokens.emeraldPillText(context),
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : InkWell(
                                  key: const ValueKey('unrevealed_mobile'),
                                  onTap: () =>
                                      setState(() => _isMobileRevealed = true),
                                  borderRadius: BorderRadius.circular(4),
                                  child: Text(
                                    'View Mobile Number',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: PvTokens.emeraldPillText(context),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _isMobileRevealed = true);
                        _launchPhone(displayMobile ?? '');
                      },
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        side: BorderSide(color: PvTokens.line(context)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        foregroundColor: PvTokens.ink(context),
                      ),
                      icon: const Icon(Icons.phone_outlined, size: 15),
                      label: const Text('Call',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _launchWhatsApp(
                        displayMobile ?? '',
                        'Hi $sellerName, I am interested in ${property.propertyCode} - ${property.title}',
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        backgroundColor: dark
                            ? const Color(0xFF064E3B).withValues(alpha: 0.3)
                            : const Color(0xFFF0FDF4),
                        side: BorderSide(
                          color: dark
                              ? const Color(0xFF10B981).withValues(alpha: 0.4)
                              : const Color(0xFFBBF7D0),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        foregroundColor: dark
                            ? const Color(0xFF34D399)
                            : const Color(0xFF15803D),
                      ),
                      icon: const Icon(Icons.chat_outlined, size: 15),
                      label: const Text('WhatsApp',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 42,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _hasClickedContact
                        ? PvTokens.softBg(context)
                        : PvTokens.green,
                    foregroundColor:
                        _hasClickedContact ? PvTokens.ink(context) : Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () async {
                    setState(() {
                      _hasClickedContact = true;
                      _isMobileRevealed = true;
                    });
                    final targetMobile = displayMobile ?? '';
                    final cleanMobile = targetMobile.replaceAll(RegExp(r'\D'), '');
                    if (cleanMobile.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No mobile number registered for this sales person.'),
                        ),
                      );
                      return;
                    }
                    final targetNum = cleanMobile.length == 10
                        ? '91$cleanMobile'
                        : (cleanMobile.startsWith('91') ? cleanMobile : '91$cleanMobile');
                    final msgText = Uri.encodeComponent(
                      'Hi $sellerName, I am interested in property ${property.propertyCode} - ${property.title}',
                    );
                    final uri = Uri.parse('https://wa.me/$targetNum?text=$msgText');
                    final apiUri = Uri.parse('https://api.whatsapp.com/send?phone=$targetNum&text=$msgText');
                    try {
                      if (await canLaunchUrl(uri)) {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } else if (await canLaunchUrl(apiUri)) {
                        await launchUrl(apiUri, mode: LaunchMode.externalApplication);
                      } else {
                        await launchUrl(uri, mode: LaunchMode.platformDefault);
                      }
                    } catch (_) {}

                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Row(
                            children: [
                              const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Contacting Sales Person $sellerName ($targetMobile)...',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          backgroundColor: const Color(0xFF25D366),
                          duration: const Duration(seconds: 4),
                        ),
                      );
                    }
                  },
                  child: Text(
                    _hasClickedContact ? 'Contacted' : 'Contact Sales Person',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: Checkbox(
                      value: _isAgreedToContact,
                      onChanged: (val) =>
                          setState(() => _isAgreedToContact = val ?? false),
                      activeColor: PvTokens.green,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'I agree to be contacted via WhatsApp, SMS, phone and email.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: PvTokens.muted(context),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Quick Actions Card (.pd-qa + #pdShortL)
        PdSectionCard(
          title: 'Quick Actions',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildQuickActionTile(
                      context,
                      icon: Icons.people_outline_rounded,
                      label: 'Match leads',
                      onTap: () => PropertyMatchLeadsDialog.show(
                        context,
                        property: property,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildQuickActionTile(
                      context,
                      icon: _isShortlisted
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      label: _isShortlisted ? 'Shortlisted' : 'Shortlist',
                      isActive: _isShortlisted,
                      onTap: _toggleShortlist,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              InkWell(
                onTap: () {
                  if (widget.showHeaderClose && Navigator.canPop(context)) {
                    Navigator.pop(context);
                  }
                  context.go('/search?categoryTab=Shortlisted');
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: dark
                        ? const Color(0xFF3A1E2A)
                        : const Color(0xFFFDF2F8),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: dark
                          ? const Color(0xFFBE185D).withValues(alpha: 0.4)
                          : const Color(0xFFFBCFE8),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Text(
                        '♥',
                        style: TextStyle(color: Color(0xFFBE185D), fontSize: 14),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Shortlisted Properties',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: dark
                                ? const Color(0xFFF9A8D4)
                                : const Color(0xFFBE185D),
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 2),
                        decoration: BoxDecoration(
                          color: PvTokens.rose,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${_shortlistedPropertyIds.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '→',
                        style: TextStyle(
                          fontSize: 14,
                          color: dark
                              ? const Color(0xFFF9A8D4)
                              : const Color(0xFFBE185D),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Explore Options in Area (moved into sidebar on desktop like property.html!)
        KeyedSubtree(
          key: _investKey,
          child: _buildInvestmentOptionsCard(context, property),
        ),
      ],
    );
  }

  Widget _buildQuickActionTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    final dark = PvTokens.isDark(context);
    return Material(
      color: isActive
          ? (dark ? const Color(0xFF3A1E2A) : const Color(0xFFFDF2F8))
          : PvTokens.pageBg(context),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 42,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isActive
                  ? (dark
                      ? const Color(0xFFBE185D).withValues(alpha: 0.5)
                      : const Color(0xFFF9A8D4))
                  : PvTokens.line(context),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: isActive
                    ? PvTokens.rose
                    : PvTokens.emeraldPillText(context),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: isActive
                        ? (dark
                            ? const Color(0xFFF9A8D4)
                            : const Color(0xFFBE185D))
                        : PvTokens.ink2(context),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final property = _property;
    final showHeaderClose = widget.showHeaderClose;
    final mediaQuery = MediaQuery.of(context);
    final screenWidth = mediaQuery.size.width;
    final isMobile = screenWidth < 768;

    final authState = context.read<AuthBloc>().state;
    bool isUserAdminOrSuperAdmin = false;
    auth_model.UserModel? currentUser;
    if (authState is Authenticated) {
      currentUser = authState.user;
      final role = currentUser.role;
      isUserAdminOrSuperAdmin = role == 'Admin' || role == 'Super Admin';
    }

    final List<PdKvData> pricingItems = [];
    if (_isValidValue(property.listingTypeName)) {
      pricingItems.add(PdKvData(label: 'Listing Type', value: property.listingTypeName, icon: Icons.sell_outlined));
    }
    if (_isValidValue(property.categoryName)) {
      pricingItems.add(PdKvData(label: 'Category', value: property.categoryName, icon: Icons.category_outlined));
    }
    if (_isValidValue(property.propertyTypeName)) {
      pricingItems.add(PdKvData(label: 'Property Type', value: property.propertyTypeName, icon: Icons.home_work_outlined));
    }
    if (_isValidValue(property.configurationName)) {
      pricingItems.add(PdKvData(label: 'Configuration', value: property.configurationName!, icon: Icons.grid_view_rounded));
    }
    if (_isValidValue(property.statusDisplayName)) {
      pricingItems.add(PdKvData(label: 'Status', value: property.statusDisplayName, icon: Icons.check_circle_outline_rounded));
    }
    final isRent = property.listingTypeName.toLowerCase() == 'rent';
    pricingItems.add(PdKvData(
      label: isRent ? 'Monthly Rent' : 'Price',
      value: '₹${BudgetFormatter.format(property.price)}',
      icon: Icons.currency_rupee_rounded,
    ));
    pricingItems.add(PdKvData(
      label: 'Price Negotiable',
      value: property.isNegotiable ? 'Yes' : 'No',
      icon: Icons.handshake_outlined,
    ));
    if (isRent && property.deposit > 0) {
      pricingItems.add(PdKvData(
        label: 'Security Deposit',
        value: '₹${BudgetFormatter.format(property.deposit)}',
        icon: Icons.account_balance_wallet_outlined,
      ));
    }
    if (property.maintenance > 0) {
      pricingItems.add(PdKvData(
        label: 'Maintenance',
        value: '₹${BudgetFormatter.format(property.maintenance)}/mo',
        icon: Icons.build_circle_outlined,
      ));
    } else {
      pricingItems.add(PdKvData(
        label: 'Maintenance',
        value: 'Not added',
        icon: Icons.build_circle_outlined,
        isMutedPlaceholder: true,
        onAddTap: () => _handleEditProperty(
          context,
          initialStep: 2,
          highlightFieldKey: 'maintenance',
        ),
      ));
    }
    if (property.brokerage != null && property.brokerage! > 0) {
      pricingItems.add(PdKvData(
        label: 'Brokerage Amount',
        value: '₹${BudgetFormatter.format(property.brokerage!)}',
        icon: Icons.handshake_outlined,
      ));
    } else {
      pricingItems.add(PdKvData(
        label: 'Brokerage Amount',
        value: 'Not added',
        icon: Icons.handshake_outlined,
        isMutedPlaceholder: true,
        onAddTap: () => _handleEditProperty(
          context,
          initialStep: 2,
          highlightFieldKey: 'brokerage',
        ),
      ));
    }

    final List<PdKvData> specsItems = [];
    if (property.bedrooms > 0) {
      specsItems.add(PdKvData(label: 'Bedrooms', value: '${property.bedrooms}', icon: Icons.king_bed_outlined));
    }
    if (property.bathrooms > 0) {
      specsItems.add(PdKvData(label: 'Bathrooms', value: '${property.bathrooms}', icon: Icons.bathtub_outlined));
    }
    if (property.balconies > 0) {
      specsItems.add(PdKvData(label: 'Balconies', value: '${property.balconies}', icon: Icons.balcony_outlined));
    }
    if (property.floorNo != null || property.totalFloor != null) {
      String floorStr = '';
      if (property.floorNo != null && property.totalFloor != null) {
        floorStr = '${property.floorNo} of ${property.totalFloor}';
      } else if (property.floorNo != null) {
        floorStr = '${property.floorNo}';
      } else {
        floorStr = 'Total Floors: ${property.totalFloor}';
      }
      specsItems.add(PdKvData(label: 'Floor', value: floorStr, icon: Icons.layers_outlined));
    }
    if (property.superBuiltupArea != null && property.superBuiltupArea! > 0) {
      specsItems.add(PdKvData(
        label: 'Super Built-up Area',
        value: '${property.superBuiltupArea!.toStringAsFixed(0)} sq.ft',
        icon: Icons.square_foot_outlined,
      ));
    }
    final hasCarpet = property.carpetArea != null && property.carpetArea! > 0;
    specsItems.add(PdKvData(
      label: 'Carpet Area Size',
      value: hasCarpet ? '${property.carpetArea!.toStringAsFixed(0)} sq.ft' : 'Not added',
      icon: Icons.aspect_ratio_rounded,
      isMutedPlaceholder: !hasCarpet,
      onAddTap: !hasCarpet
          ? () => _handleEditProperty(
                context,
                initialStep: 2,
                highlightFieldKey: 'carpet_area',
              )
          : null,
    ));
    final hasPlot = property.plotArea != null && property.plotArea! > 0;
    specsItems.add(PdKvData(
      label: 'Plot Area Size',
      value: hasPlot ? '${property.plotArea!.toStringAsFixed(0)} sq.yds' : 'Not added',
      icon: Icons.terrain_outlined,
      isMutedPlaceholder: !hasPlot,
      onAddTap: !hasPlot
          ? () => _handleEditProperty(
                context,
                initialStep: 2,
                highlightFieldKey: 'plot_area',
              )
          : null,
    ));
    final hasFacing = _isValidValue(property.facingTypeName);
    specsItems.add(PdKvData(
      label: 'Facing',
      value: hasFacing ? property.facingTypeName! : 'Not added',
      icon: Icons.compass_calibration_outlined,
      isMutedPlaceholder: !hasFacing,
      onAddTap: !hasFacing
          ? () => _handleEditProperty(
                context,
                initialStep: 2,
                highlightFieldKey: 'facing',
              )
          : null,
    ));
    final hasAge = property.ageOfProperty != null && property.ageOfProperty! > 0;
    if (hasAge) {
      final ageVal = property.ageOfProperty!;
      String ageDisplay;
      if (ageVal <= 1) {
        ageDisplay = '0 to 1 years';
      } else if (ageVal <= 5) {
        ageDisplay = '1 to 5 years';
      } else if (ageVal <= 10) {
        ageDisplay = '5 to 10 years';
      } else if (ageVal <= 14) {
        ageDisplay = '10+ years';
      } else if (ageVal <= 19) {
        ageDisplay = '15+ years';
      } else {
        ageDisplay = '20+ years';
      }
      specsItems.add(PdKvData(label: 'Property Age', value: ageDisplay, icon: Icons.hourglass_empty_rounded));
    } else {
      specsItems.add(PdKvData(
        label: 'Property Age',
        value: 'Not added',
        icon: Icons.hourglass_empty_rounded,
        isMutedPlaceholder: true,
        onAddTap: () => _handleEditProperty(
          context,
          initialStep: 2,
          highlightFieldKey: 'property_age',
        ),
      ));
    }
    if (_isValidValue(property.furnishingTypeName)) {
      specsItems.add(PdKvData(label: 'Furnishing', value: property.furnishingTypeName!, icon: Icons.chair_outlined));
    }
    final availFrom = property.availableFromFormatted;
    specsItems.add(PdKvData(
      label: 'Available From',
      value: availFrom ?? 'Immediately',
      icon: Icons.event_available_rounded,
    ));
    if (property.parking > 0) {
      specsItems.add(PdKvData(label: 'Parking', value: _getParkingDisplay(property.parking), icon: Icons.local_parking_rounded));
    }

    final int missingSpecsCount = (hasCarpet ? 0 : 1) + (hasPlot ? 0 : 1) + (hasFacing ? 0 : 1) + (hasAge ? 0 : 1);
    final int completenessPct = (100 - missingSpecsCount * 7).clamp(50, 100);

    final List<PdKvData> locationItems = [];
    if (_isValidValue(property.cityName)) {
      locationItems.add(PdKvData(label: 'City', value: property.cityName, icon: Icons.location_city_outlined));
    }
    if (_isValidValue(property.areaName)) {
      locationItems.add(PdKvData(label: 'Area / Locality', value: property.areaName, icon: Icons.map_outlined));
    }
    if (_isValidValue(property.landmark)) {
      locationItems.add(PdKvData(label: 'Landmark', value: property.landmark!, icon: Icons.landscape_outlined));
    }
    if (_isValidValue(property.pincode)) {
      locationItems.add(PdKvData(label: 'Pincode', value: property.pincode, icon: Icons.pin_drop_outlined));
    }
    final hasBlockWing = _isValidValue(property.blockWing);
    locationItems.add(PdKvData(
      label: 'Block / Wing',
      value: hasBlockWing ? property.blockWing! : 'Not added',
      icon: Icons.domain_outlined,
      isMutedPlaceholder: !hasBlockWing,
      onAddTap: !hasBlockWing
          ? () => _handleEditProperty(
                context,
                initialStep: 1,
                highlightFieldKey: 'block_wing',
              )
          : null,
    ));
    final hasFlatNo = _isValidValue(property.flatNo);
    locationItems.add(PdKvData(
      label: 'Flat Number',
      value: hasFlatNo ? property.flatNo! : 'Not added',
      icon: Icons.tag_rounded,
      isMutedPlaceholder: !hasFlatNo,
      onAddTap: !hasFlatNo
          ? () => _handleEditProperty(
                context,
                initialStep: 1,
                highlightFieldKey: 'flat_no',
              )
          : null,
    ));
    if (_isValidValue(property.section)) {
      locationItems.add(PdKvData(label: 'વિભાગ (Section)', value: property.section!, icon: Icons.grid_view_rounded));
    }
    final st1 = (_isValidValue(property.addressStreet1)) ? property.addressStreet1! : property.address;
    if (_isValidValue(st1)) {
      locationItems.add(PdKvData(label: 'Address Street 1', value: st1, icon: Icons.home_outlined));
    }
    if (_isValidValue(property.addressStreet2)) {
      locationItems.add(PdKvData(label: 'Address Street 2', value: property.addressStreet2!, icon: Icons.add_road_outlined));
    }
    if (property.latitude != null && property.longitude != null) {
      locationItems.add(PdKvData(
        label: 'Coordinates',
        value: '${property.latitude!.toStringAsFixed(5)}, ${property.longitude!.toStringAsFixed(5)}',
        icon: Icons.my_location_outlined,
      ));
    }

    final hasOwnerEmail = _isValidValue(property.ownerEmail);
    final hasRefer = _isValidValue(property.brokerName);
    final hasKeysWith = _isValidValue(property.keysWith);
    String brokerageVal = _isValidValue(property.brokerageTypeName) ? property.brokerageTypeName! : '--';
    if (brokerageVal == '--' && _isValidValue(property.brokerageTypeId)) {
      try {
        final blocState = context.read<PropertiesBloc>().state;
        if (blocState is PropertiesLoaded && blocState.metadata != null) {
          final found = blocState.metadata!.brokerages.where(
            (b) => b.id == property.brokerageTypeId || b.name == property.brokerageTypeId,
          );
          if (found.isNotEmpty) {
            brokerageVal = found.first.name;
          }
        }
      } catch (_) {}
    }
    final hasBrokerageConf = brokerageVal != '--';

    final List<PdKvData> contactsKvItems = [
      PdKvData(
        label: 'Email',
        value: hasOwnerEmail ? property.ownerEmail! : 'Not added',
        icon: Icons.email_outlined,
        isMutedPlaceholder: !hasOwnerEmail,
        onAddTap: !hasOwnerEmail
            ? () => _handleEditProperty(
                  context,
                  initialStep: 3,
                  highlightFieldKey: 'owner_email',
                )
            : null,
      ),
      PdKvData(
        label: 'Refer Name / Key Collect',
        value: hasRefer ? property.brokerName! : 'Not added',
        icon: Icons.vpn_key_outlined,
        isMutedPlaceholder: !hasRefer,
        onAddTap: !hasRefer
            ? () => _handleEditProperty(
                  context,
                  initialStep: 3,
                  highlightFieldKey: 'broker_name',
                )
            : null,
      ),
      PdKvData(
        label: 'Keys With',
        value: hasKeysWith ? property.keysWith! : 'Not added',
        icon: Icons.key_outlined,
        isMutedPlaceholder: !hasKeysWith,
        onAddTap: !hasKeysWith
            ? () => _handleEditProperty(
                  context,
                  initialStep: 3,
                  highlightFieldKey: 'keys_with',
                )
            : null,
      ),
      PdKvData(
        label: 'Brokerage Confirmation',
        value: hasBrokerageConf ? brokerageVal : 'Not added',
        icon: Icons.percent_rounded,
        isMutedPlaceholder: !hasBrokerageConf,
        onAddTap: !hasBrokerageConf
            ? () => _handleEditProperty(
                  context,
                  initialStep: 2,
                  highlightFieldKey: 'brokerage_type',
                )
            : null,
      ),
    ];

    final areaStripStr = property.superBuiltupArea != null && property.superBuiltupArea! > 0
        ? '${property.superBuiltupArea!.toStringAsFixed(0)} sq.ft'
        : (property.carpetArea != null && property.carpetArea! > 0
            ? '${property.carpetArea!.toStringAsFixed(0)} sq.ft'
            : '--');
    final floorStripStr = property.floorNo != null
        ? '${property.floorNo} of ${property.totalFloor ?? '-'}'
        : (property.totalFloor != null ? 'Total ${property.totalFloor}' : '--');

    final quickSpecs = <PdKvData>[
      PdKvData(
        label: 'Configuration',
        value: _isValidValue(property.configurationName)
            ? '${property.configurationName!} ${property.propertyTypeName}'.trim()
            : (property.propertyTypeName.isNotEmpty ? property.propertyTypeName : '--'),
        icon: Icons.home_outlined,
      ),
      PdKvData(label: 'Super built-up', value: areaStripStr, icon: Icons.grid_view_outlined),
      PdKvData(label: 'Floor', value: floorStripStr, icon: Icons.layers_outlined),
      PdKvData(
        label: 'Furnishing',
        value: _isValidValue(property.furnishingTypeName) ? property.furnishingTypeName! : 'Unfurnished',
        icon: Icons.chair_outlined,
      ),
      PdKvData(
        label: 'Bath · Balcony',
        value: '${property.bathrooms} Bath · ${property.balconies} Balc',
        icon: Icons.bathtub_outlined,
      ),
      PdKvData(
        label: 'Available from',
        value: property.availableFromFormatted ?? 'Immediately',
        icon: Icons.calendar_today_outlined,
      ),
    ];

    final areaLabel = property.areaName.isNotEmpty
        ? property.areaName
        : (property.cityName.isNotEmpty ? property.cityName : 'Area');
    final listedDateStr = DateFormat('dd MMM yyyy').format(property.createdAt);
    final showCreator = isUserAdminOrSuperAdmin &&
        _isValidValue(property.createdByName) &&
        (currentUser?.role == 'Super Admin' ||
            (currentUser?.role == 'Admin' &&
                (property.createdBy == currentUser?.id ||
                    property.adminId == currentUser?.id)));
    final remarksVal = _isValidValue(property.remarks) ? property.remarks! : 'None';
    final dark = PvTokens.isDark(context);
    final hasDesktopSide = screenWidth >= 1050;
    final ownerNameDisplay = _isValidValue(property.ownerName) ? property.ownerName : 'Owner';
    final ownerParts = ownerNameDisplay.trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty).toList();
    final ownerInitials = ownerParts.length >= 2
        ? '${ownerParts[0][0]}${ownerParts[1][0]}'.toUpperCase()
        : (ownerNameDisplay.length >= 2 ? ownerNameDisplay.substring(0, 2).toUpperCase() : 'OW');

    final tabsList = <({String id, String label})>[
      (id: 'ov', label: 'Overview'),
      (id: 'spec', label: 'Specifications'),
      (id: 'loc', label: 'Location'),
      (id: 'amen', label: 'Amenities'),
      (id: 'keys', label: 'Contacts & Keys'),
      (id: 'exp', label: 'Explore $areaLabel'),
      (id: 'sim', label: 'Similar Properties'),
    ];

    final mainCards = Column(
      key: _leftColumnKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Pricing & Listing (#pd-ov)
        KeyedSubtree(
          key: _overviewKey,
          child: PdSectionCard(
            title: 'Pricing & Listing',
            subtitle: '${isRent ? 'Rent' : 'Sale'} terms and listing classification',
            child: PdKvGrid(items: pricingItems),
          ),
        ),
        const SizedBox(height: 16),

        // 2. Specifications & Floor Details (#pd-spec)
        KeyedSubtree(
          key: _specsKey,
          child: PdSectionCard(
            title: 'Specifications & Floor Details',
            subtitle: 'Size, layout and physical details',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: missingSpecsCount == 0
                    ? PvTokens.emeraldPillBg(context)
                    : (dark ? PvTokens.amberBgDark : PvTokens.amberBg),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: missingSpecsCount == 0
                      ? PvTokens.emeraldPillBorder(context)
                      : (dark
                          ? PvTokens.amber.withValues(alpha: 0.4)
                          : PvTokens.amberBorder),
                ),
              ),
              child: Text(
                missingSpecsCount == 0
                    ? '100% complete'
                    : '$completenessPct% complete · $missingSpecsCount fields missing',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: missingSpecsCount == 0
                      ? PvTokens.emeraldPillText(context)
                      : (dark ? const Color(0xFFFCD34D) : PvTokens.amberInk),
                ),
              ),
            ),
            child: PdKvGrid(items: specsItems),
          ),
        ),
        const SizedBox(height: 16),

        // 3. Location & Address (#pd-loc)
        KeyedSubtree(
          key: _locationKey,
          child: PdSectionCard(
            title: 'Location & Address',
            trailing: OutlinedButton.icon(
              onPressed: _openGoogleMaps,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                side: BorderSide(color: PvTokens.line(context)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
                foregroundColor: PvTokens.ink(context),
              ),
              icon: const Icon(Icons.open_in_new_rounded, size: 14),
              label: const Text('Open in Maps',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wideLoc = constraints.maxWidth >= 560;
                final miniMap = PdLocationMiniMap(
                  latitude: property.latitude,
                  longitude: property.longitude,
                  areaName: property.areaName,
                );
                final kv = PdKvGrid(items: locationItems, desktopColumns: 2);
                if (!wideLoc) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      miniMap,
                      const SizedBox(height: 16),
                      kv,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(width: 240, child: miniMap),
                    const SizedBox(width: 18),
                    Expanded(child: kv),
                  ],
                );
              },
            ),
          ),
        ),
        if (_isValidValue(property.description) || _isValidValue(property.remarks)) ...[
          const SizedBox(height: 16),
          PdSectionCard(
            title: 'Description & Remarks',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_isValidValue(property.description)) ...[
                  Text(
                    'Description',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.muted(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  PdExpandableText(
                    text: property.description!,
                    maxLinesCollapsed: 3,
                    collapsedCharThreshold: 140,
                  ),
                ],
                if (_isValidValue(property.description) && _isValidValue(property.remarks))
                  const SizedBox(height: 12),
                if (_isValidValue(property.remarks)) ...[
                  Text(
                    'Operational CRM Remarks',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PvTokens.muted(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  PdExpandableText(
                    text: property.remarks!,
                    maxLinesCollapsed: 3,
                    collapsedCharThreshold: 140,
                  ),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),

        // 4. Amenities (#pd-amen)
        KeyedSubtree(
          key: _amenitiesKey,
          child: PdSectionCard(
            title: 'Amenities (${property.amenities.length})',
            trailing: InkWell(
              onTap: () => _handleEditProperty(
                context,
                initialStep: 2,
                highlightFieldKey: 'amenities',
              ),
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Text(
                  '+ Add amenities',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PvTokens.isDark(context)
                        ? AppShellTokens.emeraldLightText
                        : const Color(0xFF16A34A),
                  ),
                ),
              ),
            ),
            child: property.amenities.isEmpty
                ? Text(
                    'No amenities added yet.',
                    style: TextStyle(
                      fontSize: 13,
                      color: PvTokens.muted(context),
                      fontStyle: FontStyle.italic,
                    ),
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: property.amenities.map((am) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          border: Border.all(color: PvTokens.line(context)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _getAmenityIcon(am),
                              size: 15,
                              color: PvTokens.emeraldPillText(context),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              am,
                              style: TextStyle(
                                fontSize: 13,
                                color: PvTokens.ink(context),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ),
        const SizedBox(height: 16),

        // 5. Contacts & Key Management (#pd-keys)
        KeyedSubtree(
          key: _contactsKey,
          child: PdSectionCard(
            title: 'Contacts & Key Management',
            subtitle: 'Visible to your team only',
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: dark ? PvTokens.amberBgDark : PvTokens.amberBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: dark
                      ? PvTokens.amber.withValues(alpha: 0.4)
                      : PvTokens.amberBorder,
                ),
              ),
              child: Text(
                '🔒 Internal only',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: dark ? const Color(0xFFFCD34D) : PvTokens.amberInk,
                ),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Owner strip (.pd-own)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border.all(color: PvTokens.line(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF312E81)
                              : const Color(0xFFEEF2FF),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            ownerInitials,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: dark
                                  ? const Color(0xFFA5B4FC)
                                  : const Color(0xFF4338CA),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ownerNameDisplay,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context),
                              ),
                            ),
                            Text(
                              '${_isValidValue(property.ownershipTypeName) ? property.ownershipTypeName! : 'Owner'} · ${_isValidValue(property.ownerMobile) ? property.ownerMobile : 'No mobile'}',
                              style: TextStyle(
                                fontSize: 12,
                                color: PvTokens.muted(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_isValidValue(property.ownerMobile)) ...[
                        IconButton(
                          tooltip: 'Copy number',
                          onPressed: () => _copyText(
                              property.ownerMobile, 'Copied ${property.ownerMobile}'),
                          icon: Icon(Icons.copy_rounded,
                              size: 16, color: PvTokens.ink2(context)),
                        ),
                        IconButton(
                          tooltip: 'WhatsApp owner',
                          onPressed: () => _launchWhatsApp(
                            property.ownerMobile,
                            'Hi $ownerNameDisplay, regarding ${property.propertyCode} - ${property.title}',
                          ),
                          icon: Icon(Icons.chat_outlined,
                              size: 16, color: PvTokens.emeraldPillText(context)),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: PvTokens.green,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: 'Call owner',
                            onPressed: () => _launchPhone(property.ownerMobile),
                            icon: const Icon(Icons.phone_outlined,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                PdKvGrid(items: contactsKvItems, desktopColumns: 2),
                const SizedBox(height: 14),
                Divider(color: PvTokens.line(context), height: 1),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 22,
                  runSpacing: 8,
                  children: [
                    if (showCreator)
                      Text.rich(
                        TextSpan(
                          style: TextStyle(
                              fontSize: 12, color: PvTokens.muted(context)),
                          children: [
                            const TextSpan(text: 'Created by '),
                            TextSpan(
                              text: property.createdByName,
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: PvTokens.ink(context)),
                            ),
                          ],
                        ),
                      ),
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                            fontSize: 12, color: PvTokens.muted(context)),
                        children: [
                          const TextSpan(text: 'Created on '),
                          TextSpan(
                            text: DateFormat('dd-MM-yyyy')
                                .format(property.createdAt),
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context)),
                          ),
                        ],
                      ),
                    ),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Internal remark: ',
                          style: TextStyle(
                              fontSize: 12, color: PvTokens.muted(context)),
                        ),
                        PdExpandableText(
                          text: remarksVal,
                          maxLinesCollapsed: 1,
                          collapsedCharThreshold: 60,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: PvTokens.ink(context),
                          ),
                        ),
                        if (remarksVal == 'None')
                          InkWell(
                            onTap: () => _handleEditProperty(
                              context,
                              initialStep: 3,
                              highlightFieldKey: 'remarks',
                            ),
                            borderRadius: BorderRadius.circular(4),
                            child: Text(
                              '+ Add remark',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PvTokens.isDark(context)
                                    ? AppShellTokens.emeraldLightText
                                    : const Color(0xFF16A34A),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );

    final hPad = isMobile ? 14.0 : 24.0;

    return Container(
      width: screenWidth,
      height: double.infinity,
      color: PvTokens.pageBg(context),
      child: SafeArea(
        child: Stack(
          key: _scrollRootKey,
          children: [
            SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 18),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1260),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Top Breadcrumb & Actions (.pd-top)
                      PdTopBar(
                        property: property,
                        showBack: showHeaderClose || widget.onClose != null,
                        onBack: widget.onClose ?? () => Navigator.pop(context),
                        onPropertiesTap: () {
                          if (showHeaderClose && Navigator.canPop(context)) {
                            Navigator.pop(context);
                          } else {
                            context.go('/properties');
                          }
                        },
                        onSupportTap: () {
                          if (showHeaderClose && Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                          context.go('/support');
                        },
                        onShareTap: () {
                          PvSharePropertiesDialog.show(
                            context,
                            properties: [property],
                            headlineBuilder: (prop) {
                              final label = _drawerShareHeadline(prop);
                              return prop.areaName.trim().isNotEmpty
                                  ? '$label in ${prop.areaName.trim()}'
                                  : label;
                            },
                          );
                        },
                        onShortlistTap: _toggleShortlist,
                        onEditTap: () => _handleEditProperty(context),
                        isShortlisted: _isShortlisted,
                      ),
                      const SizedBox(height: 18),

                      // 2. Hero Header (.pd-hd)
                      PdHeroHeader(
                        property: property,
                        listedDateLabel: listedDateStr,
                        listedByLabel: showCreator ? property.createdByName : '',
                      ),
                      const SizedBox(height: 18),

                      // 3. 5-Photo Bento Gallery (.pd-gal)
                      PdBentoGallery(
                        images: property.images,
                        videos: property.videos,
                        isDownloading: _isDownloadingImages,
                        onDownloadAll: () => _downloadAllPropertyImages(context),
                        onImageTap: _openImageViewer,
                        onVideoTap:
                            property.videos.isNotEmpty ? _openVideoModal : null,
                      ),
                      const SizedBox(height: 18),

                      // 4. 6-Column Quick Specs Strip (.pd-specs)
                      PdSpecsStrip(specs: quickSpecs),
                      const SizedBox(height: 14),

                      // 5. Inline Section Tabs Anchor (.pd-tabs)
                      KeyedSubtree(
                        key: _tabsAnchorKey,
                        child: PdSectionTabs(
                          tabs: tabsList,
                          activeId: _activeTabId,
                          onSelect: _scrollToSectionById,
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 6. Main 2-Column Layout (.pd-grid)
                      if (hasDesktopSide)
                        Row(
                          key: _gridRowKey,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: mainCards),
                            const SizedBox(width: 20),
                            SizedBox(
                              width: 380,
                              child: AnimatedBuilder(
                                animation: _scrollController,
                                builder: (context, child) {
                                  final gridBox = _gridRowKey.currentContext
                                      ?.findRenderObject() as RenderBox?;
                                  final leftBox = _leftColumnKey.currentContext
                                      ?.findRenderObject() as RenderBox?;
                                  final rightBox = _rightCardKey.currentContext
                                      ?.findRenderObject() as RenderBox?;
                                  double stickyOffset = 0.0;
                                  if (gridBox != null &&
                                      gridBox.hasSize &&
                                      leftBox != null &&
                                      leftBox.hasSize &&
                                      rightBox != null &&
                                      rightBox.hasSize) {
                                    final double maxSticky = (leftBox.size.height -
                                            rightBox.size.height)
                                        .clamp(0.0, double.infinity);
                                    final double gridTopInViewport =
                                        gridBox.localToGlobal(Offset.zero).dy;
                                    stickyOffset = (120.0 - gridTopInViewport)
                                        .clamp(0.0, maxSticky);
                                  }
                                  return Padding(
                                    padding: EdgeInsets.only(top: stickyOffset),
                                    child: child,
                                  );
                                },
                                child: KeyedSubtree(
                                  key: _rightCardKey,
                                  child: _buildRightContactSellerCard(
                                    context,
                                    property,
                                    currentUser,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        )
                      else
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            mainCards,
                            const SizedBox(height: 18),
                            KeyedSubtree(
                              key: _rightCardKey,
                              child: _buildRightContactSellerCard(
                                context,
                                property,
                                currentUser,
                              ),
                            ),
                          ],
                        ),
                      const SizedBox(height: 22),

                      // 7. Full-width Similar Properties (#pd-sim)
                      KeyedSubtree(
                        key: _similarKey,
                        child: _buildSimilarPropertiesSection(
                          context,
                          property,
                          onShortlistChanged: _loadShortlistState,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),

            // Pinned Section Tabs painted ABOVE all scrollable content (including FlutterMap)
            if (_isTabsPinned)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: PvTokens.pageBg(context),
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  alignment: Alignment.center,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1260),
                    child: PdSectionTabs(
                      tabs: tabsList,
                      activeId: _activeTabId,
                      onSelect: _scrollToSectionById,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class CRMImageSlider extends StatefulWidget {
  final List<String> images;
  final List<String> videos;
  final String? downloadFileNamePrefix;
  const CRMImageSlider({super.key, required this.images, required this.videos, this.downloadFileNamePrefix});

  @override
  State<CRMImageSlider> createState() => _CRMImageSliderState();
}

class _CRMImageSliderState extends State<CRMImageSlider> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;
  Timer? _carouselTimer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _carouselTimer?.cancel();
    if (widget.images.length > 1) {
      _carouselTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
        if (_pageController.hasClients) {
          final nextPage = (_currentIndex + 1) % widget.images.length;
          _pageController.animateToPage(
            nextPage,
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeInOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _carouselTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;
    final totalCount = images.length;
    final hasVideo = widget.videos.isNotEmpty;

    if (totalCount == 0) {
      if (hasVideo) {
        return CRMVideoSlider(videos: widget.videos);
      }
      return Container(
        height: 240,
        width: double.infinity,
        decoration: BoxDecoration(
          color: CRMColors.cardBgOf(context),
          borderRadius: BorderRadius.circular(CRMBorderRadius.card),
          border: Border.all(color: CRMColors.borderOf(context).withOpacity(0.6), width: 0.5),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_outlined, color: CRMColors.textMutedOf(context), size: 48),
              const SizedBox(height: CRMSpacing.s),
              Text(
                'No Images Uploaded',
                style: CRMTypography.caption.copyWith(color: CRMColors.textMutedOf(context)),
              ),
            ],
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double height = width > 768 ? 380.0 : 260.0;
        final double spacing = 8.0;
        final bool isDesktop = width > 768;

        if (hasVideo) {
          if (isDesktop) {
            // Side-by-Side: Left is auto-sliding image, Right is video player
            final halfWidth = (width - spacing) / 2;
            return SizedBox(
              width: width,
              height: height,
              child: Row(
                children: [
                  SizedBox(
                    width: halfWidth,
                    height: height,
                    child: _buildMainImageSlider(context, height, totalCount),
                  ),
                  SizedBox(width: spacing),
                  SizedBox(
                    width: halfWidth,
                    height: height,
                    child: CRMVideoSlider(videos: widget.videos),
                  ),
                ],
              ),
            );
          } else {
            // Mobile: Stacked: Top is auto-sliding image, Bottom is video player
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildMainImageSlider(context, height, totalCount),
                SizedBox(height: spacing * 2),
                Text(
                  'Property Video',
                  style: CRMTypography.captionBold.copyWith(color: CRMColors.textOf(context)),
                ),
                const SizedBox(height: CRMSpacing.s),
                CRMVideoSlider(videos: widget.videos),
              ],
            );
          }
        }

        // NO VIDEO: Fall back to original dynamic image grids (Desktop only, Mobile is single main slider)
        if (!isDesktop) {
          return _buildMainImageSlider(context, height, totalCount);
        }

        if (totalCount == 1) {
          return _buildMainImageSlider(context, height, totalCount);
        } else if (totalCount == 2) {
          final halfWidth = (width - spacing) / 2;
          return SizedBox(
            width: width,
            height: height,
            child: Row(
              children: [
                SizedBox(
                  width: halfWidth,
                  height: height,
                  child: _buildMainImageSlider(context, height, totalCount),
                ),
                SizedBox(width: spacing),
                SizedBox(
                  width: halfWidth,
                  height: height,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                    child: _buildGalleryTile(context, images[1], 1),
                  ),
                ),
              ],
            ),
          );
        } else if (totalCount == 3) {
          final leftWidth = (width - spacing) * 0.65;
          final rightWidth = (width - spacing) * 0.35;
          final rightHeight = (height - spacing) / 2;
          return SizedBox(
            width: width,
            height: height,
            child: Row(
              children: [
                SizedBox(
                  width: leftWidth,
                  height: height,
                  child: _buildMainImageSlider(context, height, totalCount),
                ),
                SizedBox(width: spacing),
                SizedBox(
                  width: rightWidth,
                  height: height,
                  child: Column(
                    children: [
                      SizedBox(
                        width: rightWidth,
                        height: rightHeight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                          child: _buildGalleryTile(context, images[1], 1),
                        ),
                      ),
                      SizedBox(height: spacing),
                      SizedBox(
                        width: rightWidth,
                        height: rightHeight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                          child: _buildGalleryTile(context, images[2], 2),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        } else if (totalCount == 4) {
          final leftWidth = (width - spacing) * 0.6;
          final rightWidth = (width - spacing) * 0.4;
          final rightHeight = (height - (spacing * 2)) / 3;
          return SizedBox(
            width: width,
            height: height,
            child: Row(
              children: [
                SizedBox(
                  width: leftWidth,
                  height: height,
                  child: _buildMainImageSlider(context, height, totalCount),
                ),
                SizedBox(width: spacing),
                SizedBox(
                  width: rightWidth,
                  height: height,
                  child: Column(
                    children: [
                      SizedBox(
                        width: rightWidth,
                        height: rightHeight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                          child: _buildGalleryTile(context, images[1], 1),
                        ),
                      ),
                      SizedBox(height: spacing),
                      SizedBox(
                        width: rightWidth,
                        height: rightHeight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                          child: _buildGalleryTile(context, images[2], 2),
                        ),
                      ),
                      SizedBox(height: spacing),
                      SizedBox(
                        width: rightWidth,
                        height: rightHeight,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                          child: _buildGalleryTile(context, images[3], 3),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        } else {
          final leftWidth = (width - spacing) * 0.55;
          final rightWidth = (width - spacing) * 0.45;
          final rightTileWidth = (rightWidth - spacing) / 2;
          final rightTileHeight = (height - spacing) / 2;

          return SizedBox(
            width: width,
            height: height,
            child: Row(
              children: [
                SizedBox(
                  width: leftWidth,
                  height: height,
                  child: _buildMainImageSlider(context, height, totalCount),
                ),
                SizedBox(width: spacing),
                SizedBox(
                  width: rightWidth,
                  height: height,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          SizedBox(
                            width: rightTileWidth,
                            height: rightTileHeight,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                              child: _buildGalleryTile(context, images[1], 1),
                            ),
                          ),
                          SizedBox(width: spacing),
                          SizedBox(
                            width: rightTileWidth,
                            height: rightTileHeight,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                              child: _buildGalleryTile(context, images[2], 2),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: spacing),
                      Row(
                        children: [
                          SizedBox(
                            width: rightTileWidth,
                            height: rightTileHeight,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                              child: _buildGalleryTile(context, images[3], 3),
                            ),
                          ),
                          SizedBox(width: spacing),
                          SizedBox(
                            width: rightTileWidth,
                            height: rightTileHeight,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(CRMBorderRadius.card),
                              child: _buildGalleryTile(
                                context,
                                images[4],
                                4,
                                showOverlay: totalCount > 5,
                                overlayText: '+${totalCount - 5}',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }
      },
    );
  }

  Widget _buildMainImageSlider(BuildContext context, double height, int totalCount) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(CRMBorderRadius.card),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.images.length,
              onPageChanged: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              itemBuilder: (context, index) {
                return GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      barrierColor: Colors.black.withOpacity(0.9),
                      builder: (context) => CRMImageZoomViewer(
                        images: widget.images,
                        initialIndex: index,
                        downloadFileNamePrefix: widget.downloadFileNamePrefix,
                      ),
                    );
                  },
                  child: CrmNetworkImage(
                    url: widget.images[index],
                    variant: CrmImageVariant.preview,
                    cacheLogicalWidth: 800,
                    cacheLogicalHeight: 600,
                    fit: BoxFit.cover,
                    placeholder: (context) => const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2.0),
                      ),
                    ),
                    error: (context) => Container(
                      color: CRMColors.cardBgOf(context),
                      child: const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 32),
                    ),
                  ),
                );
              },
            ),
            Positioned(
              bottom: 12,
              right: 12,
              child: GestureDetector(
                onTap: () {
                  showDialog(
                    context: context,
                    barrierColor: Colors.black.withOpacity(0.9),
                    builder: (context) => CRMImageZoomViewer(
                      images: widget.images,
                      initialIndex: _currentIndex,
                      downloadFileNamePrefix: widget.downloadFileNamePrefix,
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.55),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white24, width: 0.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.photo_library_outlined, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        'View All $totalCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGalleryTile(
    BuildContext context,
    String url,
    int index, {
    bool showOverlay = false,
    String? overlayText,
  }) {
    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          barrierColor: Colors.black.withOpacity(0.9),
          builder: (context) => CRMImageZoomViewer(
            images: widget.images,
            initialIndex: index,
            downloadFileNamePrefix: widget.downloadFileNamePrefix,
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          CrmNetworkImage(
            url: url,
            variant: CrmImageVariant.preview,
            cacheLogicalWidth: 400,
            cacheLogicalHeight: 400,
            fit: BoxFit.cover,
            placeholder: (context) => const Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.0),
              ),
            ),
            error: (context) => Container(
              color: CRMColors.cardBgOf(context),
              child: Icon(Icons.broken_image_outlined,
                  color: CRMColors.textMutedOf(context), size: 32),
            ),
          ),
          if (showOverlay && overlayText != null) ...[
            Container(
              color: Colors.black.withOpacity(0.55),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      overlayText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Photos',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class CRMImageZoomViewer extends StatefulWidget {
  final List<String> images;
  final int initialIndex;

  /// When set, shows a per-image download icon; used as the downloaded file name prefix.
  final String? downloadFileNamePrefix;

  const CRMImageZoomViewer({
    super.key,
    required this.images,
    required this.initialIndex,
    this.downloadFileNamePrefix,
  });

  @override
  State<CRMImageZoomViewer> createState() => _CRMImageZoomViewerState();
}

class _CRMImageZoomViewerState extends State<CRMImageZoomViewer> {
  late PageController _pageController;
  late ScrollController _thumbScrollController;
  late int _currentIndex;
  bool _isDownloadingImage = false;
  String? _downloadStatusMessage;
  bool _downloadStatusSuccess = false;
  Timer? _downloadStatusTimer;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _thumbScrollController = ScrollController();
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToThumbnail(_currentIndex);
    });
  }

  @override
  void dispose() {
    _downloadStatusTimer?.cancel();
    _pageController.dispose();
    _thumbScrollController.dispose();
    super.dispose();
  }

  Uint8List? _zipSingleImage(String fileName, Uint8List bytes) {
    final archive = Archive()..addFile(ArchiveFile(fileName, bytes.length, bytes));
    final encoded = ZipEncoder().encode(archive);
    return encoded != null ? Uint8List.fromList(encoded) : null;
  }

  void _showDownloadStatus(String message, {required bool success}) {
    if (!mounted) return;
    _downloadStatusTimer?.cancel();
    setState(() {
      _downloadStatusMessage = message;
      _downloadStatusSuccess = success;
    });
    _downloadStatusTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _downloadStatusMessage = null);
    });
  }

  Future<void> _downloadCurrentImage() async {
    final prefix = widget.downloadFileNamePrefix;
    if (_isDownloadingImage || prefix == null || widget.images.isEmpty) return;

    final index = _currentIndex;
    final url = widget.images[index].trim();
    if (url.isEmpty) return;

    final rawExt = url.split('.').last.split('?').first.toLowerCase();
    final ext = ['jpg', 'jpeg', 'png', 'webp'].contains(rawExt) ? rawExt : 'jpg';
    final baseName = '${prefix}_image_${index + 1}';
    final fileName = '$baseName.$ext';
    final zipFileName = '$baseName.zip';
    final isMobileView = MediaQuery.sizeOf(context).width < 600;

    setState(() => _isDownloadingImage = true);
    var success = false;
    try {
      final response = await DioClient.dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      if (data != null && data.isNotEmpty) {
        final bytes = Uint8List.fromList(data);
        if (kIsWeb) {
          if (isMobileView) {
            final zipBytes = _zipSingleImage(fileName, bytes);
            if (zipBytes != null) {
              await FileDownloader.download(zipBytes, zipFileName);
              success = true;
            }
          } else {
            await FileDownloader.download(bytes, fileName);
            success = true;
          }
        } else if (Platform.isAndroid) {
          final zipBytes = _zipSingleImage(fileName, bytes);
          String? zipPath;
          if (zipBytes != null) {
            zipPath = await GalleryMediaSaver.saveZipToDownloads(
              bytes: zipBytes,
              fileName: zipFileName,
            );
          }
          final galleryCount = await GalleryMediaSaver.saveImagesToGallery(
            images: [
              {'bytes': bytes, 'fileName': fileName},
            ],
            albumName: 'PropKart - $prefix',
          );
          success = galleryCount > 0 || zipPath != null;
        } else {
          await FileDownloader.download(bytes, fileName);
          success = true;
        }
      }
    } catch (e) {
      debugPrint('Failed downloading image ${index + 1}: $e');
    } finally {
      if (mounted) setState(() => _isDownloadingImage = false);
    }

    _showDownloadStatus(
      success ? 'Image ${index + 1} downloaded successfully' : 'Failed to download image',
      success: success,
    );
  }

  void _scrollToThumbnail(int index) {
    if (_thumbScrollController.hasClients) {
      final double targetOffset = index * 68.0 - (MediaQuery.sizeOf(context).width / 2) + 34.0;
      final double maxScroll = _thumbScrollController.position.maxScrollExtent;
      final double minScroll = _thumbScrollController.position.minScrollExtent;
      _thumbScrollController.animateTo(
        targetOffset.clamp(minScroll, maxScroll),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isDesktop = size.width > 600;

    return Dialog(
      backgroundColor: Colors.black,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        children: [
          // Main Image Viewer
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.images.length,
                onPageChanged: (idx) {
                  setState(() {
                    _currentIndex = idx;
                  });
                  _scrollToThumbnail(idx);
                },
                itemBuilder: (context, index) {
                  return InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4.0,
                    child: Center(
                      child: CrmNetworkImage(
                        url: widget.images[index],
                        variant: CrmImageVariant.fullscreen,
                        cacheLogicalWidth: 1920,
                        cacheLogicalHeight: 1080,
                        fit: BoxFit.contain,
                        placeholder: (context) => const Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                        error: (context) => const Icon(
                          Icons.broken_image_outlined,
                          color: Colors.white60,
                          size: 64,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),

          // Header: Indicator and Close Button
          Positioned(
            top: 20,
            left: 20,
            right: 20,
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_currentIndex + 1} / ${widget.images.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.downloadFileNamePrefix != null) ...[
                        CircleAvatar(
                          backgroundColor: Colors.black54,
                          child: _isDownloadingImage
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : IconButton(
                                  icon: const Icon(Icons.download_rounded, color: Colors.white),
                                  onPressed: _downloadCurrentImage,
                                ),
                        ),
                        const SizedBox(width: 10),
                      ],
                      CircleAvatar(
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (_downloadStatusMessage != null)
            Positioned(
              top: 80,
              left: 20,
              right: 20,
              child: SafeArea(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: _downloadStatusSuccess ? CRMColors.success : CRMColors.danger,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _downloadStatusSuccess ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            _downloadStatusMessage!,
                            style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Left Arrow Control (Desktop)
          if (isDesktop && _currentIndex > 0)
            Positioned(
              left: 24,
              top: 0,
              bottom: 0,
              child: Center(
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  radius: 22,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
                    onPressed: () {
                      _pageController.previousPage(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeInOut,
                      );
                    },
                  ),
                ),
              ),
            ),

          // Right Arrow Control (Desktop)
          if (isDesktop && _currentIndex < widget.images.length - 1)
            Positioned(
              right: 24,
              top: 0,
              bottom: 0,
              child: Center(
                child: CircleAvatar(
                  backgroundColor: Colors.black54,
                  radius: 22,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 20),
                    onPressed: () {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeInOut,
                      );
                    },
                  ),
                ),
              ),
            ),

          // Bottom Thumbnail Navigator
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 56,
                    child: ListView.builder(
                      controller: _thumbScrollController,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: widget.images.length,
                      itemBuilder: (context, index) {
                        final isSelected = index == _currentIndex;
                        return GestureDetector(
                          onTap: () {
                            _pageController.animateToPage(
                              index,
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeInOut,
                            );
                          },
                          child: Container(
                            width: 56,
                            height: 56,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSelected ? Colors.white : Colors.white24,
                                width: isSelected ? 2.5 : 1.0,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: CrmNetworkImage(
                                url: widget.images[index],
                                variant: CrmImageVariant.thumbnail,
                                cacheLogicalWidth: 56,
                                cacheLogicalHeight: 56,
                                fit: BoxFit.cover,
                                placeholder: (context) => Container(color: Colors.white10),
                                error: (context) => Container(
                                  color: Colors.white10,
                                  child: const Icon(Icons.image, color: Colors.white30, size: 16),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PropertyDetailItem {
  final String label;
  final String value;
  final IconData icon;

  PropertyDetailItem(this.label, this.value, this.icon);
}

bool _isValidValue(String? value) {
  if (value == null) return false;
  final val = value.trim();
  if (val.isEmpty || val.toLowerCase() == 'n/a' || val.toLowerCase() == 'none' || val.toLowerCase() == 'null' || val.toLowerCase() == 'pending verification') {
    return false;
  }
  return true;
}

Widget _buildResponsiveDetailCard(BuildContext context, String title, List<PropertyDetailItem> items) {
  if (items.isEmpty) return const SizedBox.shrink();

  return LayoutBuilder(
    builder: (context, constraints) {
      final double maxW = constraints.maxWidth;
      final int cols = maxW > 350 ? 3 : (maxW > 240 ? 2 : 1);
      final double availableW = maxW - (CRMSpacing.m * 2);
      final double tileSpacing = 16.0;
      final double tileWidth = ((availableW - (cols - 1) * tileSpacing - 2.0) / cols).floorToDouble();

      return CRMCard(
        padding: const EdgeInsets.all(CRMSpacing.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(context), fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: CRMSpacing.m),
            Wrap(
              spacing: tileSpacing,
              runSpacing: 16,
              children: items.map((item) {
                return _buildOverviewTile(context, item.label, item.value, item.icon, tileWidth);
              }).toList(),
            ),
          ],
        ),
      );
    },
  );
}



Widget _buildDescriptionRemarksCard(BuildContext context, PropertyModel p) {
  final hasDesc = _isValidValue(p.description);
  final hasRemarks = _isValidValue(p.remarks);

  if (!hasDesc && !hasRemarks) return const SizedBox.shrink();

  return CRMCard(
    padding: const EdgeInsets.all(CRMSpacing.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Description & Remarks',
          style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(context), fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: CRMSpacing.s),
        Divider(color: CRMColors.borderOf(context).withOpacity(0.6), thickness: 0.5),
        const SizedBox(height: CRMSpacing.s),
        if (hasDesc) ...[
          _buildTextSection(context, 'Description', p.description!),
          const SizedBox(height: CRMSpacing.m),
        ],
        if (hasRemarks) ...[
          _buildTextSection(context, 'Operational CRM Remarks', p.remarks!),
        ],
      ],
    ),
  );
}

Widget _buildAmenitiesCard(BuildContext context, List<String> amenities) {
  if (amenities.isEmpty) return const SizedBox.shrink();

  return CRMCard(
    padding: const EdgeInsets.all(CRMSpacing.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Amenities',
          style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(context), fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: CRMSpacing.s),
        Divider(color: CRMColors.borderOf(context).withOpacity(0.6), thickness: 0.5),
        const SizedBox(height: CRMSpacing.m),
        _buildAmenitiesSection(context, 'Furnishings & Features', amenities),
      ],
    ),
  );
}

Widget _buildDescriptionCard(BuildContext context, PropertyModel p) {
  final hasDesc = _isValidValue(p.description);
  final hasRemarks = _isValidValue(p.remarks);
  final hasAmenities = p.amenities.isNotEmpty;

  if (!hasDesc && !hasRemarks && !hasAmenities) return const SizedBox.shrink();

  return CRMCard(
    padding: const EdgeInsets.all(CRMSpacing.m),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Description & Remarks',
          style: CRMTypography.bodyMedium.copyWith(color: CRMColors.primaryOf(context), fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: CRMSpacing.s),
        Divider(color: CRMColors.borderOf(context).withOpacity(0.6), thickness: 0.5),
        const SizedBox(height: CRMSpacing.s),
        if (hasDesc) ...[
          _buildTextSection(context, 'Description', p.description!),
          const SizedBox(height: CRMSpacing.m),
        ],
        if (hasRemarks) ...[
          _buildTextSection(context, 'Operational CRM Remarks', p.remarks!),
          const SizedBox(height: CRMSpacing.m),
        ],
        if (hasAmenities) ...[
          _buildAmenitiesSection(context, 'Amenities', p.amenities),
        ],
      ],
    ),
  );
}

Widget _buildTextSection(BuildContext context, String label, String content) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context)),
      ),
      const SizedBox(height: CRMSpacing.xs),
      Text(
        content,
        style: CRMTypography.body.copyWith(color: CRMColors.textOf(context)),
      ),
    ],
  );
}

Widget _buildOverviewCard(BuildContext context, PropertyModel p) {
  final areaStr = p.superBuiltupArea != null && p.superBuiltupArea! > 0
      ? '${p.superBuiltupArea!.toStringAsFixed(0)} sq.ft'
      : (p.carpetArea != null && p.carpetArea! > 0 ? '${p.carpetArea!.toStringAsFixed(0)} sq.ft' : 'N/A');

  final floorStr = p.floorNo != null
      ? '${p.floorNo} of ${p.totalFloor ?? '-'}'
      : (p.totalFloor != null ? 'Total ${p.totalFloor}' : 'N/A');

  return CRMCard(
    padding: const EdgeInsets.all(CRMSpacing.m),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final double maxW = constraints.maxWidth;
        final int cols = maxW > 400 ? 3 : (maxW > 280 ? 2 : 1);
        final double tileSpacing = 16.0;
        final double tileWidth = ((maxW - (cols - 1) * tileSpacing - 2.0) / cols).floorToDouble();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Overview',
              style: CRMTypography.sectionTitle.copyWith(color: CRMColors.textOf(context), fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: CRMSpacing.m),
            Wrap(
              spacing: tileSpacing,
              runSpacing: 16,
              children: [
                _buildOverviewTile(context, 'Property Name', p.title.isNotEmpty ? p.title : p.propertyCode, Icons.business_rounded, tileWidth),
                _buildOverviewTile(context, 'Security Deposit', p.deposit > 0 ? '₹${BudgetFormatter.format(p.deposit)}' : 'N/A', Icons.account_balance_wallet_outlined, tileWidth),
                _buildOverviewTile(context, 'Built Up Area', areaStr, Icons.square_foot_outlined, tileWidth),
                _buildOverviewTile(context, 'Furnishing', p.furnishingTypeName ?? 'Unfurnished', Icons.chair_outlined, tileWidth),
                _buildOverviewTile(context, 'Bathrooms', p.bathrooms > 0 ? '${p.bathrooms}' : 'N/A', Icons.bathtub_outlined, tileWidth),
                _buildOverviewTile(context, 'Balcony', p.balconies > 0 ? '${p.balconies}' : 'N/A', Icons.balcony_outlined, tileWidth),
                _buildOverviewTile(context, 'Available From', p.availableFromFormatted ?? 'Available Now', Icons.event_available_rounded, tileWidth),
                _buildOverviewTile(context, 'Floor Number', floorStr, Icons.layers_outlined, tileWidth),
                _buildOverviewTile(context, 'Age of Property', p.ageOfProperty != null ? '${p.ageOfProperty} years' : 'N/A', Icons.hourglass_empty_rounded, tileWidth),
                _buildOverviewTile(context, 'Parking Info', p.parking > 0 ? _getParkingDisplay(p.parking) : 'None', Icons.local_parking_rounded, tileWidth),
              ],
            ),
          ],
        );
      },
    ),
  );
}

Widget _buildOverviewTile(BuildContext context, String label, String value, IconData icon, [double tileWidth = 200.0]) {
  return SizedBox(
    width: tileWidth,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context), fontSize: 11),
        ),
        const SizedBox(height: 2),
        Row(
          children: [
            Icon(icon, size: 14, color: CRMColors.primaryOf(context)),
            const SizedBox(width: 4),
            Expanded(
              child: Tooltip(
                message: value,
                child: Text(
                  value,
                  style: CRMTypography.bodyMedium.copyWith(fontWeight: FontWeight.bold, color: CRMColors.textOf(context), fontSize: 13),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

IconData _getAmenityIcon(String name) {
  final lower = name.toLowerCase();
  if (lower.contains('ac') || lower.contains('air condition')) return Icons.ac_unit_rounded;
  if (lower.contains('tv') || lower.contains('television')) return Icons.tv_rounded;
  if (lower.contains('geyser') || lower.contains('water heater')) return Icons.water_drop_rounded;
  if (lower.contains('gym') || lower.contains('fitness')) return Icons.fitness_center_rounded;
  if (lower.contains('lift') || lower.contains('elevator')) return Icons.elevator_rounded;
  if (lower.contains('power') || lower.contains('backup') || lower.contains('generator')) return Icons.battery_charging_full_rounded;
  if (lower.contains('intercom') || lower.contains('phone')) return Icons.phone_in_talk_rounded;
  if (lower.contains('pool') || lower.contains('swim')) return Icons.pool_rounded;
  if (lower.contains('security') || lower.contains('cctv') || lower.contains('guard')) return Icons.security_rounded;
  if (lower.contains('gas') || lower.contains('pipeline')) return Icons.local_gas_station_rounded;
  if (lower.contains('park') || lower.contains('garden')) return Icons.park_rounded;
  if (lower.contains('wifi') || lower.contains('internet')) return Icons.wifi_rounded;
  if (lower.contains('club')) return Icons.meeting_room_rounded;
  if (lower.contains('play') || lower.contains('kid')) return Icons.sports_esports_rounded;
  return Icons.check_circle_outline_rounded;
}

Widget _buildAmenitiesSection(BuildContext context, String label, List<String> amenities) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (label.isNotEmpty) ...[
        Text(
          label,
          style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context)),
        ),
        const SizedBox(height: CRMSpacing.s),
      ],
      Wrap(
        spacing: CRMSpacing.s,
        runSpacing: CRMSpacing.s,
        children: amenities.map((am) {
          final icon = _getAmenityIcon(am);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: CRMColors.cardBgOf(context),
              borderRadius: BorderRadius.circular(CRMBorderRadius.s),
              border: Border.all(color: CRMColors.borderOf(context).withOpacity(0.6)),
              boxShadow: CRMShadows.small,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: CRMColors.primaryOf(context)),
                const SizedBox(width: 8),
                Text(
                  am,
                  style: CRMTypography.bodyMedium.copyWith(color: CRMColors.textOf(context), fontWeight: FontWeight.w600),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    ],
  );
}

Widget _buildInvestmentOptionsCard(BuildContext context, PropertyModel p) {
  return _InvestmentOptionsSectionWidget(property: p);
}

class _InvestmentOptionsSectionWidget extends StatefulWidget {
  final PropertyModel property;

  const _InvestmentOptionsSectionWidget({required this.property});

  @override
  State<_InvestmentOptionsSectionWidget> createState() => _InvestmentOptionsSectionWidgetState();
}

class _InvestmentOptionsSectionWidgetState extends State<_InvestmentOptionsSectionWidget> {
  late String _selectedTab;

  @override
  void initState() {
    super.initState();
    final catName = widget.property.categoryName.toLowerCase();
    if (catName.contains('resident') || catName.contains('apartment') || catName.contains('flat') || catName.contains('villa') || catName.contains('bhk')) {
      _selectedTab = 'Residential';
    } else if (catName.contains('industrial') || catName.contains('factory') || catName.contains('warehouse')) {
      _selectedTab = 'Industrial';
    } else if (catName.contains('land') || catName.contains('plot')) {
      _selectedTab = 'Land';
    } else {
      _selectedTab = 'Commercial';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    final loc = p.areaName.isNotEmpty ? p.areaName : (p.cityName.isNotEmpty ? p.cityName : 'this Area');
    final listing = p.listingTypeName.isNotEmpty
        ? (p.listingTypeName[0].toUpperCase() + p.listingTypeName.substring(1).toLowerCase())
        : 'Rent';

    final Map<String, List<Map<String, dynamic>>> categoryOptions = {
      'Residential': [
        {'title': '2 BHK Flats for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.apartment_rounded, 'keyword': '2 BHK'},
        {'title': '3 BHK Flats for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.home_work_rounded, 'keyword': '3 BHK'},
        {'title': 'Villas for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.house_rounded, 'keyword': 'Villa'},
        {'title': 'Penthouses for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.other_houses_rounded, 'keyword': 'Penthouse'},
      ],
      'Commercial': [
        {'title': 'Commercial for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.storefront_rounded, 'keyword': 'Commercial'},
        {'title': 'Offices for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.business_center_rounded, 'keyword': 'Office'},
        {'title': 'Shops for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.shopping_bag_rounded, 'keyword': 'Shop'},
        {'title': 'Showrooms for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.domain_rounded, 'keyword': 'Showroom'},
      ],
      'Industrial': [
        {'title': 'Industrial Shed for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.precision_manufacturing_rounded, 'keyword': 'Industrial'},
        {'title': 'Warehouses for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.warehouse_rounded, 'keyword': 'Warehouse'},
        {'title': 'Factories for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.factory_rounded, 'keyword': 'Factory'},
      ],
      'Land': [
        {'title': 'Residential Plots for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.landscape_rounded, 'keyword': 'Plot'},
        {'title': 'Commercial Land for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.terrain_rounded, 'keyword': 'Land'},
        {'title': 'Agricultural Land for $listing', 'subtitle': 'Available in $loc', 'icon': Icons.grass_rounded, 'keyword': 'Agricultural'},
      ],
    };

    final currentOptions = categoryOptions[_selectedTab] ?? categoryOptions['Residential']!;

    return PdSectionCard(
      title: 'Explore Options in $loc',
      subtitle: 'Other inventory in this locality',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Segmented Category Tabs (.pp-seg)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: PvTokens.softBg(context),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: ['Residential', 'Commercial', 'Industrial', 'Land'].map((cat) {
                final isSelected = _selectedTab == cat;
                return Expanded(
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => setState(() => _selectedTab = cat),
                        borderRadius: BorderRadius.circular(8),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? PvTokens.panelBg(context)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow: isSelected
                                ? [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.06),
                                      blurRadius: 4,
                                      offset: const Offset(0, 1),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Text(
                            cat,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight:
                                  isSelected ? FontWeight.w600 : FontWeight.w500,
                              color: isSelected
                                  ? PvTokens.emeraldPillText(context)
                                  : PvTokens.muted(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),

          // Vertical Explore List (.pd-ex)
          Column(
            children: List.generate(currentOptions.length, (idx) {
              final opt = currentOptions[idx];
              final keyword = opt['keyword'] as String;
              final catParam = _selectedTab == 'Land' ? 'Land & Plot' : _selectedTab;
              return Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    final String searchTerm = '$keyword $loc';
                    String bhkParam = '';
                    if (keyword.contains('2 BHK')) {
                      bhkParam = '&bhk=2';
                    } else if (keyword.contains('3 BHK')) {
                      bhkParam = '&bhk=3';
                    } else if (keyword.contains('4 BHK')) {
                      bhkParam = '&bhk=4';
                    }
                    final String path =
                        '/search?search=${Uri.encodeComponent(searchTerm)}&listingType=${Uri.encodeComponent(listing)}&categoryTab=${Uri.encodeComponent(catParam)}$bhkParam';
                    if (ModalRoute.of(context) is DialogRoute &&
                        Navigator.of(context).canPop()) {
                      Navigator.of(context).pop();
                    }
                    context.go(path);
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  decoration: BoxDecoration(
                    border: idx > 0
                        ? Border(top: BorderSide(color: PvTokens.softBg(context)))
                        : null,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: PvTokens.emeraldPillBg(context),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(
                          opt['icon'] as IconData,
                          size: 14,
                          color: PvTokens.emeraldPillText(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              opt['title'] as String,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: PvTokens.ink(context),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              opt['subtitle'] as String,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: PvTokens.muted(context),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: PvTokens.muted(context),
                      ),
                    ],
                  ),
                ),
              ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

Widget _buildSimilarPropertiesSection(
  BuildContext context,
  PropertyModel currentProp, {
  VoidCallback? onShortlistChanged,
}) {
  return _PdSimilarPropertiesSection(
    currentProp: currentProp,
    onShortlistChanged: onShortlistChanged,
  );
}

class _PdSimilarPropertiesSection extends StatefulWidget {
  final PropertyModel currentProp;
  final VoidCallback? onShortlistChanged;

  const _PdSimilarPropertiesSection({
    required this.currentProp,
    this.onShortlistChanged,
  });

  @override
  State<_PdSimilarPropertiesSection> createState() =>
      _PdSimilarPropertiesSectionState();
}

class _PdSimilarPropertiesSectionState
    extends State<_PdSimilarPropertiesSection> {
  final ScrollController _simScrollController = ScrollController();
  Set<String> _likedIds = {};

  @override
  void initState() {
    super.initState();
    _loadShortlist();
  }

  Future<void> _loadShortlist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList('shortlisted_properties') ?? [];
      if (mounted) {
        setState(() => _likedIds = list.toSet());
      }
    } catch (_) {}
  }

  Future<void> _toggleSimilarShortlist(PropertyModel p) async {
    final willAdd = !_likedIds.contains(p.id);
    setState(() {
      if (willAdd) {
        _likedIds.add(p.id);
      } else {
        _likedIds.remove(p.id);
      }
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = (prefs.getStringList('shortlisted_properties') ?? []).toSet();
      if (willAdd) {
        list.add(p.id);
      } else {
        list.remove(p.id);
      }
      await prefs.setStringList('shortlisted_properties', list.toList());
      if (mounted) {
        setState(() => _likedIds = list);
      }
      widget.onShortlistChanged?.call();
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            willAdd ? 'Property added to Shortlist!' : 'Removed from Shortlist.',
          ),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  void dispose() {
    _simScrollController.dispose();
    super.dispose();
  }

  void _scrollBy(double delta) {
    if (!_simScrollController.hasClients) return;
    final target = (_simScrollController.offset + delta)
        .clamp(0.0, _simScrollController.position.maxScrollExtent);
    _simScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentProp = widget.currentProp;
    final currentCatLower = currentProp.categoryName.toLowerCase();
    final currentPropTypeLower = currentProp.propertyTypeName.toLowerCase();
    final isCommercialOrLand = currentCatLower.contains('commercial') ||
        currentCatLower.contains('industrial') ||
        currentCatLower.contains('land') ||
        currentCatLower.contains('plot') ||
        currentPropTypeLower.contains('office') ||
        currentPropTypeLower.contains('showroom') ||
        currentPropTypeLower.contains('shop') ||
        currentPropTypeLower.contains('warehouse') ||
        currentPropTypeLower.contains('factory');

    final bhkStr = (!isCommercialOrLand && currentProp.bedrooms > 0)
        ? '${currentProp.bedrooms} BHK '
        : ((currentProp.propertyTypeName.isNotEmpty &&
                currentProp.propertyTypeName != 'N/A')
            ? '${currentProp.propertyTypeName} '
            : '');
    final locationStr = currentProp.areaName.isNotEmpty
        ? currentProp.areaName
        : (currentProp.cityName.isNotEmpty ? currentProp.cityName : 'this Area');

    return FutureBuilder<List<PropertyModel>>(
      future: PropertiesRepository().getProperties(),
      builder: (context, snapshot) {
        final allProps = snapshot.data ?? [];
        final similar = allProps.where((p) {
          if (p.id == currentProp.id) return false;
          if (isCommercialOrLand) {
            final pCatLower = p.categoryName.toLowerCase();
            final pTypeLower = p.propertyTypeName.toLowerCase();
            final pIsCommercialOrLand = pCatLower.contains('commercial') ||
                pCatLower.contains('industrial') ||
                pCatLower.contains('land') ||
                pCatLower.contains('plot') ||
                pTypeLower.contains('office') ||
                pTypeLower.contains('showroom') ||
                pTypeLower.contains('shop') ||
                pTypeLower.contains('warehouse') ||
                pTypeLower.contains('factory');
            if (!pIsCommercialOrLand) return false;
          } else {
            if (currentProp.bedrooms > 0) {
              if (p.bedrooms != currentProp.bedrooms) return false;
            } else {
              if (currentProp.propertyTypeId.isNotEmpty &&
                  p.propertyTypeId.isNotEmpty) {
                if (p.propertyTypeId != currentProp.propertyTypeId) return false;
              } else if (currentProp.categoryId.isNotEmpty &&
                  p.categoryId.isNotEmpty) {
                if (p.categoryId != currentProp.categoryId) return false;
              }
            }
          }
          if (currentProp.listingTypeName.isNotEmpty &&
              p.listingTypeName.isNotEmpty) {
            if (p.listingTypeName.toLowerCase() !=
                currentProp.listingTypeName.toLowerCase()) {
              return false;
            }
          }
          final bool matchesArea =
              currentProp.areaId.isNotEmpty && p.areaId == currentProp.areaId;
          final bool matchesCity =
              currentProp.cityId.isNotEmpty && p.cityId == currentProp.cityId;
          return matchesArea || matchesCity;
        }).take(10).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row matching .pd-ch in property.html
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Similar ${bhkStr}Properties in $locationStr',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: PvTokens.ink(context),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Suggested by location, configuration and price',
                        style: TextStyle(
                          fontSize: 12,
                          color: PvTokens.muted(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => context.go('/properties'),
                      child: Text(
                        'View all ${allProps.length}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PvTokens.emeraldPillText(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => _scrollBy(-260),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: PvTokens.panelBg(context),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: PvTokens.line(context)),
                        ),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          size: 18,
                          color: PvTokens.ink2(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    InkWell(
                      onTap: () => _scrollBy(260),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: PvTokens.green,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (similar.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: PvTokens.panelBg(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PvTokens.line(context)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.location_off_rounded,
                        color: PvTokens.muted(context), size: 34),
                    const SizedBox(height: 8),
                    Text(
                      'No similar property suggestions available for this location.',
                      style: TextStyle(
                        fontSize: 13,
                        color: PvTokens.muted(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            else
              SingleChildScrollView(
                controller: _simScrollController,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: similar.map((p) {
                    final String imgUrl = p.images.isNotEmpty ? p.images.first : '';
                    final pCatLower = p.categoryName.toLowerCase();
                    final pTypeLower = p.propertyTypeName.toLowerCase();
                    final pIsCommercialOrLand = pCatLower.contains('commercial') ||
                        pCatLower.contains('industrial') ||
                        pCatLower.contains('land') ||
                        pCatLower.contains('plot') ||
                        pTypeLower.contains('office') ||
                        pTypeLower.contains('showroom') ||
                        pTypeLower.contains('shop') ||
                        pTypeLower.contains('warehouse') ||
                        pTypeLower.contains('factory');

                    final String titleBhk = pIsCommercialOrLand
                        ? (p.propertyTypeName.isNotEmpty && p.propertyTypeName != 'N/A'
                            ? p.propertyTypeName
                            : p.categoryName)
                        : (p.bedrooms > 0
                            ? '${p.bedrooms} BHK ${p.propertyTypeName}'
                            : p.propertyTypeName);
                    final String areaText =
                        '${p.superBuiltupArea?.toStringAsFixed(0) ?? p.carpetArea?.toStringAsFixed(0) ?? "-"} sq.ft';
                    final String furnishedText =
                        p.furnishingTypeName ?? 'Unfurnished';
                    final bool isRent = p.listingTypeName.toLowerCase() == 'rent';
                    final bool isLiked = _likedIds.contains(p.id);

                    void openTarget() {
                      if (GoRouter.maybeOf(context) != null) {
                        context.push('/properties/${Uri.encodeComponent(p.id)}',
                            extra: p);
                      } else {
                        showCRMPropertyDrawer(context, p);
                      }
                    }

                    return Container(
                      width: 240,
                      margin: const EdgeInsets.only(right: 14),
                      decoration: BoxDecoration(
                        color: PvTokens.panelBg(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: PvTokens.line(context)),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            children: [
                              Container(
                                height: 130,
                                width: double.infinity,
                                color: PvTokens.softBg(context),
                                child: imgUrl.isNotEmpty
                                    ? CrmNetworkImage(
                                        url: imgUrl,
                                        fit: BoxFit.cover,
                                        height: 130,
                                        width: 240,
                                        cacheLogicalWidth: 240,
                                        error: (_) => Center(
                                          child: Text(
                                            'No photos yet',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: PvTokens.muted(context),
                                            ),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Text(
                                          'No photos yet',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: PvTokens.muted(context),
                                          ),
                                        ),
                                      ),
                              ),
                              Positioned(
                                top: 8,
                                left: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF16A34A),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Text(
                                    '✓ Verified',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.click,
                                  child: GestureDetector(
                                    onTap: () => _toggleSimilarShortlist(p),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: PvTokens.panelBg(context),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Center(
                                        child: Icon(
                                          Icons.favorite_rounded,
                                          size: 14,
                                          color: isLiked
                                              ? PvTokens.rose
                                              : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '₹${BudgetFormatter.format(p.price)}',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                          color: PvTokens.isDark(context)
                                              ? AppShellTokens.emeraldLightText
                                              : const Color(0xFF16A34A),
                                        ),
                                      ),
                                      if (isRent)
                                        TextSpan(
                                          text: ' /mo',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: PvTokens.muted(context),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  titleBhk,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: PvTokens.ink(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '⌖ ${p.areaName}, ${p.cityName}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: PvTokens.muted(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  '$furnishedText · $areaText',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: PvTokens.muted(context),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                            child: Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: openTarget,
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 32),
                                      padding: EdgeInsets.zero,
                                      side: BorderSide(
                                          color: PvTokens.line(context)),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(8)),
                                      foregroundColor: PvTokens.ink(context),
                                    ),
                                    child: const Text(
                                      'Details',
                                      style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ArrowedHScroll extends StatefulWidget {
  final double scrollStep;
  final Widget Function(ScrollController controller) builder;

  const _ArrowedHScroll({
    super.key,
    required this.scrollStep,
    required this.builder,
  });

  @override
  State<_ArrowedHScroll> createState() => _ArrowedHScrollState();
}

class _ArrowedHScrollState extends State<_ArrowedHScroll> {
  final ScrollController _controller = ScrollController();
  bool _showPrev = false;
  bool _showNext = true;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncArrows());
  }

  void _syncArrows() {
    if (!_controller.hasClients) return;
    final pos = _controller.position;
    final showPrev = pos.pixels > 4;
    final showNext = pos.maxScrollExtent > 4 && pos.pixels < pos.maxScrollExtent - 4;
    if (showPrev != _showPrev || showNext != _showNext) {
      setState(() {
        _showPrev = showPrev;
        _showNext = showNext;
      });
    }
  }

  Future<void> _scroll(bool forward) async {
    if (!_controller.hasClients) return;
    final target = (_controller.offset + (forward ? widget.scrollStep : -widget.scrollStep))
        .clamp(0.0, _controller.position.maxScrollExtent);
    await _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _arrow({required bool isLeft}) {
    final enabled = isLeft ? _showPrev : _showNext;
    return Material(
      color: CRMColors.cardBgOf(context),
      elevation: 3,
      shadowColor: Colors.black26,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? () => _scroll(!isLeft) : null,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            isLeft ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
            size: 22,
            color: enabled
                ? CRMColors.primaryOf(context)
                : CRMColors.textMutedOf(context).withValues(alpha: 0.35),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        widget.builder(_controller),
        Positioned(
          left: 0,
          child: _arrow(isLeft: true),
        ),
        Positioned(
          right: 0,
          child: _arrow(isLeft: false),
        ),
      ],
    );
  }
}

String _getParkingDisplay(int parkingVal) {
  if (parkingVal >= 11) {
    final optIndex = parkingVal ~/ 10;
    final slotVal = parkingVal % 10;
    String option = 'Basement 1';
    if (optIndex == 1) {
      option = 'Basement 1';
    } else if (optIndex == 2) {
      option = 'Basement 2';
    } else if (optIndex == 3) {
      option = 'Ground Floor';
    }
    return 'Allocated - $option (Slot $slotVal)';
  } else if (parkingVal == 1) {
    return 'Allocated - Basement 1';
  } else if (parkingVal == 2) {
    return 'Allocated - Ground Floor';
  } else {
    return 'Open';
  }
}

class CRMVideoSlider extends StatefulWidget {
  final List<String> videos;
  const CRMVideoSlider({super.key, required this.videos});

  @override
  State<CRMVideoSlider> createState() => _CRMVideoSliderState();
}

class _CRMVideoSliderState extends State<CRMVideoSlider> {
  final PageController _pageController = PageController();
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.videos.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final double width = constraints.maxWidth;
        final double containerWidth = width > 720 ? 720 : width;

        return Center(
          child: SizedBox(
            width: containerWidth,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(CRMBorderRadius.card),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      itemCount: widget.videos.length,
                      onPageChanged: (index) {
                        setState(() {
                          _currentIndex = index;
                        });
                      },
                      itemBuilder: (context, index) {
                        return Container(
                          color: Colors.black,
                          child: CRMEmbeddedVideoPlayer(videoUrl: widget.videos[index]),
                        );
                      },
                    ),
                    if (_currentIndex > 0)
                      Positioned(
                        left: 16,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
                              onPressed: () {
                                _pageController.previousPage(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    if (_currentIndex < widget.videos.length - 1)
                      Positioned(
                        right: 16,
                        top: 0,
                        bottom: 0,
                        child: Center(
                          child: CircleAvatar(
                            radius: 20,
                            backgroundColor: Colors.black54,
                            child: IconButton(
                              icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 16),
                              onPressed: () {
                                _pageController.nextPage(
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeInOut,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    if (widget.videos.length > 1) ...[
                      Positioned(
                        bottom: 16,
                        left: 0,
                        right: 0,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(widget.videos.length, (index) {
                            return Container(
                              width: 6,
                              height: 6,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _currentIndex == index ? Colors.white : Colors.white54,
                              ),
                            );
                          }),
                        ),
                      ),
                      Positioned(
                        top: 16,
                        right: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${_currentIndex + 1}/${widget.videos.length}',
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

String _drawerShareHeadline(PropertyModel p) {
  final cat = '${p.categoryName} ${p.propertyTypeName}'.toLowerCase();
  final type = p.propertyTypeName.trim();
  final typeOk = type.isNotEmpty &&
      type.toUpperCase() != 'N/A' &&
      !type.toLowerCase().contains('bhk') &&
      !type.toLowerCase().contains('bedroom');
  if (cat.contains('industrial')) return typeOk ? type : 'Industrial';
  if (cat.contains('land') || cat.contains('plot')) {
    return typeOk ? type : 'Plot';
  }
  if (cat.contains('commercial')) return typeOk ? type : 'Commercial';
  final config = p.configurationName?.trim();
  if (config != null && config.isNotEmpty) return config;
  if (p.bedrooms > 0) return '${p.bedrooms} BHK';
  return typeOk ? type : 'Property';
}
