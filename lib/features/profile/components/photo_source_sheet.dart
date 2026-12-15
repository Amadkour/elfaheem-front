// lib/features/profile/components/photo_source_sheet.dart — "where is the picture from?" as the app's one sheet:
// kit tiles (gallery, camera, a file), the first two only where the phone has them (the browser's file picker covers
// both on the web). Every screen that picks a photo or a document opens this.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';

/// The sheet's content from plain values (public so a layout test can pump it). Each tap pops the sheet, then calls back.
class PhotoSourceList extends StatelessWidget {
  const PhotoSourceList({super.key, this.onGallery, this.onCamera, this.onFile, this.web = kIsWeb});

  final VoidCallback? onGallery, onCamera, onFile;

  /// On the web the gallery and the camera rows are left out.
  final bool web;

  Widget _row(BuildContext context, IconData icon, String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.xs),
        child: AppTile(
          icon: icon,
          title: label,
          onTap: () async {
            Navigator.of(context).pop();
            onTap();
          },
        ),
      );

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (!web && onGallery != null) _row(context, Icons.photo_library_outlined, 'pick_from_gallery'.tr, onGallery!),
        if (!web && onCamera != null) _row(context, Icons.camera_alt_outlined, 'take_photo'.tr, onCamera!),
        if (onFile != null) _row(context, Icons.folder_open_outlined, 'browse_file_pdf_or_image'.tr, onFile!),
      ]);
}

Future<void> showPhotoSourceSheet(BuildContext context, {VoidCallback? onGallery, VoidCallback? onCamera, VoidCallback? onFile}) =>
    showAppSheet<void>(context, (_) => Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: PhotoSourceList(onGallery: onGallery, onCamera: onCamera, onFile: onFile),
        ));
