import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';

import 'web_camera_photo_stub.dart'
    if (dart.library.js_interop) 'web_camera_photo_web.dart';

class WebCameraPhotoDialog {
  static Future<Uint8List?> show(
    BuildContext context, {
    String title = 'Take Profile Photo',
    double aspectRatio = 1.0,
    bool showCircleGuide = true,
  }) {
    return showWebCameraPhotoDialog(
      context,
      title: title,
      aspectRatio: aspectRatio,
      showCircleGuide: showCircleGuide,
    );
  }
}
