// The student's exams list, plain values (exams redesign S01; the tab and the course's Exams tab draw it).
//
//   StuOpenCard       the open exam on petrol: "open now, closes in 22 minutes", its facts, the one orange button
//   StuUpcomingCard   a coming exam: start-edge stripe (blue online, orange on paper), facts, when, "check your device"
//   StuResultCard     a finished exam: the ring with the mark, or what happens to it; its result and a new attempt
//   StuWaitingCard    a sitting kept on this phone: not finished, or waiting for a connection to send
//
// The page around them is stu_exams_view.dart. Tests: test/ui/stu_exams_v2_layout_test.dart.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/exams/exam_pause_parts.dart' show examPausedLine;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText, examParseUtc;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show examSharedCoursesOn, parseSharedInfo;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show SharedExamChip, showSharedCoursesSheet;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

import 'stu_exams_logic.dart';

/// A course of mine as the list names it.
typedef StuCourse = ({String title, String teacher});

/// Where the two-column look starts inside the list.
const double kStuExamsWideFrom = Breakpoints.mobile;

String stuNum(Object? v) {
  final n = v is num ? v : num.tryParse('$v') ?? 0;
  return appDigits(n == n.roundToDouble() ? '${n.round()}' : n.toStringAsFixed(1));
}

String stuDots(Iterable<String> parts) => parts.where((p) => p.isNotEmpty).join(' · ');

class StuOpenCard extends StatelessWidget {
  const StuOpenCard({super.key, required this.exam, required this.now, this.course, this.saved = false, this.onOpen});

  final StuExam exam;
  final DateTime now;
  final StuCourse? course;
  final bool saved;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pause = exam.paused;
    final closes = stuClosesLine(exam.endsAt, now);
    final kicker = exam.sitting
        ? (pause != null ? examPausedLine(pause) : stuDots([xw('xw_p8_started'), closes]))
        : stuDots([xw('xw_p8_open_now'), closes]);
    final line = stuDots([
      course?.title ?? '',
      course?.teacher ?? '',
      if (exam.questions > 0) xwCount(exam.questions, 'xw_p8_n_questions'),
      if (exam.minutes > 0) xwCount(exam.minutes, 'xw_p8_n_minutes'),
      if (!exam.sitting && exam.allowed > 1) xwCount(exam.allowed, 'xw_p8_n_attempts'),
      if (exam.proctored) xw('xw_p8_proctored'),
      if (saved) xw('xw_p8_downloaded'),
    ]);
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(kicker, style: AppType.meta(context).copyWith(color: c.kit.warmTone.tint, fontWeight: FontWeight.w700)),
      const SizedBox(height: AppSpace.xxs),
      Text(exam.title(AppConfig.lang), style: AppType.pageTitle(context).copyWith(color: c.onHero)),
      if (line.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(line, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
      ],
      if (_shared(exam)) ...[const SizedBox(height: AppSpace.xs), _SharedBadge(exam: exam)],
    ]);
    final icon = Container(
      width: AppTouch.primary,
      height: AppTouch.primary,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.glyph)),
      child: Icon(exam.sitting ? Icons.play_arrow_rounded : Icons.schedule_rounded, color: c.onHero, size: AppIconSize.lg),
    );
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= kStuExamsWideFrom;
      final button = AppButton.hot(
        key: ValueKey('stu.exam.open.${exam.key}'),
        label: xw(exam.sitting ? 'xw_p8_resume' : 'xw_p8_start'),
        icon: Icons.play_arrow_rounded,
        size: wide ? AppButtonSize.md : AppButtonSize.lg,
        expand: !wide,
        onPressed: onOpen,
      );
      return GestureDetector(
        // the whole card opens it; a screen reader meets the button only
        excludeFromSemantics: true,
        onTap: onOpen,
        child: Container(
        padding: EdgeInsets.all(wide ? AppSpace.lg : AppSpace.md),
        decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(AppRadius.cardWide)),
        child: wide
            ? Row(children: [icon, AppSpace.gapMd, Expanded(child: text), AppSpace.gapMd, button])
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Align(alignment: AlignmentDirectional.centerStart, child: icon),
                AppSpace.gapSm,
                text,
                AppSpace.gapMd,
                button,
              ]),
        ),
      );
    });
  }
}

bool _shared(StuExam e) => e.raw != null && parseSharedInfo(e.raw!).shared && examSharedCoursesOn();

class _SharedBadge extends StatelessWidget {
  const _SharedBadge({required this.exam});
  final StuExam exam;

  @override
  Widget build(BuildContext context) => SharedExamChip(onTap: () => showSharedCoursesSheet(context, parseSharedInfo(exam.raw!)));
}

/// A card with a coloured start edge.
class _Striped extends StatelessWidget {
  const _Striped({required this.color, required this.child, this.onTap});
  final Color color;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        // painted on the start side only: under the far corners the colour would show as a hairline
        decoration: BoxDecoration(
            gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: [color, color, color.withValues(alpha: 0)],
                stops: const [0, 0.5, 0.5]),
            borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width))),
        child: Padding(padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs), child: AppCard(onTap: onTap, child: child)),
      );
}

class StuUpcomingCard extends StatelessWidget {
  const StuUpcomingCard({
    super.key,
    required this.exam,
    required this.now,
    this.course,
    this.saved = false,
    this.onTap,
    this.onCheck,
    this.onDownload,
  });

  final StuExam exam;
  final DateTime now;
  final StuCourse? course;

  /// Its encrypted copy is on this phone.
  final bool saved;
  final VoidCallback? onTap;

  /// Null: no device check (not proctored, or too early).
  final VoidCallback? onCheck;
  final AppAsyncCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final onPaper = exam.paper || !exam.engine;
    final tone = onPaper ? c.kit.warmTone : c.kit.accent(AppAccent.sky);
    final opens = exam.opensAt(now);
    final pause = exam.paused;
    final when = pause != null
        ? examPausedLine(pause)
        : opens != null
            ? stuWhen(opens, now)
            : xw(onPaper && exam.endsAt != null ? 'xw_p8_on_now' : 'xw_p8_date_later');
    final whenText = Text(when, style: AppType.bodyStrong(context).copyWith(color: appInkOn(context, tone.ink, c.cardBg)));
    final slot = exam.slot;
    final place = slot == null
        ? ''
        : stuDots([
            if (slot.rooms.isNotEmpty)
              // a bare number gets its word; a named room («القاعة ٣», "Lab B") already has it
              RegExp(r'^[\d٠-٩]+\S?$').hasMatch(slot.rooms) ? xwFill('xw_p8_room', {'room': appDigits(slot.rooms)}) : appDigits(slot.rooms),
            if (slot.seat.isNotEmpty) xwFill('xw_p8_seat', {'seat': appDigits(slot.seat)}),
          ]);
    final who = stuDots([course?.title ?? '', course?.teacher ?? '']);
    final chips = <Widget>[
      if (onPaper) AppChip(label: xw('xw_p8_paper_class')),
      if (place.isNotEmpty) AppChip(label: place),
      if (!exam.engine) AppChip(label: xw('xw_p8_timetable')),
      if (exam.minutes > 0) AppChip(label: xwCount(exam.minutes, 'xw_p8_n_minutes')),
      if (exam.questions > 0) AppChip(label: xwCount(exam.questions, 'xw_p8_n_questions')),
      if (!onPaper && exam.allowed > 1) AppChip(label: xwCount(exam.allowed, 'xw_p8_n_attempts')),
      if (exam.proctored) AppChip(label: xw('xw_p8_proctored'), icon: Icons.verified_user_outlined),
      if (saved) AppChip(label: xw('xw_p8_downloaded'), icon: Icons.download_done_rounded),
      if (_shared(exam)) _SharedBadge(exam: exam),
    ];
    final actions = <Widget>[
      if (onDownload != null && !saved)
        AppButton.ghost(
            key: ValueKey('stu.exam.download.${exam.key}'),
            label: xw('xw_p8_download'),
            icon: Icons.download_rounded,
            size: AppButtonSize.sm,
            onPressed: onDownload),
      if (onCheck != null && exam.deviceReady == true)
        AppStatusBadge(label: xw('xw_p8_device_ready'), tone: AppTone.success, icon: Icons.check_rounded)
      else if (onCheck != null)
        AppButton.tonal(
            key: ValueKey('stu.exam.check.${exam.key}'),
            label: xw(exam.deviceReady == false ? 'xw_p8_check_again' : 'xw_p8_check_device'),
            size: AppButtonSize.sm,
            onPressed: onCheck),
    ];
    final failed = onCheck != null && exam.deviceReady == false
        ? Text(xw('xw_p8_device_failed'), style: AppType.meta(context).copyWith(color: appInkOn(context, c.kit.warn.ink, c.cardBg)))
        : null;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(exam.title(AppConfig.lang), style: AppType.section(context)),
      if (who.isNotEmpty) ...[
        const SizedBox(height: AppSpace.hair),
        Text(who, style: AppType.meta(context)),
      ],
      if (chips.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: chips),
      ],
    ]);
    final icon = AppIconBox(icon: onPaper ? Icons.print_outlined : Icons.calendar_today_outlined, tone: tone);
    final card = LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= kStuExamsWideFrom) {
        return Row(children: [
          icon,
          AppSpace.gapSm,
          Expanded(child: text),
          AppSpace.gapMd,
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth / 3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
              whenText,
              ?failed,
              for (final a in actions) ...[const SizedBox(height: AppSpace.xs), a],
            ]),
          ),
        ]);
      }
      return Row(children: [
        icon,
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            text,
            const SizedBox(height: AppSpace.xs),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpace.xs,
              runSpacing: AppSpace.xs,
              children: [whenText, ...actions],
            ),
            ?failed,
          ]),
        ),
      ]);
    });
    return _Striped(color: tone.color, onTap: onTap, child: card);
  }
}

class StuResultCard extends StatelessWidget {
  const StuResultCard({super.key, required this.exam, required this.now, this.course, this.onOpen, this.onRetry});

  final StuExam exam;
  final DateTime now;
  final StuCourse? course;

  /// Null: there is no result page (never sat).
  final VoidCallback? onOpen;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final r = exam.last;
    final shown = r != null && r['visible'] == true && r['score'] != null;
    final passed = r?['passed'];
    final Widget mark;
    if (shown) {
      final tone = passed == true
          ? c.kit.ok
          : passed == false
              ? c.kit.live
              : c.kit.primaryTone;
      mark = AppProgressRing(
        value: r['percentage'] is num ? (r['percentage'] as num).toDouble() / 100 : 0,
        size: AppDashSize.disc,
        stroke: AppSpace.xxs + AppBorder.line,
        tone: KitTone(tone.color, c.kit.track, tone.ink),
        label: stuNum(r['score']),
        labelStyle: AppType.section(context).copyWith(color: c.textDark),
      );
    } else {
      final t = r == null ? KitTone(c.textMedium, c.kit.track, c.textMedium) : c.kit.accent(AppAccent.sun);
      mark = Container(
        width: AppDashSize.disc,
        height: AppDashSize.disc,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: t.tint, shape: BoxShape.circle),
        child: Icon(r == null ? Icons.event_busy_outlined : Icons.schedule_rounded, size: AppIconSize.lg, color: t.ink),
      );
    }
    final sent = examParseUtc(r?['submitted_at']);
    final line = shown
        ? stuDots([
            xwFill('xw_p8_score_of', {'score': stuNum(r['score']), 'max': stuNum(r['max_score'])}),
            if (passed == true) xw('xw_p8_passed'),
            if (passed == false) xw('xw_p8_not_passed'),
          ])
        : r != null
            ? stuDots([
                if (sent != null) xwFill('xw_p8_submitted_at', {'when': stuWhen(sent, now)}),
                xw(r['needs_review'] == true || r['state'] == 'submitted'
                    ? 'xw_p8_with_teacher'
                    : sent != null
                        ? 'xw_p8_not_out_yet'
                        : 'xw_p8_not_out'),
              ])
            : _unsat(exam);
    final link = !shown ? null : xw(exam.keyOut ? 'xw_p8_see_key' : 'xw_p8_see_result');
    final ink = appInkOn(context, c.primary, c.cardBg);
    return AppCard(
      onTap: onOpen,
      child: Row(children: [
        mark,
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(exam.title(AppConfig.lang), style: AppType.section(context)),
            if ((course?.title ?? '').isNotEmpty) ...[
              const SizedBox(height: AppSpace.hair),
              Text(course!.title, style: AppType.meta(context)),
            ],
            const SizedBox(height: AppSpace.hair),
            Text(line, style: AppType.meta(context)),
            if (link != null) ...[
              const SizedBox(height: AppSpace.xxs),
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (exam.keyOut) ...[Icon(Icons.key_rounded, size: AppIconSize.sm, color: ink), const SizedBox(width: AppSpace.xxs)],
                Flexible(child: Text(link, style: AppType.bodyStrong(context).copyWith(color: ink))),
              ]),
            ] else if (r != null) ...[
              const SizedBox(height: AppSpace.hair),
              Text(xw('xw_p8_will_tell'), style: AppType.meta(context)),
            ],
            if (_shared(exam)) ...[const SizedBox(height: AppSpace.xs), _SharedBadge(exam: exam)],
            if (onRetry != null) ...[
              const SizedBox(height: AppSpace.xs),
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                AppButton.tonal(
                    key: ValueKey('stu.exam.retry.${exam.key}'),
                    label: xw('xw_p8_try_again'),
                    icon: Icons.refresh_rounded,
                    size: AppButtonSize.sm,
                    onPressed: onRetry),
                if (exam.allowed > 0)
                  Text(xwFill('xw_p8_attempts_used', {'used': appDigits('${exam.used}'), 'all': appDigits('${exam.allowed}')}),
                      style: AppType.meta(context)),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }

  /// Why an exam without a result is here: the server's reason, or that it ended.
  static String _unsat(StuExam e) {
    final block = e.raw?['start_block'];
    final code = block is Map ? '${block['code'] ?? ''}' : '';
    if (code.isNotEmpty && code != 'exam_ended' && code != 'exam_not_started') {
      final text = examCodeText(code);
      if (text != code) return text;
    }
    return xw('xw_p8_ended_unsat');
  }
}

/// A sitting kept on this phone: not finished, or waiting for a connection.
class StuWaitingCard extends StatelessWidget {
  const StuWaitingCard({super.key, required this.title, required this.finished, required this.onTap});
  final String title;
  final bool finished;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(AppAccent.sun);
    return _Striped(
      color: tone.color,
      onTap: onTap,
      child: Row(children: [
        AppIconBox(icon: finished ? Icons.cloud_upload_outlined : Icons.phone_android_rounded, tone: tone),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title.isEmpty ? xw('xw_p8_wait_title') : title, style: AppType.section(context)),
            const SizedBox(height: AppSpace.hair),
            Text(xw(finished ? 'xw_p8_wait_line' : 'xw_p8_wait_going'), style: AppType.meta(context)),
            if (finished) ...[
              const SizedBox(height: AppSpace.xs),
              AppStatusBadge(label: xw('xw_p8_wait_pill'), tone: AppTone.warning, icon: Icons.wifi_off_rounded),
            ],
          ]),
        ),
      ]),
    );
  }
}
