// lib/features/home/student/home_market.dart — the lower sections of the student home (home v2), each in a card
// style of its own so no two sections look alike:
//
//   HomeTeachersStrip   "Teachers who match your interests": small figure cards. The teacher's photo is the head of
//                       a drawn figure standing ABOVE a small info card, a soft shadow behind it, two hands holding
//                       the card's top edge; the card says the name, the subject and the rating (three items).
//   HomeExploreGrid     "Explore other courses": flat colour posters (the subject's colour), the name, the teacher,
//                       the price on a light pill (coursePriceLabel) and an arrow.
//   HomeSubjectBadges   "Subjects" (always the page's last section): round colour badges with the subject's glyph.
//
// Plain values in, callbacks out; no provider and no request here.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_fit_text.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart' show CategoryModel;
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart' show subjectNameIcon, subjectToneKeys;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/features/home/student/home_provider.dart' show InstructorData;

/// A section's head: the title, then a link at the end.
class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title, this.link, this.onLink, this.linkKey});
  final String title;
  final String? link;
  final VoidCallback? onLink;
  final Key? linkKey;

  @override
  Widget build(BuildContext context) {
    final ink = AppAreaScope.of(context).ink;
    return Row(children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: context.colors.textDark)),
        ),
      ),
      if (link != null && onLink != null)
        TextButton(
          key: linkKey,
          onPressed: onLink,
          style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), padding: EdgeInsets.zero, alignment: AlignmentDirectional.centerEnd, foregroundColor: ink),
          child: Text(link!, maxLines: 1, style: StuHomeType.link(context).copyWith(color: ink)),
        ),
    ]);
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  Teachers
// ════════════════════════════════════════════════════════════════════════════

class HomeTeachersStrip extends StatelessWidget {
  const HomeTeachersStrip({super.key, required this.teachers, required this.onOpen});

  final List<InstructorData> teachers;
  final ValueChanged<InstructorData> onOpen;

  @override
  Widget build(BuildContext context) {
    final all = [for (final x in teachers) if (x.teacher != null) x];
    if (all.isEmpty) return const SizedBox.shrink();
    final keys = subjectToneKeys([for (final x in all) _subject(x)]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'hv2_teachers_title'.tr),
      const SizedBox(height: AppSpace.xs),
      LayoutBuilder(builder: (context, box) {
        // three small cards on a phone, six on a wide home; never a card wider than the figure needs
        final cols = box.maxWidth >= 900 ? 6 : (box.maxWidth >= 560 ? 4 : 3);
        final shown = all.take(cols).toList();
        final gap = box.maxWidth >= 560 ? AppSpace.md : AppSpace.xs;
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < cols; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(child: i < shown.length ? TeacherFigureCard(data: shown[i], toneKey: keys[i], onTap: () => onOpen(shown[i])) : const SizedBox.shrink()),
          ],
        ]);
      }),
    ]);
  }
}

String _subject(InstructorData x) {
  final spec = x.teacher?.teacherProfile?.specialization;
  return spec == null ? '' : (AppConfig.lang == 'ar' ? spec.nameAr : spec.nameEn).trim();
}

/// One teacher: the figure over the info card (see the file header).
class TeacherFigureCard extends StatelessWidget {
  const TeacherFigureCard({super.key, required this.data, required this.toneKey, required this.onTap});

  final InstructorData data;
  final String toneKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(toneKey);
    final p = data.teacher!;
    final name = p.name.trim();
    final subject = _subject(data);
    final rate = data.doctorRate > 0 ? appDigits(data.doctorRate.toStringAsFixed(1)) : '';
    final skin = c.kit.wood.light;
    Widget hand() => Container(
          width: StuHome.handW,
          height: StuHome.handH,
          decoration: BoxDecoration(
            color: skin,
            borderRadius: BorderRadius.circular(StuHome.handH),
            boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .22), offset: const Offset(0, 1), blurRadius: 2)],
          ),
        );
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: [name, if (subject.isNotEmpty) subject, if (rate.isNotEmpty) rate].join(', '),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.nav),
          child: ExcludeSemantics(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // the figure: the head (the photo) over the shoulders, a soft shadow behind
              SizedBox(
                height: StuHome.figureH,
                child: Stack(alignment: Alignment.topCenter, clipBehavior: Clip.none, children: [
                  Positioned(
                    bottom: 0,
                    child: Container(
                      width: StuHome.figureShoulders,
                      height: StuHome.figureH * .44,
                      decoration: BoxDecoration(
                        color: s.tone.color,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(StuHome.figureShoulders)),
                        boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .20), offset: const Offset(0, 6), blurRadius: 8)],
                      ),
                    ),
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: c.cardBg, width: 2),
                      boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .22), offset: const Offset(0, 4), blurRadius: 6)],
                    ),
                    child: AppAvatar(name: name, url: p.imageUrl ?? '', size: StuHome.figureHead),
                  ),
                ]),
              ),
              // the info card, held by two hands on its top edge
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(AppSpace.xxs, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
                  decoration: BoxDecoration(
                    color: c.cardBg,
                    borderRadius: BorderRadius.circular(AppRadius.glyph),
                    border: Border.all(color: c.divider),
                    boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .08), offset: const Offset(0, 6), blurRadius: 12)],
                  ),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      height: StuHome.figureNameH,
                      child: AppFitText(name, style: StuHomeType.tileNext(context).copyWith(color: c.textDark), min: 9, max: 13),
                    ),
                    if (subject.isNotEmpty)
                      Text(subject, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: StuHomeType.tag(context).copyWith(color: c.textMedium, fontWeight: FontWeight.w400)),
                    if (rate.isNotEmpty)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.star_rounded, size: AppIconSize.xs, color: c.accent2),
                        const SizedBox(width: AppSpace.hair),
                        Text(rate, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: c.textDark)),
                      ]),
                  ]),
                ),
                PositionedDirectional(top: -StuHome.handH / 2, start: AppSpace.sm, child: hand()),
                PositionedDirectional(top: -StuHome.handH / 2, end: AppSpace.sm, child: hand()),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  Explore other courses
// ════════════════════════════════════════════════════════════════════════════

/// One poster (plain values).
class HomeExploreItem {
  const HomeExploreItem({required this.name, required this.price, this.teacher = '', this.lessons = 0});
  final String name, teacher;

  /// The price as the page shows it everywhere (coursePriceLabel).
  final String price;
  final int lessons;
}

class HomeExploreGrid extends StatelessWidget {
  const HomeExploreGrid({super.key, required this.courses, required this.onOpen, this.onAll});

  final List<HomeExploreItem> courses;

  /// The poster's place in [courses].
  final ValueChanged<int> onOpen;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'explorer_courses'.tr, link: 'hv2_explore_all'.tr, onLink: onAll, linkKey: const ValueKey('home.explore.all')),
      const SizedBox(height: AppSpace.xs),
      LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 900 ? 4 : 2;
        final shown = courses.take(cols * (cols == 4 ? 1 : 2)).toList();
        final w = (box.maxWidth - AppSpace.sm * (cols - 1)) / cols;
        return Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (final (i, x) in shown.indexed) SizedBox(width: w, child: _Poster(course: x, onTap: () => onOpen(i))),
        ]);
      }),
    ]);
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.course, required this.onTap});
  final HomeExploreItem course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = course.name;
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(name), seed: name));
    final fill = s.tone.color;
    final ink = appInkOnFill(context, fill);
    final price = course.price;
    final who = [
      if (course.teacher.trim().isNotEmpty) course.teacher.trim(),
      if (course.lessons > 0) countText(course.lessons, ar1: 'درس واحد', ar2: 'درسان', arFew: '{n} دروس', arMany: '{n} درسًا', en1: '1 lesson', en: '{n} lessons'),
    ].join(' · ');
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: [name, if (who.isNotEmpty) who, price].join(', '),
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(AppRadius.card),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Stack(children: [
                // one quiet circle in the corner: the poster's only ornament
                PositionedDirectional(
                  top: -StuHome.posterDot * .35,
                  end: -StuHome.posterDot * .28,
                  child: Container(
                    width: StuHome.posterDot,
                    height: StuHome.posterDot,
                    decoration: BoxDecoration(color: ink.withValues(alpha: .09), shape: BoxShape.circle),
                  ),
                ),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: StuHome.posterMinH),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileTitle(context).copyWith(color: ink)),
                      if (who.isNotEmpty)
                        Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: ink.withValues(alpha: .92))),
                      const SizedBox(height: AppSpace.md),
                      Row(children: [
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                              decoration: ShapeDecoration(color: c.cardBg, shape: const StadiumBorder()),
                              child: Text(price, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: c.textDark)),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Container(
                          width: StuHome.posterArrow,
                          height: StuHome.posterArrow,
                          decoration: BoxDecoration(color: ink.withValues(alpha: .2), shape: BoxShape.circle),
                          child: Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: ink),
                        ),
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  Subjects
// ════════════════════════════════════════════════════════════════════════════

class HomeSubjectBadges extends StatelessWidget {
  const HomeSubjectBadges({super.key, required this.categories, required this.onOpen, this.onAll});

  final List<CategoryModel> categories;
  final ValueChanged<CategoryModel> onOpen;
  final VoidCallback? onAll;

  static String _nameOf(CategoryModel x) =>
      AppConfig.lang == 'ar' ? (x.nameAr.isNotEmpty ? x.nameAr : x.nameEn) : (x.nameEn.isNotEmpty ? x.nameEn : x.nameAr);

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'hv2_subjects_title'.tr, link: 'sa_explore_all_subjects'.tr, onLink: onAll, linkKey: const ValueKey('home.subjects.all')),
      const SizedBox(height: AppSpace.xs),
      LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 900 ? 8 : (box.maxWidth >= 560 ? 6 : 4);
        final shown = categories.take(cols * (cols == 4 ? 2 : 1)).toList();
        final keys = subjectToneKeys([for (final x in shown) _nameOf(x)]);
        final w = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
        return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.sm, children: [
          for (final (i, x) in shown.indexed)
            SizedBox(
              width: w,
              child: Builder(builder: (context) {
                final s = c.kit.subject(keys[i]);
                final name = _nameOf(x);
                return MergeSemantics(
                  child: Semantics(
                    button: true,
                    label: name,
                    child: InkWell(
                      onTap: () => onOpen(x),
                      borderRadius: BorderRadius.circular(AppRadius.nav),
                      child: ExcludeSemantics(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            Container(
                              width: StuHome.badge,
                              height: StuHome.badge,
                              decoration: BoxDecoration(
                                color: s.tone.color,
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .10), offset: const Offset(0, 6))],
                              ),
                              child: Icon(subjectNameIcon(name), size: AppIconSize.lg, color: appInkOnFill(context, s.tone.color)),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            SizedBox(
                              height: StuHome.badgeNameH,
                              child: AppFitText(name, style: StuHomeType.tag(context).copyWith(color: c.textDark), min: 8, max: 12.5, maxLines: 2),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
        ]);
      }),
    ]);
  }
}
