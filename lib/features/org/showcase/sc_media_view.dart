// lib/features/org/showcase/sc_media_view.dart — a project's files on its page (SHOWCASE_PLAN §6.3), plain values:
//
//   ScGallery       «صور المشروع»: a grid of thumbnails; a tap opens the picture full screen with zoom (AppNetworkImage)
//   ScVideoTile     «العرض المرئي»: a 16:9 poster with a play button
//   ScReportCard    «التقرير»: the PDF as a card (name, size, «فتح»)
//   openScMedia     a PDF / video opens on a FRESH link (`GET …/media/{id}/link`, like openGovAttachment): a PDF in the
//                   browser / viewer, a video in ScVideoPage
//   ScVideoPage     a minimal full-screen player (video_player): play / pause, a scrubbable line, close
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/share/external_link.dart' show openExternalLink;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';
import 'package:video_player/video_player.dart';

import '../../admin/admin_common.dart' show t;
import 'sc_api.dart';
import 'sc_models.dart';

/// «2.4 م.ب» / "2.4 MB".
String scFileSize(int bytes) {
  if (bytes <= 0) return '';
  const k = 1024;
  if (bytes < k * k) return t('${(bytes / k).toStringAsFixed(0)} ك.ب', '${(bytes / k).toStringAsFixed(0)} KB');
  return t('${(bytes / k / k).toStringAsFixed(1)} م.ب', '${(bytes / k / k).toStringAsFixed(1)} MB');
}

/// The pictures of a project: 2 per row on a phone, 3–4 wider. A tap zooms (the full picture when the server sent
/// its link, else the thumbnail).
class ScGallery extends StatelessWidget {
  const ScGallery({super.key, required this.images});

  final List<ScMedia> images;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return LayoutBuilder(builder: (context, box) {
      final n = box.maxWidth >= AppWidth.reading.max ? 4 : (box.maxWidth >= AppWidth.form.max ? 3 : 2);
      final w = (box.maxWidth - AppSpace.sm * (n - 1)) / n;
      return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
        for (final m in images)
          SizedBox(
            width: w,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                image: true,
                button: true,
                label: m.caption.isNotEmpty ? m.caption : t('صورة من المشروع', 'A picture of the project'),
                child: ClipRRect(
                  borderRadius: AppRadius.cardAll,
                  child: AspectRatio(
                    aspectRatio: 4 / 3,
                    child: (m.url ?? m.thumbUrl ?? '').isEmpty
                        ? ColoredBox(color: c.inputBg, child: Icon(Icons.image_outlined, color: c.textLight))
                        : AppNetworkImage(
                            url: (m.url ?? m.thumbUrl)!,
                            heroTag: 'sc.media.${m.id}',
                            enableFullscreen: true,
                          ),
                  ),
                ),
              ),
              if (m.caption.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(m.caption, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ],
            ]),
          ),
      ]);
    });
  }
}

/// The project's video as a poster with a play button.
class ScVideoTile extends StatelessWidget {
  const ScVideoTile({super.key, required this.media, this.onPlay});

  final ScMedia media;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final thumb = media.thumbUrl ?? '';
    return Semantics(
      button: true,
      label: t('تشغيل العرض المرئي', 'Play the video'),
      excludeSemantics: true,
      child: Material(
        color: c.blockInk,
        borderRadius: AppRadius.cardAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPlay,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(fit: StackFit.expand, children: [
              if (thumb.isNotEmpty) AppNetworkImage(url: thumb, fallback: const SizedBox.shrink()),
              Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: c.heroGlass, shape: BoxShape.circle, border: Border.all(color: c.heroGlassBorder)),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: Icon(Icons.play_arrow_rounded, size: AppIconSize.xl, color: c.onHero),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The report (PDF) as a card.
class ScReportCard extends StatelessWidget {
  const ScReportCard({super.key, required this.media, this.onOpen});

  final ScMedia media;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final size = scFileSize(media.size);
    return AppCard(
      onTap: onOpen,
      child: Row(children: [
        DecoratedBox(
          decoration: BoxDecoration(color: appTintOn(context, c.danger), borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Icon(Icons.picture_as_pdf_rounded, size: AppIconSize.lg, color: appInkOn(context, c.danger, appTintOn(context, c.danger))),
          ),
        ),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(media.name.isNotEmpty ? media.name : t('تقرير المشروع', 'Project report'),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context)),
            Text(['PDF', if (size.isNotEmpty) size].join(' · '), style: AppType.meta(context)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        Icon(Icons.open_in_new_rounded, size: AppIconSize.md, color: c.primary),
      ]),
    );
  }
}

/// Opens a PDF or video of project [projectId] on a fresh link.
Future<void> openScMedia(BuildContext context, ScApi api, int projectId, ScMedia m) async {
  String url;
  try {
    url = await api.mediaLink(projectId, m.id);
  } catch (e) {
    showAppNotice(appErrorMessage(e), error: true);
    return;
  }
  if (!context.mounted) return;
  if (m.kind == 'video') {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ScVideoPage(url: url, title: m.name),
    ));
    return;
  }
  await openExternalLink(url, failText: t('ما قدرنا نفتح الملف', 'Could not open the file'));
}

/// A minimal full-screen player for the project's video.
class ScVideoPage extends StatefulWidget {
  const ScVideoPage({super.key, required this.url, this.title = ''});

  final String url;
  final String title;

  @override
  State<ScVideoPage> createState() => _ScVideoPageState();
}

class _ScVideoPageState extends State<ScVideoPage> {
  late final VideoPlayerController _ctrl = VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _ctrl.initialize().then((_) {
      if (!mounted) return;
      setState(() {});
      _ctrl.play();
    }).catchError((Object _) {
      if (mounted) setState(() => _failed = true);
    });
    _ctrl.addListener(_tick);
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_tick);
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() => _ctrl.value.isPlaying ? _ctrl.pause() : _ctrl.play();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ready = _ctrl.value.isInitialized;
    return Scaffold(
      backgroundColor: c.blockInk,
      body: SafeArea(
        child: Stack(children: [
          Center(
            child: _failed
                ? Text(t('ما قدرنا نشغّل الفيديو', 'Could not play the video'), style: AppType.body(context).copyWith(color: c.onHero))
                : ready
                    ? GestureDetector(
                        onTap: _toggle,
                        child: AspectRatio(aspectRatio: _ctrl.value.aspectRatio, child: VideoPlayer(_ctrl)),
                      )
                    : CircularProgressIndicator(color: c.onHero),
          ),
          PositionedDirectional(
            top: AppSpace.xs,
            start: AppSpace.xs,
            child: AppIconButton(
              icon: Icons.close_rounded,
              tooltip: t('إغلاق', 'Close'),
              onHero: true,
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
          if (ready)
            PositionedDirectional(
              start: AppSpace.md,
              end: AppSpace.md,
              bottom: AppSpace.md,
              child: Row(children: [
                AppIconButton(
                  icon: _ctrl.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  tooltip: _ctrl.value.isPlaying ? t('إيقاف مؤقت', 'Pause') : t('تشغيل', 'Play'),
                  onHero: true,
                  onPressed: _toggle,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: VideoProgressIndicator(
                    _ctrl,
                    allowScrubbing: true,
                    colors: VideoProgressColors(playedColor: c.accent2, bufferedColor: c.heroGlassBorder, backgroundColor: c.heroGlass),
                  ),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
