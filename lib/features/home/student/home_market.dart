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
        // every card as tall as the tallest (a two-line name next to a short one)
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, x) in shown.indexed) ...[
              if (i > 0) SizedBox(width: gap),
              Flexible(child: TeacherFigureCard(data: x, toneKey: keys[i], onTap: () => onOpen(x))),
            ],
          ]),
        );
      }),
    ]);
  }
}

String _subject(InstructorData x) {
  final spec = x.teacher?.teacherProfile?.specialization;
  return spec == null ? '' : (AppConfig.lang == 'ar' ? spec.nameAr : spec.nameEn).trim();
}

/// One teacher: an upright rectangular card, never wider than StuHome.teacherCardMax. A band of the subject's
/// colour, the photo (or the drawn face) over its edge, the name on up to two lines, the subject and the rating.
class TeacherFigureCard extends StatelessWidget {
  const TeacherFigureCard({super.key, required this.data, required this.toneKey, required this.onTap, this.face = TeacherFaceStyle.plain});

  final InstructorData data;
  final String toneKey;
  final VoidCallback onTap;

  /// How a teacher without a photo is drawn.
  final TeacherFaceStyle face;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(toneKey);
    final p = data.teacher!;
    final name = p.name.trim();
    final subject = _subject(data);
    final rate = data.doctorRate > 0 ? appDigits(data.doctorRate.toStringAsFixed(1)) : '';
    final photo = (p.imageUrl ?? '').trim();
    const d = StuHome.teacherFace;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: StuHome.teacherCardMax),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          label: [name, if (subject.isNotEmpty) subject, if (rate.isNotEmpty) rate].join(', '),
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.divider)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ExcludeSemantics(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // the band, and the face standing half on it
                  SizedBox(
                    height: StuHome.teacherBand + d / 2,
                    child: Stack(alignment: Alignment.topCenter, children: [
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        height: StuHome.teacherBand,
                        child: ColoredBox(color: Color.alphaBlend(s.tone.color.withValues(alpha: .22), c.cardBg)),
                      ),
                      Positioned(
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c.cardBg, width: 3)),
                          // a photo is the teacher's own face; without one a drawn teacher (never a letter)
                          child: photo.isNotEmpty
                              ? AppAvatar(name: name, url: photo, size: d)
                              : TeacherFace(female: data.gender == 'female', tone: s.tone.color, size: d, style: face),
                        ),
                      ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.sm),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: StuHomeType.tileNext(context).copyWith(color: c.textDark, height: 1.25)),
                      if (subject.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.hair),
                        Text(subject,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: StuHomeType.tag(context).copyWith(color: s.tone.ink, fontWeight: FontWeight.w400)),
                      ],
                      if (rate.isNotEmpty) ...[
                        const SizedBox(height: AppSpace.xxs),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.star_rounded, size: AppIconSize.xs, color: c.accent2),
                          const SizedBox(width: AppSpace.hair),
                          Text(rate, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: c.textDark)),
                        ]),
                      ],
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// How a teacher without a photo is drawn (the owner picks one; [plain] until then): [plain] a flat figure with no
/// facial features, [smile] the same with eyes and a smile, [shade] a one-colour silhouette.
enum TeacherFaceStyle { plain, smile, shade }

/// The drawn figure of a teacher without a photo (home v2): a man with short hair, or a woman in a hijab ([female],
/// from the teacher card's gender; unknown draws the man). Colours come from the theme and the subject's tone.
class TeacherFace extends StatelessWidget {
  const TeacherFace({super.key, required this.female, required this.tone, required this.size, this.style = TeacherFaceStyle.plain});

  final bool female;
  final Color tone;
  final double size;
  final TeacherFaceStyle style;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _FacePainter(
            female: female,
            style: style,
            tone: tone,
            back: Color.alphaBlend(tone.withValues(alpha: .20), c.cardBg),
            skin: c.kit.wood.light,
            ink: c.textDark,
            paper: c.cardBg,
          ),
        ),
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter({required this.female, required this.style, required this.tone, required this.back, required this.skin, required this.ink, required this.paper});

  final bool female;
  final TeacherFaceStyle style;
  final Color tone, back, skin, ink, paper;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset o(double x, double y) => Offset(w * x, h * y);
    Rect oval(double cx, double cy, double rx, double ry) => Rect.fromCenter(center: o(cx, cy), width: w * rx * 2, height: h * ry * 2);
    final fill = Paint()..isAntiAlias = true;
    final shade = style == TeacherFaceStyle.shade;
    // a silhouette is one colour on its tint; the flat figures use skin, hair and the subject's colour
    final cloth = tone;
    final face = shade ? Color.alphaBlend(tone.withValues(alpha: .34), paper) : skin;
    final hair = shade ? tone : Color.alphaBlend(ink.withValues(alpha: .86), paper);
    canvas.drawRect(Offset.zero & size, fill..color = back);
    // the shoulders: a wide soft shape that leaves the frame at the bottom
    Path shoulders(double top, double half) => Path()
      ..moveTo(w * (.5 - half), h * 1.05)
      ..cubicTo(w * (.5 - half), h * (top + .04), w * (.5 - half * .45), h * top, w * .5, h * top)
      ..cubicTo(w * (.5 + half * .45), h * top, w * (.5 + half), h * (top + .04), w * (.5 + half), h * 1.05)
      ..close();
    if (female) {
      // the hijab: one piece over the head that widens into the shoulders; the face is its opening
      canvas.drawPath(shoulders(.60, .50), fill..color = cloth);
      canvas.drawOval(oval(.50, .43, .30, .33), fill..color = cloth);
      canvas.drawOval(oval(.50, .455, .185, .225), fill..color = face);
      // the under-scarf: a darker band across the forehead
      final band = Path.combine(
          PathOperation.difference, Path()..addOval(oval(.50, .455, .185, .225)), Path()..addOval(oval(.50, .53, .23, .235)));
      canvas.drawPath(band, fill..color = Color.alphaBlend(ink.withValues(alpha: .28), cloth));
    } else {
      canvas.drawPath(shoulders(.74, .46), fill..color = cloth);
      // the neck, then the collar's notch over it
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(w * .425, h * .58, w * .575, h * .80), Radius.circular(w * .06)), fill..color = face);
      canvas.drawPath(
          Path()
            ..moveTo(w * .41, h * .745)
            ..lineTo(w * .50, h * .86)
            ..lineTo(w * .59, h * .745)
            ..close(),
          fill..color = face);
      canvas.drawOval(oval(.50, .44, .19, .225), fill..color = face);
      // short hair: a cap that sits on the head and comes down a little at the sides
      final cap = Path.combine(
          PathOperation.difference, Path()..addOval(oval(.50, .40, .21, .225)), Path()..addOval(oval(.50, .54, .20, .235)));
      canvas.drawPath(cap, fill..color = hair);
    }
    if (style == TeacherFaceStyle.smile) {
      final y = female ? .47 : .46;
      canvas.drawCircle(o(.43, y), w * .022, fill..color = ink);
      canvas.drawCircle(o(.57, y), w * .022, fill..color = ink);
      canvas.drawArc(
          oval(.50, y + .075, .065, .045),
          .35,
          2.44,
          false,
          Paint()
            ..isAntiAlias = true
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w * .028
            ..color = ink);
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.female != female || old.style != style || old.tone != tone || old.back != back || old.skin != skin || old.ink != ink || old.paper != paper;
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
                        Text(who, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: ink)),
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
