import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter/foundation.dart';
import '../../../api/cloudinary_uploader.dart';
import '../crm_network_image.dart';
import '../../tokens/app_colors.dart';
import '../../tokens/app_spacing.dart';
import '../../tokens/app_typography.dart';

class CRMImagePicker extends StatefulWidget {
  final List<String> imageUrls;
  final Function(String url) onImageAdded;
  final Function(int index) onImageRemoved;
  final Function(int index, String url) onImageReplaced;
  final Function(List<String> urls)? onImagesReordered;
  final int maxImages;
  final String uploadEndpoint;
  final bool compactThumbnails;

  const CRMImagePicker({
    super.key,
    required this.imageUrls,
    required this.onImageAdded,
    required this.onImageRemoved,
    required this.onImageReplaced,
    this.onImagesReordered,
    this.maxImages = 3,
    this.uploadEndpoint = '/properties/upload-media',
    this.compactThumbnails = false,
  });

  @override
  State<CRMImagePicker> createState() => _CRMImagePickerState();
}

class _CRMImagePickerState extends State<CRMImagePicker> {
  bool _isUploading = false;

  Future<void> _showSourceDialog(int index) async {
    if (!kIsWeb && Platform.isWindows) {
      if (index < widget.imageUrls.length) {
        _pickImageSingle(index, ImageSource.gallery);
      } else {
        _pickImagesMultiple(ImageSource.gallery);
      }
      return;
    }

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded),
              title: const Text('Take Photo (Camera)'),
              onTap: () {
                Navigator.pop(context);
                _pickImageSingle(index, ImageSource.camera);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded),
              title: const Text('Choose from Gallery'),
              onTap: () {
                Navigator.pop(context);
                if (index < widget.imageUrls.length) {
                  // If replacing, pick a single image
                  _pickImageSingle(index, ImageSource.gallery);
                } else {
                  // If adding new, allow multiple image selection
                  _pickImagesMultiple(ImageSource.gallery);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImageSingle(int index, ImageSource source) async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);
    if (pickedFile == null) return;

    setState(() {
      _isUploading = true;
    });

    try {
      final String fileExt = pickedFile.name.split('.').last.toLowerCase();
      final bool isPng = fileExt == 'png';
      final String mimeType = isPng ? 'image/png' : 'image/jpeg';
      List<int> uploadBytes;
      String filename = pickedFile.name;

      if (kIsWeb || (!kIsWeb && Platform.isWindows)) {
        uploadBytes = await pickedFile.readAsBytes();
        if (uploadBytes.length > 10 * 1024 * 1024) {
          throw Exception("Image size exceeds the 10 MB file limit.");
        }
      } else {
        final File file = File(pickedFile.path);
        File uploadFile = file;

        try {
          final String targetPath = "${Directory.systemTemp.path}/compressed_img_${DateTime.now().millisecondsSinceEpoch}.${isPng ? 'png' : 'jpg'}";
          
          XFile? compressedFile = await FlutterImageCompress.compressAndGetFile(
            file.absolute.path,
            targetPath,
            quality: 70,
            format: isPng ? CompressFormat.png : CompressFormat.jpeg,
            minWidth: 1000,
            minHeight: 1000,
          );

          if (compressedFile != null) {
            uploadFile = File(compressedFile.path);
            filename = isPng ? 'upload_image.png' : 'upload_image.jpg';
          }
        } catch (compressErr) {
          debugPrint("Image compression skipped/fallback: $compressErr");
          uploadFile = file;
        }

        uploadBytes = await uploadFile.readAsBytes();
        if (uploadBytes.length > 10 * 1024 * 1024) {
          throw Exception("Compressed image exceeds the 10 MB file limit.");
        }
      }

      final publicUrl = await CloudinaryUploader.upload(
        bytes: uploadBytes,
        filename: filename,
        mimeType: mimeType,
        resourceType: 'image',
        fallbackEndpoint: widget.uploadEndpoint,
      );

      setState(() {
        if (index < widget.imageUrls.length) {
          widget.onImageReplaced(index, publicUrl);
        } else {
          widget.onImageAdded(publicUrl);
        }
        _isUploading = false;
      });
    } catch (e) {
      setState(() {
        _isUploading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to upload image: $e"), backgroundColor: CRMColors.danger),
        );
      }
    }
  }

  Future<void> _pickImagesMultiple(ImageSource source) async {
    final picker = ImagePicker();
    final List<XFile> pickedFiles = [];
    
    if (source == ImageSource.gallery) {
      final results = await picker.pickMultiImage();
      if (results.isNotEmpty) {
        pickedFiles.addAll(results);
      }
    } else {
      final result = await picker.pickImage(source: source);
      if (result != null) {
        pickedFiles.add(result);
      }
    }
    
    if (pickedFiles.isEmpty) return;

    final remainingSlots = widget.maxImages - widget.imageUrls.length;
    if (remainingSlots <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Maximum limit of ${widget.maxImages} photos reached."),
            backgroundColor: CRMColors.danger,
          ),
        );
      }
      return;
    }

    final filesToUpload = pickedFiles.take(remainingSlots).toList();
    if (pickedFiles.length > remainingSlots) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Only uploading first $remainingSlots image(s). Limit is ${widget.maxImages}."),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }

    setState(() {
      _isUploading = true;
    });

    try {
      for (final pickedFile in filesToUpload) {
        final String fileExt = pickedFile.name.split('.').last.toLowerCase();
        final bool isPng = fileExt == 'png';
        final String mimeType = isPng ? 'image/png' : 'image/jpeg';
        List<int> uploadBytes;
        String filename = pickedFile.name;

        if (kIsWeb || (!kIsWeb && Platform.isWindows)) {
          uploadBytes = await pickedFile.readAsBytes();
          if (uploadBytes.length > 10 * 1024 * 1024) {
            throw Exception("Image size exceeds the 10 MB file limit.");
          }
        } else {
          final File file = File(pickedFile.path);
          File uploadFile = file;

          try {
            final String targetPath = "${Directory.systemTemp.path}/compressed_img_${DateTime.now().millisecondsSinceEpoch}.${isPng ? 'png' : 'jpg'}";
            
            XFile? compressedFile = await FlutterImageCompress.compressAndGetFile(
              file.absolute.path,
              targetPath,
              quality: 70,
              format: isPng ? CompressFormat.png : CompressFormat.jpeg,
              minWidth: 1000,
              minHeight: 1000,
            );

            if (compressedFile != null) {
              uploadFile = File(compressedFile.path);
              filename = isPng ? 'upload_image.png' : 'upload_image.jpg';
            }
          } catch (compressErr) {
            debugPrint("Image compression skipped/fallback: $compressErr");
            uploadFile = file;
          }

          uploadBytes = await uploadFile.readAsBytes();
          if (uploadBytes.length > 10 * 1024 * 1024) {
            throw Exception("Compressed image exceeds the 10 MB file limit.");
          }
        }

        final publicUrl = await CloudinaryUploader.upload(
          bytes: uploadBytes,
          filename: filename,
          mimeType: mimeType,
          resourceType: 'image',
          fallbackEndpoint: widget.uploadEndpoint,
        );
        
        if (mounted) {
          widget.onImageAdded(publicUrl);
        }
      }
      
      setState(() {
        _isUploading = false;
      });
    } catch (e) {
      setState(() {
        _isUploading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Failed to upload image: $e"), backgroundColor: CRMColors.danger),
        );
      }
    }
  }

  void _moveImage(int index, int direction) {
    if (widget.onImagesReordered == null) return;
    final newIndex = index + direction;
    if (newIndex < 0 || newIndex >= widget.imageUrls.length) return;
    
    final List<String> list = List.from(widget.imageUrls);
    final temp = list[index];
    list[index] = list[newIndex];
    list[newIndex] = temp;
    
    widget.onImagesReordered!(list);
  }

  void _makeCover(int index) {
    if (widget.onImagesReordered == null ||
        index <= 0 ||
        index >= widget.imageUrls.length) {
      return;
    }
    final List<String> list = List.from(widget.imageUrls);
    final item = list.removeAt(index);
    list.insert(0, item);
    widget.onImagesReordered!(list);
  }

  @override
  Widget build(BuildContext context) {
    final showUploadField = widget.imageUrls.length < widget.maxImages;
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (widget.compactThumbnails) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showUploadField)
            InkWell(
              onTap: _isUploading ? null : () => _showSourceDialog(widget.imageUrls.length),
              borderRadius: BorderRadius.circular(14),
              child: CustomPaint(
                painter: DashedBorderPainter(
                  color: dark ? const Color(0xFF059669) : const Color(0xFFA7F3D0),
                  radius: 14,
                  strokeWidth: 1.5,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                  decoration: BoxDecoration(
                    color: dark ? const Color(0x1410B981) : const Color(0xFFF7FEFA),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: dark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF10B981).withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.file_upload_outlined,
                          size: 20,
                          color: Color(0xFF10B981),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Tap to upload photos',
                        style: CRMTypography.bodyMedium.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: dark ? const Color(0xFF34D399) : const Color(0xFF047857),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Multiple images · up to ${widget.maxImages}',
                        style: CRMTypography.caption.copyWith(
                          fontSize: 12,
                          color: CRMColors.textSecondaryOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                color: CRMColors.backgroundOf(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: CRMColors.borderOf(context)),
              ),
              child: Center(
                child: Text(
                  'Maximum limit of ${widget.maxImages} photos reached',
                  style: CRMTypography.body.copyWith(
                    fontWeight: FontWeight.w600,
                    color: CRMColors.textSecondaryOf(context),
                  ),
                ),
              ),
            ),
          if (_isUploading) ...[
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Uploading photos…',
                  style: CRMTypography.caption.copyWith(
                    color: dark ? const Color(0xFF34D399) : const Color(0xFF047857),
                  ),
                ),
              ],
            ),
          ],
          if (widget.imageUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.imageUrls.length,
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 122,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 4 / 3,
              ),
              itemBuilder: (context, index) => _CompactPhotoThumbnail(
                url: widget.imageUrls[index],
                isCover: index == 0,
                onEdit: () => _showSourceDialog(index),
                onRemove: () => widget.onImageRemoved(index),
                onMakeCover: widget.onImagesReordered != null && index > 0
                    ? () => _makeCover(index)
                    : null,
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Photos / Attachments (${widget.imageUrls.length}/${widget.maxImages})',
              style: CRMTypography.captionBold.copyWith(color: CRMColors.textOf(context)),
            ),
            if (_isUploading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: CRMSpacing.s),
        
        if (showUploadField) ...[
          InkWell(
            onTap: _isUploading ? null : () => _showSourceDialog(widget.imageUrls.length),
            borderRadius: BorderRadius.circular(CRMBorderRadius.s),
            child: CustomPaint(
              painter: DashedBorderPainter(
                color: CRMColors.primaryOf(context).withValues(alpha: 0.4),
                radius: CRMBorderRadius.s,
              ),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: CRMSpacing.l),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 32,
                      color: CRMColors.primaryOf(context),
                    ),
                    const SizedBox(height: CRMSpacing.xs),
                    Text(
                      'Tap to Upload Photos',
                      style: CRMTypography.bodyMedium.copyWith(
                        fontWeight: FontWeight.bold,
                        color: CRMColors.primaryOf(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Supports multiple image selection (Max ${widget.maxImages})',
                      style: CRMTypography.caption.copyWith(color: CRMColors.textSecondaryOf(context)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ] else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: CRMSpacing.s + 2),
            decoration: BoxDecoration(
              color: CRMColors.backgroundOf(context),
              borderRadius: BorderRadius.circular(CRMBorderRadius.s),
              border: Border.all(color: CRMColors.borderOf(context)),
            ),
            child: Center(
              child: Text(
                'Maximum limit of ${widget.maxImages} photos reached',
                style: CRMTypography.body.copyWith(
                  fontWeight: FontWeight.bold,
                  color: CRMColors.textSecondaryOf(context),
                ),
              ),
            ),
          ),
        ],

        if (_isUploading) ...[
          const SizedBox(height: CRMSpacing.s),
          Center(
            child: Text(
              'Uploading images... Please wait.',
              style: CRMTypography.caption.copyWith(color: CRMColors.primaryOf(context)),
            ),
          ),
        ],

        if (widget.imageUrls.isNotEmpty) ...[
          const SizedBox(height: CRMSpacing.m),
          LayoutBuilder(
            builder: (context, constraints) {
              final isMobile = constraints.maxWidth < 480;
              final crossAxisCount = isMobile ? 1 : (constraints.maxWidth > 900 ? 4 : 3);
              final itemSpacing = CRMSpacing.s;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: widget.imageUrls.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: itemSpacing,
                  mainAxisSpacing: itemSpacing,
                  childAspectRatio: isMobile ? 16 / 10 : 4 / 3.5,
                ),
                itemBuilder: (context, index) {
                  final imageUrl = widget.imageUrls[index];
                  return Container(
                    decoration: BoxDecoration(
                      color: CRMColors.cardBgOf(context),
                      borderRadius: BorderRadius.circular(CRMBorderRadius.s),
                      border: Border.all(color: CRMColors.borderOf(context), width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(CRMBorderRadius.s - 1)),
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CrmNetworkImage(
                                  url: imageUrl,
                                  fit: BoxFit.cover,
                                  cacheLogicalWidth: 240,
                                  cacheLogicalHeight: 240,
                                  placeholder: (context) => const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                  error: (context) => Container(
                                    color: CRMColors.backgroundOf(context),
                                    child: Icon(
                                      Icons.broken_image_outlined,
                                      color: CRMColors.textSecondaryOf(context),
                                    ),
                                  ),
                                ),
                                // Reorder Arrows stacked on top of the image preview
                                if (index > 0)
                                  Positioned(
                                    left: 8,
                                    top: 0,
                                    bottom: 0,
                                    child: Center(
                                      child: CircleAvatar(
                                        radius: 14,
                                        backgroundColor: Colors.black54,
                                        child: IconButton(
                                          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 10),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () => _moveImage(index, -1),
                                          tooltip: 'Move Left',
                                        ),
                                      ),
                                    ),
                                  ),
                                if (index < widget.imageUrls.length - 1)
                                  Positioned(
                                    right: 8,
                                    top: 0,
                                    bottom: 0,
                                    child: Center(
                                      child: CircleAvatar(
                                        radius: 14,
                                        backgroundColor: Colors.black54,
                                        child: IconButton(
                                          icon: const Icon(Icons.arrow_forward_ios_rounded, color: Colors.white, size: 10),
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(),
                                          onPressed: () => _moveImage(index, 1),
                                          tooltip: 'Move Right',
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: CRMSpacing.xs, vertical: CRMSpacing.xxs),
                          decoration: BoxDecoration(
                            border: Border(top: BorderSide(color: CRMColors.borderOf(context), width: 0.5)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(left: 4.0),
                                child: Text(
                                  'Photo ${index + 1}',
                                  style: CRMTypography.captionBold.copyWith(color: CRMColors.textSecondaryOf(context)),
                                ),
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.edit_outlined, size: 16, color: CRMColors.primaryOf(context)),
                                    onPressed: () => _showSourceDialog(index),
                                    constraints: const BoxConstraints(),
                                    padding: const EdgeInsets.all(4),
                                    tooltip: 'Replace Photo',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline_rounded, size: 16, color: CRMColors.danger),
                                    onPressed: () => widget.onImageRemoved(index),
                                    constraints: const BoxConstraints(),
                                    padding: const EdgeInsets.all(4),
                                    tooltip: 'Delete Photo',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ],
    );
  }
}

class DashedBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double gap;
  final double dashLength;
  final double radius;

  DashedBorderPainter({
    required this.color,
    this.strokeWidth = 1.5,
    this.gap = 4.0,
    this.dashLength = 6.0,
    this.radius = 8.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final path = Path();
    path.addRRect(RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    ));

    final dashPath = Path();
    double distance = 0.0;
    for (final pathMetric in path.computeMetrics()) {
      while (distance < pathMetric.length) {
        final len = dashLength;
        if (distance + len > pathMetric.length) {
          dashPath.addPath(
            pathMetric.extractPath(distance, pathMetric.length),
            Offset.zero,
          );
        } else {
          dashPath.addPath(
            pathMetric.extractPath(distance, distance + len),
            Offset.zero,
          );
        }
        distance += len + gap;
      }
    }
    canvas.drawPath(dashPath, paint);
  }

  @override
  bool shouldRepaint(covariant DashedBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.gap != gap ||
        oldDelegate.dashLength != dashLength ||
        oldDelegate.radius != radius;
  }
}

class _CompactPhotoThumbnail extends StatefulWidget {
  final String url;
  final bool isCover;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback? onMakeCover;

  const _CompactPhotoThumbnail({
    required this.url,
    required this.isCover,
    required this.onEdit,
    required this.onRemove,
    this.onMakeCover,
  });

  @override
  State<_CompactPhotoThumbnail> createState() => _CompactPhotoThumbnailState();
}

class _CompactPhotoThumbnailState extends State<_CompactPhotoThumbnail> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFE2E8F0),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: widget.isCover ? const Color(0xFF10B981) : Colors.transparent,
            width: 2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CrmNetworkImage(
                url: widget.url,
                fit: BoxFit.cover,
                cacheLogicalWidth: 220,
                cacheLogicalHeight: 165,
                placeholder: (_) => const Center(
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                error: (_) => Container(
                  color: const Color(0xFFE2E8F0),
                  child: const Icon(
                    Icons.broken_image_outlined,
                    size: 20,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
            ),
            // Top-right Edit + Cancel buttons (shown only on cursor hover)
            Positioned(
              top: 4,
              right: 4,
              child: AnimatedOpacity(
                opacity: _hovered ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 140),
                child: IgnorePointer(
                  ignoring: !_hovered,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _thumbIconBtn(
                        icon: Icons.edit_outlined,
                        tooltip: 'Replace photo',
                        onTap: widget.onEdit,
                      ),
                      const SizedBox(width: 4),
                      _thumbIconBtn(
                        icon: Icons.close_rounded,
                        tooltip: 'Remove photo',
                        onTap: widget.onRemove,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            // Bottom-left COVER / Make cover badge
            Positioned(
              left: 4,
              bottom: 4,
              child: widget.isCover
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: const Text(
                        'COVER',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          height: 1.15,
                        ),
                      ),
                    )
                  : (widget.onMakeCover != null
                      ? AnimatedOpacity(
                          opacity: _hovered ? 1.0 : 0.85,
                          duration: const Duration(milliseconds: 140),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: widget.onMakeCover,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(5),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.black.withValues(alpha: 0.12),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                                child: const Text(
                                  'Make cover',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF111827),
                                    height: 1.15,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      : const SizedBox.shrink()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _thumbIconBtn({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withValues(alpha: 0.68),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 12.5, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
