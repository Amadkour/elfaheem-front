// lib/features/profile/public_profile/teacher_public_card.dart
//
// A teacher's public page as ONE card (Tea2Account `screen=public`): the cover band with the photo over its edge, the
// name with the subject and the rating, the bio, the figures, the most joined courses beside the students of each
// month. Plain values; the owner, a signed-in visitor and a guest all see this same card (public_profile_view.dart).
// A figure that is 0 or unknown is left out; an account with none of them reads "New on NextBrain".
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseSubjectCover, courseSubjectKeyOf;
import 'package:flutter_education_app/features/profile/public_profile/public_profile.dart';
import 'package:flutter_education_app/features/teachers/anon_reviews.dart';

class TeacherPublicCard extends StatelessWidget {
  const TeacherPublicCard({super.key, required this.profile, required this.replyTime, this.onOpenCourse});

  final PublicProfile profile;

  /// The reply time in words (profileReplyTime).
  final String Function(double hours) replyTime;
  final void Function(int courseId)? onOpenCourse;

  static const double _band = 132, _face = 92, _wideFrom = 640;

  List<(String, String)> _figures() {
    final p = profile;
    final s = p.stats;
    if (s == null) return const [];
    return [
      if (s.studentsTaught > 0) (appCompact(s.studentsTaught), t('طالب درّسهم', 'Students taught')),
      if (s.liveSessions > 0) (appCompact(s.liveSessions), t('حصة مباشرة', 'Live sessions held')),
      if (s.hours > 0) (s.hours < 1 ? appDigits('< 1') : appCompact(s.hours.round()), t('ساعة محتوى', 'Hours of content')),
      if (s.certificates > 0) (appCompact(s.certificates), t('شهادة صادرة', 'Certificates issued')),
      if (s.rating != null) (appNumber(s.rating!, decimals: 1), t('التقييم', 'Rating')),
      if (s.activeLearners > 0) (appCompact(s.activeLearners), t('متعلّم نشط هذا الشهر', 'Active this month')),
      if (s.lessons > 0) (appCompact(s.lessons), t('درس', 'Lessons')),
      if (s.completionRate != null) (appPercent(s.completionRate!), t('نسبة إكمال الدورات', 'Completion rate')),
      if (s.responseHours != null) (appDigits(replyTime(s.responseHours!)), t('متوسط وقت الرد', 'Typical reply time')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final p = profile;
    final s = p.stats;
    final sub = p.headline ?? p.specialization(AppConfig.lang);
    final figures = _figures();
    final top = [for (final x in s?.topCourses ?? const <PublicCourseBrief>[]) if (x.students > 0) x].take(3).toList();
    final growth = p.growth.any((g) => g.students > 0) ? p.growth : const <PublicGrowthPoint>[];
    return AppCard(
      padding: EdgeInsets.zero,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= _wideFrom;
          final face = Container(
            width: _face,
            height: _face,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: c.cardBg, width: AppSpace.xxs),
              gradient: set.button,
            ),
            child: (p.imageUrl ?? '').isNotEmpty
                ? Image.network(p.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())
                : Center(
                    child: Text(_initial(p.name), style: AppType.display(context).copyWith(color: set.btnFg)),
                  ),
          );
          final rating = s?.rating == null
              ? null
              : Semantics(
                  label: '${t('التقييم', 'Rating')} ${s!.rating!.toStringAsFixed(1)}',
                  excludeSemantics: true,
                  child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < 5; i++)
                      Icon(i + .5 <= s.rating! ? Icons.star_rounded : Icons.star_border_rounded, size: AppIconSize.sm, color: c.kit.warm),
                    const SizedBox(width: AppSpace.xxs),
                    Text(appNumber(s.rating!, decimals: 1), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                    if (s.ratingsCount > 0) Text(' (${appNumber(s.ratingsCount)})', style: AppType.meta(context)),
                  ])),
                );
          final who = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Semantics(header: true, child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.headline(context))),
            if (sub != null) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            if (p.username.isNotEmpty)
              Text('@${p.username}', textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]);
          final courses = top.isEmpty ? null : _MostJoined(courses: top, wide: wide, onOpen: onOpenCourse);
          final months = growth.isEmpty ? null : _Growth(growth: growth.length > 6 ? growth.sublist(growth.length - 6) : growth);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            // the band, and the photo half over its lower edge
            SizedBox(
              height: _band + _face / 2,
              child: Stack(children: [
                PositionedDirectional(
                  start: 0,
                  end: 0,
                  top: 0,
                  height: _band,
                  child: CustomPaint(
                    foregroundPainter: _Stripes(c.onHero.withValues(alpha: .05)),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd, colors: [set.a, c.kit.deep]),
                      ),
                    ),
                  ),
                ),
                PositionedDirectional(start: AppSpace.lg, top: _band - _face / 2, child: face),
                if (wide)
                  PositionedDirectional(
                    start: AppSpace.lg + _face + AppSpace.md,
                    end: AppSpace.lg,
                    top: _band,
                    height: _face / 2,
                    child: rating == null ? const SizedBox.shrink() : Align(alignment: AlignmentDirectional.centerEnd, child: rating),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.lg),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                who,
                if (!wide && rating != null) ...[const SizedBox(height: AppSpace.xs), Align(alignment: AlignmentDirectional.centerStart, child: rating)],
                if (p.bio != null) ...[const SizedBox(height: AppSpace.md), Text(p.bio!, style: AppType.body(context))],
                if (figures.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  _Figures(figures: figures, columns: wide ? 5 : 2),
                ] else if (s != null) ...[
                  const SizedBox(height: AppSpace.md),
                  Row(children: [
                    AppStatusBadge(label: t('جديد', 'New'), tone: AppTone.brand),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text(t('معلم جديد على NextBrain — كن من أوائل طلابه.', 'New on NextBrain — be one of the first students.'), style: AppType.body(context)),
                    ),
                  ]),
                ],
                if (courses != null || months != null) ...[
                  const SizedBox(height: AppSpace.lg),
                  if (wide && courses != null && months != null)
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 2, child: courses),
                      const SizedBox(width: AppSpace.lg),
                      Expanded(child: months),
                    ])
                  else ...[
                    ?courses,
                    if (courses != null && months != null) const SizedBox(height: AppSpace.lg),
                    ?months,
                  ],
                ],
                if (p.reviews.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.lg),
                  Semantics(header: true, child: Text('w3_reviews'.tr, style: AppType.section(context))),
                  const SizedBox(height: AppSpace.sm),
                  AnonReviewList(p.reviews),
                ],
              ]),
            ),
          ]);
        }),
      ),
    );
  }

  /// The first letter of the name itself, past a title ("أ. ماجد" → "م").
  static String _initial(String name) {
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty && !w.endsWith('.')).toList();
    final w = words.isEmpty ? name.trim() : words.first;
    return w.isEmpty ? '?' : w.characters.first.toUpperCase();
  }
}

/// The figure boxes, [columns] a row.
class _Figures extends StatelessWidget {
  const _Figures({required this.figures, required this.columns});

  final List<(String, String)> figures;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget box((String, String) f) => Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
          decoration: BoxDecoration(
            color: c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.kit.line, width: AppBorder.strong),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(f.$1, maxLines: 1, style: AppType.figure(context).copyWith(color: c.textDark))),
            Text(f.$2, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < figures.length; i += columns) ...[
        if (i > 0) const SizedBox(height: AppSpace.sm),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var k = 0; k < columns; k++) ...[
              if (k > 0) const SizedBox(width: AppSpace.sm),
              Expanded(child: i + k < figures.length ? box(figures[i + k]) : const SizedBox.shrink()),
            ],
          ]),
        ),
      ],
    ]);
  }
}

/// "Most joined": the courses as small covers with how many students each has; never who joined.
class _MostJoined extends StatelessWidget {
  const _MostJoined({required this.courses, required this.wide, this.onOpen});

  final List<PublicCourseBrief> courses;
  final bool wide;
  final void Function(int courseId)? onOpen;

  static const double _cover = 84;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget tile(PublicCourseBrief x) {
      final name = x.name(AppConfig.lang);
      final drawn = CourseSubjectCover(subjectKey: courseSubjectKeyOf(name), seed: name, height: _cover, width: double.infinity);
      return Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen == null ? null : () => onOpen!(x.id),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              height: _cover,
              child: (x.imageUrl ?? '').isEmpty ? drawn : Image.network(x.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => drawn),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: c.textDark)),
                Text(
                  appDigits(countText(x.students,
                      ar1: 'طالب واحد', ar2: 'طالبان', arFew: '${x.students} طلاب', arMany: '${x.students} طالبًا', en1: '1 student', en: '${x.students} students')),
                  style: AppType.meta(context),
                ),
              ]),
            ),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('الأكثر انضمامًا', 'Most joined'), style: AppType.section(context)),
      const SizedBox(height: AppSpace.sm),
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.sm),
            Expanded(child: i < courses.length ? tile(courses[i]) : const SizedBox.shrink()),
          ],
        ])
      else
        for (var i = 0; i < courses.length; i++) ...[if (i > 0) const SizedBox(height: AppSpace.sm), tile(courses[i])],
    ]);
  }
}

/// "Growth": the new students of each of the last months, a bar each with its figure on top.
class _Growth extends StatelessWidget {
  const _Growth({required this.growth});

  final List<PublicGrowthPoint> growth;

  static const double _full = 88;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final peak = growth.fold<int>(1, (m, g) => math.max(m, g.students));
    String month(PublicGrowthPoint g) => g.date == null ? g.month : AppTime.date(g.date!, pattern: 'MMM');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(t('النمو', 'Growth'), style: AppType.section(context))),
        const SizedBox(width: AppSpace.xs),
        Flexible(child: Text(t('طلاب جدد كل شهر', 'New students each month'), textAlign: TextAlign.end, style: AppType.meta(context))),
      ]),
      const SizedBox(height: AppSpace.sm),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, g) in growth.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpace.xs),
          Expanded(
            child: Semantics(
              label: '${month(g)}: ${g.students}',
              excludeSemantics: true,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(appNumber(g.students), style: AppType.overline(context).copyWith(color: c.textDark))),
                const SizedBox(height: AppSpace.xxs),
                Container(
                  height: (g.students / peak * _full).clamp(AppSpace.xxs, _full),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.chip),
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(set.a, c.cardBg, .15)!, set.a]),
                  ),
                ),
                const SizedBox(height: AppSpace.xxs),
                FittedBox(fit: BoxFit.scaleDown, child: Text(month(g), maxLines: 1, style: AppType.meta(context))),
              ]),
            ),
          ),
        ],
      ]),
    ]);
  }
}

/// Quiet slanted stripes over the cover band.
class _Stripes extends CustomPainter {
  _Stripes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..strokeWidth = AppSpace.sm;
    canvas.clipRect(Offset.zero & size);
    for (double x = -size.height; x < size.width + size.height; x += AppSpace.xl) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), pen);
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.color != color;
}
