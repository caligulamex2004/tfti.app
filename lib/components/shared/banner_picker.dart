import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'image_cropper_dialog.dart';
import 'web_camera_photo_dialog.dart';

// stateful widget manages its own image cropping and picking, and simply tells
// the parent page when a new image is ready or if the current one was removed
class BannerPicker extends StatefulWidget {
  final String? existingImageUrl;
  final bool isPast;
  final Function(String? localPath, bool isRemoved) onImageChanged;
  final Function(Uint8List? bytes)? onBytesChanged;

  const BannerPicker({
    super.key,
    this.existingImageUrl,
    required this.isPast,
    required this.onImageChanged,
    this.onBytesChanged,
  });

  @override
  State<BannerPicker> createState() => _BannerPickerState();
}

class _BannerPickerState extends State<BannerPicker> {
  String? _localBannerPath;
  Uint8List? _localBannerBytes;
  bool _removeBanner = false;

  void _showBannerOptions() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasExistingUrl = widget.existingImageUrl != null && !_removeBanner;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text("Choose from Gallery"),
              onTap: () {
                Navigator.pop(ctx);
                _pickAndCropBanner(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text("Take a Photo"),
              onTap: () {
                Navigator.pop(ctx);
                _handleTakeBannerPhoto();
              },
            ),
            if (_localBannerPath != null ||
                _localBannerBytes != null ||
                hasExistingUrl) ...[
              const Divider(),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text(
                  "Remove Banner",
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _localBannerPath = null;
                    _localBannerBytes = null;
                    _removeBanner = true;
                  });
                  widget.onImageChanged(null, true);
                  widget.onBytesChanged?.call(null);
                },
              ),
            ],
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _handleTakeBannerPhoto() async {
    if (kIsWeb) {
      final rawBytes = await WebCameraPhotoDialog.show(
        context,
        title: 'Take Banner Photo',
        aspectRatio: 16 / 9,
        showCircleGuide: false,
      );
      if (rawBytes == null || !mounted) return;
      final croppedBytes = await ImageCropperDialog.show(
        context,
        imageBytes: rawBytes,
        aspectRatio: 16 / 9,
        isCircle: false,
        title: 'Adjust Banner',
        outputWidth: 1280,
        outputHeight: 720,
      );
      if (croppedBytes == null || !mounted) return;
      final syntheticPath =
          'web-camera-banner-${DateTime.now().millisecondsSinceEpoch}.png';
      setState(() {
        _localBannerPath = syntheticPath;
        _localBannerBytes = croppedBytes;
        _removeBanner = false;
      });
      widget.onImageChanged(_localBannerPath, false);
      widget.onBytesChanged?.call(croppedBytes);
    } else {
      await _pickAndCropBanner(ImageSource.camera);
    }
  }

  Future<void> _pickAndCropBanner(ImageSource source) async {
    final primaryColor = Theme.of(context).colorScheme.primary;
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: source);

    if (pickedFile == null) return;

    if (kIsWeb) {
      final rawBytes = await pickedFile.readAsBytes();
      if (!mounted) return;
      final croppedBytes = await ImageCropperDialog.show(
        context,
        imageBytes: rawBytes,
        aspectRatio: 16 / 9,
        isCircle: false,
        title: 'Adjust Banner',
        outputWidth: 1280,
        outputHeight: 720,
      );
      if (croppedBytes == null || !mounted) return;
      setState(() {
        _localBannerPath = pickedFile.path;
        _localBannerBytes = croppedBytes;
        _removeBanner = false;
      });
      widget.onImageChanged(_localBannerPath, false);
      widget.onBytesChanged?.call(croppedBytes);
      return;
    }

    final croppedFile = await ImageCropper().cropImage(
      sourcePath: pickedFile.path,
      aspectRatio: const CropAspectRatio(ratioX: 16, ratioY: 9),
      compressQuality: 100,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Adjust Banner',
          toolbarColor: primaryColor,
          toolbarWidgetColor: Colors.white,
          initAspectRatio: CropAspectRatioPreset.ratio16x9,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(
          title: 'Adjust Banner',
          cancelButtonTitle: 'Cancel',
          doneButtonTitle: 'Save',
          aspectRatioLockEnabled: true,
          resetAspectRatioEnabled: false,
        ),
      ],
    );

    if (!mounted) return;

    if (croppedFile != null) {
      final bytes = await croppedFile.readAsBytes();
      setState(() {
        _localBannerPath = croppedFile.path;
        _localBannerBytes = bytes;
        _removeBanner = false;
      });
      widget.onImageChanged(_localBannerPath, false);
      widget.onBytesChanged?.call(bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = Theme.of(context).colorScheme.primary;

    final hasExistingUrl = widget.existingImageUrl != null && !_removeBanner;
    final hasLocalImage =
        _localBannerPath != null || _localBannerBytes != null;
    final hasImage = hasExistingUrl || hasLocalImage;

    DecorationImage? imageDecoration;
    if (hasLocalImage) {
      imageDecoration = DecorationImage(
        image: _localBannerBytes != null
            ? MemoryImage(_localBannerBytes!)
            : (!kIsWeb && _localBannerPath != null
                ? FileImage(File(_localBannerPath!))
                : MemoryImage(Uint8List(0))) as ImageProvider,
        fit: BoxFit.cover,
      );
    } else if (hasExistingUrl) {
      imageDecoration = DecorationImage(
        image: kIsWeb
            ? NetworkImage(widget.existingImageUrl!)
            : CachedNetworkImageProvider(widget.existingImageUrl!)
                as ImageProvider,
        fit: BoxFit.cover,
      );
    }

    return GestureDetector(
      onTap: widget.isPast ? null : _showBannerOptions,
      child: Container(
        margin: const EdgeInsets.only(bottom: 24),
        width: double.infinity,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Container(
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade900 : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasImage
                    ? primaryColor
                    : (isDark ? Colors.grey.shade800 : Colors.grey.shade300),
                width: hasImage ? 2 : 1.5,
              ),
              image: imageDecoration,
            ),
            child: !hasImage
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 40,
                        color: isDark
                            ? Colors.grey.shade500
                            : Colors.grey.shade400,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        "Add Event Banner",
                        style: TextStyle(
                          color: isDark
                              ? Colors.grey.shade400
                              : Colors.grey.shade600,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  )
                : Container(
                    alignment: Alignment.topRight,
                    padding: const EdgeInsets.all(12),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.edit,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
