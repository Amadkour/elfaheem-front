// lib/features/attendance/student_ui/student_attend_view.dart
//
// The student's "حضوري" page (Stu1Learn screen=attend), plain values: the learn hero ("<subject>، <grade>" + حضوري),
// the mint card while attendance is open ("الحين، <lesson> مع <teacher>", "الحضور مفتوح، يقفل بعد ٨ دقايق", the white
// "سجّل حضوري"), and "سجل حضوري" with the student's OWN rows only (حضرت / متأخر / غبت) and the "حضرت ٨٧٪" pill.
//
// Privacy (DESIGN_SYSTEM §1.2, O-6): no classmate, no count, no "through a classmate", no system words.
// Motion (live / attendance area): M8 on the open card's dot only.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/features/attendance/analysis/teacher/attendance_model.dart' show FullAttendance;
import 'package:flutter_education_app/core/plural.dart';

/// `'key'.tr` with `{name}` placeholders filled.
String sbAttTr(String key, [Map<String, String> args = const {}]) {
  var s = key.tr;
  args.forEach((k, v) => s = s.replaceAll('{$k}', v));
  return s;
}

/// How a past class went for the student.
enum StudentAttendStatus { present, late, absent }

/// One row of "سجل حضوري".
class StudentAttendRow {
  const StudentAttendRow({required this.lesson, required this.status, this.at, this.lateMinutes});

  /// How late, when the server measured it.
  final int? lateMinutes;

  final String lesson;
  final DateTime? at;
  final StudentAttendStatus status;
}

/// The open attendance of the class happening now.
class StudentAttendOpen {
  const StudentAttendOpen({this.lesson, this.teacherName, this.minutesLeft});

  final String? lesson;
  final String? teacherName;

  /// Whole minutes until it closes; null when not known.
  final int? minutesLeft;
}

/// The share of past classes attended, 0..100 (late counts as attended); null with no rows.
int? studentAttendPercent(List<StudentAttendRow> rows) {
  if (rows.isEmpty) return null;
  final ok = rows.where((r) => r.status != StudentAttendStatus.absent).length;
  return (ok * 100 / rows.length).round();
}

/// A check-in this many minutes after the class started reads "متأخر".
const int kStudentLateAfterMinutes = 10;

/// "متأخر", with the minutes when they are known.
String studentLateLabel(int? minutes) => minutes == null || minutes <= 0
    ? 'sb_att_late'.tr
    : countText(minutes,
        ar1: 'متأخر دقيقة', ar2: 'متأخر دقيقتين', arFew: 'متأخر {n} دقائق', arMany: 'متأخر {n} دقيقة', en1: '1 min late', en: '{n} min late');

/// The student's rows from `course_attendance/me`, newest first.
List<StudentAttendRow> studentAttendRows(List<FullAttendance> list, {DateTime? now}) {
  final at = (now ?? DateTime.now()).toUtc();
  final rows = <(DateTime?, StudentAttendRow)>[];
  for (final f in list) {
    final when = f.sessions.scheduledAt?.toUtc();
    if (when != null && when.isAfter(at)) continue; // a class still to come is not a row yet
    final me = f.attendance.isEmpty ? null : f.attendance.first;
    final present = me?.isPresent ?? false;
    // the server's own measure first, else the check-in against the class's start
    final minutes = me?.lateMinutes ??
        (when == null || me?.checkIn == null ? null : me!.checkIn!.toUtc().difference(when).inMinutes);
    final late = present && minutes != null && minutes > kStudentLateAfterMinutes;
    rows.add((
      when,
      StudentAttendRow(
        lesson: f.sessions.name,
        at: when,
        status: !present ? StudentAttendStatus.absent : (late ? StudentAttendStatus.late : StudentAttendStatus.present),
        lateMinutes: late ? me?.lateMinutes : null,
      ),
    ));
  }
  rows.sort((a, b) => (b.$1 ?? DateTime(0)).compareTo(a.$1 ?? DateTime(0)));
  return [for (final r in rows) r.$2];
}

class StudentAttendView extends StatelessWidget {
  const StudentAttendView({
    super.key,
    required this.rows,
    this.kicker,
    this.open,
    this.onCheckIn,
    this.checkedIn = false,
    this.loading = false,
    this.error,
    this.onRetry,
    this.onBack,
    this.onRefresh,
  });

  /// "الرياضيات، ثاني ثانوي".
  final String? kicker;
  final StudentAttendOpen? open;
  final VoidCallback? onCheckIn;

  /// The student already checked in to the open class.
  final bool checkedIn;
  final List<StudentAttendRow> rows;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onBack;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) => AppAreaScope(
        area: AppArea.learn,
        child: LayoutBuilder(builder: (context, box) {
          final gutter = AppSpace.gutter(box.maxWidth);
          final body = Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (open != null) ...[
                      StudentAttendOpenCard(open: open!, onCheckIn: onCheckIn, checkedIn: checkedIn),
                      const SizedBox(height: AppSpace.md),
                    ],
                    _RecordCard(rows: rows, loading: loading, error: error, onRetry: onRetry),
                    const SizedBox(height: AppSpace.xl),
                  ],
                ),
              ),
            ),
          );
          final list = ListView(
            padding: EdgeInsets.zero,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              AppHeroOverlap(
                // no open-attendance card: the hero reserves no room for one, so the body must not ride over its title
                overlap: open != null ? null : 0,
                hero: AppHero(
                  kicker: kicker,
                  title: 'sb_att_title'.tr,
                  wipe: false,
                  overlap: open != null,
                ),
                body: body,
              ),
            ],
          );
          return Column(children: [
            ScreenAppBar(title: 'sb_att_title'.tr, showBack: onBack != null),
            Expanded(child: onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list)),
          ]);
        }),
      );
}

/// The mint card while attendance is open. Public: tests pump it alone.
class StudentAttendOpenCard extends StatelessWidget {
  const StudentAttendOpenCard({super.key, required this.open, this.onCheckIn, this.checkedIn = false, this.compact = false});

  /// The small card beside the lessons and on the subject page (`.l1-att`): "الحضور مفتوح", one line, a 38 px button.
  final bool compact;

  final StudentAttendOpen open;
  final VoidCallback? onCheckIn;
  final bool checkedIn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ok = c.kit.accent(AppAccent.mint);
    final lesson = (open.lesson ?? '').trim();
    final teacher = (open.teacherName ?? '').trim();
    final now = lesson.isEmpty
        ? 'sb_att_now'.tr
        : teacher.isEmpty
            ? sbAttTr('sb_att_now_lesson', {'lesson': lesson})
            : sbAttTr('sb_att_now_lesson_with', {'lesson': lesson, 'teacher': teacher});
    final left = open.minutesLeft;
    final title = checkedIn
        ? 'sb_att_done_title'.tr
        : left == null || left < 1
            ? 'sb_att_open'.tr
            : sbAttTr('sb_att_open_closes', {'n': appDigits('$left')});
    // .l1-att: a radial mint (light at the top start, deep at the far end), a faint 26 px ring over the top end
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.mobile;
    final dot = AppBreathe(
      color: c.onHero,
      active: !checkedIn,
      child: Container(
        width: AppSpace.sm,
        height: AppSpace.sm,
        decoration: BoxDecoration(shape: BoxShape.circle, color: c.onHero),
      ),
    );
    final closes = left == null || left < 1 ? '' : sbAttTr('sb_att_closes_in', {'n': appDigits('$left')});
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadius.block - AppBorder.focus),
        gradient: RadialGradient(
          center: Alignment(rtl ? 0.8 : -0.8, -1),
          radius: 1.6,
          colors: [Color.lerp(ok.color, c.onHero, 0.2)!, ok.color, ok.ink],
          stops: const [0, 0.5, 1],
        ),
        boxShadow: AppShadow.button(context, ok.ink),
      ),
      child: Stack(children: [
        PositionedDirectional(
          top: -AppDashSize.courseTile / 2 + AppSpace.xs,
          end: -AppDashSize.ring + AppSpace.xxs,
          child: IgnorePointer(
            child: Container(
              width: AppDashSize.courseTile * 0.9,
              height: AppDashSize.courseTile * 0.9,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.onHero.withValues(alpha: 0.1), width: AppSpace.lg + AppBorder.focus),
              ),
            ),
          ),
        ),
        if (compact)
          Padding(
            padding: const EdgeInsets.all(AppSpace.md + AppBorder.focus),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                dot,
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(checkedIn ? 'sb_att_done_title'.tr : 'sb_att_open'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: AppSpace.xs),
              Text([if (lesson.isNotEmpty) lesson, if (closes.isNotEmpty) closes].join(AppConfig.lang == 'ar' ? '، ' : ', '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: c.onHero.withValues(alpha: 0.9))),
              if (!checkedIn && onCheckIn != null) ...[
                const SizedBox(height: AppSpace.sm),
                _WhitePill(label: 'sb_att_check_in'.tr, ink: ok.ink, onTap: onCheckIn!),
              ],
            ]),
          )
        else
        Padding(
      padding: EdgeInsets.all(phone ? AppSpace.md + AppBorder.focus : AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              dot,
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(now,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: c.onHero.withValues(alpha: 0.9), fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.md),
          Text(title, style: AppType.headline(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
          if (!checkedIn && onCheckIn != null) ...[
            const SizedBox(height: AppSpace.md),
            AppJelly(
              wide: true,
              child: Material(
                color: c.cardBg,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onCheckIn,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: AppTouch.primary),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_rounded, color: ok.ink, size: AppIconSize.lg),
                        const SizedBox(width: AppSpace.xs),
                        Flexible(
                          child: Text('sb_att_check_in'.tr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppType.section(context).copyWith(color: ok.ink)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
        ),
      ]),
    );
  }
}

/// `.k-btn.sm` in white on the mint card.
class _WhitePill extends StatelessWidget {
  const _WhitePill({required this.label, required this.ink, required this.onTap});

  final String label;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: context.colors.cardBg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: AppTouch.min - AppSpace.xs,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              child: Center(
                widthFactor: 1,
                child: Text(label, style: AppType.label(context).copyWith(fontSize: 13.5, color: ink, fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        ),
      );
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({required this.rows, required this.loading, this.error, this.onRetry});

  final List<StudentAttendRow> rows;
  final bool loading;
  final String? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final pct = studentAttendPercent(rows);
    final Widget child;
    if (loading && rows.isEmpty) {
      child = const AppListSkeleton(items: 4);
    } else if (error != null && rows.isEmpty) {
      child = AppErrorState(message: error, onRetry: onRetry);
    } else if (rows.isEmpty) {
      child = AppEmpty(icon: Icons.event_available_rounded, title: 'sb_att_empty'.tr, message: 'sb_att_empty_msg'.tr);
    } else {
      child = Column(
        children: [
          for (final (i, r) in rows.indexed) ...[
            if (i > 0) CustomPaint(size: const Size.fromHeight(AppBorder.hairline), painter: _DashedLine(context.colors.kit.line)),
            _Row(row: r),
          ],
        ],
      );
    }
    return AppCard(
      title: 'sb_att_record'.tr,
      // flex 0: the badge keeps its size at the end of the title row (AppCard gives a plain action half the row)
      action: pct == null
          ? null
          : Flexible(flex: 0, child: AppStatusBadge(label: sbAttTr('sb_att_percent', {'n': appDigits('$pct')}), tone: AppTone.success)),
      child: child,
    );
  }
}

/// `1px dashed` between two rows.
class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.hairline;
    for (var x = 0.0; x < size.width; x += AppSpace.xxs + 3) {
      canvas.drawLine(Offset(x, size.height / 2), Offset(x + AppSpace.xxs, size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

class _Row extends StatelessWidget {
  const _Row({required this.row});

  final StudentAttendRow row;

  @override
  Widget build(BuildContext context) {
    final at = row.at;
    final (String label, AppTone tone) = switch (row.status) {
      StudentAttendStatus.present => ('sb_att_present'.tr, AppTone.success),
      StudentAttendStatus.late => (studentLateLabel(row.lateMinutes), AppTone.warning),
      StudentAttendStatus.absent => ('sb_att_absent'.tr, AppTone.danger),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(
          children: [
            // .l1-hist: the date in a 110 px column (96 on a phone), bold in the ink; the lesson in the text colour
            if (at != null) ...[
              SizedBox(
                width: MediaQuery.sizeOf(context).width < Breakpoints.mobile
                    ? AppTouch.primary * 2 - AppSpace.md
                    : AppTouch.primary * 2 - AppBorder.focus,
                child: Text(AppTime.date(at, pattern: 'EEEE d MMM'),
                    maxLines: 2,
                    style: AppType.label(context).copyWith(color: context.colors.kit.ink, fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: AppSpace.sm),
            ],
            Expanded(
              child: Text(row.lesson,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: context.colors.textDark)),
            ),
            const SizedBox(width: AppSpace.sm),
            AppStatusBadge(label: label, tone: tone),
          ],
        ),
      ),
    );
  }
}
