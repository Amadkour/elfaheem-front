// lib/features/sessions/material/components/lesson_material_view.dart
//
// The student's lesson content (Stu1Learn material, exam=retry): plain values only, so the layout harness and the
// goldens pump it at every size.
//
//   LessonVideoCard      the lesson's video in the area's gradient: play disc (M8), "شرح الدرس", length and where
//                        the student stopped, a progress line and ONE white "كمّل المشاهدة" / "شغّل الدرس"
//   LessonMaterialTile   a file of the lesson: tinted icon box by kind, title, kind + size; a done check or a
//                        download ring at the top end
//   LessonQuizCard       the lesson quiz: its state (ready · try again · passed · waiting · closed · no tries left),
//                        one line, the forward button and what is left
//   LessonMaterialView   the paper card holding the video and a 2-column grid of files (M1 flip-in), then the quiz
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show AppAccent, KitTone;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/features/sessions/material/video_numbers.dart' show videoNumberLabel;
import 'package:flutter_education_app/features/sessions/material/video_thumbnail.dart' show VideoThumbImage;

/// What a file is, for its colour and icon.
enum LessonFileKind { pdf, doc, image, link, video, recorded, recording, cards }

/// "١٢:٣٠" (or "1:02:33").
String lessonClock(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return appDigits(h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s');
}

/// "٣٨ دقيقة"
String lessonMinutes(int n) => appDigits(countText(n,
    ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes'));

// ─────────────────────────────────────────────────────────────────────────────
// Video
// ─────────────────────────────────────────────────────────────────────────────

class LessonVideoData {
  const LessonVideoData({this.minutes, this.stoppedAt, this.progress, this.onPlay, this.title, this.thumbnailUrl, this.number});

  /// The video's number in its module (1, 2, 3), drawn before the title (null: none).
  final int? number;

  /// The video image (D-1960): drawn in place of the play disc, the play mark on it.
  final String? thumbnailUrl;

  /// Null: "شرح الدرس".
  final String? title;
  final int? minutes;

  /// Where the student stopped last time (null: not started).
  final Duration? stoppedAt;

  /// 0..1 (null: none drawn).
  final double? progress;
  final VoidCallback? onPlay;
}

class LessonVideoCard extends StatelessWidget {
  const LessonVideoCard({super.key, required this.data});

  final LessonVideoData data;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final started = data.stoppedAt != null && data.stoppedAt! > Duration.zero;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final meta = [
      if (data.minutes != null && data.minutes! > 0) 'sb_learn_video_len'.tr.replaceAll('{len}', lessonMinutes(data.minutes!)),
      if (started) 'sb_learn_video_stopped'.tr.replaceAll('{at}', lessonClock(data.stoppedAt!)),
    ].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final button = _WhitePill(
      label: started ? 'sb_learn_video_continue'.tr : 'sb_learn_video_play'.tr,
      ink: set.ink,
      onTap: data.onPlay,
    );
    final thumb = data.thumbnailUrl;
    final disc = thumb != null && thumb.isNotEmpty
        ? SizedBox(
            key: const ValueKey('lesson.video.thumb'),
            width: AppDashSize.disc * 16 / 9,
            height: AppDashSize.disc,
            child: VideoThumbImage(
              url: thumb,
              fallback: c.heroGlass,
              child: Center(
                child: Container(
                  width: AppDashSize.disc * 0.6,
                  height: AppDashSize.disc * 0.6,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg),
                  child: Icon(Icons.play_arrow_rounded, color: c.kit.live.color, size: AppIconSize.lg, textDirection: TextDirection.ltr),
                ),
              ),
            ),
          )
        : AppBreathe(
            color: c.onHero,
            child: Container(
              width: wide ? AppDashSize.disc : AppDashSize.disc - AppSpace.md + AppSpace.xxs / 2,
              height: wide ? AppDashSize.disc : AppDashSize.disc - AppSpace.md + AppSpace.xxs / 2,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.cardBg),
              child: Icon(Icons.play_arrow_rounded, color: c.kit.live.color, size: AppIconSize.xl, textDirection: TextDirection.ltr),
            ),
          );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          if (data.number != null) ...[
            _NumberDot(number: data.number!, fill: c.onHero, ink: set.ink),
            AppSpace.gapSm,
          ],
          Expanded(
            child: Text(data.title ?? 'sb_learn_video_title'.tr,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
          ),
        ]),
        if (meta.isNotEmpty)
          Text(meta, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
        if (data.progress != null) ...[
          AppSpace.gapXs,
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: LinearProgressIndicator(
              value: data.progress!.clamp(0.0, 1.0),
              minHeight: AppSpace.xxs + AppSpace.xxs / 2,
              color: c.onHero,
              backgroundColor: c.heroGlass,
            ),
          ),
        ],
      ],
    );
    // .l1-feat: the area colour under a white light at the top end and a deep shade at the bottom, a faint ring
    // (22 px stroke, 170 px) riding over the top edge
    const radius = AppRadius.block - AppSpace.xxs;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      container: true,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          gradient: set.button,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: AppShadow.button(context, set.btnB),
        ),
        child: Stack(children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(rtl ? 1 : -1, -1),
                  radius: 1.3,
                  colors: [c.onHero.withValues(alpha: 0.28), c.onHero.withValues(alpha: 0)],
                  stops: const [0, 0.55],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [c.kit.deep.withValues(alpha: 0), c.kit.deep.withValues(alpha: 0.22)],
                  stops: const [0.3, 1],
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: -AppDashSize.ring - AppSpace.xxs,
            end: wide ? AppDashSize.courseTile / 2 : AppSpace.xl,
            child: IgnorePointer(
              child: Container(
                width: AppDashSize.ring * 2 + AppSpace.md + AppSpace.xxs / 2,
                height: AppDashSize.ring * 2 + AppSpace.md + AppSpace.xxs / 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: c.onHero.withValues(alpha: 0.12), width: AppSpace.ml + AppBorder.focus),
                ),
              ),
            ),
          ),
          Padding(
        padding: EdgeInsets.all(wide ? AppSpace.md + AppBorder.focus : AppSpace.sm + AppBorder.focus),
        child: wide
            ? Row(children: [
                disc,
                AppSpace.gapMd,
                Expanded(child: text),
                AppSpace.gapMd,
                button,
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [disc, AppSpace.gapMd, Expanded(child: text)]),
                AppSpace.gapMd,
                button,
              ]),
          ),
        ]),
      ),
    );
  }
}

/// The round number of a video (1, 2, 3 in the person's digits).
class _NumberDot extends StatelessWidget {
  const _NumberDot({required this.number, required this.fill, required this.ink});

  final int number;
  final Color fill;
  final Color ink;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'c2_video_n'.tr.replaceAll('{n}', videoNumberLabel(number)),
        excludeSemantics: true,
        child: Container(
          constraints: const BoxConstraints(minWidth: AppSpace.xl, minHeight: AppSpace.xl),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(videoNumberLabel(number),
              textDirection: TextDirection.ltr,
              style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
      );
}

class _WhitePill extends StatelessWidget {
  const _WhitePill({required this.label, required this.ink, this.onTap});

  final String label;
  final Color ink;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppJelly(
      child: Semantics(
        button: true,
        child: Material(
          color: c.cardBg,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.primary),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: Center(
                  widthFactor: 1,
                  child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.colors.button.copyWith(color: ink)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Files
// ─────────────────────────────────────────────────────────────────────────────

class LessonFileData {
  const LessonFileData({
    required this.kind,
    required this.title,
    this.meta,
    this.done = false,
    this.downloading,
    this.onTap,
    this.trailing,
    this.footer,
  });

  final LessonFileKind kind;
  final String title;
  final String? meta;
  final bool done;

  /// 0..1 while the file comes to the device.
  final double? downloading;
  final VoidCallback? onTap;

  /// A small action at the top end in place of the check (the offline mark of a video).
  final Widget? trailing;

  /// Under the text (the stars once someone rated, "rate it").
  final Widget? footer;
}

KitTone lessonFileTone(BuildContext context, LessonFileKind k) {
  final kit = context.colors.kit;
  return switch (k) {
    LessonFileKind.pdf => kit.error,
    LessonFileKind.doc => kit.accent(AppAccent.sun),
    LessonFileKind.image => kit.accent(AppAccent.mint),
    LessonFileKind.link => kit.accent(AppAccent.grape),
    LessonFileKind.video || LessonFileKind.recorded => kit.accent(AppAccent.sky),
    LessonFileKind.recording => kit.live,
    LessonFileKind.cards => kit.accent(AppAccent.pink),
  };
}

IconData lessonFileIcon(LessonFileKind k) => switch (k) {
      LessonFileKind.pdf => Icons.description_outlined,
      LessonFileKind.doc => Icons.article_outlined,
      LessonFileKind.image => Icons.image_outlined,
      LessonFileKind.link => Icons.link_rounded,
      LessonFileKind.video => Icons.smart_display_outlined,
      LessonFileKind.recorded => Icons.videocam_outlined,
      LessonFileKind.recording => Icons.fiber_manual_record_rounded,
      LessonFileKind.cards => Icons.style_outlined,
    };

/// One more video of the module, a numbered row under the large card.
class LessonVideoRowData {
  const LessonVideoRowData({required this.number, required this.title, this.meta, this.done = false, this.onTap});

  final int number;
  final String title;
  final String? meta;
  final bool done;
  final VoidCallback? onTap;
}

class LessonVideoRow extends StatelessWidget {
  const LessonVideoRow({super.key, required this.data});

  final LessonVideoRowData data;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final tone = kit.accent(AppAccent.sky);
    return Semantics(
      button: data.onTap != null,
      child: Material(
        color: kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: data.onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: kit.line, width: AppBorder.strong),
            ),
            child: Row(children: [
              _NumberDot(number: data.number, fill: tone.tint, ink: tone.ink),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(data.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                  if (data.meta != null && data.meta!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpace.xxs),
                      child: Text(data.meta!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ),
                ]),
              ),
              if (data.done) ...[
                AppSpace.gapSm,
                Container(
                  width: AppIconSize.lg,
                  height: AppIconSize.lg,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: kit.ok.color),
                  child: Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero, semanticLabel: 'completed'.tr),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

class LessonMaterialTile extends StatelessWidget {
  const LessonMaterialTile({super.key, required this.data});

  final LessonFileData data;

  static const double minHeight = AppDashSize.courseTile / 2 + AppSpace.lg;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final tone = lessonFileTone(context, data.kind);
    final mark = data.downloading != null
        ? SizedBox.square(
            dimension: AppIconSize.lg,
            child: CircularProgressIndicator(
              value: data.downloading!.clamp(0.0, 1.0),
              strokeWidth: AppSpace.xxs,
              color: kit.hotB,
              backgroundColor: kit.track,
            ),
          )
        : data.trailing ??
            (data.done
                ? Container(
                    width: AppIconSize.lg,
                    height: AppIconSize.lg,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: kit.ok.color),
                    child: Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero, semanticLabel: 'completed'.tr),
                  )
                : null);
    final tile = Material(
      color: kit.well,
      borderRadius: BorderRadius.circular(AppRadius.tile),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: data.onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: minHeight),
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: kit.line, width: AppBorder.strong),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppIconBox(icon: lessonFileIcon(data.kind), tone: tone, size: AppTouch.min),
                  const Spacer(),
                  ?mark,
                ],
              ),
              AppSpace.gapSm,
              Text(data.title,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
              if (data.meta != null && data.meta!.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(data.meta!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ],
              ?data.footer,
            ],
          ),
        ),
      ),
    );
    return Semantics(button: data.onTap != null, child: AppJelly(wide: true, child: tile));
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Quiz
// ─────────────────────────────────────────────────────────────────────────────

enum LessonQuizState { start, retry, passed, waiting, closed, none }

class LessonQuizData {
  const LessonQuizData({
    required this.state,
    this.questions = 0,
    this.minutes,
    this.score,
    this.left,
    this.onOpen,
  });

  final LessonQuizState state;
  final int questions;
  final int? minutes;

  /// The best score, 0..100.
  final double? score;

  /// Tries left (null: unlimited / not known).
  final int? left;

  /// The button (start, try again, see answers …); null leaves it out.
  final VoidCallback? onOpen;
}

String _tries(int n) => appDigits(countText(n,
    ar1: 'محاولة وحدة', ar2: 'محاولتين', arFew: '{n} محاولات', arMany: '{n} محاولة', en1: '1 try', en: '{n} tries'));

String _questions(int n) => appDigits(countText(n,
    ar1: 'سؤال واحد', ar2: 'سؤالين', arFew: '{n} أسئلة', arMany: '{n} سؤال', en1: '1 question', en: '{n} questions'));

class LessonQuizCard extends StatelessWidget {
  const LessonQuizCard({super.key, required this.data});

  final LessonQuizData data;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final score = data.score == null ? '' : appDigits('${data.score!.round()}%');
    final (KitTone tone, IconData icon, String tag, String line, String? cta, bool hot, String? left) = switch (data.state) {
      LessonQuizState.start => (
          kit.accent(AppAccent.grape),
          Icons.assignment_turned_in_outlined,
          'sb_learn_quiz_ready'.tr,
          [
            if (data.questions > 0) _questions(data.questions),
            if (data.minutes != null && data.minutes! > 0) lessonMinutes(data.minutes!),
          ].join(AppConfig.lang == 'ar' ? '، ' : ', '),
          'sb_learn_quiz_start'.tr,
          true,
          data.left == null ? null : 'sb_learn_quiz_left'.tr.replaceAll('{n}', _tries(data.left!)),
        ),
      LessonQuizState.retry => (
          kit.warmTone,
          Icons.replay_rounded,
          'sb_learn_quiz_failed'.tr,
          'sb_learn_quiz_close'.tr.replaceAll('{score}', score),
          'sb_learn_quiz_retry'.tr,
          true,
          data.left == null ? null : 'sb_learn_quiz_left'.tr.replaceAll('{n}', _tries(data.left!)),
        ),
      LessonQuizState.passed => (
          kit.ok,
          Icons.check_rounded,
          'sb_learn_quiz_passed'.tr,
          'sb_learn_quiz_passed_line'.tr.replaceAll('{score}', score),
          'sb_learn_quiz_answers'.tr,
          false,
          'sb_learn_quiz_next_open'.tr,
        ),
      LessonQuizState.waiting => (
          kit.warn,
          Icons.schedule_rounded,
          'sb_learn_quiz_waiting'.tr,
          'sb_learn_quiz_waiting_line'.tr,
          null,
          false,
          'sb_learn_quiz_waiting_left'.tr,
        ),
      LessonQuizState.closed => (
          kit.primaryTone,
          Icons.event_busy_rounded,
          'sb_learn_quiz_closed'.tr,
          'sb_learn_quiz_closed_line'.tr,
          null,
          false,
          null,
        ),
      LessonQuizState.none => (
          kit.live,
          Icons.block_rounded,
          'sb_learn_quiz_none'.tr,
          score.isEmpty ? '' : 'sb_learn_quiz_score'.tr.replaceAll('{score}', score),
          null,
          false,
          null,
        ),
    };
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final button = cta == null || data.onOpen == null
        ? null
        : hot
            ? AppButton.hot(label: cta, expand: !wide, onPressed: data.onOpen)
            : AppButton.secondary(label: cta, expand: !wide, onPressed: data.onOpen);
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: AppTouch.primary,
          height: AppTouch.primary,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.tile), color: tone.color),
          child: Icon(icon, color: c.onHero, size: AppIconSize.lg + AppBorder.focus),
        ),
        AppSpace.gapMd,
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: AppSpace.xs,
                runSpacing: AppSpace.xxs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('sb_learn_quiz_title'.tr, style: AppType.section(context).copyWith(fontWeight: FontWeight.w700)),
                  _Tag(label: tag, tone: tone),
                ],
              ),
              if (line.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(line, style: AppType.body(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w600)),
              ],
            ],
          ),
        ),
      ],
    );
    final act = Column(
      crossAxisAlignment: wide ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (button != null)
          wide ? ConstrainedBox(constraints: const BoxConstraints(minWidth: AppWidth.chip + AppSpace.xs + AppBorder.focus), child: button) : button,
        if (left != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(left, textAlign: TextAlign.center, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
        ],
      ],
    );
    // .l1-quiz: 2 px in the state's colour, white for the first 40 % then its tint
    return Container(
      padding: EdgeInsets.all(wide ? AppSpace.md + AppBorder.focus : AppSpace.sm + AppBorder.focus),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.block - AppBorder.focus),
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: [c.cardBg, c.cardBg, tone.tint],
          stops: const [0, 0.4, 1],
        ),
        border: Border.all(color: tone.color, width: AppBorder.focus),
      ),
      child: wide
          ? Row(children: [Expanded(child: head), if (button != null || left != null) ...[AppSpace.gapMd, act]])
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              head,
              if (button != null || left != null) ...[AppSpace.gapMd, act],
            ]),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.tone});

  final String label;
  final KitTone tone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(label, style: AppType.overline(context).copyWith(color: tone.ink)),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
// The whole content
// ─────────────────────────────────────────────────────────────────────────────

class LessonMaterialView extends StatelessWidget {
  const LessonMaterialView({super.key, this.video, this.videos = const [], this.files = const [], this.quiz, this.empty, this.footer});

  final LessonVideoData? video;

  /// The module's other videos, numbered, between the large card and the files.
  final List<LessonVideoRowData> videos;
  final List<LessonFileData> files;
  final LessonQuizData? quiz;

  /// Shown in the card when there is no video and no file.
  final Widget? empty;

  /// Under the files, inside the card (the lesson's rating).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (video != null) AppFlipIn(group: 'lesson.material', child: LessonVideoCard(data: video!)),
              if (video != null && (videos.isNotEmpty || files.isNotEmpty)) AppSpace.gapMd,
              for (final (k, v) in videos.indexed) ...[
                if (k > 0) AppSpace.gapSm,
                AppFlipIn(index: k + 1, group: 'lesson.material', child: LessonVideoRow(key: ValueKey('lesson.video.row.${v.number}'), data: v)),
              ],
              if (videos.isNotEmpty && files.isNotEmpty) AppSpace.gapMd,
              if (files.isNotEmpty)
                LayoutBuilder(builder: (context, box) {
                  final cols = box.maxWidth >= Breakpoints.desktop * 0.6 ? 3 : 2;
                  final rows = <Widget>[];
                  for (var i = 0; i < files.length; i += cols) {
                    rows.add(IntrinsicHeight(
                      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (var j = 0; j < cols; j++) ...[
                          if (j > 0) AppSpace.gapSm,
                          Expanded(
                            child: i + j < files.length
                                ? AppFlipIn(
                                    index: i + j + 1,
                                    group: 'lesson.material',
                                    child: LessonMaterialTile(data: files[i + j]),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ]),
                    ));
                  }
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (k, r) in rows.indexed) ...[if (k > 0) AppSpace.gapSm, r],
                  ]);
                }),
              if (video == null && videos.isEmpty && files.isEmpty) ?empty,
              if (footer != null) ...[AppSpace.gapSm, footer!],
            ],
          ),
        ),
        if (quiz != null) ...[
          AppSpace.gapMd,
          AppFlipIn(index: files.length + 2, group: 'lesson.material', child: LessonQuizCard(data: quiz!)),
        ],
      ],
    );
  }
}
