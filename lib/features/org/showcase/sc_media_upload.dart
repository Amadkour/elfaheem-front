// lib/features/org/showcase/sc_media_upload.dart — the media half of the submit wizard (SHOWCASE_PLAN §3, §6.4):
// limits and client-side checks (the server re-checks: `media_limit` / `media_type` / `media_too_large`), the file
// pickers, the video upload (presign → PUT straight to storage on a bare Dio with no timeouts and no auth header, the
// same shape as UploadQueueManager's raw uploader → confirm) and the plain-values media grid the wizard draws.
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

import '../../admin/admin_common.dart' show t;
import 'sc_api.dart';
import 'sc_models.dart';
import 'sc_texts.dart';

const scMaxImages = 12;
const scMaxImageBytes = 8 * 1024 * 1024;
const scMaxPdfBytes = 25 * 1024 * 1024;
const scDefaultVideoMb = 300;

const scImageExtensions = ['jpg', 'jpeg', 'png', 'webp'];
const scVideoExtensions = ['mp4', 'webm', 'mov'];

/// A file the person chose.
class ScPickedFile {
  const ScPickedFile(this.name, this.bytes);

  final String name;
  final Uint8List bytes;

  int get size => bytes.length;
}

String _ext(String name) => name.contains('.') ? name.split('.').last.toLowerCase() : '';

/// The MIME type the video PUT is signed for.
String scVideoContentType(String name) => switch (_ext(name)) {
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      _ => 'video/mp4',
    };

/// What is wrong with a file before it leaves the device: a server code (`media_type`, `media_too_large`,
/// `media_limit`) or null. [count] is how many of that kind the project already has.
String? scCheckFile(String kind, String name, int size, {int count = 0, int videoMaxMb = scDefaultVideoMb}) {
  final ext = _ext(name);
  switch (kind) {
    case 'image':
      if (!scImageExtensions.contains(ext)) return 'media_type';
      if (count >= scMaxImages) return 'media_limit';
      if (size > scMaxImageBytes) return 'media_too_large';
    case 'pdf':
      if (ext != 'pdf') return 'media_type';
      if (count >= 1) return 'media_limit';
      if (size > scMaxPdfBytes) return 'media_too_large';
    case 'video':
      if (!scVideoExtensions.contains(ext)) return 'media_type';
      if (count >= 1) return 'media_limit';
      if (size > videoMaxMb * 1024 * 1024) return 'media_too_large';
  }
  return null;
}

/// The words for a [scCheckFile] code (the same ones the server sends).
String scMediaProblemText(String code) => scCodeTexts()[code] ?? code;

/// Sends [bytes] to the presigned [url]; reports `(sent, total)`.
typedef ScVideoPut = Future<void> Function(
    String url, Uint8List bytes, String contentType, void Function(int sent, int total) onProgress);

// A bare Dio: the storage host is not the API (no auth interceptor, no encryption envelope), and a big file
// legitimately takes a while (no send / receive timeout). Same reasoning as UploadQueueManager._rawDio.
final Dio _rawDio = Dio(BaseOptions(sendTimeout: null, receiveTimeout: null));

Future<void> scRawPut(String url, Uint8List bytes, String contentType, void Function(int sent, int total) onProgress) async {
  await _rawDio.put(
    url,
    data: Stream.fromIterable([bytes]),
    options: Options(headers: {Headers.contentTypeHeader: contentType, Headers.contentLengthHeader: bytes.length}),
    onSendProgress: onProgress,
  );
}

/// presign → PUT → confirm. Throws an `ApiException` (the API's own, or `media_too_large` / `media_type` found here).
Future<ScMedia> scUploadVideo(
  ScApi api,
  int projectId, {
  required String name,
  required Uint8List bytes,
  ScVideoPut put = scRawPut,
  void Function(double fraction)? onProgress,
  int videoMaxMb = scDefaultVideoMb,
  int existingVideos = 0,
}) async {
  final problem = scCheckFile('video', name, bytes.length, count: existingVideos, videoMaxMb: videoMaxMb);
  if (problem != null) throw ApiException(statusCode: 422, message: scMediaProblemText(problem), code: problem);
  final type = scVideoContentType(name);
  final p = await api.presignVideo(projectId, filename: name, contentType: type, size: bytes.length);
  try {
    await put(p.uploadUrl, bytes, type, (sent, total) {
      if (total > 0) onProgress?.call(sent / total);
    });
  } on DioException catch (e) {
    throw ApiException(statusCode: e.response?.statusCode ?? 0, message: t('ما قدرنا نرفع الفيديو؛ تأكد من الاتصال وجرّب مرة ثانية', 'The video could not be uploaded; check your connection and try again'));
  }
  return api.confirmVideo(projectId, objectKey: p.objectKey, name: name);
}

// ── pickers ─────────────────────────────────────────────────────────────────

Future<List<ScPickedFile>> scPickFiles(String kind) async {
  final picked = switch (kind) {
    'pdf' => await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: const ['pdf']),
    'video' => await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: scVideoExtensions),
    _ => await FilePicker.pickFiles(type: FileType.image),
  };
  return [for (final f in picked) ScPickedFile(f.name, await f.readAsBytes())];
}

// ── the grid ────────────────────────────────────────────────────────────────

/// The gallery of the media step: thumbnails (an icon plate for a PDF or video), the cover marked, a remove button.
class ScMediaGrid extends StatelessWidget {
  const ScMediaGrid({super.key, required this.media, this.onRemove, this.onMakeCover, this.busyIds = const {}});

  final List<ScMedia> media;
  final void Function(ScMedia m)? onRemove;
  final void Function(ScMedia m)? onMakeCover;
  final Set<int> busyIds;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
      for (final m in media) _MediaTile(m, busy: busyIds.contains(m.id), onRemove: onRemove, onMakeCover: onMakeCover),
    ]);
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile(this.m, {required this.busy, this.onRemove, this.onMakeCover});

  final ScMedia m;
  final bool busy;
  final void Function(ScMedia m)? onRemove;
  final void Function(ScMedia m)? onMakeCover;

  static const _side = AppTouch.primary * 2;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isImage = m.kind == 'image';
    final plate = Container(
      color: c.primaryTint,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpace.xs),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(m.kind == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.movie_rounded, color: c.primary, size: AppIconSize.lg),
        Text(m.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.meta(context)),
      ]),
    );
    final thumb = m.thumbUrl ?? (isImage ? m.url : null);
    return Semantics(
      label: m.isCover ? '${m.name} — ${t('الغلاف', 'Cover')}' : m.name,
      child: SizedBox(
        width: _side,
        height: _side,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Stack(fit: StackFit.expand, children: [
            thumb == null ? plate : AppNetworkImage(url: thumb, fit: BoxFit.cover),
            if (busy) ColoredBox(color: c.cardBg.withAlpha(180), child: const Center(child: AppLogoLoader(size: AppLogoLoaderSize.small))),
            PositionedDirectional(
              top: 0,
              end: 0,
              child: onRemove == null
                  ? const SizedBox.shrink()
                  : AppIconButton(
                      icon: Icons.close_rounded,
                      tooltip: t('إزالة', 'Remove'),
                      variant: AppIconButtonVariant.standard,
                      onPressed: busy ? null : () => onRemove!(m),
                    ),
            ),
            if (isImage)
              PositionedDirectional(
                bottom: AppSpace.xxs,
                start: AppSpace.xxs,
                child: m.isCover
                    ? AppStatusBadge(label: t('الغلاف', 'Cover'), tone: AppTone.brand, dense: true)
                    : (onMakeCover == null
                        ? const SizedBox.shrink()
                        : AppChip(label: t('اجعلها غلافًا', 'Make cover'), onTap: busy ? null : () => onMakeCover!(m))),
              ),
          ]),
        ),
      ),
    );
  }
}
