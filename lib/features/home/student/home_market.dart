// lib/features/home/student/home_market.dart — the lower sections of the student home (home v2), each in a card
// style of its own so no two sections look alike:
//
//   HomeTeachersStrip   "Teachers who match your interests": small figure cards. The teacher's photo is the head of
//                       a drawn figure standing ABOVE a small info card, a soft shadow behind it, two hands holding
//                       the card's top edge; the card says the name, the subject and the rating (three items).
//   HomeExploreGrid     "Learning courses" (program_kind course): a sideways row of lifted paper cards under a head
//                       of the subject's colour (no price on the home); the row ends with a "More" card.
//   HomeLevelSubjects   "Study subjects" (courses with program_kind subject): my grade's as tinted cards with my
//                       progress, then the next grade's in a warm colour of their own ("prepare early").
//   HomeSubjectBadges   "Categories": at most six row tiles.
//   HomeBooksRow        the store's books as leaning covers, a medal shape and sign per kind.
//
// Plain values in, callbacks out; no provider and no request here.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_fit_text.dart';
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart' show CategoryModel;
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart' show subjectNameIcon, subjectToneKeys;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/features/home/student/home_provider.dart' show InstructorData;
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency, AppCurrencyX, CourseModel, DiscountInfoX;

/// A section's head: the title. No "show all" link: a row's way to everything is its last item, a dashed ghost of
/// its own cards (_GhostFrame).
class _SectionHead extends StatelessWidget {
  const _SectionHead({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context).copyWith(color: context.colors.textDark)),
      );
}

/// A row of cards that scrolls sideways, every card as tall as the tallest.
class _CardRow extends StatelessWidget {
  const _CardRow({required this.children, this.gap = AppSpace.sm});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, w) in children.indexed) ...[if (i > 0) SizedBox(width: gap), w],
          ]),
        ),
      );
}

/// The ghost's colours: the area's ink for the dashed line and the way forward, a soft tint of it for the paper
/// and a deeper one for the well where the picture stands.
({Color ink, Color line, Color paper, Color well}) _ghostInks(BuildContext context) {
  final c = context.colors;
  final ink = AppAreaScope.of(context).ink;
  return (
    ink: ink,
    line: ink.withValues(alpha: .55),
    paper: Color.alphaBlend(ink.withValues(alpha: .05), c.cardBg),
    well: Color.alphaBlend(ink.withValues(alpha: .12), c.cardBg),
  );
}

/// The way forward where a card's picture stands: a dashed disc (a dashed square of [radius] when given) with the
/// arrow in it. Opaque, so a line it stands on does not show through.
class _GhostKnob extends StatelessWidget {
  const _GhostKnob({required this.size, this.radius, this.icon = AppIconSize.lg});
  final double size, icon;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final g = _ghostInks(context);
    return SizedBox.square(
      dimension: size,
      // a plain well: only the card's outer frame is dashed
      child: DecoratedBox(
        decoration: BoxDecoration(color: g.well, shape: radius == null ? BoxShape.circle : BoxShape.rectangle, borderRadius: radius),
        // arrow_forward turns with the reading direction by itself
        child: Center(child: Icon(Icons.arrow_forward_rounded, size: icon, color: g.ink)),
      ),
    );
  }
}

/// A row's last item ("More"): a ghost of the row's own card. The same size and shape as its siblings, drawn as a
/// dashed outline on a soft tint; one tap target ([tapKey]) and one label for a screen reader.
class _GhostFrame extends StatelessWidget {
  const _GhostFrame({required this.label, required this.onTap, required this.tapKey, required this.radius, required this.child});
  final String label;
  final VoidCallback onTap;
  final Key tapKey;
  final BorderRadiusGeometry radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final g = _ghostInks(context);
    return Semantics(
      button: true,
      label: label,
      child: AppDashedBox(
        color: g.line,
        fill: g.paper,
        radius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: tapKey,
            onTap: onTap,
            customBorder: RoundedRectangleBorder(borderRadius: radius),
            child: ExcludeSemantics(child: child),
          ),
        ),
      ),
    );
  }
}

/// The teachers' "More": a teacher card with no teacher. The portrait's medallion is a dashed disc with the way
/// forward in it (the figure's head), the name's place says "More teachers".
class _TeacherGhost extends StatelessWidget {
  const _TeacherGhost({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = _ghostInks(context);
    final label = 'hv2_more_teachers'.tr;
    const inside = StuHome.teacherPopH - StuHome.teacherLift;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: StuHome.teacherCardMax),
      child: Stack(fit: StackFit.passthrough, alignment: Alignment.topCenter, children: [
        Padding(
          padding: const EdgeInsets.only(top: StuHome.teacherLift),
          child: _GhostFrame(
            label: label,
            onTap: onTap,
            tapKey: const ValueKey('home.teachers.more'),
            radius: BorderRadius.circular(AppRadius.card),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.xs, inside + AppSpace.sm, AppSpace.xs, AppSpace.sm),
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: StuHomeType.tileNext(context).copyWith(color: g.ink, height: 1.25)),
            ),
          ),
        ),
        // the head: the medallion's place, standing out of the card's top edge like a portrait
        const Positioned(
          top: 0,
          child: IgnorePointer(
            child: SizedBox(
              width: StuHome.teacherFace,
              height: StuHome.teacherPopH,
              child: Align(alignment: Alignment.bottomCenter, child: _GhostKnob(size: StuHome.teacherPhoto, icon: AppIconSize.xl)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The courses' "More": a course card with no course. Its coloured head is a dashed well with the way forward in
/// it, the name's place says "All courses".
class _CourseTicketGhost extends StatelessWidget {
  const _CourseTicketGhost({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = _ghostInks(context);
    final label = 'hv2_explore_all'.tr;
    return _GhostFrame(
      label: label,
      onTap: onTap,
      tapKey: const ValueKey('home.explore.all'),
      radius: BorderRadius.circular(AppRadius.card),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.xxs, AppSpace.xxs, AppSpace.xxs, 0),
          child: SizedBox(
            height: StuHome.ticketTop - AppSpace.xxs,
            child: DecoratedBox(
              decoration: BoxDecoration(color: g.well, borderRadius: BorderRadius.circular(AppRadius.glyph)),
              child: Center(child: Icon(Icons.arrow_forward_rounded, size: AppIconSize.xl, color: g.ink)),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileTitle(context).copyWith(color: g.ink)),
          ),
        ),
      ]),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════════
//  Teachers
// ════════════════════════════════════════════════════════════════════════════

class HomeTeachersStrip extends StatelessWidget {
  const HomeTeachersStrip({super.key, required this.teachers, required this.onOpen, this.onMore, this.title});

  /// The section's title; null = "Teachers who match your interests". A guest has no interests: pass the plain one.
  final String? title;

  final List<InstructorData> teachers;
  final ValueChanged<InstructorData> onOpen;

  /// Every teacher (the row's last card); null = no such card.
  final VoidCallback? onMore;

  /// The home shows the best five.
  static const max = 5;

  @override
  Widget build(BuildContext context) {
    final shown = [for (final x in teachers) if (x.teacher != null) x].take(max).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    final keys = subjectToneKeys([for (final x in shown) _subject(x)]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: title ?? 'hv2_teachers_title'.tr),
      const SizedBox(height: AppSpace.xs),
      _CardRow(gap: AppSpace.xs, children: [
        for (final (i, x) in shown.indexed)
          SizedBox(width: StuHome.teacherCardW, child: TeacherFigureCard(data: x, toneKey: keys[i], onTap: () => onOpen(x))),
        if (onMore != null) SizedBox(width: StuHome.teacherCardW, child: _TeacherGhost(onTap: onMore!)),
      ]),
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

/// A teacher's portrait (home v2): a round medallion with depth. A raised rim lit from the top, its shadow on the
/// card, and inside it the teacher's photo, or, without one, a drawn bust (a man in a formal suit and tie, or a woman
/// in a hijab and a formal jacket when [female]; eyes, a nose and a smile). StuHome.teacherFace wide,
/// StuHome.teacherPopH tall.
class TeacherPortrait extends StatelessWidget {
  const TeacherPortrait({super.key, required this.photoUrl, required this.name, required this.female, required this.tone});

  final String photoUrl, name;
  final bool female;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    const d = StuHome.teacherPhoto, rim = 4.0, inner = d - 2 * rim;
    final deep = Color.alphaBlend(c.textDark.withValues(alpha: .34), tone);
    final light = Color.alphaBlend(c.cardBg.withValues(alpha: .34), tone);
    final Widget face = photoUrl.isNotEmpty
        ? AppAvatar(name: name, url: photoUrl, size: inner)
        : DecoratedBox(
            // the wall behind the bust: light where the lamp is, the subject's colour toward the far edge
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-.35, -.5),
                radius: 1.05,
                colors: [Color.alphaBlend(tone.withValues(alpha: .08), c.cardBg), Color.alphaBlend(tone.withValues(alpha: .46), c.cardBg)],
              ),
            ),
            child: ClipOval(
              child: CustomPaint(
                size: const Size.square(inner),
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
            ),
          );
    return SizedBox(
      width: StuHome.teacherFace,
      height: StuHome.teacherPopH,
      child: Stack(alignment: Alignment.bottomCenter, children: [
        // the rim: a ring that catches the light on its upper edge and falls into shade below
        Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c.cardBg, light, deep], stops: const [0, .45, 1]),
            boxShadow: [
              BoxShadow(color: c.textDark.withValues(alpha: .20), offset: const Offset(0, 2), blurRadius: 3),
              BoxShadow(color: deep.withValues(alpha: .42), offset: const Offset(0, 10), blurRadius: 14, spreadRadius: -4),
            ],
          ),
        ),
        Padding(padding: const EdgeInsets.all(rim), child: SizedBox.square(dimension: inner, child: face)),
        // the glass over it: light on the upper half, a little shade at the lower edge
        Container(
          width: inner,
          height: inner,
          margin: const EdgeInsets.only(bottom: rim),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [c.cardBg.withValues(alpha: .30), c.cardBg.withValues(alpha: 0), c.textDark.withValues(alpha: .16)],
              stops: const [0, .46, 1],
            ),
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
    final base = size.height + 2; // the bust runs out of the medallion's lower edge
    Rect oval(double cx, double cy, double rx, double ry) => Rect.fromCenter(center: Offset(w * cx, h * cy), width: w * rx * 2, height: h * ry * 2);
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

/// One course of "Explore other courses" (plain values). The price is drawn (as a seal) only when the teacher turned it
/// on (D-2311, [price] non-null); otherwise the home shows none and the course's page does.
class HomeExploreItem {
  const HomeExploreItem({required this.name, this.teacher = '', this.lessons = 0, this.price});
  final String name, teacher;
  final int lessons;
  final HomeCardPrice? price;
}

/// The price a home card shows as a seal (D-2311): set only for a course whose teacher turned the price on.
class HomeCardPrice {
  const HomeCardPrice({required this.amount, required this.currency, this.original, this.from = false});

  /// From /me/home's `price` {amount, original, currency, free, from}; null when absent. `from` = the course sells by
  /// package and [amount] is its cheapest open one: such a seal never reads "Free" (a free amount draws no seal).
  static HomeCardPrice? fromJson(Object? j) {
    if (j is! Map) return null;
    final a = j['amount'];
    if (a is! num) return null;
    final o = j['original'];
    final from = j['from'] == true;
    final amount = j['free'] == true ? 0.0 : a.toDouble();
    if (from && amount <= 0) return null;
    return HomeCardPrice(
      amount: amount,
      currency: AppCurrencyX.fromCode('${j['currency'] ?? ''}'),
      original: from ? null : (o is num ? o.toDouble() : null),
      from: from,
    );
  }

  /// The seal of a catalogue course on the home ("Learning courses"): its price, or for a course sold by package where
  /// its packages start («من ٣٠٠ ر.س»). None for a package course whose booking is not open or that has no paid
  /// package to name: the seal never says «مجاني» by mistake.
  static HomeCardPrice? ofCourse(CourseModel x) {
    if (x.sellsByPackage) {
      if (x.bookingClosed || x.bookingState != 'open' || x.effectivePrice <= 0) return null;
      return HomeCardPrice(amount: x.effectivePrice, currency: x.currency, from: true);
    }
    return HomeCardPrice(amount: x.finalPrice ?? x.price, currency: x.currency, original: (x.discountActive ?? false) ? x.price : null);
  }

  /// A course sold by package: «من» over the amount.
  final bool from;

  final double amount;
  final double? original;
  final AppCurrency currency;

  Widget seal() => CoursePriceSeal(amount: amount, currency: currency, original: original, compact: true, from: from);
}

class HomeExploreGrid extends StatelessWidget {
  const HomeExploreGrid({super.key, required this.courses, required this.onOpen, this.onAll});

  final List<HomeExploreItem> courses;

  /// The card's place in [courses].
  final ValueChanged<int> onOpen;

  /// Every course (the row's last card, "More").
  final VoidCallback? onAll;

  static const max = 5;

  @override
  Widget build(BuildContext context) {
    if (courses.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      // "Learning courses": named apart from the study subjects' section (HomeLevelSubjects) so the two never mix
      _SectionHead(title: 'hv2_learning_courses'.tr),
      const SizedBox(height: AppSpace.xs),
      _CardRow(children: [
        for (final (i, x) in courses.take(max).indexed) SizedBox(width: StuHome.ticketW, child: _CourseTicket(course: x, onTap: () => onOpen(i))),
        if (onAll != null)
          SizedBox(width: StuHome.ticketW, child: _CourseTicketGhost(onTap: onAll!)),
      ]),
    ]);
  }
}

/// One course to explore: a lifted paper card. Its head is the subject's colour with two soft rings and the lessons
/// count; the subject's sign sits on a paper seal across the head's lower edge; then the name (two lines), who
/// teaches it and the way in.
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
    final deep = Color.alphaBlend(c.textDark.withValues(alpha: .24), tone);
    final ink = appInkOnFill(context, tone);
    final teacher = course.teacher.trim();
    final lessons = course.lessons > 0
        ? countText(course.lessons, ar1: 'درس واحد', ar2: 'درسان', arFew: '{n} دروس', arMany: '{n} درسًا', en1: '1 lesson', en: '{n} lessons')
        : '';
    const seal = StuHome.ticketSeal;
    Widget ring(double d, double a) => Container(width: d, height: d, decoration: BoxDecoration(shape: BoxShape.circle, color: ink.withValues(alpha: a)));
    final radius = BorderRadius.circular(AppRadius.card);
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: [name, if (teacher.isNotEmpty) teacher, if (lessons.isNotEmpty) lessons].join(', '),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(color: tone.withValues(alpha: .26), offset: const Offset(0, 8), blurRadius: 14, spreadRadius: -8),
              BoxShadow(color: c.textDark.withValues(alpha: .07), offset: const Offset(0, 1), blurRadius: 2),
            ],
          ),
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ExcludeSemantics(
                child: Stack(fit: StackFit.passthrough, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(
                      height: StuHome.ticketTop,
                      child: Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: AlignmentDirectional.topStart,
                              end: AlignmentDirectional.bottomEnd,
                              colors: [Color.alphaBlend(c.cardBg.withValues(alpha: .20), tone), tone, deep],
                              stops: const [0, .5, 1],
                            ),
                          ),
                        ),
                        PositionedDirectional(end: -seal * .4, top: -seal * .6, child: ring(seal * 1.7, .12)),
                        PositionedDirectional(end: seal * .9, bottom: -seal * .7, child: ring(seal * 1.2, .09)),
                        if (lessons.isNotEmpty)
                          PositionedDirectional(
                            end: AppSpace.xs,
                            top: AppSpace.xs,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                              decoration: ShapeDecoration(color: ink.withValues(alpha: .18), shape: const StadiumBorder()),
                              child: Text(lessons, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: ink)),
                            ),
                          ),
                      ]),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.sm, seal * .5 + AppSpace.xs, AppSpace.sm, AppSpace.sm),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileTitle(context).copyWith(color: c.textDark)),
                          const SizedBox(height: AppSpace.xxs),
                          const Spacer(),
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
                              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
                              child: Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: ink),
                            ),
                          ]),
                        ]),
                      ),
                    ),
                  ]),
                  // the price, when the teacher turned it on (D-2311): the mirror of the subject's sign, across the
                  // head's lower edge on the end side
                  if (course.price != null)
                    PositionedDirectional(
                      top: StuHome.ticketTop - CoursePriceSeal.diameterOf(compact: true) / 2,
                      end: AppSpace.sm,
                      child: course.price!.seal(),
                    ),
                  // the subject's sign on a paper seal, across the head's lower edge
                  PositionedDirectional(
                    top: StuHome.ticketTop - seal / 2,
                    start: AppSpace.sm,
                    child: Container(
                      width: seal,
                      height: seal,
                      padding: const EdgeInsets.all(AppSpace.xxs),
                      decoration: BoxDecoration(
                        color: c.cardBg,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .16), offset: const Offset(0, 3), blurRadius: 6, spreadRadius: -1)],
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: s.tone.tint, shape: BoxShape.circle),
                        child: Icon(subjectNameIcon(name), size: AppIconSize.md, color: s.tone.ink),
                      ),
                    ),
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

/// A kind's sign, the subject tone that colours its books and the shape of its medal: every kind has its own three,
/// so the eye tells a summary from a reference before it reads a word.
({IconData icon, String tone, int shape}) homeBookKind(String kind) => switch (kind) {
      'summary' => (icon: Icons.format_list_bulleted_rounded, tone: 'math', shape: 2),
      'revision' => (icon: Icons.autorenew_rounded, tone: 'physics', shape: 4),
      'booklet' => (icon: Icons.import_contacts_rounded, tone: 'bio', shape: 5),
      'reference' => (icon: Icons.account_balance_rounded, tone: 'quran', shape: 1),
      'exams' => (icon: Icons.fact_check_rounded, tone: 'chem', shape: 3),
      'notes' => (icon: Icons.edit_note_rounded, tone: 'code', shape: 6),
      'ebook' => (icon: Icons.menu_book_rounded, tone: 'arabic', shape: 7),
      _ => (icon: Icons.description_rounded, tone: 'english', shape: 0),
    };

/// "Books" under the subjects: the books of the store to discover, each a tilted cover that carries its kind (a
/// medal with the kind's sign), its name, its writer and its subject or grade. A row that scrolls sideways; "More"
/// opens the store, a book opens its page (where it is bought).
class HomeBooksRow extends StatelessWidget {
  const HomeBooksRow({super.key, required this.books, required this.kindLabel, required this.onOpen, this.onMore});

  final List<HomeBookItem> books;
  static const max = 5;

  /// The kind's name ("Summary", "Revision" …).
  final String Function(String kind) kindLabel;
  final ValueChanged<HomeBookItem> onOpen;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    if (books.isEmpty) return const SizedBox.shrink();
    // five on the home, the rest behind More
    final shown = books.length < max ? books.length : max;
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'hv2_books_title'.tr),
      SizedBox(
        // the covers lean, so the row keeps room above and below them
        height: StuHome.bookCoverH * scale + 2 * StuHome.bookLean,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(vertical: StuHome.bookLean, horizontal: AppSpace.xs),
          // the last "book" is the store's: a dashed cover that leans with the others
          itemCount: shown + (onMore != null ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(width: AppSpace.md),
          itemBuilder: (context, i) => Transform.rotate(
            // every cover leans the same way
            angle: StuHome.bookTilt,
            child: i == shown
                ? _BookCoverGhost(width: StuHome.bookCoverW * scale, onTap: onMore!)
                : _BookCover(book: books[i], kind: kindLabel(books[i].kind), width: StuHome.bookCoverW * scale, onTap: () => onOpen(books[i])),
          ),
        ),
      ),
    ]);
  }
}

/// A cover's corners: tight at the binding, round at the open edge.
const _coverRadius = BorderRadiusDirectional.only(
    topStart: Radius.circular(AppSpace.xxs), bottomStart: Radius.circular(AppSpace.xxs), topEnd: Radius.circular(AppSpace.sm), bottomEnd: Radius.circular(AppSpace.sm));

/// The books' "More": the row's last cover, a book with nothing printed yet. A dashed cover with the binding's fold
/// as a dashed rule along its spine side, the way forward where the title stands and "More books" under it.
class _BookCoverGhost extends StatelessWidget {
  const _BookCoverGhost({required this.width, required this.onTap});
  final double width;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = _ghostInks(context);
    final label = 'hv2_books_more_all'.tr;
    return _GhostFrame(
      label: label,
      onTap: onTap,
      tapKey: const ValueKey('home.books.more'),
      radius: _coverRadius,
      child: SizedBox(
        width: width,
        child: Stack(children: [
          // the binding's fold
          PositionedDirectional(
            top: AppSpace.xs,
            bottom: AppSpace.xs,
            start: StuHome.bookFold,
            width: AppBorder.strong,
            child: ColoredBox(color: g.well),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(StuHome.bookFold + AppSpace.xs, AppSpace.xs, AppSpace.xs, AppSpace.xs),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Center(child: _GhostKnob(size: StuHome.moreKnob + AppSpace.xs)),
              const SizedBox(height: AppSpace.xs),
              Flexible(
                child: AppFitText(label, style: StuHomeType.tileTitle(context).copyWith(color: g.ink), min: 9, max: 16, maxLines: 3),
              ),
            ]),
          ),
        ]),
      ),
    );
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
    const r = _coverRadius;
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
                          _KindMedal(icon: k.icon, shape: k.shape, tone: tone, paper: c.cardBg, ink: c.kit.subject(k.tone).tone.ink),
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
                          Text(by,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: StuHomeType.tag(context).copyWith(
                                  color: ink.withValues(alpha: .86),
                                  fontWeight: FontWeight.w400,
                                  fontSize: (StuHomeType.tag(context).fontSize ?? 11) * StuHome.bookByScale)),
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

/// A kind's logo: a paper medal in the kind's own shape ([shape], see homeBookKind) with the kind's sign in its
/// colour.
class _KindMedal extends StatelessWidget {
  const _KindMedal({required this.icon, required this.shape, required this.tone, required this.paper, required this.ink});
  final IconData icon;
  final int shape;
  final Color tone, paper, ink;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: StuHome.bookMedal,
        child: CustomPaint(
          painter: _MedalPainter(shape: shape, paper: paper, ring: tone, shadow: context.colors.textDark.withValues(alpha: .28)),
          child: Center(child: Icon(icon, size: StuHome.bookMedal * (shape == 4 ? .44 : .5), color: ink)),
        ),
      );
}

/// 0 scalloped seal · 1 shield · 2 hexagon · 3 burst · 4 diamond · 5 bookmark · 6 disc · 7 rounded square.
class _MedalPainter extends CustomPainter {
  _MedalPainter({required this.shape, required this.paper, required this.ring, required this.shadow});
  final int shape;
  final Color paper, ring, shadow;

  static Path _polygon(Offset c, int n, double r, {double r2 = 0, double turn = -math.pi / 2}) {
    final path = Path();
    final count = r2 > 0 ? n * 2 : n;
    for (var i = 0; i < count; i++) {
      final p = c + Offset.fromDirection(turn + i * 2 * math.pi / count, r2 > 0 && i.isOdd ? r2 : r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  Path _edge(Offset c, double r) {
    switch (shape) {
      case 1:
        return Path()
          ..moveTo(c.dx - r * .80, c.dy - r * .88)
          ..lineTo(c.dx + r * .80, c.dy - r * .88)
          ..lineTo(c.dx + r * .80, c.dy + r * .10)
          ..quadraticBezierTo(c.dx + r * .74, c.dy + r * .72, c.dx, c.dy + r * .98)
          ..quadraticBezierTo(c.dx - r * .74, c.dy + r * .72, c.dx - r * .80, c.dy + r * .10)
          ..close();
      case 2:
        return _polygon(c, 6, r * .98);
      case 3:
        return _polygon(c, 12, r * .99, r2: r * .78);
      case 4:
        return _polygon(c, 4, r);
      case 5:
        return Path()
          ..moveTo(c.dx - r * .70, c.dy - r * .94)
          ..lineTo(c.dx + r * .70, c.dy - r * .94)
          ..lineTo(c.dx + r * .70, c.dy + r * .98)
          ..lineTo(c.dx, c.dy + r * .62)
          ..lineTo(c.dx - r * .70, c.dy + r * .98)
          ..close();
      case 6:
        return Path()..addOval(Rect.fromCircle(center: c, radius: r * .94));
      case 7:
        return Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCircle(center: c, radius: r * .86), Radius.circular(r * .34)));
      default:
        // twelve scallops around the disc
        final edge = Path();
        for (var i = 0; i < 12; i++) {
          edge.addOval(Rect.fromCircle(center: c + Offset.fromDirection(i * 2 * math.pi / 12, r * .80), radius: r * .22));
        }
        return edge..addOval(Rect.fromCircle(center: c, radius: r * .84));
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final edge = _edge(c, r);
    canvas.drawPath(
        edge.shift(const Offset(0, 1)),
        Paint()
          ..color = shadow
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
    canvas.drawPath(edge, Paint()..color = paper);
    if (shape == 0 || shape == 6) {
      canvas.drawCircle(
          c,
          r * .70,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = ring);
    }
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.shape != shape || old.paper != paper || old.ring != ring || old.shadow != shadow;
}

// ════════════════════════════════════════════════════════════════════════════
//  Subjects
// ════════════════════════════════════════════════════════════════════════════

/// "Categories" (always the page's last section but the books): at most six row tiles, two across on a phone and
/// three on a wide home. A tile is a paper card with the category's sign on a colour seal, its name and the way in.
class HomeSubjectBadges extends StatelessWidget {
  const HomeSubjectBadges({super.key, required this.categories, required this.onOpen, this.onAll});

  final List<CategoryModel> categories;
  final ValueChanged<CategoryModel> onOpen;
  final VoidCallback? onAll;

  static const max = 5;

  static String _nameOf(CategoryModel x) =>
      AppConfig.lang == 'ar' ? (x.nameAr.isNotEmpty ? x.nameAr : x.nameEn) : (x.nameEn.isNotEmpty ? x.nameEn : x.nameAr);

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final shown = categories.take(max).toList();
    final keys = subjectToneKeys([for (final x in shown) _nameOf(x)]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'hv2_subjects_title'.tr),
      const SizedBox(height: AppSpace.xs),
      LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 900 ? 3 : 2;
        // the last tile is "All subjects", a category tile drawn as a dashed ghost
        final cells = shown.length + (onAll != null ? 1 : 0);
        Widget cell(int k) => k < shown.length
            ? _CategoryTile(name: _nameOf(shown[k]), toneKey: keys[k], onTap: () => onOpen(shown[k]))
            : k == shown.length && onAll != null
                ? _CategoryGhost(onTap: onAll!)
                : const SizedBox.shrink();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (var r = 0; r * cols < cells; r++) ...[
            if (r > 0) const SizedBox(height: AppSpace.xs),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < cols; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.xs),
                  Expanded(child: cell(r * cols + i)),
                ],
              ]),
            ),
          ],
        ]);
      }),
    ]);
  }
}

/// The categories' "More": a category tile with no category. The colour seal is a dashed square with the way
/// forward in it, the name's place says "All subjects".
class _CategoryGhost extends StatelessWidget {
  const _CategoryGhost({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final g = _ghostInks(context);
    final label = 'sa_explore_all_subjects'.tr;
    return _GhostFrame(
      label: label,
      onTap: onTap,
      tapKey: const ValueKey('home.subjects.all'),
      radius: BorderRadius.circular(AppRadius.card),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xs, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
          child: Row(children: [
            _GhostKnob(size: StuHome.catSeal, radius: BorderRadius.circular(AppRadius.glyph), icon: AppIconSize.md),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileNext(context).copyWith(color: g.ink, height: 1.25)),
            ),
          ]),
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.name, required this.toneKey, required this.onTap});
  final String name, toneKey;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(toneKey);
    final tone = s.tone.color;
    return MergeSemantics(
      child: Semantics(
        button: true,
        label: name,
        child: Material(
          color: c.cardBg,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.divider)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.sm),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xs, AppSpace.xs, AppSpace.xxs, AppSpace.xs),
                  child: Row(children: [
                    Container(
                      width: StuHome.catSeal,
                      height: StuHome.catSeal,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.glyph),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color.alphaBlend(c.cardBg.withValues(alpha: .26), tone), tone],
                        ),
                        boxShadow: [BoxShadow(color: tone.withValues(alpha: .34), offset: const Offset(0, 4), blurRadius: 8, spreadRadius: -3)],
                      ),
                      child: Icon(subjectNameIcon(name), size: AppIconSize.md, color: appInkOnFill(context, tone)),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Expanded(
                      child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileNext(context).copyWith(color: c.textDark, height: 1.25)),
                    ),
                    Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: c.textMedium),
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

// ════════════════════════════════════════════════════════════════════════════
//  My grade's subjects and the next grade's
// ════════════════════════════════════════════════════════════════════════════

/// One study subject of a grade (home v2, round 7): a COURSE with `program_kind = 'subject'`. [name] is the course's
/// name, [subject] the school subject it teaches ('' when none), [mine] = I am enrolled (it is on my library shelf),
/// [progress] 0..100 when mine, [saved] = it is in "My library" without an enrolment.
class HomeLevelSubject {
  const HomeLevelSubject({
    required this.id,
    required this.name,
    this.subject = '',
    this.teacher = '',
    this.mine = false,
    this.progress,
    this.saved = false,
    this.price,
  });

  /// Drawn as a seal on the card's top-end corner; null unless the teacher turned the price on (D-2311).
  final HomeCardPrice? price;

  /// The course's id (the card opens its page).
  final int id;
  final String name, subject, teacher;
  final bool mine, saved;
  final double? progress;
}

/// A grade and its subjects.
class HomeLevel {
  const HomeLevel({required this.gradeId, required this.stageId, required this.name, required this.subjects});
  final int gradeId, stageId;
  final String name;
  final List<HomeLevelSubject> subjects;
}

/// /me/home's `grade_subjects`: my own grade and (when the ladder goes on) the next one.
class HomeLevels {
  const HomeLevels({required this.own, this.next, this.country});
  final HomeLevel own;
  final HomeLevel? next;
  final String? country;

  static HomeLevels? fromHome(Map<String, dynamic>? j) {
    if (j == null) return null;
    final ar = AppConfig.lang == 'ar';
    String str(Object? v) => v is String ? v.trim() : '';
    int num0(Object? v) => v is num ? v.toInt() : 0;
    String pick(Map m, String a, String e) {
      final x = str(m[a]), y = str(m[e]);
      return ar ? (x.isNotEmpty ? x : y) : (y.isNotEmpty ? y : x);
    }

    HomeLevelSubject? card(Object? x) {
      if (x is! Map || num0(x['id']) <= 0) return null;
      final subject = pick(x, 'subject_name_ar', 'subject_name_en');
      final name = pick(x, 'name_ar', 'name_en');
      if (name.isEmpty && subject.isEmpty) return null;
      final mine = x['mine'] == true;
      final p = x['progress'];
      return HomeLevelSubject(
        id: num0(x['id']),
        name: name.isNotEmpty ? name : subject,
        subject: subject == name ? '' : subject,
        teacher: str(x['teacher_name']),
        mine: mine,
        progress: mine && p is num ? p.toDouble().clamp(0, 100).toDouble() : null,
        saved: x['saved'] == true,
        price: mine ? null : HomeCardPrice.fromJson(x['price']),
      );
    }

    HomeLevel? level(Object? grade, Object? subjects) {
      if (grade is! Map || num0(grade['id']) <= 0) return null;
      return HomeLevel(
        gradeId: num0(grade['id']),
        stageId: num0(grade['stage_id']),
        name: pick(grade, 'name_ar', 'name_en'),
        subjects: [if (subjects is List) for (final x in subjects) ?card(x)],
      );
    }

    final own = level(j['grade'], j['subjects']);
    if (own == null) return null;
    final n = j['next'];
    final next = n is Map ? level(n['grade'], n['subjects']) : null;
    if (own.subjects.isEmpty && (next == null || next.subjects.isEmpty)) return null;
    final country = str(j['country']);
    return HomeLevels(own: own, next: next != null && next.subjects.isNotEmpty ? next : null, country: country.isEmpty ? null : country);
  }
}

/// "Study subjects" (home v2, round 7): the subject COURSES of my grade, small tinted cards in a sideways row, each
/// in its subject's colour, mine first with a tick and my progress. Under them the NEXT grade's in one warm colour
/// of their own, on a panel that says why they are here ("prepare early and excel"). A card opens the course's page.
/// "Courses" (HomeExploreGrid) is a separate section with a card style of its own.
class HomeLevelSubjects extends StatelessWidget {
  const HomeLevelSubjects({super.key, required this.levels, required this.onOpen});

  final HomeLevels levels;
  final void Function(HomeLevel level, HomeLevelSubject subject) onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final own = levels.own, next = levels.next;
    final warm = c.accent2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      _SectionHead(title: 'hv2_study_subjects'.tr),
      if (own.subjects.isNotEmpty) ...[
        if (own.name.isNotEmpty)
          Text('hv2_study_subjects_grade'.tr.replaceAll('{grade}', own.name),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.xs),
        _CardRow(gap: AppSpace.xs, children: [
          for (final x in own.subjects) _LevelCard(subject: x, ahead: false, onTap: () => onOpen(own, x)),
        ]),
      ],
      if (next != null) ...[
        const SizedBox(height: AppSpace.sm),
        Container(
          key: const ValueKey('home.levels.next'),
          padding: const EdgeInsets.all(AppSpace.xs),
          decoration: BoxDecoration(
            color: Color.alphaBlend(warm.withValues(alpha: .10), c.cardBg),
            borderRadius: BorderRadius.circular(AppRadius.card),
            border: Border.all(color: warm.withValues(alpha: .40)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: StuHome.catSeal,
                height: StuHome.catSeal,
                decoration: BoxDecoration(color: warm, shape: BoxShape.circle),
                child: Icon(Icons.rocket_launch_rounded, size: AppIconSize.md, color: appInkOnFill(context, warm)),
              ),
              const SizedBox(width: AppSpace.xs),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Semantics(
                    header: true,
                    child: Text('hv2_gs_next'.tr.replaceAll('{grade}', next.name),
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileTitle(context).copyWith(color: c.textDark)),
                  ),
                  Text('hv2_gs_next_hint'.tr, maxLines: 3, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: c.textMedium)),
                ]),
              ),
            ]),
            const SizedBox(height: AppSpace.xs),
            _CardRow(gap: AppSpace.xs, children: [
              for (final x in next.subjects) _LevelCard(subject: x, ahead: true, onTap: () => onOpen(next, x)),
            ]),
          ]),
        ),
      ],
    ]);
  }
}

/// One study subject: a small tinted card. A round seal with the subject's sign, the subject's name over the
/// course's name, then who teaches it; one I study wears a tick and my progress (a thin bar and the figure). My
/// grade's wear the subject's own colour; the next grade's ([ahead]) all wear the warm accent and a "Next" tab.
class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.subject, required this.ahead, required this.onTap});
  final HomeLevelSubject subject;
  final bool ahead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = subject.name;
    final key = subject.subject.isNotEmpty ? subject.subject : name;
    final s = c.kit.subject(courseToneKeyOf(courseSubjectKeyOf(key), seed: key));
    final fill = ahead ? c.accent2 : s.tone.color;
    final onFill = appInkOnFill(context, fill);
    final paper = ahead ? c.cardBg : s.tone.tint;
    final eyebrowInk = ahead ? c.textMedium : s.tone.ink;
    final progress = subject.mine ? (subject.progress ?? 0).clamp(0, 100).round() : null;
    final percent = progress == null ? '' : '${appDigits('$progress')}%';
    final tab = ahead ? 'hv2_gs_next_tag'.tr : '';
    const corner = Radius.circular(AppRadius.card);
    final label = [
      if (subject.subject.isNotEmpty) subject.subject,
      name,
      if (subject.teacher.isNotEmpty) subject.teacher,
      if (tab.isNotEmpty) tab,
      if (subject.mine) 'hv2_gs_mine'.tr,
      if (percent.isNotEmpty) '$percent ${'hv2_done_percent'.tr}',
      if (subject.saved && !subject.mine) 'hv2_saved'.tr,
    ].join(', ');
    return SizedBox(
      width: StuHome.subjectCardW,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          label: label,
          child: Material(
            color: paper,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(corner),
              side: BorderSide(color: ahead ? fill.withValues(alpha: .55) : s.tone.color.withValues(alpha: .22)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('home.level.${ahead ? 'next' : 'own'}.${subject.id}'),
              onTap: onTap,
              child: ExcludeSemantics(
                child: Stack(fit: StackFit.passthrough, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Container(
                        width: StuHome.levelSeal,
                        height: StuHome.levelSeal,
                        decoration: BoxDecoration(
                          color: fill,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: fill.withValues(alpha: .34), offset: const Offset(0, 4), blurRadius: 8, spreadRadius: -3)],
                        ),
                        child: Icon(subjectNameIcon(key), size: AppIconSize.md, color: onFill),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      if (subject.subject.isNotEmpty)
                        Text(subject.subject, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: eyebrowInk)),
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileNext(context).copyWith(color: c.textDark, height: 1.3)),
                      if (subject.teacher.isNotEmpty)
                        Text(subject.teacher, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: c.textMedium)),
                      if (progress != null) ...[
                        const Spacer(),
                        const SizedBox(height: AppSpace.xs),
                        Row(children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(StuHome.subjectBar),
                              child: Stack(children: [
                                Container(height: StuHome.subjectBar, color: s.tone.color.withValues(alpha: .22)),
                                FractionallySizedBox(
                                  widthFactor: progress / 100,
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Container(height: StuHome.subjectBar, color: s.tone.ink),
                                ),
                              ]),
                            ),
                          ),
                          const SizedBox(width: AppSpace.xs),
                          Text(percent, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: s.tone.ink)),
                        ]),
                      ],
                    ]),
                  ),
                  if (subject.price != null && !AppConfig.disableList.contains('course.price_on_home'))
                    PositionedDirectional(top: ahead ? AppSpace.lg : AppSpace.xs, end: AppSpace.xs, child: subject.price!.seal()),
                  if (ahead)
                    PositionedDirectional(
                      top: 0,
                      end: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
                        decoration: BoxDecoration(color: fill, borderRadius: const BorderRadiusDirectional.only(bottomStart: corner)),
                        child: Text(tab, maxLines: 1, style: StuHomeType.tag(context).copyWith(color: onFill)),
                      ),
                    )
                  else if (subject.mine)
                    PositionedDirectional(
                      top: AppSpace.xs,
                      end: AppSpace.xs,
                      child: Icon(Icons.check_circle_rounded, key: const ValueKey('home.level.mine'), size: AppIconSize.sm, color: s.tone.ink),
                    )
                  else if (subject.saved)
                    PositionedDirectional(
                      top: AppSpace.xs,
                      end: AppSpace.xs,
                      child: Icon(Icons.bookmark_rounded, size: AppIconSize.sm, color: s.tone.ink),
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
