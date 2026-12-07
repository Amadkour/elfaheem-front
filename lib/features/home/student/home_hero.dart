// lib/features/home/student/home_hero.dart — the student home's redesign head (StuHome?screen=home, phase 2 S-A).
//
//   StudentHomeTopBar   phone only: the dark top band (the mark, "Home", the shell's icons as glass chips)
//   StudentHomeHero     the area hero: the greeting kicker, ONE line that says what matters now (a live class, the
//                       course to pick up, or a free day) with its squiggled word; on a wide window the day's line,
//                       the four figures as glass stats and a countdown to the next class; under them (every width)
//                       [panels]: "Needs your attention" and "Today" as glass panels (v11 P5, home_hero_panels.dart)
//   StudentContinueCard "Pick up where you left off": up to three courses as tiles (subject glyph, the next lesson,
//                       a progress ring) and a row of small figures (courses · progress · finished)
//   studentHeroLine()   the hero's line from plain values (tested)
//
// Plain values only: the screen (home_screen.dart) feeds them from /me/home (one call; no request here).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_fold_head.dart' show AppFieldPaint;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_area.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_hero.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppCard;
import 'package:flutter_education_app/design/app_progress.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppOdometer;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/guest/guest_home_parts.dart' show GuestBook, GuestBookTrio;
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeBar;
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon, courseSubjectKeyOf, courseToneKeyOf;

/// The hero's line and its one squiggled word.
typedef StudentHeroLine = ({String title, String? squiggle});

/// What the hero says: a live class first, then the course to pick up, else a free day.
StudentHeroLine studentHeroLine(
    {List<MeLiveRoom> live = const [], MeCourseProgress? featured, bool guest = false, List<MeCourseProgress> courses = const []}) {
  if (guest) return (title: 'sa_home_guest_title'.tr, squiggle: 'sa_home_guest_squiggle'.tr);
  final room = live.where((r) => !r.isMeeting).firstOrNull ?? live.firstOrNull;
  if (room != null) {
    // the subject's name ("حصة الرياضيات شغّالة الحين"): the room's course when I study it, else the room's title
    // before its lesson part ("الرياضيات: الدوال الأسية" → "الرياضيات")
    final course = courses.where((c) => c.courseId == room.courseId).firstOrNull;
    final named = course == null ? '' : (AppConfig.lang == 'ar' ? course.nameAr : course.nameEn).trim();
    final head = room.title.split(RegExp(r'[:：]')).first.trim();
    final subject = named.isNotEmpty ? named : (head.isEmpty ? 'sa_home_class'.tr : head);
    return (title: 'sa_home_live_title'.tr.replaceAll('{subject}', subject), squiggle: 'sa_home_live_squiggle_now'.tr);
  }
  if (featured != null) {
    final name = AppConfig.lang == 'ar' ? featured.nameAr : featured.nameEn;
    return (title: 'sa_home_featured_title'.tr.replaceAll('{course}', name), squiggle: 'sa_home_featured_squiggle'.tr);
  }
  return (title: 'sa_home_free_title'.tr, squiggle: 'sa_home_free_squiggle'.tr);
}

/// "Good morning, Faisal" / "Good evening, Faisal" by the viewer's wall clock.
String studentGreetingKicker(String name, [DateTime? nowUtc]) {
  final h = AppTime.toZone(nowUtc ?? AppTime.now()).hour;
  final key = h >= 4 && h < 12 ? 'sa_greet_morning' : 'sa_greet_evening';
  return key.tr.replaceAll('{name}', name);
}

/// The phone's top band: the mark and "Home" at the start, the shell's icons (glass) at the end.
class StudentHomeTopBar extends StatelessWidget {
  const StudentHomeTopBar({super.key, this.actions = const [], this.title});

  final List<Widget> actions;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppFieldPaint(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: StuHome.topBarPhone),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: StuHome.topBarPadPhone),
          child: Row(children: [
            ExcludeSemantics(
              child: Image.asset('assets/images/logo_mark_on_dark.png', width: StuHome.phoneLogoW),
            ),
            const SizedBox(width: StuHome.topBarGapPhone),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title ?? 'sa_home_top_title'.tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.topTitlePhone(context).copyWith(color: c.onHero),
                ),
              ),
            ),
            // the tools take what they need, up to 60 % of the row; the title keeps the rest
            ChromeBar(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .6),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  reverse: true,
                  child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The student home's hero (see the file header).
class StudentHomeHero extends StatelessWidget {
  const StudentHomeHero({
    super.key,
    required this.name,
    required this.line,
    this.home,
    this.daySummary,
    this.now,
    this.guest = false,
    this.guestBooks = const [],
    this.onTab,
    this.surface = true,
    this.panels,
  });

  final String name;
  final StudentHeroLine line;

  /// False: the content only, on AppFoldHead's container (D-1900).
  final bool surface;
  final MeHome? home;

  /// The day in one line (wide only).
  final String? daySummary;
  final DateTime? now;
  final bool guest;

  /// A guest's hero books (wide): the first subjects' colours and names, from the public catalogue.
  final List<GuestBook> guestBooks;
  final ValueChanged<String>? onTab;

  /// Under the figures, on every width (StudentHeroPanels): the day's two glass panels; null = none.
  final Widget? panels;

  /// The next class or exam within two days (a countdown on a wide window).
  static CalEvent? nextEvent(MeHome? home, DateTime nowUtc) {
    if (home == null) return null;
    final soon = [...home.today, ...home.upcoming]
        .where((e) => !e.declined && e.start.isAfter(nowUtc) && e.start.difference(nowUtc) < const Duration(days: 2))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    return soon.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final nowUtc = now ?? AppTime.now();
    final h = home;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final kit = context.colors.kit;
    final stats = <Widget>[];
    if (h != null && !guest) {
      final cp = h.coursesProgress;
      final avg = cp.isEmpty ? 0 : (cp.fold<double>(0, (s, x) => s + x.progress) / cp.length).round();
      final streak = studentStreakDays(h);
      stats.addAll([
        if (_on('my_courses'))
          _HeroStatTile(
              icon: Icons.menu_book_rounded, glyph: 'book',
              ink: kit.heroInk('courses'),
              value: '${cp.length}',
              label: 'sa_stat_courses'.tr,
              onTap: onTab == null ? null : () => onTab!('my_courses')),
        if (_on('my_schedule'))
          _HeroStatTile(
              icon: Icons.sensors_rounded, glyph: 'live',
              ink: kit.heroInk('today'),
              value: '${h.today.where((e) => !e.declined && e.source != 'exam').length}', // classes only: an exam has its own row
              label: 'sa_stat_today'.tr,
              onTap: onTab == null ? null : () => onTab!('my_schedule')),
        if (_on('analysis'))
          _HeroStatTile(
              icon: Icons.bar_chart_rounded, glyph: 'chart',
              ink: kit.heroInk('progress'),
              value: '$avg%',
              label: 'sa_stat_progress'.tr,
              onTap: onTab == null ? null : () => onTab!('analysis')),
        // days in a row when the payload has them (the design's flame), else the courses I finished
        if (streak != null)
          _HeroStatTile(
              icon: Icons.local_fire_department_rounded, glyph: 'flame',
              ink: kit.heroInk('streak'),
              value: '$streak',
              label: 'sa_stat_streak'.tr)
        else if (_on('my_courses'))
          _HeroStatTile(
              icon: Icons.emoji_events_rounded,
              ink: kit.heroInk('streak'),
              value: '${cp.where((x) => x.progress >= 100).length}',
              label: 'sa_stat_done'.tr),
      ]);
    }
    final next = guest ? null : nextEvent(h, nowUtc);
    final exam = next?.source == 'exam';
    return AppHero(
      kicker: guest ? 'sa_greet_guest'.tr : studentGreetingKicker(name, nowUtc),
      title: line.title,
      squiggle: line.squiggle,
      // the phone's hero stays two lines (the 5-second rules): the day's line and the figures are the wide window's
      subtitle: guest ? (wide ? 'sa_home_guest_sub'.tr : null) : (wide ? daySummary : null),
      surface: surface,
      // the figures sit under the title row on the full width (the countdown beside the title only), the day's
      // panels under them
      bottom: _bottom(wide ? stats : const []),
      trailing: guest
          ? (wide && guestBooks.isNotEmpty ? GuestBookTrio(books: guestBooks) : null)
          : next == null
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text((exam ? 'sa_home_exam_closes_in' : 'sa_home_next_in').tr,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.countLabel(context).copyWith(color: context.colors.onHero.withValues(alpha: .8))),
              const SizedBox(height: StuHome.countLabelGap),
              AppCountdown(until: next.start, onHero: true),
            ]),
    );
  }

  Widget? _bottom(List<Widget> stats) {
    final figures = stats.isEmpty
        ? null
        : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0) const SizedBox(width: StuHome.statGap),
              Expanded(child: stats[i]),
            ],
          ]);
    if (figures == null || panels == null) return figures ?? panels;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      figures,
      const SizedBox(height: StuHome.statGap),
      panels!,
    ]);
  }

  static bool _on(String tab) => !AppConfig.disableList.contains('student_tab_$tab');
}

/// Days in a row I studied, when /me/home carries them (`streak_days`); null otherwise (an older server).
int? studentStreakDays(MeHome? home) {
  final v = home?.raw['streak_days'];
  final n = v is num ? v.toInt() : int.tryParse('${v ?? ''}');
  return n == null || n <= 0 ? null : n;
}

/// The hero's line under the title (wide only): what comes after the live class / next today — "Then the functions
/// quiz, it closes at 9:00 PM" — else null (no line). Pure.
String? studentHeroSubline(MeHome? home, DateTime nowUtc, {bool live = false}) {
  if (home == null) return null;
  final next = home.today.where((e) => !e.declined && e.start.isAfter(nowUtc)).toList()
    ..sort((a, b) => a.start.compareTo(b.start));
  final e = next.firstOrNull;
  if (e == null) return null;
  final key = e.source == 'exam'
      ? (live ? 'sa_home_sub_then_exam' : 'sa_home_sub_next_exam')
      : (live ? 'sa_home_sub_then' : 'sa_home_sub_next');
  return key.tr.replaceAll('{title}', e.title.trim()).replaceAll('{time}', AppTime.friendly(e.start));
}

/// One figure on the wide hero (StuHome .sh-stat): a glass tile, the icon in its own glass box at the start, the
/// value over its label.
class _HeroStatTile extends StatelessWidget {
  const _HeroStatTile({required this.icon, this.glyph, required this.ink, required this.value, required this.label, this.onTap});

  final IconData icon;
  final String? glyph;
  final Color ink;
  final String value, label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(StuHome.statTileRadius);
    final tile = Container(
      padding: const EdgeInsets.all(StuHome.statTilePad),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: radius,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(children: [
        ExcludeSemantics(
          child: Container(
            width: StuHome.statIconBox,
            height: StuHome.statIconBox,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(StuHome.statIconRadius)),
            child: glyph != null
                ? KitLineIcon(glyph!, size: StuHome.statIcon, color: ink)
                : Icon(icon, size: StuHome.statIcon, color: ink),
          ),
        ),
        const SizedBox(width: StuHome.statInnerGap),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AppOdometer(value,
                  memoryKey: 'herostat:$label', style: StuHomeType.statFigure(context).copyWith(color: c.onHero)),
            ),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StuHomeType.statLabel(context).copyWith(color: c.onHero.withValues(alpha: .75))),
          ]),
        ),
      ]),
    );
    if (onTap == null) return Semantics(container: true, child: tile);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(borderRadius: radius, onTap: onTap, child: tile),
    );
  }
}

/// "Pick up where you left off" (StuHome .sh-cc): up to three courses I have not finished, in the payload's order (the
/// one I touched last first) — three tiles side by side on a wide card, rows on a phone — and, on a phone only (a wide
/// window carries them in the hero), the small figures under them.
class StudentContinueCard extends StatelessWidget {
  const StudentContinueCard({
    super.key,
    required this.courses,
    this.lineFor,
    this.onOpen,
    this.onShowAll,
    this.streakDays,
  });

  final List<MeCourseProgress> courses;

  /// The next lesson line of a course (homeNextLectureLine); null = its next lecture's name.
  final String Function(MeCourseProgress x)? lineFor;
  final ValueChanged<int>? onOpen;
  final VoidCallback? onShowAll;

  /// Days in a row, when the payload has them.
  final int? streakDays;

  /// Wider than this, the tiles stand side by side.
  static const double gridMin = 560;

  @override
  Widget build(BuildContext context) {
    final ar = AppConfig.lang == 'ar';
    // what is still going first, in the server's order; a finished course only fills a free place
    final list = [...courses.where((x) => x.progress < 100), ...courses.where((x) => x.progress >= 100)];
    final shown = list.take(3).toList();
    final avg = courses.isEmpty ? 0 : (courses.fold<double>(0, (s, x) => s + x.progress) / courses.length).round();
    final done = courses.where((x) => x.progress >= 100).length;
    final ink = AppAreaScope.of(context).ink;
    final link = onShowAll == null
        ? null
        : TextButton(
            onPressed: onShowAll,
            style: TextButton.styleFrom(
                minimumSize: const Size(AppTouch.min, AppTouch.min),
                padding: EdgeInsets.zero,
                alignment: AlignmentDirectional.centerEnd,
                foregroundColor: ink),
            child: Text('sa_home_all_courses'.tr,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.link(context).copyWith(color: ink)),
          );
    // the link keeps its 48 target, the card gives the slack back (the design's head is 25 high)
    final padBase = MediaQuery.sizeOf(context).width >= 700 ? StuHome.cardPadWide : StuHome.cardPadPhone;
    return AppCard(
      padding: EdgeInsets.fromLTRB(padBase, padBase - StuHome.headSlack, padBase, padBase),
      child: LayoutBuilder(builder: (context, box) {
        final grid = box.maxWidth >= gridMin;
        final tiles = [
          for (final x in shown)
            _CourseTile(
              course: x,
              line: lineFor?.call(x) ?? x.nextLecture?.name ?? '',
              title: ar ? x.nameAr : x.nameEn,
              column: grid,
              onTap: onOpen == null ? null : () => onOpen!(x.courseId),
            ),
        ];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          // the head: the title and "All my courses" (the link gives way first on a narrow card)
          Row(children: [
            Expanded(
              child: Text('sa_home_cont_card'.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.cardTitle(context)),
            ),
            if (link != null) ...[
              const SizedBox(width: AppSpace.xs),
              Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, child: link)),
            ],
          ]),
          const SizedBox(height: StuHome.cardInnerGap - StuHome.headSlack),
          if (grid)
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: StuHome.ccGapWide),
                  Expanded(child: i < tiles.length ? tiles[i] : const SizedBox.shrink()),
                ],
              ]),
            )
          else
            for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(height: StuHome.ccGapPhone), tiles[i]],
          if (!grid) ...[
            const SizedBox(height: StuHome.cardInnerGap),
            Wrap(spacing: StuHome.chipGap, runSpacing: StuHome.chipGap, children: [
              _KTag(
                label: countText(courses.length,
                    ar1: 'دورة واحدة', ar2: 'دورتان', arFew: '{n} دورات', arMany: '{n} دورة', en1: '1 course', en: '{n} courses'),
                tone: AppTone.info,
              ),
              _KTag(label: 'sa_home_chip_progress'.tr.replaceAll('{n}', appDigits('$avg')), accent: AppAccent.sun),
              if (streakDays != null && streakDays! > 0)
                _KTag(label: 'sa_home_chip_streak'.tr.replaceAll('{n}', appDigits('$streakDays')), tone: AppTone.success)
              else if (done > 0)
                _KTag(label: 'sa_home_chip_done'.tr.replaceAll('{n}', appDigits('$done')), tone: AppTone.success),
            ]),
          ],
        ]);
      }),
    );
  }
}

/// The design's `.k-tag`: 24 high, 10 padding, radius 12, 11.5 / 700, on a tone's or an accent's tint.
class _KTag extends StatelessWidget {
  const _KTag({required this.label, this.tone = AppTone.neutral, this.accent});

  final String label;
  final AppTone tone;
  final AppAccent? accent;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final KitTone t = accent != null ? kit.accent(accent!) : appKitTone(context, tone);
    final ink = appInkOn(context, t.ink, t.tint);
    return Container(
      height: StuHome.tagH,
      padding: const EdgeInsets.symmetric(horizontal: StuHome.tagPadH),
      decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(StuHome.tagRadius)),
      child: Center(widthFactor: 1, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: ink))),
    );
  }
}

/// One course of the continue card: the subject's solid glyph, the name, "◀ the next lesson" in the subject's ink and
/// a progress ring, on the subject's tint fading into the card. [column]: the wide card's upright tile (glyph and
/// ring on top, the text under them).
class _CourseTile extends StatelessWidget {
  const _CourseTile({required this.course, required this.title, required this.line, this.column = false, this.onTap});

  final MeCourseProgress course;
  final String title;
  final String line;
  final bool column;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final key = courseSubjectKeyOf(title);
    // a course no subject is found for still gets its own colour of the set (the same one every time)
    final s = c.kit.subject(courseToneKeyOf(key, seed: title));
    final t = s.tone;
    final radius = BorderRadius.circular(StuHome.ccRadius);
    final glyph = ExcludeSemantics(
      child: Container(
        width: StuHome.ccGlyph,
        height: StuHome.ccGlyph,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: t.color,
          borderRadius: BorderRadius.circular(StuHome.ccGlyphRadius),
          boxShadow: [BoxShadow(color: t.color.withValues(alpha: .5), blurRadius: 16, offset: const Offset(0, 8), spreadRadius: -8)],
        ),
        child: kitLineGlyphForSubject(key) != null
            ? KitLineIcon(kitLineGlyphForSubject(key)!, size: StuHome.ccGlyphIcon, color: s.fg)
            : Icon(courseSubjectIcon(key), size: StuHome.ccGlyphIcon, color: s.fg),
      ),
    );
    final ringSize = column ? StuHome.ringWide : StuHome.ringPhone;
    final ring = AppProgressRing(
      value: course.progress / 100,
      tone: t,
      size: ringSize,
      stroke: StuHome.ringStroke * ringSize / StuHome.ringViewBox,
      labelStyle: StuHomeType.ringLabel(context).copyWith(color: t.ink),
      radiusFactor: StuHome.ringRadius / StuHome.ringViewBox,
      mirror: false,
    );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: StuHomeType.tileTitle(context).copyWith(color: c.textDark)),
      if (line.isNotEmpty) ...[
        const SizedBox(height: StuHome.ccTextGap),
        Row(children: [
          // the kit's play triangle, pointing to the end (left in RTL), sharp
          Transform.flip(
            flipX: Directionality.of(context) == TextDirection.rtl,
            child: CustomPaint(size: const Size.square(StuHome.ccNextIcon), painter: _PlayPainter(t.ink)),
          ),
          const SizedBox(width: StuHome.ccNextGap),
          Flexible(
            child: Text(line,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StuHomeType.tileNext(context).copyWith(color: t.ink)),
          ),
        ]),
      ],
    ]);
    final body = column
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [glyph, const Spacer(), ring]),
            const SizedBox(height: StuHome.ccInnerGap),
            text,
          ])
        : Row(children: [glyph, const SizedBox(width: StuHome.ccInnerGap), Expanded(child: text), const SizedBox(width: StuHome.ccInnerGap), ring]);
    return Semantics(
      button: onTap != null,
      label: '$title, ${appDigits('${course.progress.round()}%')}',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: t.tint, width: StuHome.ccBorder),
              // the subject's tint fading into the card (StuHome: 165° on a tile, from the end side on a row)
              gradient: column
                  // 165 deg: the tint at the top fading into the card by 62 %
                  ? LinearGradient(
                      begin: const Alignment(-.26, -1), end: const Alignment(.26, 1), colors: [t.tint, c.cardBg], stops: const [0, .62])
                  // 110 deg: the card to 40 %, then the tint at the end side
                  : LinearGradient(
                      // CSS angles are physical: the tint stays on the glyph side in both directions
                      begin: const Alignment(-1, -.36),
                      end: const Alignment(1, .36),
                      colors: [c.cardBg, t.tint],
                      stops: const [.4, 1]),
            ),
            padding: column ? const EdgeInsets.all(StuHome.ccPadWide) : StuHome.ccPadPhone,
            child: ExcludeSemantics(child: body),
          ),
        ),
      ),
    );
  }
}

/// The kit's play triangle (`M8 5v14l11-7z` in a 24 box), pointing right; the caller flips it under RTL.
class _PlayPainter extends CustomPainter {
  _PlayPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final path = Path()
      ..moveTo(8 * k, 5 * k)
      ..lineTo(8 * k, 19 * k)
      ..lineTo(19 * k, 12 * k)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PlayPainter old) => old.color != color;
}

/// The guest's "Sign in" on the phone's top band: a glass pill.
class StudentGuestSignIn extends StatelessWidget {
  const StudentGuestSignIn({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          minimumSize: const Size(AppTouch.min, AppTouch.min),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          backgroundColor: c.heroGlass,
          foregroundColor: c.onHero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline),
          ),
        ),
        child: Text('sa_guest_signin'.tr, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
