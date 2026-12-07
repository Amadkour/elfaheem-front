// lib/features/courses/teacher/courses_parts.dart — the plain-values parts of the teacher's "My courses" page (redesign
// T1, Tea1Courses): the toolbar card that rides up over the hero (search + Published / Drafts) and the delete
// (trash) sheet. They read no provider, so the layout harness pumps them as they are.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/app_side_sheet.dart' show AppSheetMode;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

/// The card under the hero: [scope] (the app-mode banner), the search box and the filter, on one paper card.
class TeacherCoursesToolbarCard extends StatelessWidget {
  const TeacherCoursesToolbarCard({super.key, this.scope, this.search, this.filter});

  final Widget? scope;
  final Widget? search;
  final Widget? filter;

  bool get isEmpty => scope == null && search == null && filter == null;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width)),
        border: Border.all(color: c.kit.line, width: AppBorder.hairline),
        boxShadow: AppShadow.card(context),
      ),
      child: LayoutBuilder(builder: (context, box) {
        // wide: search and filter side by side, as the reference's web layout
        final wide = box.maxWidth >= 700;
        return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (scope != null) ...[scope!, const SizedBox(height: AppSpace.xs)],
          if (wide && search != null && filter != null)
            Row(children: [
              Expanded(child: search!),
              const SizedBox(width: AppSpace.sm),
              Flexible(child: filter!),
            ])
          else ...[
            ?search,
            if (search != null && filter != null) const SizedBox(height: AppSpace.xs),
            ?filter,
          ],
        ]);
      }),
    );
  }
}

/// The trash question for a course: a red mark, the title, what happens, one line about who is enrolled, and
/// Cancel / Move to trash. Pops `true` on confirm.
class TeacherDeleteCourseSheet extends StatelessWidget {
  const TeacherDeleteCourseSheet({super.key, required this.title, required this.students, this.onCancel, this.onConfirm});

  final String title;

  /// Enrolled students: the line under the note names them.
  final int students;
  final VoidCallback? onCancel;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warn = students > 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.lg, AppSpace.md, AppSpace.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: AppIconBox(icon: Icons.delete_outline_rounded, tone: c.kit.error, size: AppDashSize.glyph + AppSpace.sm)),
        const SizedBox(height: AppSpace.md),
        Text('t1_cs_del_title'.tr.replaceAll('{name}', title),
            textAlign: TextAlign.center, style: AppType.section(context)),
        const SizedBox(height: AppSpace.xs),
        Text('t1_cs_del_note'.tr, textAlign: TextAlign.center, style: AppType.body(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: warn ? c.kit.warn.tint : c.kit.ok.tint,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Row(children: [
            Icon(warn ? Icons.warning_amber_rounded : Icons.check_circle_outline_rounded,
                size: AppIconSize.md, color: warn ? c.kit.warn.color : c.kit.ok.color),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(
                warn
                    ? countText(students,
                        ar1: 'فيها طالب مسجّل واحد.',
                        ar2: 'فيها طالبان مسجّلان.',
                        arFew: 'فيها {n} طلاب مسجّلين.',
                        arMany: 'فيها {n} طالبًا مسجّلًا.',
                        en1: '1 student is enrolled.',
                        en: '{n} students are enrolled.')
                    : 't1_cs_del_none'.tr,
                style: AppType.label(context).copyWith(color: c.textDark),
              ),
            ),
          ]),
        ),
        const SizedBox(height: AppSpace.md),
        Row(children: [
          Expanded(
            child: AppButton.secondary(
              key: const ValueKey('t1_cs.del.cancel'),
              label: 'cancel'.tr,
              expand: true,
              onPressed: onCancel ?? () => Navigator.of(context).pop(false),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: AppButton.dangerFilled(
              key: const ValueKey('t1_cs.del.confirm'),
              label: 'course_move_to_trash'.tr,
              expand: true,
              onPressed: onConfirm ?? () => Navigator.of(context).pop(true),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Opens [TeacherDeleteCourseSheet]; true when the teacher confirmed.
Future<bool> showTeacherDeleteCourseSheet(BuildContext context, {required String title, required int students}) async {
  final r = await showAppSheet<bool>(
    context,
    (_) => T2Scope(child: TeacherDeleteCourseSheet(title: title, students: students)),
    // a question, not a form: the middle of a wide page
    mode: MediaQuery.sizeOf(context).width < Breakpoints.mobile ? AppSheetMode.bottom : AppSheetMode.dialog,
  );
  return r ?? false;
}

/// A teacher card's figures (Tea1Courses .tc-ft): the students and the sessions (lessons for a recorded course), each
/// a line glyph, the number in bold and its word, then the rating at the far end. Every number in the digit system.
class TeacherCourseFigures extends StatelessWidget {
  const TeacherCourseFigures({super.key, required this.students, required this.sessions, this.recorded = false, this.rating});

  final int students, sessions;

  /// A recorded course counts lessons, a live one sessions.
  final bool recorded;
  final double? rating;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final meta = AppType.meta(context).copyWith(fontWeight: FontWeight.w600, height: 1.2);
    Widget figure(IconData icon, String n, String word, {Color? tint}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: AppIconSize.xs, color: tint ?? c.textMedium),
          const SizedBox(width: AppSpace.xxs),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: n, style: meta.copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                if (word.isNotEmpty) TextSpan(text: ' $word'),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: meta,
            ),
          ),
        ]);
    final studentsWord = countText(students,
        ar1: 'طالب', ar2: 'طالبان', arFew: 'طلاب', arMany: 'طالبًا', en1: 'student', en: 'students');
    final sessionsWord = recorded
        ? countText(sessions, ar1: 'درس', ar2: 'درسان', arFew: 'دروس', arMany: 'درسًا', en1: 'lesson', en: 'lessons')
        : countText(sessions, ar1: 'حصة', ar2: 'حصتان', arFew: 'حصص', arMany: 'حصة', en1: 'session', en: 'sessions');
    final rated = rating != null && rating! > 0;
    return Semantics(
      container: true,
      label: [
        appNumber(students), studentsWord, appNumber(sessions), sessionsWord,
        if (rated) 'course_list_rating_sem'.tr.replaceAll('{n}', appNumber(rating!, decimals: 1, fixed: true)),
      ].join(' '),
      excludeSemantics: true,
      child: Row(children: [
        Flexible(child: figure(Icons.people_outline_rounded, appNumber(students), studentsWord)),
        const SizedBox(width: AppSpace.sm),
        Flexible(child: figure(recorded ? Icons.play_circle_outline_rounded : Icons.videocam_outlined, appNumber(sessions), sessionsWord)),
        const Spacer(),
        // a rating is a mark earned: the star in gold, a dash until the first one
        figure(Icons.star_border_rounded, rated ? appNumber(rating!, decimals: 1, fixed: true) : '–', '', tint: rated ? c.accent2 : null),
      ]),
    );
  }
}

/// The last cell of the teacher's course grid (Tea1Courses .tc-add): a dashed role-tinted card, the plus in a raised
/// white box, "Add a new course" and its line. Wide lists only; a phone has the floating button.
class TeacherAddCourseTile extends StatelessWidget {
  const TeacherAddCourseTile({super.key, required this.onTap});

  final VoidCallback onTap;

  /// .tc-add min-height 300; the plus box 56.
  static const double _minHeight = 300, _box = 56;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final radius = AppRadius.cardFor(MediaQuery.sizeOf(context).width);
    return Semantics(
      button: true,
      label: 'add_new_course'.tr,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: _minHeight),
        child: CustomPaint(
          foregroundPainter: _DashedRect(Color.lerp(area.tint, area.b, .35)!, radius),
          child: Material(
            type: MaterialType.transparency,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(radius),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color.lerp(c.cardBg, area.tint, .55)!, c.cardBg],
                ),
              ),
              child: InkWell(
                key: const ValueKey('teacher_courses.add_tile'),
                onTap: onTap,
                borderRadius: BorderRadius.circular(radius),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: _box,
                        height: _box,
                        decoration: BoxDecoration(
                          color: c.cardBg,
                          borderRadius: BorderRadius.circular(AppRadius.tile),
                          boxShadow: AppShadow.button(context, area.b),
                        ),
                        child: Icon(Icons.add_rounded, size: AppIconSize.lg, color: area.ink),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text('add_new_course'.tr,
                          textAlign: TextAlign.center,
                          style: AppType.bodyStrong(context).copyWith(color: area.ink, fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpace.xxs),
                      Text('t1_cs_add_tile_sub'.tr,
                          textAlign: TextAlign.center, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 2 px dashed rounded edge (the add tile's border).
class _DashedRect extends CustomPainter {
  _DashedRect(this.color, this.radius);

  final Color color;
  final double radius;

  static const double _dash = 8, _gap = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.focus / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.focus;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRect old) => old.color != color || old.radius != radius;
}
