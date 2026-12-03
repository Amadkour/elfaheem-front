// lib/features/sessions/material/video_thumbnail.dart
//
// The video image of a lesson video (D-1960). The server takes it from the video itself (~10 % in, black frames
// skipped) and the teacher may change it; every material / session payload carries it as `thumbnail_url` (a public
// JPEG, cacheable: a new image is a new URL).
//
//   VideoThumbImage          the picture in a rounded box over a tone fill: the fill shows until the image arrives and
//                            stays when there is none / it fails (the old coloured box), [child] on top (badges)
//   VideoThumbnailApi        POST …/thumbnail (upload) · …/frame {at} · …/preview {at} (base64, nothing stored) · …/reset
//   VideoThumbnailPanel      plain values (layout harness): the current / previewed image, a slider over the video's
//                            length, "Use this frame", "Upload a picture", "Back to automatic"
//   showVideoThumbnailSheet  the teacher's sheet around the panel; returns the updated material (null: nothing changed)
library;

import 'dart:async';
import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_image_cropper.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';

/// Tests swap the network for a local image.
@visibleForTesting
ImageProvider Function(String url)? debugVideoThumbProvider;

/// Phones keep the picture on the device; the web leans on the browser's HTTP cache (nginx: 7 days).
ImageProvider videoThumbProvider(String url) =>
    debugVideoThumbProvider?.call(url) ?? (kIsWeb ? NetworkImage(url) : CachedNetworkImageProvider(url));

class VideoThumbImage extends StatelessWidget {
  const VideoThumbImage({
    super.key,
    this.url,
    this.bytes,
    required this.fallback,
    this.radius = AppRadius.control,
    this.scrim,
    this.child,
  });

  final String? url;

  /// A frame in memory (the teacher's preview) wins over [url].
  final Uint8List? bytes;

  /// The tone box under the picture (and in its place when there is none).
  final Color fallback;
  final double radius;

  /// A wash over the picture (a locked lesson).
  final Color? scrim;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final ImageProvider? image =
        bytes != null ? MemoryImage(bytes!) : (url != null && url!.isNotEmpty ? videoThumbProvider(url!) : null);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Stack(fit: StackFit.expand, children: [
        ColoredBox(color: fallback),
        if (image != null)
          Image(
            image: image,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            excludeFromSemantics: true,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
            frameBuilder: (_, img, frame, sync) => sync
                ? img
                : AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: AppMotion.of(context).fast,
                    curve: AppMotion.curve,
                    child: img,
                  ),
          ),
        if (image != null && scrim != null) ColoredBox(color: scrim!),
        ?child,
      ]),
    );
  }
}

// ── API ─────────────────────────────────────────────────────────────────────

class VideoThumbnailApi {
  VideoThumbnailApi([ApiClient? api]) : _api = api ?? ApiClient();

  final ApiClient _api;

  static SessionMaterialModel _material(dynamic r) => SessionMaterialModel.fromJson(Map<String, dynamic>.from(r as Map));

  /// The teacher's own picture (the cropper's PNG; the server stores a JPEG).
  Future<SessionMaterialModel> upload(int sessionId, int materialId, Uint8List png) async => _material(await _api
      .postForm('/api/v1/sessions/$sessionId/materials/$materialId/thumbnail', fields: const {}, fileField: 'file', fileName: 'video-image.png', fileBytes: png));

  Future<SessionMaterialModel> useFrame(int sessionId, int materialId, double at) async =>
      _material(await _api.post('/api/v1/sessions/$sessionId/materials/$materialId/thumbnail/frame', body: {'at': at}));

  /// The frame at [at] seconds as JPEG bytes; nothing is stored.
  Future<Uint8List> preview(int sessionId, int materialId, double at) async {
    final r = await _api.post('/api/v1/sessions/$sessionId/materials/$materialId/thumbnail/preview', body: {'at': at});
    return parseThumbnailPreview(r);
  }

  Future<SessionMaterialModel> reset(int sessionId, int materialId) async =>
      _material(await _api.post('/api/v1/sessions/$sessionId/materials/$materialId/thumbnail/reset'));
}

/// `{image: <base64 JPEG>}` → the bytes (empty when the reply has none).
Uint8List parseThumbnailPreview(dynamic r) {
  final s = r is Map ? r['image'] : null;
  if (s is! String || s.isEmpty) return Uint8List(0);
  try {
    return base64Decode(s);
  } on FormatException {
    return Uint8List(0);
  }
}

/// Seconds → "m:ss" / "h:mm:ss" (Latin digits through [appDigits]).
String videoThumbClock(double seconds) {
  final t = seconds.isFinite && seconds > 0 ? seconds.round() : 0;
  final h = t ~/ 3600, m = (t % 3600) ~/ 60, s = t % 60;
  final mm = h > 0 ? m.toString().padLeft(2, '0') : '$m';
  return appDigits('${h > 0 ? '$h:' : ''}$mm:${s.toString().padLeft(2, '0')}');
}

// ── The panel (plain values) ────────────────────────────────────────────────

class VideoThumbnailPanel extends StatelessWidget {
  const VideoThumbnailPanel({
    super.key,
    this.imageUrl,
    this.preview,
    this.custom = false,
    this.durationSeconds,
    this.position = 0,
    this.busy,
    this.previewLoading = false,
    this.onSeek,
    this.onSeekEnd,
    this.onUseFrame,
    this.onUpload,
    this.onReset,
  });

  final String? imageUrl;

  /// The frame under the slider (not saved yet).
  final Uint8List? preview;
  final bool custom;

  /// Null / 0: the length is unknown, no frame picker (upload only).
  final int? durationSeconds;
  final double position;

  /// The action running: `frame` | `upload` | `reset`.
  final String? busy;
  final bool previewLoading;
  final ValueChanged<double>? onSeek;
  final ValueChanged<double>? onSeekEnd;
  final VoidCallback? onUseFrame;
  final VoidCallback? onUpload;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = (durationSeconds ?? 0).toDouble();
    final canPick = d > 1;
    final idle = busy == null;
    final showing = preview != null && preview!.isNotEmpty;
    final badge = showing
        ? 'vthumb_frame_at'.tr.replaceAll('{t}', videoThumbClock(position))
        : imageUrl == null
            ? null
            : (custom ? 'vthumb_custom_badge'.tr : 'vthumb_auto_badge'.tr);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('vthumb_hint'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        AspectRatio(
          aspectRatio: 16 / 9,
          child: VideoThumbImage(
            key: const ValueKey('vthumb.image'),
            url: imageUrl,
            bytes: showing ? preview : null,
            fallback: c.inputBg,
            radius: AppRadius.card,
            child: Stack(children: [
              if (imageUrl == null && !showing)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.image_outlined, size: AppIconSize.xl, color: c.textLight),
                      const SizedBox(height: AppSpace.xs),
                      Text('vthumb_none'.tr,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(color: c.textMedium)),
                    ]),
                  ),
                ),
              if (badge != null)
                PositionedDirectional(
                  top: AppSpace.xs,
                  start: AppSpace.xs,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                    decoration: BoxDecoration(
                      color: c.kit.deep.withValues(alpha: 0.72),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text(badge, style: AppType.overline(context).copyWith(color: c.onHero)),
                  ),
                ),
              if (previewLoading)
                const PositionedDirectional(
                  bottom: AppSpace.xs,
                  end: AppSpace.xs,
                  child: SizedBox.square(dimension: AppIconSize.md, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
            ]),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        if (canPick) ...[
          Text('vthumb_pick_frame'.tr, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
          Row(children: [
            Text(videoThumbClock(position),
                textDirection: TextDirection.ltr,
                style: AppType.meta(context).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
            Expanded(
              child: Semantics(
                label: 'vthumb_pick_frame'.tr,
                child: Slider(
                  key: const ValueKey('vthumb.slider'),
                  value: position.clamp(0, d).toDouble(),
                  max: d,
                  onChanged: idle ? onSeek : null,
                  onChangeEnd: idle ? onSeekEnd : null,
                ),
              ),
            ),
            Text(videoThumbClock(d),
                textDirection: TextDirection.ltr,
                style: AppType.meta(context).copyWith(color: c.textLight, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
          AppButton.primary(
            key: const ValueKey('vthumb.use'),
            label: 'vthumb_use_frame'.tr,
            icon: Icons.check_rounded,
            expand: true,
            busy: busy == 'frame',
            onPressed: idle && showing ? onUseFrame : null,
          ),
        ] else
          Text('vthumb_no_duration'.tr, style: AppType.meta(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          AppButton.secondary(
            key: const ValueKey('vthumb.upload'),
            label: 'vthumb_upload'.tr,
            icon: Icons.add_photo_alternate_outlined,
            busy: busy == 'upload',
            onPressed: idle ? onUpload : null,
          ),
          if (custom)
            AppButton.tonal(
              key: const ValueKey('vthumb.reset'),
              label: 'vthumb_reset'.tr,
              icon: Icons.auto_awesome_outlined,
              busy: busy == 'reset',
              onPressed: idle ? onReset : null,
            ),
        ]),
      ],
    );
  }
}

// ── The sheet ───────────────────────────────────────────────────────────────

/// The teacher's "Video image" sheet for [material]. Returns the material as the server answered after the last
/// change (null when nothing changed).
Future<SessionMaterialModel?> showVideoThumbnailSheet(BuildContext context, SessionMaterialModel material,
    {VideoThumbnailApi? api}) async {
  SessionMaterialModel? changed;
  await showAppSheet<void>(
    context,
    (_) => AppSheetContent(
      title: 'vthumb_title'.tr,
      icon: Icons.image_outlined,
      subtitle: material.name,
      children: [
        _VideoThumbnailSheet(material: material, api: api ?? VideoThumbnailApi(), onChanged: (m) => changed = m),
      ],
    ),
  );
  return changed;
}

class _VideoThumbnailSheet extends StatefulWidget {
  const _VideoThumbnailSheet({required this.material, required this.api, required this.onChanged});

  final SessionMaterialModel material;
  final VideoThumbnailApi api;
  final ValueChanged<SessionMaterialModel> onChanged;

  @override
  State<_VideoThumbnailSheet> createState() => _VideoThumbnailSheetState();
}

class _VideoThumbnailSheetState extends State<_VideoThumbnailSheet> {
  late SessionMaterialModel _m = widget.material;
  late double _pos = (widget.material.durationSeconds ?? 0) * 0.1;
  Uint8List? _preview;
  bool _previewLoading = false;
  String? _busy;
  int _ask = 0;

  int get _sid => _m.sessionId;

  void _apply(SessionMaterialModel m) {
    // the reply carries only what the server stores: keep the list's local fields (completion, rating)
    _m = _m.copyWith(thumbnailUrl: m.thumbnailUrl, thumbnailCustom: m.thumbnailCustom, clearThumbnail: m.thumbnailUrl == null);
    widget.onChanged(_m);
  }

  Future<void> _loadPreview(double at) async {
    final ask = ++_ask;
    setState(() => _previewLoading = true);
    try {
      final b = await widget.api.preview(_sid, _m.id, at);
      if (!mounted || ask != _ask) return;
      setState(() => _preview = b.isEmpty ? null : b);
    } catch (e) {
      if (mounted && ask == _ask) showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted && ask == _ask) setState(() => _previewLoading = false);
    }
  }

  Future<void> _run(String what, Future<SessionMaterialModel> Function() call, String done) async {
    setState(() => _busy = what);
    try {
      final m = await call();
      if (!mounted) return;
      setState(() {
        _apply(m);
        _preview = null;
      });
      showAppNotice(done.tr);
    } catch (e) {
      if (mounted) showAppNotice(ApiException.from(e).message, error: true);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _upload() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 92);
    if (x == null || !mounted) return;
    final bytes = await x.readAsBytes();
    if (!mounted) return;
    // a cover of a video: 16:9, no background tool, flattened to JPEG on the server (no transparency)
    final out = await showAppImageCropper(context, bytes,
        shape: CropShape.wide, allowShapeChange: false, allowBackground: false, allowTransparent: false);
    if (out == null || !mounted) return;
    await _run('upload', () => widget.api.upload(_sid, _m.id, out), 'vthumb_saved');
  }

  @override
  Widget build(BuildContext context) {
    return VideoThumbnailPanel(
      imageUrl: _m.thumbnailUrl,
      preview: _preview,
      custom: _m.thumbnailCustom,
      durationSeconds: _m.durationSeconds,
      position: _pos,
      busy: _busy,
      previewLoading: _previewLoading,
      onSeek: (v) => setState(() => _pos = v),
      onSeekEnd: _loadPreview,
      onUseFrame: () => _run('frame', () => widget.api.useFrame(_sid, _m.id, _pos), 'vthumb_saved'),
      onUpload: _upload,
      onReset: () => _run('reset', () => widget.api.reset(_sid, _m.id), 'vthumb_reset_done'),
    );
  }
}
