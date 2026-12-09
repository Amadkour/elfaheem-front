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

/// One teacher: an upright rectangular card, never wider than StuHome.teacherCardMax, with the portrait standing
/// out of its top edge (TeacherPortrait); under it the name on up to two lines, the subject and the rating.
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
    const inside = StuHome.teacherPopH - StuHome.teacherLift;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: StuHome.teacherCardMax),
      child: MergeSemantics(
        child: Semantics(
          button: true,
          label: [name, if (subject.isNotEmpty) subject, if (rate.isNotEmpty) rate].join(', '),
          child: Stack(fit: StackFit.passthrough, alignment: Alignment.topCenter, children: [
            Padding(
              padding: const EdgeInsets.only(top: StuHome.teacherLift),
              child: Material(
                color: c.cardBg,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.divider)),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: onTap,
                  child: ExcludeSemantics(
                    // a wash of the subject's colour falls from the top edge, behind the portrait
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: const [0, .62],
                          colors: [Color.alphaBlend(s.tone.color.withValues(alpha: .20), c.cardBg), c.cardBg],
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.xs, inside + AppSpace.sm, AppSpace.xs, AppSpace.sm),
                        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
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
                            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                              Icon(Icons.star_rounded, size: AppIconSize.xs, color: c.accent2),
                              const SizedBox(width: AppSpace.hair),
                              Text(rate, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: c.textDark)),
                            ]),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // the portrait is decoration over the card: a tap on it is the card's
            Positioned(
              top: 0,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: TeacherPortrait(photoUrl: (p.imageUrl ?? '').trim(), name: name, female: data.gender == 'female', tone: s.tone.color),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A teacher's portrait with depth (home v2). With a photo: the photo in a round frame lit from above, its shadow
/// on the card. Without one: a drawn bust on NO background (a man in a formal suit and tie, or a woman in a hijab and a formal jacket when
/// [female]; eyes, a nose and a smile), shaded from the top and standing on its own shadow. StuHome.teacherFace wide,
/// StuHome.teacherPopH tall.
class TeacherPortrait extends StatelessWidget {
  const TeacherPortrait({super.key, required this.photoUrl, required this.name, required this.female, required this.tone});

  final String photoUrl, name;
  final bool female;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const d = StuHome.teacherPhoto;
    final deep = Color.alphaBlend(c.textDark.withValues(alpha: .34), tone);
    final light = Color.alphaBlend(c.cardBg.withValues(alpha: .34), tone);
    if (photoUrl.isEmpty) {
      return SizedBox(
        width: StuHome.teacherFace,
        height: StuHome.teacherPopH,
        child: CustomPaint(
          painter: _FigurePainter(
            female: female,
            light: light,
            cloth: tone,
            deep: deep,
            skin: c.kit.wood.light,
            skinDeep: Color.alphaBlend(c.textDark.withValues(alpha: .16), c.kit.wood.light),
            hair: Color.alphaBlend(c.textDark.withValues(alpha: .88), c.cardBg),
            shadow: c.textDark.withValues(alpha: .26),
            paper: c.cardBg,
            suit: Color.alphaBlend(c.textDark.withValues(alpha: .80), tone),
            suitDeep: Color.alphaBlend(c.textDark.withValues(alpha: .93), tone),
          ),
        ),
      );
    }
    return SizedBox(
      width: StuHome.teacherFace,
      height: StuHome.teacherPopH,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: c.cardBg,
            boxShadow: [
              BoxShadow(color: c.textDark.withValues(alpha: .18), offset: const Offset(0, 2), blurRadius: 3),
              BoxShadow(color: deep.withValues(alpha: .38), offset: const Offset(0, 10), blurRadius: 14, spreadRadius: -4),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.all(3), child: AppAvatar(name: name, url: photoUrl, size: d - 6)),
        // the light on the glass: a soft crescent on the upper half
        Container(
          width: d - 6,
          height: d - 6,
          margin: const EdgeInsets.only(bottom: 3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.center, colors: [c.cardBg.withValues(alpha: .22), c.cardBg.withValues(alpha: 0)]),
          ),
        ),
      ]),
    );
  }
}

/// The drawn bust: clothes in the subject's colour shaded from light to deep, the head over them, a soft shadow on
/// the ground under it. Nothing is painted behind it.
class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.female,
    required this.light,
    required this.cloth,
    required this.deep,
    required this.skin,
    required this.skinDeep,
    required this.hair,
    required this.shadow,
    required this.paper,
    required this.suit,
    required this.suitDeep,
  });

  final bool female;
  final Color light, cloth, deep, skin, skinDeep, hair, shadow;

  /// A man's formal suit: the jacket ([suit] to [suitDeep]), the shirt ([paper]) and a tie of the subject's colour.
  final Color paper, suit, suitDeep;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.width; // the figure's own square, from the box's top
    final base = size.height - 3; // where the bust ends
    Rect oval(double cx, double cy, double rx, double ry) => Rect.fromCenter(center: Offset(w * cx, h * cy), width: w * rx * 2, height: h * ry * 2);
    // the shadow it stands on
    canvas.drawOval(
        Rect.fromCenter(center: Offset(w / 2, base), width: w * .84, height: 9),
        Paint()
          ..color = shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    final clothPaint = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, cloth, deep], stops: const [0, .45, 1])
          .createShader(Offset.zero & size);
    final skinPaint = Paint()
      ..isAntiAlias = true
      ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [skin, skin, skinDeep], stops: const [0, .55, 1])
          .createShader(oval(.50, .44, .20, .24));
    final fill = Paint()..isAntiAlias = true;
    // the bust: shoulders that round into a soft base
    Path bust(double top, double half) {
      final l = w * (.5 - half), r = w * (.5 + half), k = w * .16;
      return Path()
        ..moveTo(l + k, base)
        ..quadraticBezierTo(l, base, l, base - k)
        ..lineTo(l, h * (top + .17))
        ..cubicTo(l, h * (top + .03), w * (.5 - half * .45), h * top, w * .5, h * top)
        ..cubicTo(w * (.5 + half * .45), h * top, r, h * (top + .03), r, h * (top + .17))
        ..lineTo(r, base - k)
        ..quadraticBezierTo(r, base, r - k, base)
        ..close();
    }

    if (female) {
      // the hijab: one piece over the head that widens into the shoulders; the face is its opening
      // a formal jacket; the hijab falls over the chest inside its lapels
      final jacket = bust(.66, .45);
      canvas.drawPath(
          jacket,
          Paint()
            ..isAntiAlias = true
            ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [suit, suitDeep]).createShader(Offset.zero & size));
      canvas.save();
      canvas.clipPath(jacket);
      canvas.drawPath(
          Path()
            ..moveTo(w * .22, h * .62)
            ..quadraticBezierTo(w * .36, h * .98, w * .50, h * 1.10)
            ..quadraticBezierTo(w * .64, h * .98, w * .78, h * .62)
            ..close(),
          clothPaint);
      for (final sx in const [-1.0, 1.0]) {
        canvas.drawPath(
            Path()
              ..moveTo(w * (.5 + sx * .25), h * .69)
              ..lineTo(w * (.5 + sx * .36), h * .80)
              ..lineTo(w * (.5 + sx * .26), h * .86)
              ..lineTo(w * (.5 + sx * .31), h * .90)
              ..lineTo(w * (.5 + sx * .05), h * 1.08)
              ..quadraticBezierTo(w * (.5 + sx * .20), h * .92, w * (.5 + sx * .25), h * .69)
              ..close(),
            fill..color = suitDeep);
      }
      canvas.restore();
      canvas.drawOval(oval(.50, .40, .285, .32), clothPaint);
      canvas.drawOval(oval(.50, .425, .18, .22), skinPaint);
      // the under-scarf: a deeper band across the forehead
      canvas.drawPath(
          Path.combine(PathOperation.difference, Path()..addOval(oval(.50, .425, .18, .22)), Path()..addOval(oval(.50, .50, .225, .23))),
          fill..color = deep);
      // the fold of the scarf under the chin
      canvas.drawArc(
          oval(.50, .56, .20, .16),
          .5,
          2.14,
          false,
          Paint()
            ..isAntiAlias = true
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w * .028
            ..color = deep.withValues(alpha: .55));
    } else {
      // a formal suit: the jacket, the shirt's V, the tie, then the lapels over the shirt's edges
      final jacket = bust(.72, .43);
      canvas.drawPath(
          jacket,
          Paint()
            ..isAntiAlias = true
            ..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [suit, suitDeep]).createShader(Offset.zero & size));
      canvas.save();
      canvas.clipPath(jacket);
      canvas.drawPath(
          Path()
            ..moveTo(w * .36, h * .70)
            ..lineTo(w * .50, h * 1.04)
            ..lineTo(w * .64, h * .70)
            ..close(),
          fill..color = paper);
      // the tie: a knot and a blade
      canvas.drawPath(
          Path()
            ..moveTo(w * .465, h * .775)
            ..lineTo(w * .535, h * .775)
            ..lineTo(w * .52, h * .835)
            ..lineTo(w * .555, h * 1.02)
            ..lineTo(w * .50, h * 1.08)
            ..lineTo(w * .445, h * 1.02)
            ..lineTo(w * .48, h * .835)
            ..close(),
          clothPaint);
      for (final sx in const [-1.0, 1.0]) {
        canvas.drawPath(
            Path()
              ..moveTo(w * (.5 + sx * .15), h * .715)
              ..lineTo(w * (.5 + sx * .30), h * .80)
              ..lineTo(w * (.5 + sx * .20), h * .86)
              ..lineTo(w * (.5 + sx * .26), h * .90)
              ..lineTo(w * (.5 + sx * .04), h * 1.06)
              ..close(),
            fill..color = suitDeep);
      }
      canvas.restore();
      // the neck over the collar
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(w * .425, h * .54, w * .575, h * .765), Radius.circular(w * .06)), fill..color = skinDeep);
      // the shirt's collar points
      for (final sx in const [-1.0, 1.0]) {
        canvas.drawPath(
            Path()
              ..moveTo(w * (.5 + sx * .085), h * .70)
              ..lineTo(w * (.5 + sx * .01), h * .775)
              ..lineTo(w * (.5 + sx * .10), h * .80)
              ..close(),
            fill..color = paper);
      }
      canvas.drawOval(oval(.50, .40, .19, .225), skinPaint);
      // short hair: a cap on the head that comes down a little at the sides
      canvas.drawPath(
          Path.combine(PathOperation.difference, Path()..addOval(oval(.50, .36, .21, .225)), Path()..addOval(oval(.50, .50, .20, .235))),
          fill..color = hair);
    }
    // the face: eyes, a small nose, a smile
    final fy = female ? .445 : .42;
    canvas.drawOval(oval(.435, fy, .019, .024), fill..color = hair);
    canvas.drawOval(oval(.565, fy, .019, .024), fill..color = hair);
    final line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * .02;
    canvas.drawPath(
        Path()
          ..moveTo(w * .50, h * (fy + .025))
          ..quadraticBezierTo(w * .478, h * (fy + .075), w * .508, h * (fy + .078)),
        line..color = Color.alphaBlend(hair.withValues(alpha: .42), skin));
    canvas.drawArc(oval(.50, fy + .105, .06, .038), .4, 2.34, false, line..color = hair);
  }

  @override
  bool shouldRepaint(_FigurePainter old) =>
      old.female != female || old.light != light || old.cloth != cloth || old.deep != deep || old.skin != skin || old.hair != hair || old.shadow != shadow;
}

// ════════════════════════════════════════════════════════════════════════════
//  Explore other courses
// ════════════════════════════════════════════════════════════════════════════

/// One course of "Explore other courses" (plain values). No price: the home shows none, the course's page does.
class HomeExploreItem {
  const HomeExploreItem({required this.name, this.teacher = '', this.lessons = 0});
  final String name, teacher;
  final int lessons;
}

class HomeExploreGrid extends StatelessWidget {
  const HomeExploreGrid({super.key, required this.courses, required this.onOpen, this.onAll});

  final List<HomeExploreItem> courses;

  /// The card's place in [courses].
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
        // rows of equal height: a two-line name next to a short one
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r * cols < shown.length; r++) ...[
            if (r > 0) const SizedBox(height: AppSpace.sm),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < cols; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: r * cols + i < shown.length
                        ? _CourseTicket(course: shown[r * cols + i], onTap: () => onOpen(r * cols + i))
                        : const SizedBox.shrink(),
                  ),
                ],
              ]),
            ),
          ],
        ]);
      }),
    ]);
  }
}

/// One course to explore: a paper card under a band of the subject's colour that carries the subject's sign and the
/// number of lessons; then the name (two lines), who teaches it, and the way in.
class _CourseTicket extends StatelessWidget {
  const _CourseTicket({required this.course, required this.onTap});
  final HomeExploreItem course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = course.name;
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(name), seed: name));
    final tone = s.tone.color;
    final ink = appInkOnFill(context, tone);
    final teacher = course.teacher.trim();
    final lessons = course.lessons > 0
        ? countText(course.lessons, ar1: 'درس واحد', ar2: 'درسان', arFew: '{n} دروس', arMany: '{n} درسًا', en1: '1 lesson', en: '{n} lessons')
        : '';
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: [name, if (teacher.isNotEmpty) teacher, if (lessons.isNotEmpty) lessons].join(', '),
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.divider)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                // the band: the subject's colour from light to full, its sign large and faint at the end
                Container(
                  constraints: const BoxConstraints(minHeight: StuHome.ticketBand),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                      colors: [tone, Color.alphaBlend(c.textDark.withValues(alpha: .22), tone)],
                    ),
                  ),
                  child: Row(children: [
                    Container(
                      width: StuHome.ticketSign,
                      height: StuHome.ticketSign,
                      decoration: BoxDecoration(color: ink.withValues(alpha: .16), borderRadius: BorderRadius.circular(AppRadius.glyph)),
                      child: Icon(subjectNameIcon(name), size: AppIconSize.md, color: ink),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    if (lessons.isNotEmpty)
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                            decoration: ShapeDecoration(color: ink.withValues(alpha: .16), shape: const StadiumBorder()),
                            child: Text(lessons, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: ink)),
                          ),
                        ),
                      ),
                  ]),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileTitle(context).copyWith(color: c.textDark)),
                      const SizedBox(height: AppSpace.xxs),
                      Row(children: [
                        if (teacher.isNotEmpty) ...[
                          Icon(Icons.person_outline_rounded, size: AppIconSize.xs, color: c.textMedium),
                          const SizedBox(width: AppSpace.hair),
                        ],
                        Expanded(
                          child: Text(teacher, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: c.textMedium)),
                        ),
                        const SizedBox(width: AppSpace.xs),
                        Container(
                          width: StuHome.posterArrow,
                          height: StuHome.posterArrow,
                          decoration: BoxDecoration(color: Color.alphaBlend(tone.withValues(alpha: .16), c.cardBg), shape: BoxShape.circle),
                          child: Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: s.tone.ink),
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
//  Books
// ════════════════════════════════════════════════════════════════════════════

/// One book of the home's "Books" row (plain values; no price: the home shows none).
class HomeBookItem {
  const HomeBookItem({required this.id, required this.kind, required this.title, this.author = '', this.subject = '', this.grade = ''});

  /// From /me/home's `store_books` entry.
  factory HomeBookItem.fromHome(Map<String, dynamic> j) {
    String str(Object? v) => v is String ? v.trim() : '';
    final ar = str(j['title_ar']), en = str(j['title_en']);
    return HomeBookItem(
      id: j['id'] is num ? (j['id'] as num).toInt() : 0,
      kind: str(j['kind']),
      title: AppConfig.lang == 'ar' ? (ar.isNotEmpty ? ar : en) : (en.isNotEmpty ? en : ar),
      author: str(j['owner_name']),
      subject: str(j['subject_name']),
      grade: str(j['grade_name']),
    );
  }

  final int id;
  final String kind, title, author, subject, grade;
}

/// A kind's sign and the subject tone that colours its books: every kind has its own.
({IconData icon, String tone}) homeBookKind(String kind) => switch (kind) {
      'summary' => (icon: Icons.summarize_rounded, tone: 'math'),
      'revision' => (icon: Icons.published_with_changes_rounded, tone: 'physics'),
      'booklet' => (icon: Icons.auto_stories_rounded, tone: 'bio'),
      'reference' => (icon: Icons.local_library_rounded, tone: 'quran'),
      'exams' => (icon: Icons.quiz_rounded, tone: 'chem'),
      'notes' => (icon: Icons.sticky_note_2_rounded, tone: 'code'),
      'ebook' => (icon: Icons.menu_book_rounded, tone: 'arabic'),
      _ => (icon: Icons.description_rounded, tone: 'english'),
    };

/// "Books" under the subjects: the books of the store to discover, each a tilted cover that carries its kind (a
/// medal with the kind's sign), its name, its writer and its subject or grade. A row that scrolls sideways; "More"
/// opens the store, a book opens its page (where it is bought).
class HomeBooksRow extends StatelessWidget {
  const HomeBooksRow({super.key, required this.books, required this.kindLabel, required this.onOpen, this.onMore});

  final List<HomeBookItem> books;

  /// The kind's name ("Summary", "Revision" …).
  final String Function(String kind) kindLabel;
  final ValueChanged<HomeBookItem> onOpen;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    if (books.isEmpty) return const SizedBox.shrink();
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'hv2_books_title'.tr, link: 'hv2_books_more'.tr, onLink: onMore, linkKey: const ValueKey('home.books.more')),
      SizedBox(
        // the covers lean, so the row keeps room above and below them
        height: StuHome.bookCoverH * scale + 2 * StuHome.bookLean,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(vertical: StuHome.bookLean, horizontal: AppSpace.xs),
          itemCount: books.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpace.md),
          itemBuilder: (context, i) => Transform.rotate(
            // each cover leans its own way, as books left on a table do
            angle: const [-.07, .05, -.04, .06][i % 4],
            child: _BookCover(book: books[i], kind: kindLabel(books[i].kind), width: StuHome.bookCoverW * scale, onTap: () => onOpen(books[i])),
          ),
        ),
      ),
    ]);
  }
}

class _BookCover extends StatelessWidget {
  const _BookCover({required this.book, required this.kind, required this.width, required this.onTap});
  final HomeBookItem book;
  final String kind;
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = homeBookKind(book.kind);
    final tone = c.kit.subject(k.tone).tone.color;
    final deep = Color.alphaBlend(c.textDark.withValues(alpha: .30), tone);
    final ink = appInkOnFill(context, deep);
    final where = [book.subject, book.grade].where((x) => x.isNotEmpty).join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final by = book.author.isEmpty ? '' : 'hv2_books_by'.tr.replaceAll('{name}', book.author);
    const r = BorderRadiusDirectional.only(
        topStart: Radius.circular(4), bottomStart: Radius.circular(4), topEnd: Radius.circular(12), bottomEnd: Radius.circular(12));
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: [kind, book.title, if (by.isNotEmpty) by, if (where.isNotEmpty) where].join(', '),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: r,
            boxShadow: [
              BoxShadow(color: c.textDark.withValues(alpha: .20), offset: const Offset(0, 8), blurRadius: 14, spreadRadius: -4),
              BoxShadow(color: c.textDark.withValues(alpha: .14), offset: const Offset(0, 2), blurRadius: 3),
            ],
          ),
          child: Material(
            color: tone,
            borderRadius: r,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('home.books.${book.id}'),
              onTap: onTap,
              child: ExcludeSemantics(
                child: SizedBox(
                  width: width,
                  child: Stack(children: [
                    // the cover's colour from light to deep, and the binding's fold along the spine side
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone, deep]),
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 0,
                      bottom: 0,
                      start: 0,
                      width: StuHome.bookFold,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.centerStart,
                            end: AlignmentDirectional.centerEnd,
                            colors: [c.textDark.withValues(alpha: .34), c.textDark.withValues(alpha: 0), c.onHero.withValues(alpha: .18), c.onHero.withValues(alpha: 0)],
                            stops: const [0, .55, .7, 1],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsetsDirectional.fromSTEB(StuHome.bookFold + AppSpace.xxs, AppSpace.xs, AppSpace.xs, AppSpace.xs),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        // the kind: its medal and its name
                        Row(children: [
                          _KindMedal(icon: k.icon, tone: tone, paper: c.cardBg, ink: c.kit.subject(k.tone).tone.ink),
                          const SizedBox(width: AppSpace.xxs),
                          Expanded(
                            child: Text(kind,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: StuHomeType.tag(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                          ),
                        ]),
                        Expanded(
                          child: Center(
                            child: AppFitText(book.title,
                                style: StuHomeType.tileTitle(context).copyWith(color: ink), min: 9, max: 16, maxLines: 3),
                          ),
                        ),
                        Container(height: AppBorder.hairline, color: ink.withValues(alpha: .35)),
                        const SizedBox(height: AppSpace.xxs),
                        if (by.isNotEmpty)
                          Text(by, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: ink)),
                        if (where.isNotEmpty)
                          Text(where,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StuHomeType.tag(context).copyWith(color: ink, fontWeight: FontWeight.w400)),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A kind's logo: a paper medal with a scalloped edge and the kind's sign in its colour.
class _KindMedal extends StatelessWidget {
  const _KindMedal({required this.icon, required this.tone, required this.paper, required this.ink});
  final IconData icon;
  final Color tone, paper, ink;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: StuHome.bookMedal,
        child: CustomPaint(
          painter: _MedalPainter(paper: paper, ring: tone, shadow: context.colors.textDark.withValues(alpha: .28)),
          child: Center(child: Icon(icon, size: StuHome.bookMedal * .52, color: ink)),
        ),
      );
}

class _MedalPainter extends CustomPainter {
  _MedalPainter({required this.paper, required this.ring, required this.shadow});
  final Color paper, ring, shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    // twelve scallops around the disc
    final edge = Path();
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = i * 6.283185307 / n;
      edge.addOval(Rect.fromCircle(center: c + Offset.fromDirection(a, r * .80), radius: r * .22));
    }
    edge.addOval(Rect.fromCircle(center: c, radius: r * .84));
    canvas.drawPath(
        edge.shift(const Offset(0, 1)),
        Paint()
          ..color = shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
    canvas.drawPath(edge, Paint()..color = paper);
    canvas.drawCircle(
        c,
        r * .70,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = ring);
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.paper != paper || old.ring != ring || old.shadow != shadow;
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
