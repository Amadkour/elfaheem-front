// lib/features/home/student/home_hero_panels.dart — the student hero's two glass panels (the owner, v11 P5).
//
// The home is ONE column at every width: what used to be its side column now sits INSIDE the petrol hero, under the
// figures, so the day is read in the top block before anything else.
//
//   StudentHeroPanels  the two panels side by side on a wide hero, stacked on a phone
//   StudentHeroNeeds   "Needs your attention": up to [max] waiting things (a glyph by kind, the title, when it is
//                      due), then "Show all"; nothing waiting is the calm caught-up line
//   StudentHeroToday   "Today": up to [max] of today's events (the time, the course, a Live / Exam / Done word),
//                      "My schedule" at the head; a free day is one line
//
//   HeroGlassPanel / HeroGlassRow / HeroGlassGlyph / HeroGlassTag  the shell the panels are built from (public: the
//                      teacher home draws its own two panels in it)
//
// On-hero roles only (c.onHero, onHeroMuted, heroGlass, heroGlassBorder). Plain values in, callbacks out: no provider
// and no request (the home stays ONE call).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/home/home_booking.dart';
import 'package:flutter_education_app/design/app_badges.dart' show appInkOnFill;
import 'package:flutter_education_app/design/app_tokens.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/features/home/student/home_sections.dart' show StudentTodo;

/// The two panels: side by side from [sideBySideMin] px, stacked under it.
class StudentHeroPanels extends StatelessWidget {
  const StudentHeroPanels({super.key, required this.needs, this.today});

  final Widget needs;

  /// Null on the personal home (home v2): the day is the body's first card (StudentDayCard).
  final Widget? today;

  /// Narrower than this, the panels stack.
  static const double sideBySideMin = 640;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final today = this.today;
        if (today == null) return needs;
        if (box.maxWidth < sideBySideMin) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            needs,
            const SizedBox(height: AppSpace.sm),
            today,
          ]);
        }
        return IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: needs),
            const SizedBox(width: StuHome.statGap),
            Expanded(child: today),
          ]),
        );
      });
}

/// A small reminder inside "Needs your attention" (home v2): an icon and two words in a glass chip ("Complete
/// your profile", "Plan your path"). It replaces the full cards those reminders had in the body.
class StudentNudge {
  const StudentNudge({required this.id, required this.icon, required this.label, required this.onTap});
  final String id, label;
  final IconData icon;
  final VoidCallback onTap;
}

/// "Needs your attention" on the hero. [count] is every waiting thing (also those without a row); [onOpenAll] opens
/// the whole list.
class StudentHeroNeeds extends StatelessWidget {
  const StudentHeroNeeds({
    super.key,
    required this.items,
    required this.count,
    this.onOpen,
    this.onOpenAll,
    this.caughtUpLine,
    this.max = 3,
    this.nudges = const [],
    this.bookings = const [],
    this.onBooking,
    this.onBookings,
  });

  /// My open package bookings (D-3130): the ones to pay stand first, the ones the teacher answers after the to-dos.
  final List<HomeBooking> bookings;
  final ValueChanged<HomeBooking>? onBooking;

  /// All my bookings; the head's link while no other to-do has a list of its own.
  final VoidCallback? onBookings;

  /// The most bookings the panel shows.
  static const int maxBookings = 2;

  /// The small reminders under the rows; with nothing else waiting they stand alone (no "all caught up").
  final List<StudentNudge> nudges;

  final List<StudentTodo> items;
  final int count;
  final ValueChanged<StudentTodo>? onOpen;
  final VoidCallback? onOpenAll;

  /// Under "You're all caught up" when nothing waits (what comes next); null = the generic hint.
  final String? caughtUpLine;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final books = [...bookings.where((b) => b.needsMe), ...bookings.where((b) => !b.needsMe)].take(maxBookings).toList();
    final shown = items.take(max - books.length).toList();
    final all = count > 0 && onOpenAll != null;
    return HeroGlassPanel(
      title: 'home_needs_you'.tr,
      count: count + bookings.where((b) => b.needsMe).length,
      linkLabel: all ? 'show_all'.tr : (bookings.isNotEmpty && onBookings != null ? 'mbk_title'.tr : null),
      onLink: all ? onOpenAll : onBookings,
      children: [
        for (final b in books)
          if (b.needsMe) _bookingRow(context, b),
        if (count <= 0 && shown.isEmpty && (nudges.isNotEmpty || books.isNotEmpty))
          ...const <Widget>[]
        else if (count <= 0 && shown.isEmpty)
          HeroGlassRow(
            leading: HeroGlassGlyph(child: Icon(Icons.check_rounded, size: StuHome.todoGlyphIcon, color: c.onHero)),
            title: 'home_caught_up'.tr,
            sub: caughtUpLine ?? 'home_caught_up_hint'.tr,
          )
        else if (shown.isEmpty)
          // counted on the server, listed only in the attention sheet
          HeroGlassRow(
            leading: HeroGlassGlyph(child: KitLineIcon('task', size: StuHome.todoGlyphIcon, color: c.onHero)),
            title: 'home_todo'.tr,
            onTap: onOpenAll,
          )
        else
          for (final x in shown)
            HeroGlassRow(
              leading: HeroGlassGlyph(child: KitLineIcon(_glyphOf(x.kind), size: StuHome.todoGlyphIcon, color: c.onHero)),
              title: x.title,
              sub: x.subtitle,
              onTap: onOpen == null ? null : () => onOpen!(x),
            ),
        for (final b in books)
          if (!b.needsMe) _bookingRow(context, b),
        if (nudges.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xxs),
            child: Wrap(spacing: AppSpace.xs, children: [for (final (i, n) in nudges.indexed) _NudgeChip(nudge: n, index: i)]),
          ),
      ],
    );
  }

  Widget _bookingRow(BuildContext context, HomeBooking b) {
    final c = context.colors;
    final state = switch (b.step) {
      HomeBookingStep.pay || HomeBookingStep.confirm => (b.held ? 'mbk_held' : 'mbk_accepted_short').tr,
      HomeBookingStep.blocked => 'hbk_blocked'.tr,
      HomeBookingStep.waitTeacher => 'mbk_wait_teacher'.tr,
      HomeBookingStep.waitSeat => 'pkp_st_waitlisted'.tr,
    };
    return HeroGlassRow(
      key: ValueKey('home.booking.${b.enrollmentId}'),
      leading: HeroGlassGlyph(
          child: Icon(b.needsMe ? Icons.payments_outlined : Icons.hourglass_top_rounded, size: StuHome.todoGlyphIcon, color: c.onHero)),
      title: b.name,
      sub: [state, if (b.teacher.trim().isNotEmpty) b.teacher.trim()].join(' · '),
      trailing: b.needsMe
          ? HeroGlassTag(label: (b.step == HomeBookingStep.pay ? 'pkb_pay_now' : 'mbk_confirm_short').tr, action: true)
          : null,
      onTap: onBooking == null ? null : () => onBooking!(b),
    );
  }

  static String _glyphOf(String kind) => switch (kind) {
        'task' => 'task',
        'chat' => 'chat',
        _ => 'exam',
      };
}

/// "Today" on the hero: what is running or still to come first, by the clock; [now] is UTC. [courseName] names an
/// event's course (my courses), so a row reads "Mathematics" rather than a lesson's title.
class StudentHeroToday extends StatelessWidget {
  const StudentHeroToday({
    super.key,
    required this.events,
    required this.now,
    this.courseName,
    this.freeLine,
    this.onOpen,
    this.onSchedule,
    this.max = 3,
  });

  final List<CalEvent> events;
  final DateTime now;
  final String? Function(int courseId)? courseName;

  /// A free day's one line ("No classes today · Next: …").
  final String? freeLine;
  final ValueChanged<CalEvent>? onOpen;
  final VoidCallback? onSchedule;
  final int max;

  /// The rows the panel shows: running and coming events by start, then the finished ones while there is room. Pure.
  static List<CalEvent> rowsOf(List<CalEvent> events, DateTime nowUtc, {int max = 3}) {
    final day = events.where((e) => !e.declined).toList()..sort((a, b) => a.start.compareTo(b.start));
    return [...day.where((e) => e.end.isAfter(nowUtc)), ...day.where((e) => !e.end.isAfter(nowUtc))].take(max).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = rowsOf(events, now, max: max);
    return HeroGlassPanel(
      title: 'home_today'.tr,
      linkLabel: onSchedule == null ? null : 'my_schedule'.tr,
      onLink: onSchedule,
      children: [
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Text(freeLine ?? 'home_no_classes_today'.tr,
                maxLines: 3, overflow: TextOverflow.ellipsis, style: StuHomeType.meta(context).copyWith(color: c.onHeroMuted)),
          )
        else
          for (final e in rows) _eventRow(context, e),
      ],
    );
  }

  Widget _eventRow(BuildContext context, CalEvent e) {
    final c = context.colors;
    final exam = e.source == 'exam';
    final running = !e.start.isAfter(now) && e.end.isAfter(now);
    final over = !e.end.isAfter(now);
    final course = e.courseId == null ? null : courseName?.call(e.courseId!);
    final title = exam || course == null || course.trim().isEmpty ? e.title : course;
    // the line under the title: who teaches (a timetable slot) or the lesson, then where (remote / in person)
    final who = [e.title, e.subtitle ?? ''].map((x) => x.trim()).firstWhere((x) => x.isNotEmpty && x != title, orElse: () => '');
    final where = switch (e.mode) {
      'online' => 'sa_home_mode_online'.tr,
      'offline' || 'in_person' => 'sa_home_mode_in_person'.tr,
      _ => '',
    };
    final sub = [
      if (who.isNotEmpty) e.source == 'timetable' ? 'home_live_with'.tr.replaceAll('{name}', who) : who,
      if (where.isNotEmpty) where,
    ].join(AppConfig.lang == 'ar' ? '، ' : ', ');
    final tag = running && !exam
        ? 'sa_home_tag_live'.tr
        : exam
            ? 'sa_home_tag_exam'.tr
            : over
                ? 'sa_home_tag_done'.tr
                : null;
    return HeroGlassRow(
      leading: SizedBox(
        width: StuHome.agendaTimeW,
        child: Text(AppTime.clockOf(e.start),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaTime(context).copyWith(color: c.onHero)),
      ),
      title: title,
      sub: sub.isEmpty ? null : sub,
      trailing: tag == null ? null : HeroGlassTag(label: tag, live: running && !exam),
      onTap: onOpen == null ? null : () => onOpen!(e),
    );
  }
}

/// A glass panel on the hero: the head (title, a count, a link), then its rows with hairlines between them.
class HeroGlassPanel extends StatelessWidget {
  const HeroGlassPanel({super.key, required this.title, required this.children, this.count = 0, this.linkLabel, this.onLink});

  final String title;
  final List<Widget> children;
  final int count;
  final String? linkLabel;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final link = linkLabel != null && onLink != null;
    // the link keeps its 48 target; the panel gives the slack back so the head reads at the title's height
    final slack = link ? StuHome.headSlack : 0.0;
    return Container(
      padding: EdgeInsets.fromLTRB(StuHome.statTilePad, StuHome.statTilePad - slack, StuHome.statTilePad, AppSpace.xs),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(StuHome.statTileRadius),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            flex: 3,
            child: Row(children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(title,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.todoTitle(context).copyWith(color: c.onHero)),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: AppSpace.xs),
                Flexible(child: HeroGlassTag(label: appDigits('$count'))),
              ],
            ]),
          ),
          if (link)
            Flexible(
              flex: 2,
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
              onPressed: onLink,
              style: TextButton.styleFrom(
                minimumSize: const Size(AppTouch.min, AppTouch.min),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                foregroundColor: c.onHero,
              ),
              child: Text(linkLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: StuHomeType.link(context).copyWith(color: c.onHero, decoration: TextDecoration.underline, decorationColor: c.onHero)),
                ),
              ),
            ),
        ]),
        SizedBox(height: AppSpace.xxs - slack.clamp(0, AppSpace.xxs)),
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.heroGlassBorder),
          children[i],
        ],
      ]),
    );
  }
}

/// One row of a panel: [leading], the title over [sub], an optional [trailing] word; the whole row is the target.
class HeroGlassRow extends StatelessWidget {
  const HeroGlassRow({super.key, required this.leading, required this.title, this.sub, this.trailing, this.onTap, this.trailingMax = AppTouch.min * 2});

  final Widget leading;
  final String title;
  final String? sub;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// The widest the trailing word may grow.
  final double trailingMax;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTouch.min),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(children: [
          leading,
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(title,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaTitle(context).copyWith(color: c.onHero)),
              if (sub != null && sub!.isNotEmpty)
                Text(sub!,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.agendaSub(context).copyWith(color: c.onHeroMuted)),
            ]),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpace.xs),
            // the word keeps to the end; a long one gives way (ellipsis) rather than push the title out
            ConstrainedBox(constraints: BoxConstraints(maxWidth: trailingMax), child: trailing!),
          ],
        ]),
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: BorderRadius.circular(AppRadius.control), onTap: onTap, child: row),
      ),
    );
  }
}

/// A row's glyph box: a glass square with the on-hero ink.
class HeroGlassGlyph extends StatelessWidget {
  const HeroGlassGlyph({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Container(
          width: AppIconSize.hero,
          height: AppIconSize.hero,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: context.colors.heroGlass, borderRadius: BorderRadius.circular(StuHome.todoGlyphRadius)),
          child: child,
        ),
      );
}

/// A small glass word (a count, Live, Exam, Done); [live] adds the live dot before it (the word is never the colour
/// alone).
/// One reminder chip: a 48 target around a small glass pill (the icon and its label).
class _NudgeChip extends StatelessWidget {
  const _NudgeChip({required this.nudge, this.index = 0});
  final StudentNudge nudge;

  /// Its place in the row: every chip wears a colour of its own, so the eye lands on each.
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fills = [c.accent2, c.kit.subject('physics').tone.color, c.kit.subject('bio').tone.color, c.kit.subject('math').tone.color];
    final fill = fills[index % fills.length];
    final ink = appInkOnFill(context, fill);
    return Semantics(
      button: true,
      label: nudge.label,
      child: InkWell(
        key: ValueKey('home.nudge.${nudge.id}'),
        onTap: nudge.onTap,
        borderRadius: BorderRadius.circular(StuHome.tagRadius),
        child: ExcludeSemantics(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Center(
              widthFactor: 1,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.xxs, AppSpace.xxs, AppSpace.sm, AppSpace.xxs),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(StuHome.tagRadius),
                  boxShadow: [BoxShadow(color: c.textDark.withValues(alpha: .22), offset: const Offset(0, 3), blurRadius: 6, spreadRadius: -1)],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    padding: const EdgeInsets.all(AppSpace.hair),
                    decoration: BoxDecoration(color: ink, shape: BoxShape.circle),
                    child: Icon(nudge.icon, size: AppIconSize.sm, color: fill),
                  ),
                  const SizedBox(width: AppSpace.xxs),
                  Flexible(
                    child: Text(nudge.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: StuHomeType.tag(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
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

class HeroGlassTag extends StatelessWidget {
  const HeroGlassTag({super.key, required this.label, this.live = false, this.action = false});

  /// The row's one action ("Pay now"): the filled accent instead of glass.
  final bool action;

  final String label;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = action ? appInkOnFill(context, c.accent2) : c.onHero;
    return Container(
      height: StuHome.tagH,
      padding: const EdgeInsets.symmetric(horizontal: StuHome.tagPadH),
      decoration: BoxDecoration(
        color: action ? c.accent2 : c.heroGlass,
        borderRadius: BorderRadius.circular(StuHome.tagRadius),
        border: Border.all(color: action ? c.accent2 : c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (live) ...[
          Container(
            width: AppSpace.xs,
            height: AppSpace.xs,
            decoration: BoxDecoration(color: c.kit.live.color, shape: BoxShape.circle),
          ),
          const SizedBox(width: AppSpace.xxs),
        ],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: StuHomeType.tag(context).copyWith(color: ink))),
      ]),
    );
  }
}
