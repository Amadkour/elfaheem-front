// lib/features/courses/course_space/subject_space_parts.dart
//
// The pieces of the student's subject page (SubjectProfile, S-B): the spiral book of the hero, the teacher's
// avatar, the live and next-class cards, one step of "مسارك في المادة" and the tool rows. Plain values only.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RendererBinding;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_identity.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/design/book/book_flip_view.dart' show BookStyle;
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart' show kCourseBookFeature;
import 'package:flutter_education_app/features/courses/course_space/course_space.dart' show CourseSpaceAction, CourseSpaceTopAction;
import 'package:flutter_education_app/utils/widget/parent_component.dart';

// ═════════════════════════════════════════════════════════════════════════════
// Sizes (the reference's book: 290 × 400; on the page it is half the page wide, at most AppHeroMetrics.bookMaxWide)
// ═════════════════════════════════════════════════════════════════════════════

const Size kSubjectBookWide = Size(290, 400);
const Size kSubjectBookPhone = Size(100, 138);
const Size kSubjectBookSheet = Size(160, 220);

/// The book's shape: width over height (290 × 400).
const double kSubjectBookAspect = 290 / 400;

/// The hero's text beside a wide open book keeps at least this width.
const double kSubjectBookInfoMin = 320;

/// A book [width] wide, in the book's shape.
Size subjectBookSize(double width) => Size(width, width / kSubjectBookAspect);

/// The closed book on a page [pageWidth] wide: half of it, never wider than [AppHeroMetrics.bookMaxWide].
Size subjectBookClosed(double pageWidth) => subjectBookSize(math.min(pageWidth / 2, AppHeroMetrics.bookMaxWide));

/// One page of the open spread: the closed size, smaller when two pages would not fit in [room].
Size subjectBookPage(Size closed, double room) =>
    subjectBookSize(math.max(kSubjectBookPhone.width, math.min(closed.width, room / 2)));

/// The coil's rings, the ribbon's width, the spread's gap.
const double _kRibbon = 14;
const double _kAvatarRing = 3;

/// The cover's corners (`.pf-cv-f`: 16 at the free edge, 6 at the spine), the step of each page under it
/// (`.pf-pg` box-shadow -2 2 / -4 4 / -6 6) and the coil's ring width (`.pf-coil i`: 26 × 13).
const double _kCoverRadius = 16;
const double _kSpineRadius = 6;
const double _kPageStep = 2;
const double _kCoilW = 26;

/// The bookmark page's ribbon (wider than the cover's: it carries the swallow tail).
const double _kBookmarkRibbon = 22;

/// A mouse must rest on the book this long before it opens (a pointer that only crosses it opens nothing).
const Duration kSubjectBookHoverIntent = Duration(milliseconds: 150);

/// On a touch screen the book must stay whole on screen this long before it opens (a fling past it opens nothing).
const Duration kSubjectBookViewIntent = Duration(milliseconds: 300);

/// Touch: the book opens once it is whole on screen and closes when less than this share of it is left (so a
/// small scroll while reading the open pages does not shut it).
const double kSubjectBookLeaveShare = .5;

/// The stage's depth and the closed book's lean (`.pf-stage` perspective 2200px; `.pf-book` rotateY(-20deg)
/// rotateX(5deg)).
const double _kStagePerspective = 2200;
const double _kBookLeanY = 20 * math.pi / 180;
const double _kBookLeanX = 5 * math.pi / 180;

// ═════════════════════════════════════════════════════════════════════════════
// Plain values
// ═════════════════════════════════════════════════════════════════════════════

/// The ring beside "٩ من ٢٤ درس" (`.l1-pr svg`).
const double kSubjectCountRing = 38;

enum SubjectStepKind { lesson, live, exam }

enum SubjectStepState { done, live, current, todo, locked }

/// One step of the path: a درس (recorded), a حصة (live) or an اختبار.
class SubjectStep {
  const SubjectStep({
    required this.id,
    required this.number,
    required this.title,
    required this.meta,
    this.kind = SubjectStepKind.lesson,
    this.state = SubjectStepState.todo,
    this.chip,
    this.onTap,
    this.onJoin,
    this.play = false,
  });

  /// A stable key ("s12", "e4").
  final String id;
  final int number;
  final String title, meta;
  final SubjectStepKind kind;
  final SubjectStepState state;

  /// A short word at the end (a day: "الخميس").
  final String? chip;
  final VoidCallback? onTap;

  /// A live step's "ادخل الحصة" (the lessons page draws it under the row).
  final VoidCallback? onJoin;

  /// A free preview to watch (the page before subscribing): the mint "شغّل" chip at the end.
  final bool play;
}

/// One fact on the open book's inside page (lessons, minutes a class, hours, rating). Never a student count.
class SubjectFact {
  const SubjectFact({required this.icon, required this.value, required this.label, this.accent = AppAccent.sun});

  final IconData icon;
  final String value, label;
  final AppAccent accent;
}

/// A row of the tools card ("اسأل المساعد الذكي", "دفتر المادة" …).
class SubjectTool {
  const SubjectTool({required this.icon, required this.label, required this.onTap, this.note, this.accent, this.warm = false, this.featureKey});

  final IconData icon;
  final String label;
  final String? note;
  final VoidCallback onTap;
  final AppAccent? accent;

  /// The brand's warm tone instead of an [accent] (the notebook, the recordings).
  final bool warm;
  final String? featureKey;
}

/// Where the student is in the course, for the book's bookmark page (V5 B2).
enum SubjectBookmarkState { start, resume, review }

/// The bookmark page of the open book: the last thing done, the next step and its one button. Plain values; the
/// subject page fills it from `GET /courses/{id}/bookmark`.
class SubjectBookmark {
  const SubjectBookmark({
    required this.state,
    this.lastTitle,
    this.lastAt,
    this.nextTitle,
    this.onContinue,
    this.streakDays = 0,
    this.lastActivityAt,
    this.onCertificate,
  });

  final SubjectBookmarkState state;

  /// The last lesson or activity finished, and when (UTC).
  final String? lastTitle;
  final DateTime? lastAt;

  /// The next step's title.
  final String? nextTitle;

  /// "ابدأ من هنا" / "كمّل" / "مراجعة": opens the step. Null hides the button.
  final VoidCallback? onContinue;
  final int streakDays;
  final DateTime? lastActivityAt;

  /// The course's certificate (state review, issued). Null hides the button.
  final VoidCallback? onCertificate;
}

/// "٣ أيام متتالية", "يوم واحد".
String sbStreak(int n) => appDigits(countText(n,
    ar1: 'يوم متتالٍ', ar2: 'يومان متتاليان', arFew: '{n} أيام متتالية', arMany: '{n} يومًا متتاليًا',
    en1: '1 day in a row', en: '{n} days in a row'));

String sbDigits(Object n) => appDigits('$n');

String sbFill(String key, Map<String, Object> values) {
  var s = key.tr;
  values.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
  return s;
}

/// "٥ دقايق", "دقيقة", "دقيقتين".
String sbMinutes(int n) => appDigits(countText(n,
    ar1: 'دقيقة', ar2: 'دقيقتين', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes'));

/// "١٠ أسئلة", "سؤال".
String sbQuestions(int n) => appDigits(countText(n,
    ar1: 'سؤال', ar2: 'سؤالين', arFew: '{n} أسئلة', arMany: '{n} سؤال', en1: '1 question', en: '{n} questions'));

/// "٢٤ درس".
String sbLessons(int n) => appDigits(countText(n,
    ar1: 'درس', ar2: 'درسين', arFew: '{n} دروس', arMany: '{n} درس', en1: '1 lesson', en: '{n} lessons'));

// ═════════════════════════════════════════════════════════════════════════════
// Avatar
// ═════════════════════════════════════════════════════════════════════════════

/// The teacher's round avatar: the photo when there is one, else the initial on the area's button gradient.
class SubjectAvatar extends StatelessWidget {
  const SubjectAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = AppDashSize.ringSm,
    this.ring,
    this.gap = true,
  });

  final String name;
  final String? imageUrl;
  final double size;

  /// A ring around it (the live card's coral ring, the hero's glass ring).
  final Color? ring;

  /// A paper gap between the face and [ring] (the live card's `0 0 0 3px #fff, 0 0 0 5px live`); false: the ring
  /// hugs the face (the hero's `0 0 0 3px` glass ring).
  final bool gap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final initial = sbInitial(name);
    final url = imageUrl ?? '';
    Widget face = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: set.button,
        image: url.startsWith('http') ? DecorationImage(image: NetworkImage(url), fit: BoxFit.cover) : null,
      ),
      child: url.startsWith('http')
          ? null
          : Text(initial, style: AppType.section(context).copyWith(color: set.btnFg, fontSize: size * .4, height: 1)),
    );
    if (ring != null && !gap) {
      face = Container(
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring!, width: _kAvatarRing)),
        child: face,
      );
    } else if (ring != null) {
      face = Container(
        padding: const EdgeInsets.all(_kAvatarRing),
        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring!, width: AppBorder.focus), color: c.cardBg),
        child: face,
      );
    }
    return ExcludeSemantics(child: face);
  }
}

/// The first letter of a name, skipping a title ("أ. ماجد" → "م", "Mr Majed" → "M").
String sbInitial(String name) {
  final n = name.withoutTitle;
  return n.isEmpty ? '' : n.characters.first.toUpperCase();
}

// ═════════════════════════════════════════════════════════════════════════════
// The spiral book
// ═════════════════════════════════════════════════════════════════════════════

/// One face of the book, for the stage that turns the cover on its spine (D-1929).
enum SubjectBookFace { cover, inside, back }

/// The subject's book: a cover in the subject's colour with a gold ribbon and a coil on the spine (the start edge).
/// [open] shows the spread: the inside page (the facts and the schedule note) at the spine, the cover's back (the
/// progress ring and the first lessons) beside it.
class SubjectBook extends StatelessWidget {
  const SubjectBook({
    super.key,
    required this.title,
    required this.subject,
    this.grade,
    this.teacher,
    this.facts = const [],
    this.note,
    this.progress,
    this.progressLabel,
    this.toc = const [],
    this.open = false,
    this.size = kSubjectBookWide,
    this.showOpenChip = true,
    this.face,
    this.imageUrl,
    this.image,
    this.bookmark,
    this.maxFacts = 4,
  });

  /// How many facts the inside page holds: 4 (2 × 2, the student's book) or up to 6 (2 × 3, the staff's book of
  /// the course's figures, CP1).
  final int maxFacts;

  /// The course's picture: with it (even empty: the subject's plate stands in) the cover's back is the picture
  /// page — picture, title, progress ring. Null keeps the first lessons there.
  final String? imageUrl;

  /// A picture already in hand; wins over [imageUrl].
  final ImageProvider? image;

  /// Set: the inside page is the bookmark page (kill switch `course.book`), else the facts.
  final SubjectBookmark? bookmark;

  /// Set: only that face, at [size] (the stage draws the three and turns the cover).
  final SubjectBookFace? face;

  final String title;

  /// The server's subject (slug or name): the cover's colour (`subjectColors`).
  final String? subject;
  final String? grade, teacher;
  final List<SubjectFact> facts;
  final String? note;
  final double? progress;
  final String? progressLabel;
  final List<String> toc;
  final bool open;
  final Size size;
  final bool showOpenChip;

  bool get _small => size.width < kSubjectBookSheet.width;

  /// The open pages' padding: tight on a small page, a step roomier on a phone's page, full from the wide size.
  double get _pagePad => _small ? AppSpace.xs : (size.width < kSubjectBookWide.width ? AppSpace.sm : AppSpace.lg);

  Widget _inside() {
    final mark = bookmark;
    if (mark == null || AppConfig.disableList.contains(kCourseBookFeature)) {
      return _InsidePage(facts: facts, note: note, small: _small, pad: _pagePad, max: maxFacts);
    }
    return ParentComponent(featureKey: kCourseBookFeature, child: _BookmarkPage(mark: mark, small: _small, pad: _pagePad));
  }

  Widget _back() => image == null && imageUrl == null
      ? _CoverBack(progress: progress, label: progressLabel, toc: toc, small: _small, pad: _pagePad)
      : _PictureBack(
          title: title,
          subject: subject,
          imageUrl: imageUrl,
          image: image,
          progress: progress,
          label: progressLabel,
          small: _small,
          pad: _pagePad,
        );

  @override
  Widget build(BuildContext context) {
    switch (face) {
      case SubjectBookFace.inside:
        return SizedBox.fromSize(size: size, child: _inside());
      case SubjectBookFace.back:
        return SizedBox.fromSize(size: size, child: _back());
      case SubjectBookFace.cover:
        return SizedBox.fromSize(
          size: size,
          child: _Cover(title: title, subject: subject, grade: grade, teacher: teacher, small: _small, showOpenChip: showOpenChip),
        );
      case null:
        break;
    }
    final motion = AppMotion.of(context);
    final spread = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.fromSize(size: size, child: _inside()),
        SizedBox.fromSize(size: size, child: _back()),
      ],
    );
    final cover = SizedBox.fromSize(
      size: size,
      child: _Cover(
        title: title,
        subject: subject,
        grade: grade,
        teacher: teacher,
        small: _small,
        showOpenChip: showOpenChip,
      ),
    );
    return AnimatedSwitcher(
      duration: motion.slow,
      switchInCurve: AppEase.out,
      switchOutCurve: AppEase.out,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween<double>(begin: .94, end: 1).animate(a), child: child),
      ),
      child: KeyedSubtree(key: ValueKey(open), child: open ? spread : cover),
    );
  }
}

/// The cover (`.pf-cv-f`): the subject's colour with fine diagonal lines and a shade in the corner, a soft light
/// edge, the pages peeking out under it at the free edge and the foot (`.pf-pg`), the gold ribbon at the free edge
/// and the coil on the spine (the start edge). Drawn at the reference size (290 wide) and scaled; a [small] book
/// (the enrolled phone's 100 px book beside the title, `.pf.cmp`) keeps only the kicker and the title.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.title,
    required this.subject,
    required this.small,
    required this.showOpenChip,
    this.grade,
    this.teacher,
  });

  final String title;
  final String? subject, grade, teacher;
  final bool small, showOpenChip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = subjectColors(context, subject);
    final tone = s.tone;
    final light = Color.lerp(tone.color, c.onHero, .28)!;
    final dark = Color.lerp(tone.color, c.kit.deep, .22)!;
    final fg = s.fg;
    final paper = BookStyle.of(context);
    final sun = c.kit.accent(AppAccent.sun).color;
    // `.pf-cv-f` border-radius 16 6 6 16: the free edge round, the spine edge tight
    final radius = BorderRadiusDirectional.horizontal(
      start: Radius.circular(small ? AppSpace.xxs : _kSpineRadius),
      end: Radius.circular(small ? AppRadius.chip : _kCoverRadius),
    );
    final shade = c.heroShade;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        // the pages under the cover: three sheets stepping out at the free edge and the foot, the book's shadow
        for (var i = 3; i >= 1; i--)
          PositionedDirectional(
            start: 0,
            top: 0,
            end: -_kPageStep * i,
            bottom: -_kPageStep * i,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color.lerp(paper.paper, paper.ink, .04 + .04 * i),
                borderRadius: radius,
                boxShadow: i == 3
                    ? [
                        BoxShadow(
                          color: shade.withValues(alpha: .55),
                          offset: Offset(0, small ? AppSpace.sm : AppSpace.xl - AppSpace.hair),
                          blurRadius: small ? AppSpace.md : AppSpace.xxl - AppSpace.xs,
                          spreadRadius: small ? -AppSpace.xs : -AppSpace.sm,
                        ),
                      ]
                    : null,
              ),
            ),
          ),
        Positioned.fill(
          child: ClipRRect(
            borderRadius: radius,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                  colors: [light, tone.color, dark],
                  stops: const [0, .55, 1],
                ),
              ),
              child: CustomPaint(
                // the corner shade and the fine lines (`.pf-cv-f::before`)
                painter: _CoverGrain(lines: c.onHero.withValues(alpha: .07), shade: shade.withValues(alpha: .28)),
                foregroundPainter: _CoverEdge(color: c.onHero.withValues(alpha: .35), radius: radius.resolve(Directionality.of(context))),
                child: Padding(
                  // `.pf-cv-f` padding 24 40 22 22: the coil's room at the spine
                  padding: small
                      ? const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.xs, AppSpace.sm)
                      : const EdgeInsetsDirectional.fromSTEB(AppSpace.xxl - AppSpace.xs, AppSpace.lg, AppSpace.ml + AppSpace.hair, AppSpace.ml + AppSpace.hair),
                  child: small ? _smallFace(context, fg, sun) : _face(context, fg, sun, tone),
                ),
              ),
            ),
          ),
        ),
        // the ribbon at the free edge (`.pf-ribbon`: 18 × 64, 26 in, over the top edge)
        PositionedDirectional(
          end: small ? AppSpace.sm - AppSpace.hair : AppSpace.lg + AppSpace.hair,
          top: -AppSpace.xxs,
          child: ClipPath(
            clipper: const _SwallowTail(),
            child: Container(
              width: small ? _kRibbon * .65 : _kRibbon + AppSpace.xxs,
              height: small ? AppSpace.lg + AppSpace.xxs : AppSpace.xxxl,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  Color.lerp(sun, c.kit.warm, .35)!,
                  Color.lerp(sun, c.onHero, .4)!,
                  Color.lerp(sun, c.kit.warm, .35)!,
                ]),
              ),
            ),
          ),
        ),
        // the coil on the spine, its rings half over the edge (`.pf-coil`)
        PositionedDirectional(
          start: small ? -AppSpace.xxs - AppSpace.hair : -_kCoilW / 2,
          top: small ? AppSpace.xxs + AppSpace.hair : AppSpace.sm + AppSpace.hair,
          bottom: small ? AppSpace.xxs + AppSpace.hair : AppSpace.sm + AppSpace.hair,
          child: _Coil(small: small),
        ),
      ],
    );
  }

  /// `.pf.cmp`: the kicker and the title at the foot.
  Widget _smallFace(BuildContext context, Color fg, Color sun) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Spacer(),
          Text('sb_subj_kicker'.tr,
              maxLines: 1,
              style: AppType.overline(context).copyWith(color: Color.lerp(sun, context.colors.onHero, .75), fontWeight: FontWeight.w700, fontSize: 9.5, letterSpacing: 0)),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppType.label(context).copyWith(color: fg, fontWeight: FontWeight.w700, fontSize: 14, height: 1.3),
          ),
        ],
      );

  /// The full cover: the brand, then at the foot the kicker, the title, the grade and the teacher with "افتحه".
  Widget _face(BuildContext context, Color fg, Color sun, KitTone tone) {
    final cc = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _CoverBrand(),
        const Spacer(),
        Text('sb_subj_kicker'.tr,
            maxLines: 1,
            style: AppType.label(context).copyWith(color: Color.lerp(sun, cc.onHero, .75), fontWeight: FontWeight.w700)),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.display(context).copyWith(
            color: fg,
            fontWeight: FontWeight.w700,
            height: 1.35,
            shadows: [Shadow(color: cc.heroShade.withValues(alpha: .3), offset: const Offset(0, AppSpace.hair), blurRadius: AppSpace.sm - AppSpace.hair)],
          ),
        ),
        if (grade != null && grade!.isNotEmpty)
          Text(grade!, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppType.body(context).copyWith(color: fg.withValues(alpha: .9), fontSize: 13.5)),
        const SizedBox(height: AppSpace.xs),
        DecoratedBox(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: fg.withValues(alpha: .35)))),
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.sm),
            child: Row(
              children: [
                Expanded(
                  child: Text(teacher ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: fg, fontWeight: FontWeight.w700)),
                ),
                if (showOpenChip)
                  Container(
                    height: AppSpace.xl - AppSpace.xxs,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm - AppBorder.hairline),
                    decoration: BoxDecoration(color: cc.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('sb_subj_open'.tr,
                          style: AppType.overline(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700, fontSize: 12, letterSpacing: 0)),
                      const SizedBox(width: AppSpace.xxs),
                      Icon(Icons.chevron_right_rounded, size: AppIconSize.xs, color: tone.ink),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

}

/// The cover's brand line (`.pf-brand`): the app mark in white and the app's name.
class _CoverBrand extends StatelessWidget {
  const _CoverBrand();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final name = AppIdentity.instance.name.isNotEmpty ? AppIdentity.instance.name : 'NextBrain';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      ExcludeSemantics(
        child: Image.asset(
          'assets/images/logo_mark_on_dark.png',
          width: AppIconSize.md + AppSpace.hair,
          height: AppIconSize.md + AppSpace.hair,
          fit: BoxFit.contain,
          errorBuilder: (context, _, _) => Icon(Icons.menu_book_rounded, size: AppIconSize.sm, color: c.onHero),
        ),
      ),
      const SizedBox(width: AppSpace.xs - 1),
      Flexible(
        child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: AppType.label(context).copyWith(color: c.onHero.withValues(alpha: .95), fontWeight: FontWeight.w700)),
      ),
    ]);
  }
}

/// `.pf-cv-f::before`: a shade in the corner at the free edge's foot and lines at 135° (2 px every 14 px).
class _CoverGrain extends CustomPainter {
  const _CoverGrain({required this.lines, required this.shade});

  final Color lines, shade;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.bottomLeft,
          radius: 1.1,
          colors: [shade, shade.withValues(alpha: 0)],
          stops: const [0, .6],
        ).createShader(r),
    );
    final p = Paint()
      ..color = lines
      ..strokeWidth = AppSpace.hair;
    // lines x + y = k, 14 px apart along the 135° normal
    const step = 14 * math.sqrt2;
    for (var k = 0.0; k < size.width + size.height; k += step) {
      canvas.drawLine(Offset(k, 0), Offset(0, k), p);
    }
  }

  @override
  bool shouldRepaint(_CoverGrain old) => old.lines != lines || old.shade != shade;
}

/// `box-shadow: 0 0 0 2px rgba(255,255,255,.35) inset`: a light line just inside the cover's edge.
class _CoverEdge extends CustomPainter {
  const _CoverEdge({required this.color, required this.radius});

  final Color color;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rr = radius.toRRect(Offset.zero & size).deflate(AppSpace.hair / 2);
    canvas.drawRRect(rr, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSpace.hair
      ..color = color);
  }

  @override
  bool shouldRepaint(_CoverEdge old) => old.color != color || old.radius != radius;
}

/// The coil (`.pf-coil`): metal rings half over the spine, each through a punched hole.
class _Coil extends StatelessWidget {
  const _Coil({required this.small});

  final bool small;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // `.pf-coil i`: 26 × 13 rings with a 3 px band, light at the top, steel at the foot (12 × 6 on the small book)
    final w = small ? AppSpace.sm : _kCoilW;
    final h = small ? AppSpace.xs - AppSpace.hair : _kCoilW / 2;
    final band = small ? AppBorder.strong : AppBorder.focus;
    final steel = Color.lerp(c.kit.line, c.textMedium, .45)!;
    final hole = c.kit.deep.withValues(alpha: .55);
    return LayoutBuilder(builder: (context, box) {
      final n = small ? (box.maxHeight / (h * 2.1)).floor().clamp(3, 14) : 14;
      return SizedBox(
        width: w,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (var i = 0; i < n; i++)
              SizedBox(
                width: w,
                height: h,
                child: Stack(alignment: Alignment.center, children: [
                  // the punched hole under the ring (`.pf-coil::before`)
                  if (!small)
                    Container(
                      width: AppSpace.xs - AppSpace.hair,
                      height: h * .55,
                      decoration: BoxDecoration(color: hole, borderRadius: BorderRadius.circular(AppSpace.hair)),
                    ),
                  CustomPaint(size: Size(w, h), painter: _CoilRing(band: band, top: c.inputBg, foot: steel, shadow: c.heroShade)),
                ]),
              ),
          ],
        ),
      );
    });
  }
}

/// One ring of the coil: a rounded band with a light-to-steel gradient and a small drop shadow.
class _CoilRing extends CustomPainter {
  const _CoilRing({required this.band, required this.top, required this.foot, required this.shadow});

  final double band;
  final Color top, foot, shadow;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(r.deflate(band / 2), const Radius.circular(AppRadius.pill));
    canvas.drawRRect(
      rr.shift(const Offset(0, 1.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band
        ..color = shadow.withValues(alpha: .3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, foot]).createShader(r),
    );
  }

  @override
  bool shouldRepaint(_CoilRing old) => old.band != band || old.top != top || old.foot != foot || old.shadow != shadow;
}

/// The ruled inside page: the facts (2 × 2) and the schedule note.
class _InsidePage extends StatelessWidget {
  const _InsidePage({required this.facts, required this.note, required this.small, required this.pad, this.max = 4});

  final List<SubjectFact> facts;
  final String? note;
  final bool small;
  final double pad;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: c.kit.warmTone.tint,
        borderRadius: const BorderRadiusDirectional.horizontal(
          start: Radius.circular(AppSpace.xxs),
          end: Radius.circular(AppRadius.tile),
        ),
        boxShadow: AppShadow.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: facts.length > 4 && max > 4
                ? _rows(math.min(facts.length, max))
                : GridView.count(
                    crossAxisCount: 2,
                    mainAxisSpacing: small ? AppSpace.xxs : AppSpace.xs,
                    crossAxisSpacing: small ? AppSpace.xxs : AppSpace.xs,
                    physics: const NeverScrollableScrollPhysics(),
                    childAspectRatio: small ? .95 : 1,
                    children: [
                      for (final (i, f) in facts.take(4).indexed)
                        AppPop(delay: Duration(milliseconds: 100 * i), child: _FactTile(fact: f, small: small)),
                    ],
                  ),
          ),
          if (note != null && note!.isNotEmpty) ...[
            SizedBox(height: small ? AppSpace.xxs : AppSpace.xs),
            Text(note!, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
          ],
        ],
      ),
    );
  }
}

extension on _InsidePage {
  /// More than four facts: two columns, the rows sharing the page's height.
  Widget _rows(int n) {
    final gap = small ? AppSpace.xxs : AppSpace.xs;
    final shown = facts.take(n).toList();
    final rows = (n + 1) ~/ 2;
    return Column(children: [
      for (var r = 0; r < rows; r++) ...[
        if (r > 0) SizedBox(height: gap),
        Expanded(
          child: Row(children: [
            for (var k = 0; k < 2; k++) ...[
              if (k > 0) SizedBox(width: gap),
              Expanded(
                child: r * 2 + k < shown.length
                    ? AppPop(
                        delay: Duration(milliseconds: 100 * (r * 2 + k)),
                        child: _FactTile(fact: shown[r * 2 + k], small: small),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ]),
        ),
      ],
    ]);
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({required this.fact, required this.small});

  final SubjectFact fact;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final tone = context.colors.kit.accent(fact.accent);
    return Container(
      padding: EdgeInsets.all(small ? AppSpace.xxs : AppSpace.sm),
      decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
      // a fixed-shape tile: large text scales the content down instead of spilling out
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(width: box.maxWidth, child: _content(context, tone)),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, KitTone tone) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(fact.icon, size: small ? AppIconSize.xs : AppIconSize.sm, color: tone.ink),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(appDigits(fact.value),
                style: (small ? AppType.figure(context) : AppType.figureLarge(context)).copyWith(color: tone.ink)),
          ),
          Text(fact.label, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
        ],
      );
}

/// The cover's back: the progress ring and the first lessons.
class _CoverBack extends StatelessWidget {
  const _CoverBack({required this.progress, required this.label, required this.toc, required this.small, required this.pad});

  final double? progress;
  final String? label;
  final List<String> toc;
  final bool small;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: set.tint,
        borderRadius: const BorderRadiusDirectional.horizontal(
          start: Radius.circular(AppRadius.tile),
          end: Radius.circular(AppSpace.xxs),
        ),
        boxShadow: AppShadow.card(context),
      ),
      // a fixed-shape page: large text scales the content down instead of spilling out
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: box.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (progress != null)
                  Row(children: [
                    AppProgressRing(value: progress!, size: small ? AppDashSize.ringSm : AppDashSize.disc),
                    const SizedBox(width: AppSpace.xs),
                    if (label != null)
                      Expanded(
                        child: Text(label!, maxLines: 3, overflow: TextOverflow.ellipsis,
                            style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                      ),
                  ]),
                SizedBox(height: small ? AppSpace.xs : AppSpace.md),
                for (final (i, t) in toc.take(small ? 2 : 4).indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.xs),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${sbDigits(i + 1)}. ', style: AppType.label(context).copyWith(color: set.ink, fontWeight: FontWeight.w600)),
                        Expanded(
                          child: Text(t, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The page's size on screen over the size it is drawn at (the stage draws a face at the reference size and scales it
/// down on a small book). A button on a page divides its touch size by it, so it is still a full target under a
/// finger.
class SubjectBookScale extends InheritedWidget {
  const SubjectBookScale({super.key, required this.scale, required super.child});

  final double scale;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SubjectBookScale>()?.scale ?? 1;

  @override
  bool updateShouldNotify(SubjectBookScale old) => old.scale != scale;
}

/// The course's picture on a page: the picture over the subject's plate (which stays when there is no picture, or
/// it fails to load).
class _BookPicture extends StatelessWidget {
  const _BookPicture({required this.subject, this.imageUrl, this.image});

  final String? subject, imageUrl;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = subjectColors(context, subject);
    final plate = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [Color.lerp(s.tone.color, c.onHero, .28)!, s.tone.color],
        ),
      ),
      child: Center(child: Icon(Icons.auto_stories_rounded, size: AppIconSize.hero, color: s.fg)),
    );
    final url = imageUrl ?? '';
    final provider = image ?? (url.startsWith('http') ? NetworkImage(url) : null);
    if (provider == null) return plate;
    return Stack(fit: StackFit.expand, children: [
      plate,
      Image(
        image: provider,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
        frameBuilder: (context, child, frame, sync) => sync
            ? child
            : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: AppMotion.of(context).slow, child: child),
      ),
    ]);
  }
}

/// The cover's back as the picture page (V5 B2): the course's picture, its title and the progress ring.
class _PictureBack extends StatelessWidget {
  const _PictureBack({
    required this.title,
    required this.subject,
    required this.imageUrl,
    required this.image,
    required this.progress,
    required this.label,
    required this.small,
    required this.pad,
  });

  final String title;
  final String? subject, imageUrl, label;
  final ImageProvider? image;
  final double? progress;
  final bool small;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: set.tint,
        borderRadius: const BorderRadiusDirectional.horizontal(
          start: Radius.circular(AppRadius.tile),
          end: Radius.circular(AppSpace.xxs),
        ),
        boxShadow: AppShadow.card(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.tile),
              child: _BookPicture(subject: subject, imageUrl: imageUrl, image: image),
            ),
          ),
          SizedBox(height: small ? AppSpace.xxs : AppSpace.sm),
          Row(children: [
            if (progress != null) ...[
              AppProgressRing(value: progress!, size: small ? AppDashSize.ringSm : AppDashSize.disc),
              const SizedBox(width: AppSpace.xs),
            ],
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, maxLines: small ? 1 : 2, overflow: TextOverflow.ellipsis,
                      style: (small ? AppType.label(context) : AppType.section(context))
                          .copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                  if (!small && label != null)
                    Text(label!, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ]),
        ],
      ),
    );
  }
}

/// The bookmark page (V5 B2), where the facts were: a ribbon, the last thing done and its date, the next step with
/// its one button ("ابدأ من هنا" / "كمّل" / "مراجعة", and the certificate once it is issued), the streak and the
/// last day of activity.
class _BookmarkPage extends StatelessWidget {
  const _BookmarkPage({required this.mark, required this.small, required this.pad});

  final SubjectBookmark mark;
  final bool small;
  final double pad;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final warm = c.kit.warmTone;
    final touch = AppTouch.min / SubjectBookScale.of(context);
    final start = mark.state == SubjectBookmarkState.start;
    final review = mark.state == SubjectBookmarkState.review;
    final kicker = AppType.label(context).copyWith(color: warm.ink, fontWeight: FontWeight.w600);
    final title = (small ? AppType.label(context) : AppType.section(context))
        .copyWith(color: c.textDark, fontWeight: FontWeight.w600);
    final last = mark.lastTitle ?? '';
    final next = mark.nextTitle ?? '';
    final action = (start ? 'v5_book_start' : review ? 'v5_book_review' : 'v5_book_continue').tr;
    final ribbon = small ? _kBookmarkRibbon / 2 : _kBookmarkRibbon;
    final texts = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text((start ? 'v5_book_start_note' : review ? 'v5_book_done_all' : 'v5_book_last_done').tr, style: kicker),
        if (last.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(last, maxLines: 2, overflow: TextOverflow.ellipsis, style: title),
          if (mark.lastAt != null) Text(AppTime.date(mark.lastAt!), style: AppType.meta(context)),
        ],
        if (next.isNotEmpty) ...[
          SizedBox(height: small ? AppSpace.xs : AppSpace.md),
          Text('v5_book_next'.tr, style: kicker),
          const SizedBox(height: AppSpace.xxs),
          Text(next, maxLines: 2, overflow: TextOverflow.ellipsis, style: title),
        ],
      ],
    );
    final foot = <(IconData, String)>[
      if (mark.streakDays > 0) (Icons.local_fire_department_rounded, sbStreak(mark.streakDays)),
      if (mark.lastActivityAt != null)
        (Icons.event_available_rounded, sbFill('v5_book_last_activity', {'date': AppTime.date(mark.lastActivityAt!)})),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: warm.tint,
        borderRadius: const BorderRadiusDirectional.horizontal(
          start: Radius.circular(AppSpace.xxs),
          end: Radius.circular(AppRadius.tile),
        ),
        boxShadow: AppShadow.card(context),
      ),
      child: Stack(children: [
        PositionedDirectional(
          end: pad,
          top: 0,
          child: ExcludeSemantics(
            child: ClipPath(
              clipper: const _SwallowTail(),
              child: Container(
                width: ribbon,
                height: small ? AppSpace.lg : AppSpace.xxl + AppSpace.xs,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.kit.warmOnDark, c.kit.warm],
                  ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.all(pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // a fixed-shape page: large text scales the lines down instead of spilling out
              Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(end: ribbon + AppSpace.xs),
                  child: LayoutBuilder(
                    builder: (context, box) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.topStart,
                      child: SizedBox(width: box.maxWidth, child: texts),
                    ),
                  ),
                ),
              ),
              if (mark.onContinue != null || mark.onCertificate != null) ...[
                const SizedBox(height: AppSpace.xs),
                Row(children: [
                  if (mark.onContinue != null)
                    Expanded(
                      child: _BookButton(
                        key: const ValueKey('book_continue'),
                        label: action,
                        hint: next.isEmpty ? action : sbFill('v5_book_step_hint', {'action': action, 'title': next}),
                        icon: review ? Icons.replay_rounded : Icons.arrow_forward_rounded,
                        onTap: mark.onContinue!,
                        minHeight: touch,
                      ),
                    ),
                  if (mark.onContinue != null && mark.onCertificate != null) const SizedBox(width: AppSpace.xs),
                  if (mark.onCertificate != null)
                    Expanded(
                      child: _BookButton(
                        key: const ValueKey('book_certificate'),
                        label: 'v5_book_certificate'.tr,
                        icon: Icons.workspace_premium_rounded,
                        onTap: mark.onCertificate!,
                        minHeight: touch,
                        filled: false,
                      ),
                    ),
                ]),
              ],
              if (foot.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (icon, text) in foot)
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(icon, size: AppIconSize.sm, color: warm.ink),
                          const SizedBox(width: AppSpace.xxs),
                          Text(text, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
                        ]),
                    ],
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

/// A ribbon's end: a V cut into the bottom.
class _SwallowTail extends CustomClipper<Path> {
  const _SwallowTail();

  @override
  Path getClip(Size size) => Path()
    ..lineTo(size.width, 0)
    ..lineTo(size.width, size.height)
    ..lineTo(size.width / 2, size.height - size.width / 2)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(_SwallowTail old) => false;
}

/// A button on a page of the book: the area's button colours ([filled]) or an outline, at least [minHeight] tall
/// (the page's touch size, see [SubjectBookScale]).
class _BookButton extends StatelessWidget {
  const _BookButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.minHeight,
    this.hint,
    this.icon,
    this.filled = true,
  });

  final String label;
  final String? hint;
  final IconData? icon;
  final VoidCallback onTap;
  final double minHeight;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final fg = filled ? set.btnFg : set.ink;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: hint ?? label,
      excludeSemantics: true,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            gradient: filled ? set.button : null,
            color: filled ? null : c.cardBg,
            border: filled ? null : Border.all(color: set.ink, width: AppBorder.strong),
            borderRadius: radius,
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: minHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[Icon(icon, size: AppIconSize.md, color: fg), const SizedBox(width: AppSpace.xxs)],
                      Text(label, style: AppType.section(context).copyWith(color: fg, fontWeight: FontWeight.w600)),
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

/// The book where it sits on the hero, opening like a real one (the owner, D-1929): the cover turns on its spine in
/// 3D. The inside page shows where the book lies, and the cover's back lands flat on the other side of the spine,
/// over whatever is there (the stage keeps the closed book's size, so nothing around it moves). The spine is the
/// book's start edge, so the cover swings toward the page's start (Arabic: the book on the left opens to the right).
/// Under Reduce motion the turn is instant.
///
/// What opens it: a tap ([onToggle]; [open] is "held open by a tap"), and with [auto] (V5 B2) the book itself —
///   * a mouse resting on it for [kSubjectBookHoverIntent] opens it, leaving the open spread closes it; a click
///     while it is open under the mouse pins it open, a click on a pinned book closes it;
///   * on a phone or tablet with no mouse, the book opens once it has been whole on screen for
///     [kSubjectBookViewIntent] (read from the enclosing Scrollable) and closes when less than
///     [kSubjectBookLeaveShare] of it is left; a tap closes it, and it stays closed until it has left the screen.
/// The pill under it always says what a tap does. [book] draws one face at a size; [closed] is the book's size.
class SubjectBookStage extends StatefulWidget {
  const SubjectBookStage({
    super.key,
    required this.open,
    required this.onToggle,
    required this.closed,
    required this.book,
    this.auto = false,
    this.hint = true,
    this.tilt = true,
    this.opensToEnd = false,
    this.followScroll = true,
    this.semanticsLabel,
    this.onShownChanged,
  });

  /// Told (after the frame) each time the book starts to open or to close, by hand or by itself: the staff hero
  /// makes room for the spread with it (CP1).
  final ValueChanged<bool>? onShownChanged;

  /// Without the [hint]: the stage is still two books wide, the closed book at its start, and the open spread
  /// fills it toward the end (the staff hero's book, CP1: it opens over the text beside it, never off the page).
  final bool opensToEnd;

  /// With [auto]: a touch screen opens the book while it is whole on screen. Off: only a resting mouse opens it.
  final bool followScroll;

  /// Read before what a tap does (the staff book reads its figures).
  final String? semanticsLabel;

  /// The glass pill under the book and the gold glow behind it (`.pf-hint`, `.pf-halo`); off on the enrolled
  /// phone's small book (`.pf.cmp`).
  final bool hint;

  /// The closed book leans back (`.pf-book`: rotateY(-20deg) rotateX(5deg)) and stands square as it opens.
  final bool tilt;

  /// Held open by a tap.
  final bool open;
  final VoidCallback onToggle;
  final Size closed;
  final Widget Function(SubjectBookFace face, Size size) book;

  /// The book also opens by itself: under a resting mouse, or while whole on a touch screen.
  final bool auto;

  @override
  State<SubjectBookStage> createState() => _SubjectBookStageState();
}

class _SubjectBookStageState extends State<SubjectBookStage> with SingleTickerProviderStateMixin {
  late final AnimationController _turn = AnimationController(vsync: this, value: widget.open ? 1 : 0);
  final GlobalKey _bookKey = GlobalKey();

  /// A mouse rests on the open spread · the book is whole on a touch screen · closed by hand while one of the two
  /// still holds (it may open by itself again only after the mouse / the book has left).
  bool _hover = false, _inView = false, _snooze = false;

  /// What is drawn: open or closed.
  late bool _shown = widget.open;
  bool _watching = false;
  Timer? _hoverTimer, _viewTimer;
  ScrollableState? _scrollable;
  ScrollPosition? _position;

  bool get _wanted => widget.open || (widget.auto && !_snooze && (_hover || _inView));

  /// A phone or tablet with no mouse plugged in: there the book follows the scroll.
  static bool get _touchFirst =>
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.fuchsia) &&
      !RendererBinding.instance.mouseTracker.mouseIsConnected;

  @override
  void initState() {
    super.initState();
    RendererBinding.instance.mouseTracker.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scrollable = widget.auto ? Scrollable.maybeOf(context) : null;
    final position = scrollable?.position;
    _scrollable = scrollable;
    if (!identical(position, _position)) {
      _position?.removeListener(_onScroll);
      _position = position;
      position?.addListener(_onScroll);
    }
    if (widget.auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkView());
    }
  }

  @override
  void didUpdateWidget(SubjectBookStage old) {
    super.didUpdateWidget(old);
    _apply(rebuild: false);
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _viewTimer?.cancel();
    _position?.removeListener(_onScroll);
    RendererBinding.instance.mouseTracker.removeListener(_onScroll);
    _unwatch();
    _turn.dispose();
    super.dispose();
  }

  /// Turns the cover to where it should be. A real cover takes a moment: twice the slow step; nothing under
  /// Reduce motion.
  void _apply({bool rebuild = true}) {
    final want = _wanted;
    if (want == _shown) return;
    if (rebuild) {
      setState(() => _shown = want);
    } else {
      _shown = want;
    }
    final told = widget.onShownChanged;
    if (told != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) told(_shown);
      });
    }
    _turn.animateTo(want ? 1 : 0, duration: AppMotion.of(context).slow * 2, curve: Curves.easeInOutCubic);
  }

  // ── a tap ──────────────────────────────────────────────────────────────────

  void _tap() {
    // closed: open it and hold it open; open under the mouse only: hold it open
    if (!widget.auto || !_shown || (!widget.open && _hover && !_snooze)) {
      widget.onToggle();
      return;
    }
    _close();
  }

  void _close() {
    if (widget.auto) _snooze = _hover || _inView || (_hoverTimer?.isActive ?? false);
    if (widget.open) {
      widget.onToggle();
    } else {
      _apply();
    }
  }

  // ── a mouse ────────────────────────────────────────────────────────────────

  void _enter(PointerEnterEvent e) {
    if (e.kind == PointerDeviceKind.touch || _hover) return;
    _hoverTimer?.cancel();
    _hoverTimer = Timer(kSubjectBookHoverIntent, () {
      if (!mounted) return;
      _hover = true;
      _watch();
      _apply();
    });
  }

  void _exit(PointerExitEvent e) {
    // open under the mouse: the spread decides (the cover's back lies outside the book's own box)
    if (_hover) {
      _onPointer(e);
    } else {
      _leave();
    }
  }

  /// The open spread on screen: two books wide, the second one beside the spine.
  Rect? _spread() {
    final box = _bookKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    final b = box.localToGlobal(Offset.zero) & box.size;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final two = rtl
        ? Rect.fromLTRB(b.left, b.top, b.right + b.width, b.bottom)
        : Rect.fromLTRB(b.left - b.width, b.top, b.right, b.bottom);
    return two.inflate(AppSpace.xs);
  }

  void _watch() {
    if (_watching) return;
    _watching = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
  }

  void _unwatch() {
    if (!_watching) return;
    _watching = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
  }

  void _onPointer(PointerEvent e) {
    if (!mounted || e.kind == PointerDeviceKind.touch) return;
    final spread = _spread();
    if (e is PointerRemovedEvent || spread == null || !spread.contains(e.position)) _leave();
  }

  void _leave() {
    _hoverTimer?.cancel();
    _unwatch();
    _hover = false;
    if (!_inView) _snooze = false;
    _apply();
  }

  // ── a touch screen: the scroll ─────────────────────────────────────────────

  void _onScroll() {
    if (!widget.auto) return;
    // a position may report from inside layout: look once the frame is done
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkView());
    WidgetsBinding.instance.scheduleFrame();
  }

  /// How much of the book the enclosing Scrollable shows: 0 (none) to 1 (whole).
  double _seenShare() {
    final scrollable = _scrollable;
    if (scrollable == null || !scrollable.mounted) return 0;
    final book = _bookKey.currentContext?.findRenderObject();
    final port = scrollable.context.findRenderObject();
    if (book is! RenderBox || port is! RenderBox || !book.attached || !port.attached || !book.hasSize || !port.hasSize) {
      return 0;
    }
    final b = book.localToGlobal(Offset.zero) & book.size;
    if (b.isEmpty) return 0;
    final seen = b.intersect(port.localToGlobal(Offset.zero) & port.size);
    if (seen.width <= 0 || seen.height <= 0) return 0;
    return (seen.width * seen.height) / (b.width * b.height);
  }

  void _checkView() {
    if (!mounted || !widget.auto) return;
    final share = _touchFirst && widget.followScroll ? _seenShare() : 0.0;
    if (share >= .999) {
      if (_inView || (_viewTimer?.isActive ?? false)) return;
      _viewTimer = Timer(kSubjectBookViewIntent, () {
        // still whole on screen, still no mouse
        if (!mounted || !_touchFirst || _seenShare() < .999) return;
        _inView = true;
        _apply();
      });
      return;
    }
    _viewTimer?.cancel();
    if (share < kSubjectBookLeaveShare && (_inView || _snooze)) {
      _inView = false;
      if (!_hover) _snooze = false;
      _apply();
    }
  }

  /// A face drawn at the reference size and scaled to the book (every line keeps its place on a small book).
  Widget _face(SubjectBookFace f) {
    final size = widget.closed;
    // the small book's cover (`.pf.cmp`, under 160 px) has its own face at its own size: the kicker and the title
    if (f == SubjectBookFace.cover && size.width < kSubjectBookSheet.width) return widget.book(f, size);
    final ref = size.width < kSubjectBookWide.width ? kSubjectBookWide : size;
    return SizedBox.fromSize(
      size: size,
      child: FittedBox(child: SubjectBookScale(scale: size.width / ref.width, child: widget.book(f, ref))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.closed;
    final c = context.colors;
    final shade = c.heroShade;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // the spine is the book's start edge (right in Arabic): the cover turns there
    final hinge = rtl ? Alignment.centerRight : Alignment.centerLeft;
    final away = rtl ? Alignment.centerLeft : Alignment.centerRight;
    final side = rtl ? 1.0 : -1.0;
    final cover = _face(SubjectBookFace.cover);
    final back = _face(SubjectBookFace.back);
    final inside = _face(SubjectBookFace.inside);
    final k = size.width / kSubjectBookWide.width;
    final gold = c.kit.accent(AppAccent.sun).color;
    // a book that opens here ([hint]) has a stage as wide as its spread; the small one is just the book
    final spreads = widget.hint;
    final toEnd = widget.opensToEnd && !spreads;
    final stageW = spreads || toEnd ? size.width * 2 : size.width;
    final turning = AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final t = _turn.value;
        final a = t * math.pi;
        final firstHalf = a <= math.pi / 2;
        // the cover (then its back) on the spine, a touch of perspective, a shade while it stands up
        final leaf = Transform(
          alignment: firstHalf ? hinge : away,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0011)
            ..rotateY(firstHalf ? side * a : side * (a - math.pi)),
          child: Stack(children: [
            firstHalf ? cover : back,
            Positioned.fill(
              child: IgnorePointer(child: ColoredBox(color: shade.withValues(alpha: .28 * math.sin(a)))),
            ),
          ]),
        );
        final pages = Stack(clipBehavior: Clip.none, children: [
          // the first page under the cover; the cover's shadow on it fades as the cover leaves
          if (t > 0) Positioned.fill(child: inside),
          if (t > 0 && t < 1)
            Positioned.fill(
              child: IgnorePointer(child: ColoredBox(color: shade.withValues(alpha: .22 * (1 - t)))),
            ),
          // past the half, the leaf is the cover's back, beside the spine
          Positioned(
            top: 0,
            bottom: 0,
            left: firstHalf ? 0 : (rtl ? size.width : -size.width),
            width: size.width,
            child: leaf,
          ),
        ]);
        // `.pf-book`: leaning back while closed, square once open
        final lean = widget.tilt ? 1 - t : 0.0;
        final pose = Matrix4.identity()
          ..setEntry(3, 2, 1 / _kStagePerspective)
          ..rotateY(side * _kBookLeanY * lean)
          ..rotateX(-_kBookLeanX * lean);
        // the stage (`.pf-stage`) is the open spread's width with the closed book in its middle; open, the book
        // slides half a book toward the end so the spread fills it (`.pf-stage.open .pf-book { translateX(-145px) }`).
        // A layout move, not a paint one: every page of the spread stays inside the stage, so its buttons take taps.
        final x = toEnd
            ? (rtl ? size.width * (1 - t) : size.width * t)
            : !spreads
                ? 0.0
                : (rtl ? size.width / 2 * (1 - t) : size.width / 2 * (1 + t));
        // `.pf-shadow`: an oval under the book that widens with the spread
        final floorW = size.width * (.97 + .97 * t);
        // under the closed book, then under the whole spread
        final floorMid = toEnd ? ui.lerpDouble(rtl ? size.width * 1.5 : size.width / 2, size.width, t)! : stageW / 2;
        return SizedBox(
          width: stageW,
          height: size.height,
          child: Stack(clipBehavior: Clip.none, children: [
            if (widget.hint)
              // `.pf-halo`: a soft gold glow behind the book, brighter and wider once it is open
              Positioned(
                left: (stageW - size.width * 1.44) / 2,
                width: size.width * 1.44,
                top: AppSpace.xl * k,
                height: size.height * .95,
                child: IgnorePointer(
                  child: Transform.scale(
                    scale: 1 + .3 * t,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [gold.withValues(alpha: .38 * (.6 + .4 * t)), gold.withValues(alpha: 0)],
                          stops: const [0, .65],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: floorMid - floorW / 2,
              width: floorW,
              bottom: -AppSpace.sm * k,
              height: AppSpace.lg * k,
              child: IgnorePointer(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: AppSpace.xs * k, sigmaY: AppSpace.xs * k),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: shade.withValues(alpha: .45 + .25 * t),
                      borderRadius: BorderRadius.all(Radius.elliptical(floorW / 2, AppSpace.sm * k)),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: x,
              top: 0,
              width: size.width,
              height: size.height,
              child: Semantics(
                button: true,
                expanded: _shown,
                label: [
                  if (widget.semanticsLabel != null && widget.semanticsLabel!.isNotEmpty) widget.semanticsLabel!,
                  (_shown ? 'sb_subj_close_book' : 'sb_subj_tap_book_hint').tr,
                ].join('. '),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _tap,
                  child: MouseRegion(
                    onEnter: widget.auto ? _enter : null,
                    onExit: widget.auto ? _exit : null,
                    child: AppWobble(
                      child: SizedBox.fromSize(
                        key: _bookKey,
                        size: size,
                        child: Transform(alignment: Alignment.center, transform: pose, child: pages),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        );
      },
    );
    return Column(mainAxisSize: MainAxisSize.min, children: [
      turning,
      if (widget.hint) ...[
        const SizedBox(height: AppSpace.xxs),
        FittedBox(fit: BoxFit.scaleDown, child: SubjectBookHint(open: _shown, onTap: _shown ? _close : _tap)),
      ],
    ]);
  }
}

/// The enrolled phone's book opened in a sheet (the small book beside the title has no room to open in place,
/// `.pf.cmp`): the learn hero with the book, which turns open as the sheet comes up. A tap on the book or
/// "أغلق الكتاب" runs [onClose].
class SubjectBookSheet extends StatefulWidget {
  const SubjectBookSheet({super.key, required this.book, required this.onClose, this.startOpen = false});

  final Widget Function(SubjectBookFace face, Size size) book;
  final VoidCallback onClose;

  /// Open from the first frame (renders, tests).
  final bool startOpen;

  @override
  State<SubjectBookSheet> createState() => _SubjectBookSheetState();
}

class _SubjectBookSheetState extends State<SubjectBookSheet> {
  late bool _open = widget.startOpen;

  @override
  void initState() {
    super.initState();
    if (!_open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _open = true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // two pages side by side in the sheet, never wider than the reference book
    final room = MediaQuery.sizeOf(context).width - 4 * AppSpace.md;
    final closed = subjectBookSize(math.min(kSubjectBookWide.width, math.max(kSubjectBookPhone.width, room / 2)));
    return Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: AppHeroSurface(
        borderRadius: BorderRadius.circular(AppRadius.block),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.lg, horizontal: AppSpace.md),
          child: Center(
            child: SubjectBookStage(open: _open, onToggle: widget.onClose, closed: closed, book: widget.book),
          ),
        ),
      ),
    );
  }
}

/// The glass pill under the book: a hand and "اضغط على الكتاب", or, once [open], a cross and "أغلق الكتاب".
class SubjectBookHint extends StatelessWidget {
  const SubjectBookHint({super.key, this.open = false, this.onTap});

  final bool open;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pill = AppPop(
      delay: const Duration(milliseconds: 600),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        decoration: BoxDecoration(
          color: c.heroGlass,
          border: Border.all(color: c.heroGlassBorder),
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(open ? Icons.close_rounded : Icons.touch_app_outlined, size: AppIconSize.sm, color: c.onHero),
          const SizedBox(width: AppSpace.xxs),
          Text((open ? 'sb_subj_close_book' : 'sb_subj_tap_book').tr,
              style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
    if (onTap == null) return pill;
    // the pill stays small; its tap area is a full touch target (the book above carries the label)
    return ExcludeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Center(widthFactor: 1, child: pill),
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// Hero pills
// ═════════════════════════════════════════════════════════════════════════════

/// A pill on the hero (`.pf-tag`, 28 high): glass with on-hero ink; [tone] tints the glass (`.pf-badge`, "مشترك":
/// the tone at 20 % with a 60 % edge and a light ink of it); [warm] is the mode pill (`.pf-mode`: sun at 20 %, a
/// light sun ink, no edge). [chip] is the bigger figure chip (`.pf-hc`, 36 high, the icon in sun).
class SubjectHeroPill extends StatelessWidget {
  const SubjectHeroPill({super.key, required this.label, this.icon, this.tone, this.warm = false, this.chip = false});

  final String label;
  final IconData? icon;
  final KitTone? tone;

  /// The mode pill ("مجموعة، عن بعد").
  final bool warm;

  /// The lessons / rating chips under the teacher.
  final bool chip;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun).color;
    final t = tone;
    final Color fg = t != null
        ? Color.lerp(t.color, c.onHero, .62)!
        : warm
            ? Color.lerp(sun, c.onHero, .55)!
            : c.onHero;
    final Color fill = t != null ? t.color.withValues(alpha: .2) : warm ? sun.withValues(alpha: .2) : c.heroGlass;
    final Border? edge = t != null
        ? Border.all(color: t.color.withValues(alpha: .6), width: AppBorder.hairline)
        : warm
            ? null
            : Border.all(color: c.heroGlassBorder, width: AppBorder.hairline);
    return Container(
      constraints: BoxConstraints(minHeight: chip ? AppSpace.xl + AppSpace.xxs : AppSpace.xl - AppSpace.xxs),
      padding: EdgeInsets.symmetric(horizontal: chip ? AppSpace.sm + AppSpace.hair : AppSpace.sm),
      decoration: BoxDecoration(color: fill, border: edge, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: chip ? AppIconSize.sm : AppIconSize.xs, color: chip ? sun : fg),
          SizedBox(width: chip ? AppSpace.xs - 1 : AppSpace.xxs + AppSpace.hair),
        ],
        Flexible(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: chip ? 14 : 12.5,
              )),
        ),
      ]),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
// The page frame: the top bar, the hero, the cards over it
// ═════════════════════════════════════════════════════════════════════════════

/// The first cards ride this far over the hero (`.pf-body` margin-top: -84 px wide, -72 px on a phone).
double subjectOverlap({required bool phone}) => phone ? AppSpace.xxxl + AppSpace.xs : AppSpace.xxxl + AppSpace.ml;

/// The top bar's height under the status bar (`.sp-head-in`: 64 px wide, 58 px on a phone).
double subjectBarHeight({required bool phone}) => phone ? AppDashSize.topBarPhone : AppSpace.xxxl;


/// The subject page's top bar (`.sp-head`): back, the subject's name over its state ("مشترك", "تصفح المادة"), the
/// page's ⋮ menu and the app's mark with its name at the end.
class SubjectTopBar extends StatelessWidget {
  const SubjectTopBar({
    super.key,
    required this.title,
    this.state,
    this.onBack,
    this.menu = const [],
    this.phone = false,
  });

  final String title;
  final String? state;
  final VoidCallback? onBack;
  final List<CourseSpaceTopAction> menu;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = [
      for (final a in menu)
        if (a.featureKey == null || !AppConfig.disableList.contains(a.featureKey)) a,
    ];
    final name = AppIdentity.instance.name.isNotEmpty ? AppIdentity.instance.name : 'NextBrain';
    return Row(children: [
      if (onBack != null) ...[AppBackButton(onPressed: onBack, onHero: true), const SizedBox(width: AppSpace.sm)],
      Expanded(
        child: Semantics(
          header: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700, height: 1.35)),
              if (state != null && state!.isNotEmpty)
                Text(state!, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .75), fontSize: 12.5, height: 1.35)),
            ],
          ),
        ),
      ),
      if (shown.isNotEmpty)
        PopupMenuButton<int>(
          tooltip: 'sb_subj_menu'.tr,
          icon: Icon(Icons.more_vert_rounded, color: c.onHero),
          onSelected: (i) => shown[i].onTap(),
          itemBuilder: (_) => [
            for (final (i, a) in shown.indexed)
              PopupMenuItem<int>(
                value: i,
                child: Row(children: [
                  Icon(a.icon, size: AppIconSize.md, color: a.color ?? c.textMedium),
                  const SizedBox(width: AppSpace.sm),
                  Flexible(child: Text(a.tooltip, style: AppType.row(context))),
                ]),
              ),
          ],
        ),
      const SizedBox(width: AppSpace.xs),
      // `.sp-logo`: the mark (30 wide) and the app's name at 18 · 700
      ExcludeSemantics(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Image.asset(
              'assets/images/logo_mark_on_dark.png',
              width: AppIconSize.xl - AppSpace.hair,
              height: AppIconSize.xl + AppSpace.hair,
              fit: BoxFit.contain,
              errorBuilder: (context, _, _) => Icon(Icons.school_rounded, color: c.onHero, size: AppIconSize.lg),
            ),
            if (!phone || MediaQuery.sizeOf(context).width >= Breakpoints.mobile / 2) ...[
              const SizedBox(width: AppSpace.xs),
              Text(name, maxLines: 1, style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700, fontSize: 18)),
            ],
          ]),
        ),
    ]);
  }
}

/// The subject page (SubjectProfile): the top bar pinned over the page in the hero's own colour (one block), the learn area's hero under it (`.pf-hero`, the area's three stops) and [body] riding [subjectOverlap]
/// over the hero's foot. [hero] is the hero's content inside the page's width; [heroTop] / [heroFoot] its room
/// above and below (the foot is added to the overlap). Under the flat kit (D-1920) the bar sits on the hero and the
/// hero keeps its carved foot.
class SubjectPageFrame extends StatelessWidget {
  const SubjectPageFrame({
    super.key,
    required this.bar,
    required this.hero,
    required this.body,
    required this.phone,
    required this.heroTop,
    required this.heroFoot,
    this.onRefresh,
  });

  final SubjectTopBar bar;
  final Widget hero, body;
  final bool phone;
  final double heroTop, heroFoot;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final width = MediaQuery.sizeOf(context).width;
    final gutter = AppSpace.gutter(width);
    final overlap = subjectOverlap(phone: phone);
    Widget capped(Widget child) => Center(
          child: ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.content.max), child: child),
        );
    final top = MediaQuery.paddingOf(context).top;
    final gradient = c.kit.gradient;
    final barH = subjectBarHeight(phone: phone);
    final heroBox = Padding(
      padding: EdgeInsets.fromLTRB(gutter, heroTop, gutter, overlap + heroFoot),
      child: capped(hero),
    );
    final Widget heroPart = gradient
        ? Padding(padding: EdgeInsets.only(top: top + barH), child: AppHeroSurface(child: heroBox))
        : AppCarvedHead(
            wide: !phone,
            child: AppHeroSurface(
              child: SafeArea(
                bottom: false,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(height: barH, child: Padding(padding: EdgeInsets.symmetric(horizontal: gutter), child: capped(bar))),
                  Padding(padding: EdgeInsets.only(bottom: AppCarvedHead.roomOf(context, wide: !phone)), child: heroBox),
                ]),
              ),
            ),
          );
    Widget scroll = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(child: AppHeroOverlap(overlap: overlap, hero: heroPart, body: body)),
        const SliverToBoxAdapter(child: SizedBox(height: AppSpace.xl)),
      ],
    );
    if (onRefresh != null) scroll = AppRefresh(onRefresh: onRefresh!, edgeOffset: gradient ? top + barH : 0, child: scroll);
    if (!gradient) return scroll;
    // the owner's order over `.sp-head`: the bar and the hero are ONE block of one colour, with no line between them
    final head = AppHeroBarFollow(
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: SizedBox(
          height: barH,
          child: Padding(padding: EdgeInsets.symmetric(horizontal: phone ? AppSpace.sm + AppSpace.hair : gutter), child: capped(bar)),
        ),
      ),
    );
    return Stack(children: [
      Positioned.fill(child: scroll),
      Positioned(top: 0, left: 0, right: 0, child: head),
    ]);
  }
}

/// The hero's book and text from [Breakpoints.mobile] (`.pf-top`): the book's stage at the start (the open spread's
/// width, the closed book in its middle) and the text beside it, starting 596 px in as in the design. Below 1136 px of content the whole row scales down (never under half), so the text keeps
/// [kSubjectBookInfoMin].
class SubjectWideHero extends StatelessWidget {
  const SubjectWideHero({super.key, required this.stage, required this.info});

  /// The stage for a closed book of the given size.
  final Widget Function(Size closed) stage;
  final Widget info;

  /// At the reference: the stage (`.pf-stage` 620 wide, its margin -80 past the content's start edge) and the gap
  /// (`.pf-top` gap 56).
  static const double _stageW = 620, _pastEdge = 80, _gap = 56;

  /// The stage here is the spread (two books): it starts at the content's edge, so the open spread stays in the
  /// row (every page takes taps), and the text starts where the design's does (620 - 80 + 56 = 596 in).
  static const double _afterStage = _stageW - _pastEdge + _gap - 2 * 290;
  static const double _rowAtRef = _stageW - _pastEdge + _gap;

  /// The book's scale in a content row [inner] wide.
  static double scaleFor(double inner) =>
      ((inner - kSubjectBookInfoMin) / _rowAtRef).clamp(.5, 1.0).toDouble();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final k = scaleFor(box.maxWidth);
        final book = subjectBookSize(kSubjectBookWide.width * k);
        return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          stage(book),
          SizedBox(width: _afterStage * k),
          Expanded(child: info),
        ]);
      });
}

// ═════════════════════════════════════════════════════════════════════════════
// Cards
// ═════════════════════════════════════════════════════════════════════════════

/// "مباشر الحين": the class is on. The one forward button of the page.
class SubjectLiveCard extends StatelessWidget {
  const SubjectLiveCard({
    super.key,
    required this.title,
    required this.teacher,
    required this.onJoin,
    this.teacherImageUrl,
    this.startedAgo,
  });

  final String title, teacher;
  final String? teacherImageUrl;

  /// "بدأت قبل ٥ دقايق" (already formatted).
  final String? startedAgo;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      variant: AppCardVariant.tint,
      tone: c.kit.live,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            const _LiveNowPill(),
            if (startedAgo != null) Text(startedAgo!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
          const SizedBox(height: AppSpace.md),
          Row(children: [
            SubjectAvatar(name: teacher, imageUrl: teacherImageUrl, size: AppDashSize.avatarSm, ring: c.kit.live.color),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                const SizedBox(height: AppSpace.xxs),
                Text(sbFill('sb_subj_explaining', {'teacher': teacher}), maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context)),
              ]),
            ),
          ]),
          const SizedBox(height: AppSpace.md),
          AppBreathe(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: AppButton.hot(
              label: 'sb_subj_join'.tr,
              trailingIcon: Icons.arrow_forward_rounded,
              size: AppButtonSize.lg,
              expand: true,
              onPressed: onJoin,
            ),
          ),
        ],
      ),
    );
  }
}

/// "مباشر الحين" on the live card (the reference): the live fill, a ringed on-hero dot, on-hero ink.
class _LiveNowPill extends StatelessWidget {
  const _LiveNowPill();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppSlap(
      child: Container(
        height: 28,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        decoration: BoxDecoration(color: c.kit.liveFill, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: AppSpace.xs,
            height: AppSpace.xs,
            decoration: BoxDecoration(color: c.onHero, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpace.xs),
          Flexible(
            child: Text('sb_subj_live_now'.tr, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

/// "حصتك الجاية": the date, the countdown, and a quiet join that opens ten minutes before.
class SubjectNextCard extends StatelessWidget {
  const SubjectNextCard({super.key, required this.when, this.title, this.until, this.onJoin, this.note});

  /// "الثلاثاء ١ ديسمبر، ٧:٣٠ إلى ٨:٢٠ م" (already formatted by AppTime).
  final String when;
  final String? title;
  final DateTime? until;

  /// Null until the room opens.
  final VoidCallback? onJoin;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = c.kit.live;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: AppSpace.xs,
              height: AppSpace.xs,
              decoration: BoxDecoration(color: live.color, shape: BoxShape.circle),
            ),
            const SizedBox(width: AppSpace.xs),
            Text('sb_subj_next'.tr, style: AppType.label(context).copyWith(color: live.ink, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: AppSpace.xs),
          if (title != null && title!.isNotEmpty) Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          Text(when, style: AppType.section(context)),
          if (until != null && until!.isAfter(DateTime.now().toUtc())) ...[
            const SizedBox(height: AppSpace.sm),
            AppCountdown(until: until!),
          ],
          const SizedBox(height: AppSpace.md),
          SizedBox(
            width: double.infinity,
            child: AppButton.secondary(label: 'sb_subj_join'.tr, onPressed: onJoin, expand: true),
          ),
          const SizedBox(height: AppSpace.xs),
          Center(child: Text(note ?? 'sb_subj_opens_before'.tr, textAlign: TextAlign.center, style: AppType.meta(context))),
        ],
      ),
    );
  }
}

/// One step of the path (`.l1-step` / `.sp-step`): a 38 px number circle, the title over its meta and the chip at the
/// end, 64 high on the well. The live and the current step wear a soft tint and a light edge.
class SubjectStepRow extends StatelessWidget {
  const SubjectStepRow({super.key, required this.step, this.showJoin = false});

  final SubjectStep step;

  /// The lessons page: a live step carries its join button (beside the text on a wide page, under it on a phone) and
  /// a locked one is dashed with a lock in its circle.
  final bool showJoin;

  static const double _num = 38, _padWide = 14, _gapPhone = 10;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final set = AppAreaScope.of(context);
    final s = step.state;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final live = s == SubjectStepState.live;
    final current = s == SubjectStepState.current;
    final locked = s == SubjectStepState.locked;
    final dashed = locked && showJoin;
    final tone = live
        ? kit.live
        : s == SubjectStepState.done
        ? kit.ok
        : step.kind == SubjectStepKind.exam && showJoin
        ? kit.accent(AppAccent.grape)
        : set.tone;
    final num = Container(
      width: _num,
      height: _num,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: live || current ? null : (dashed ? kit.track : tone.tint),
        gradient: live ? LinearGradient(colors: [kit.liveFill, kit.live.color]) : (current ? set.button : null),
      ),
      child: dashed
          ? Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: kit.lockInk)
          : Text(sbDigits(step.number),
              style: AppType.label(context).copyWith(
                fontSize: 14,
                color: live ? c.onHero : (current ? set.btnFg : tone.ink),
                fontWeight: FontWeight.w700,
              )),
    );
    final join = showJoin && live && step.onJoin != null;
    final Widget? chip = switch (s) {
      SubjectStepState.done => SubjectStepChip(label: 'sb_subj_done'.tr, tone: kit.ok, icon: Icons.check_rounded),
      SubjectStepState.live => join ? null : const _LiveDotChip(),
      SubjectStepState.current => _GoChip(label: (step.kind == SubjectStepKind.lesson && step.number > 1)
          ? 'sb_subj_continue'.tr
          : 'sb_subj_start_here'.tr),
      // the subject page: a locked step keeps its number, a small lock sits at the end
      SubjectStepState.locked => dashed ? null : Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: kit.lockInk),
      _ when step.play && step.onTap != null =>
        SubjectStepChip(label: 'sb_subj_play'.tr, tone: kit.ok, icon: Icons.play_arrow_rounded),
      _ => step.chip == null ? null : SubjectStepChip(label: step.chip!, tone: kit.accent(AppAccent.sun)),
    };
    final button = !join
        ? null
        : AppBreathe(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: AppButton.hot(
              label: 'sb_subj_join'.tr,
              icon: Icons.play_arrow_rounded,
              size: wide ? AppButtonSize.sm : AppButtonSize.md,
              expand: !wide,
              onPressed: step.onJoin,
            ),
          );
    final gap = SizedBox(width: wide ? _padWide : _gapPhone);
    final row = Row(children: [
      num,
      gap,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(step.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.tileTitle(context)
                  .copyWith(fontWeight: FontWeight.w700, height: 1.45, color: dashed ? c.textMedium : null)),
          if (step.meta.isNotEmpty)
            Text(step.meta,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(fontSize: 12.5, height: 1.45)),
        ]),
      ),
      if (chip != null) ...[gap, if (chip is Icon) chip else _endChip(chip)],
      if (button != null && wide) ...[gap, button],
    ]);
    final radius = BorderRadius.circular(AppRadius.tile);
    final hot = live || current;
    final edge = live ? kit.live.color.withValues(alpha: .45) : set.tone.color.withValues(alpha: .55);
    final tap = locked ? null : step.onTap;
    Widget tile = Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: hot ? null : (dashed ? c.cardBg : kit.well),
          gradient: hot
              ? LinearGradient(
                  begin: AlignmentDirectional.topStart.resolve(Directionality.of(context)),
                  end: AlignmentDirectional.bottomEnd.resolve(Directionality.of(context)),
                  colors: [c.cardBg, Color.lerp(c.cardBg, live ? kit.live.tint : set.tint, .8)!],
                )
              : null,
          border: dashed ? null : Border.all(color: hot ? edge : kit.line, width: AppBorder.strong),
        ),
        child: InkWell(
          onTap: tap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTile.minHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: wide ? _padWide : _gapPhone, vertical: _gapPhone),
              child: button != null && !wide
                  ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      row,
                      const SizedBox(height: _gapPhone),
                      button,
                    ])
                  : row,
            ),
          ),
        ),
      ),
    );
    if (dashed) tile = CustomPaint(foregroundPainter: SubjectDashedEdge(kit.line, AppRadius.tile), child: tile);
    return Semantics(
      container: true,
      button: tap != null,
      enabled: !locked,
      hint: locked ? 'sb_subj_locked'.tr : null,
      child: tile,
    );
  }
}

/// `.l1-chip`: a 30 px pill, the tone's ink on its tint.
class SubjectStepChip extends StatelessWidget {
  const SubjectStepChip({super.key, required this.label, required this.tone, this.icon});

  final String label;
  final KitTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: tone.ink), const SizedBox(width: AppSpace.xxs + 2)],
          Text(label,
              maxLines: 1, style: AppType.label(context).copyWith(fontSize: 12.5, color: tone.ink, fontWeight: FontWeight.w700)),
        ]),
      );
}

/// A dashed round-rect edge (`1.5px dashed`).
class SubjectDashedEdge extends CustomPainter {
  const SubjectDashedEdge(this.color, this.radius);

  final Color color;
  final double radius;

  static const double _dash = 5, _gap = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(AppBorder.strong / 2), Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  bool shouldRepaint(SubjectDashedEdge old) => old.color != color || old.radius != radius;
}

/// A step's chip at the end of its row; a longer one shrinks so the title keeps its room.
Widget _endChip(Widget child) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing),
      child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: child),
    );

/// "● مباشر": the live step's chip (the live tint, a solid dot).
class _LiveDotChip extends StatelessWidget {
  const _LiveDotChip();

  @override
  Widget build(BuildContext context) {
    final live = context.colors.kit.live;
    return Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
      decoration: BoxDecoration(color: live.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: AppSpace.xs,
          height: AppSpace.xs,
          decoration: BoxDecoration(color: live.color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpace.xs),
        Text('sb_subj_live'.tr, style: AppType.label(context).copyWith(fontSize: 12.5, color: live.ink, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// `.l1-go`: a 34 px pill in the area's button gradient.
class _GoChip extends StatelessWidget {
  const _GoChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
      decoration: BoxDecoration(gradient: set.button, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: AppType.label(context).copyWith(color: set.btnFg, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

/// The teacher card: avatar, name, years, the short bio, and "راسل المعلم".
class SubjectTeacherCard extends StatelessWidget {
  const SubjectTeacherCard({super.key, required this.name, this.imageUrl, this.years, this.bio, this.onChat, this.onOpen});

  final String name;
  final String? imageUrl;
  final int? years;
  final String? bio;
  final VoidCallback? onChat;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            SubjectAvatar(name: name, imageUrl: imageUrl, size: AppDashSize.avatarSm),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                if (years != null && years! > 0)
                  Text(appDigits(countText(years!, ar1: 'سنة خبرة', ar2: 'سنتين خبرة', arFew: '{n} سنوات خبرة',
                      arMany: '{n} سنة خبرة', en1: '1 year of experience', en: '{n} years of experience')),
                      style: AppType.meta(context)),
              ]),
            ),
          ]),
          if (bio != null && bio!.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            Text(bio!.trim(), maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.body(context)),
          ],
          if (onChat != null) ...[
            const SizedBox(height: AppSpace.md),
            AppButton.secondary(label: 'sb_subj_message_teacher'.tr, onPressed: onChat, expand: true),
          ],
        ],
      ),
    );
  }
}

/// The tools card: one tile per tool.
class SubjectToolsCard extends StatelessWidget {
  const SubjectToolsCard({super.key, required this.tools});

  final List<SubjectTool> tools;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final t in tools)
        if (t.featureKey == null || !AppConfig.disableList.contains(t.featureKey)) t,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, t) in shown.indexed) ...[
            if (i > 0) const SizedBox(height: SubjectToolTile.between),
            SubjectToolTile(
              icon: t.icon,
              tone: t.warm ? c.kit.warmTone : (t.accent == null ? null : c.kit.accent(t.accent!)),
              label: t.label,
              note: t.note,
              onTap: t.onTap,
            ),
          ],
        ],
      ),
    );
  }
}

/// `.pf-tool` / `.l1-tool`: a 60 px row, a 40 px glyph box, the label and a short note ("٢ قريب") at the end.
class SubjectToolTile extends StatelessWidget {
  const SubjectToolTile({super.key, required this.icon, required this.label, this.tone, this.note, this.onTap});

  final IconData icon;
  final String label;
  final KitTone? tone;
  final String? note;
  final VoidCallback? onTap;

  /// The gap between two tools (the card's own gap in the design).
  static const double between = 14;
  static const double _height = 60, _box = 40, _radius = 16;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final radius = BorderRadius.circular(_radius);
    return Semantics(
      button: onTap != null,
      child: Material(
        type: MaterialType.transparency,
        child: Ink(
          decoration: BoxDecoration(
            color: kit.well,
            borderRadius: radius,
            border: Border.all(color: kit.line, width: AppBorder.strong),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: _height),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(children: [
                  AppIconBox(icon: icon, tone: tone, size: _box),
                  AppSpace.gapSm,
                  Expanded(
                    child: Text(label,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.tileTitle(context).copyWith(fontSize: 14.5, fontWeight: FontWeight.w700)),
                  ),
                  if (note != null && note!.isNotEmpty) ...[
                    AppSpace.gapXs,
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: AppTile.wideTrailing),
                      child: Text(note!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.meta(context).copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "المزيد": every entry of the course the design does not draw (exams list, announcements, progress, the archive,
/// the path, about, support …), each behind its own kill switch.
class SubjectMoreCard extends StatelessWidget {
  const SubjectMoreCard({super.key, required this.items});

  final List<CourseSpaceAction> items;

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final a in items)
        if (a.featureKey == null || !AppConfig.disableList.contains(a.featureKey)) a,
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return AppCard(
      title: 'sb_subj_more'.tr,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, a) in shown.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            AppTile(
              dense: true,
              icon: a.icon,
              title: a.label,
              subtitle: a.caption,
              trailing: a.badge == null
                  ? Icon(Icons.chevron_right_rounded, color: c.textLight)
                  : _endChip(AppCountBadge(count: int.tryParse(a.badge!) ?? 0)),
              onTap: a.onTap,
            ),
          ],
        ],
      ),
    );
  }
}
