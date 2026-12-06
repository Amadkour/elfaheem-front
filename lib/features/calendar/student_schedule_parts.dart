// lib/features/calendar/student_schedule_parts.dart — a student's own schedule (redesign Stu2Schedule?screen=list),
// in plain values: the page (schedule_page.dart) turns its events into these and keeps every action.
//
//   StuSchHero        the date, the live class ("Maths class is on now") or what is next, "Join the class", and on
//                     the lower edge the Appointments / Calendar switch with the round "+" (a new meeting)
//   StuWeekStrip      Saturday to Friday, today filled, a dot under a day that holds something
//   StuDayHead        "Today  Tuesday 24 November" with a hairline to the end
//   StuSchRow         one appointment: the time over the length, the subject bar, the title with its kind tag,
//                     the line under it and the state at the end (ended · on now · not answered)
//   StuFreeDay        the dashed "Free day" plate
//   StuInviteCard     the web side column's "Invitation for you"
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppBreathe;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/home_kit.dart' show HomePulseDot;
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/schedule_logic.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf;

/// The course or subject an event belongs to, as the hero names it ("Maths: functions" → "Maths").
String stuSchSubjectOf(CalEvent e) {
  final i = e.title.indexOf(':');
  return (i > 0 ? e.title.substring(0, i) : e.title).trim();
}

/// The hero's line on wide screens: what comes after the live class (an exam says when it closes).
String? stuSchAfterLine(CalEvent? next) {
  if (next == null) return null;
  final key = next.source == 'exam' ? 'sc2_sch_after_exam' : 'sc2_sch_after';
  return key.tr.replaceAll('{title}', next.title).replaceAll('{time}', AppTime.time(next.source == 'exam' ? next.end : next.start));
}

/// The day's name in the strip: "Today", else the short weekday ("Sat"; Arabic drops the article: "سبت").
String stuSchStripLabel(DateTime day, DateTime today) {
  if (day == today) return 'today'.tr;
  final noon = AppTime.fromZone(DateTime(day.year, day.month, day.day, 12));
  if (AppConfig.lang != 'ar') return AppTime.date(noon, pattern: 'EEE');
  final w = AppTime.date(noon, pattern: 'EEEE');
  return w.startsWith('ال') ? w.substring(2) : w;
}

/// The day head's two parts: "Today" / "Tomorrow" / the weekday, then the date.
(String, String) stuSchDayHead(DateTime day, DateTime today) {
  final noon = AppTime.fromZone(DateTime(day.year, day.month, day.day, 12));
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  if (day == today) return ('today'.tr, AppTime.date(noon, pattern: 'EEEE d MMMM'));
  if (day == tomorrow) return ('sc2_tomorrow'.tr, AppTime.date(noon, pattern: 'EEEE d MMMM'));
  return (AppTime.date(noon, pattern: 'EEEE'), AppTime.date(noon, pattern: 'd MMMM'));
}

/// The state shown at a row's end.
enum StuSchState { none, ended, live, waiting }

/// A student's schedule hero (plain values).
class StuSchHero extends StatelessWidget {
  const StuSchHero({
    super.key,
    required this.date,
    required this.calendar,
    required this.onTab,
    this.liveName,
    this.nextTitle,
    this.nextAt,
    this.afterLine,
    this.onJoin,
    this.onNew,
    this.menu,
    this.bare = false,
  });

  /// The page could not load: no hero, only the switch and "+" on the page.
  final bool bare;

  final String date;

  /// The Calendar tab is open (else Appointments).
  final bool calendar;
  final ValueChanged<bool> onTab;

  /// The live class's subject ("Maths"); null when nothing is on.
  final String? liveName;
  final String? nextTitle, nextAt, afterLine;
  final VoidCallback? onJoin, onNew;

  /// The page's More menu, drawn on the hero.
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    if (bare) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xl, AppSpace.md, 0),
        child: Row(children: [
          if (wide) ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.strip), child: StuSchTabs(calendar: calendar, onTab: onTab)) else Expanded(child: StuSchTabs(calendar: calendar, onTab: onTab)),
          if (wide) const Spacer(),
          if (onNew != null) ...[const SizedBox(width: AppSpace.sm), _NewButton(onTap: onNew!, label: wide)],
          if (menu != null) ...[const SizedBox(width: AppSpace.xxs), menu!],
        ]),
      );
    }
    final word = 'sc_sch_on_now'.tr;
    final title = liveName != null
        ? '${'sc2_sch_live_title'.tr.replaceAll('{name}', liveName!)} $word'
        : nextTitle != null
            ? 'sc_sch_next'.tr.replaceAll('{title}', nextTitle!)
            : 'sc_sch_nothing'.tr;
    final join = liveName != null && onJoin != null
        ? AppBreathe(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: AppButton.hot(label: 'sc_sch_join'.tr, icon: Icons.play_arrow_rounded, onPressed: onJoin),
          )
        : null;
    final tabs = StuSchTabs(calendar: calendar, onTab: onTab);
    return AppHero(
      overlap: false,
      wipe: false,
      kicker: date,
      title: title,
      subtitle: liveName != null ? (wide ? afterLine : null) : nextAt,
      trailing: wide && join != null ? Align(alignment: AlignmentDirectional.centerEnd, child: join) : null,
      actions: [if (!wide && join != null) Align(alignment: AlignmentDirectional.centerStart, child: join)],
      bottom: Row(children: [
        if (wide) ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppWidth.strip), child: tabs) else Expanded(child: tabs),
        if (wide) const Spacer(),
        if (onNew != null) ...[
          const SizedBox(width: AppSpace.sm),
          _NewButton(onTap: onNew!, label: wide),
        ],
        if (menu != null) ...[const SizedBox(width: AppSpace.xxs), menu!],
      ]),
    );
  }
}

/// The hero's Appointments / Calendar switch: a card-coloured track, the chosen side raised in the ink.
class StuSchTabs extends StatelessWidget {
  const StuSchTabs({super.key, required this.calendar, required this.onTab});

  final bool calendar;
  final ValueChanged<bool> onTab;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget side(bool cal) {
      final on = cal == calendar;
      final ink = on ? appInk(context, c.primary) : c.textMedium;
      return Expanded(
        child: Semantics(
          key: ValueKey(cal ? 'cal.tab.calendar' : 'cal.tab.list'),
          button: true,
          selected: on,
          child: AnimatedContainer(
            duration: AppMotion.of(context).base,
            curve: AppMotion.curve,
            decoration: BoxDecoration(
              color: on ? c.background : c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              boxShadow: on ? AppElevation.of(context, 1) : null,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                onTap: on ? null : () => onTab(cal),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(cal ? Icons.calendar_today_outlined : Icons.format_list_bulleted_rounded, size: AppIconSize.md, color: ink),
                      const SizedBox(width: AppSpace.xs),
                      Flexible(
                        child: Text((cal ? 'sc2_tab_cal' : 'sc2_tab_list').tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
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

    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(children: [side(false), side(true)]),
    );
  }
}

/// The round "+" on the hero (wide: "+ Meeting").
class _NewButton extends StatelessWidget {
  const _NewButton({required this.onTap, required this.label});

  final VoidCallback onTap;
  final bool label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = appInk(context, c.primary);
    final shape = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      key: const ValueKey('cal.new_meeting'),
      button: true,
      label: 'sc2_new'.tr,
      excludeSemantics: true,
      child: Material(
        color: c.cardBg,
        borderRadius: shape,
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min + AppSpace.xs, minWidth: AppTouch.min + AppSpace.xs),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: label ? AppSpace.md : AppSpace.xs),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_rounded, size: AppIconSize.lg, color: ink),
                if (label) ...[
                  const SizedBox(width: AppSpace.xs),
                  Text('sc2_new'.tr, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Saturday to Friday: today filled in the area's colour, a dot under a day that holds something.
class StuWeekStrip extends StatelessWidget {
  const StuWeekStrip({super.key, required this.days, required this.today, required this.dotOf, this.onPick});

  final List<DateTime> days;
  final DateTime today;

  /// The dot under a day (null: nothing that day).
  final Color? Function(DateTime day) dotOf;
  final ValueChanged<DateTime>? onPick;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final num = AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w800);
    final pill = BorderRadius.circular(AppRadius.control);
    // the design's `.sd-strip`: a well track, the chosen day a 160-degree gradient pill with its own glow
    return Container(
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(color: c.kit.track, borderRadius: BorderRadius.circular(AppRadius.block)),
      child: Row(spacing: AppSpace.xxs, children: [
        for (final d in days)
          Expanded(
            child: Builder(builder: (context) {
              final on = d == today;
              final dot = dotOf(d);
              final ink = on ? set.btnFg : c.textDark;
              return Semantics(
                button: onPick != null,
                selected: on,
                child: Material(
                  type: MaterialType.transparency,
                  child: Ink(
                    decoration: BoxDecoration(
                      borderRadius: pill,
                      gradient: on
                          ? LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomRight, colors: [set.btnA, set.btnB])
                          : null,
                      boxShadow: on ? AppShadow.button(context, set.btnB) : null,
                    ),
                    child: InkWell(
                    borderRadius: pill,
                    onTap: onPick == null ? null : () => onPick!(d),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(stuSchStripLabel(d, today),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.meta(context).copyWith(color: on ? ink : c.textMedium, fontWeight: FontWeight.w700)),
                        Text(AppTime.date(AppTime.fromZone(DateTime(d.year, d.month, d.day, 12)), pattern: 'd'),
                            maxLines: 1, style: num.copyWith(color: ink)),
                        const SizedBox(height: AppSpace.xxs),
                        Container(
                          width: AppSpace.xs - AppBorder.focus,
                          height: AppSpace.xs - AppBorder.focus,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: dot == null ? Colors.transparent : (on ? ink : dot),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  ),
                ),
              );
            }),
          ),
      ]),
    );
  }
}

/// "Today  Tuesday 24 November ───────".
class StuDayHead extends StatelessWidget {
  const StuDayHead({super.key, required this.label, required this.date});

  final String label, date;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.sm),
      child: Row(children: [
        Semantics(header: true, child: Text(label, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w800))),
        const SizedBox(width: AppSpace.xs),
        Flexible(child: Text(date, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider)),
      ]),
    );
  }
}

/// One appointment (plain values).
class StuSchRow extends StatelessWidget {
  const StuSchRow({
    super.key,
    required this.time,
    required this.length,
    required this.title,
    required this.kind,
    required this.kindTone,
    required this.bar,
    required this.icon,
    this.tint,
    this.line,
    this.state = StuSchState.none,
    this.cancelled = false,
    this.onTap,
    this.onJoin,
  });

  final String time, length, title, kind;
  final KitTone kindTone;

  /// The subject's colour on the start edge.
  final Color bar;
  final IconData icon;

  /// The icon box's tint (the subject's); the kind's when null.
  final Color? tint;
  final String? line;
  final StuSchState state;
  final bool cancelled;
  final VoidCallback? onTap, onJoin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final live = state == StuSchState.live;
    final radius = BorderRadius.circular(AppRadius.block);
    final muted = state == StuSchState.ended || cancelled;
    final titleStyle = AppType.tileTitle(context).copyWith(
      color: muted ? c.textMedium : c.textDark,
      decoration: cancelled ? TextDecoration.lineThrough : null,
    );
    final Widget? end = switch (state) {
      StuSchState.ended => _Chip(label: 'sc2_ended'.tr, fg: c.textMedium, bg: c.background),
      StuSchState.live => _LiveChip(onJoin: onJoin),
      StuSchState.waiting => _Chip(label: 'sc2_waiting'.tr, fg: kit.accent(AppAccent.pink).ink, bg: kit.accent(AppAccent.pink).tint),
      StuSchState.none => null,
    };
    final body = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(0, AppSpace.sm, AppSpace.sm, AppSpace.sm),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            width: AppSpace.xxs + AppBorder.focus,
            decoration: BoxDecoration(
              color: bar,
              borderRadius: const BorderRadiusDirectional.horizontal(end: Radius.circular(AppRadius.chip)),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          // the time over the length ("50 min", an exam: "Closes")
          Flexible(
            flex: 2,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: AppSpace.xxl),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(time,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.bodyStrong(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
                if (length.isNotEmpty)
                  Text(length, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          if (wide) ...[
            Center(child: AppIconBox(icon: icon, tone: KitTone(bar, tint ?? kindTone.tint, bar), size: AppTouch.min)),
            const SizedBox(width: AppSpace.sm),
          ],
          Expanded(
            flex: 6,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
                _Chip(label: kind, fg: kindTone.ink, bg: kindTone.tint),
              ]),
              if (line != null && line!.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ],
            ]),
          ),
          if (end != null) ...[
            const SizedBox(width: AppSpace.xs),
            Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppTouch.min * 2), child: end)),
          ],
        ]),
      ),
    );
    final live0 = kit.live;
    // the design's `.sd-ev`: a card with a 1.5 px line; the live one a tint fading to white with a soft red line; an
    // ended or cancelled one at .62
    final card = Material(
      color: live ? Colors.transparent : c.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: live ? Color.lerp(live0.tint, live0.color, .25)! : c.divider, width: AppBorder.strong),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: live
            ? BoxDecoration(
                gradient: LinearGradient(colors: [live0.tint, c.cardBg], stops: const [0, .7], begin: Alignment.topRight, end: Alignment.bottomLeft))
            : null,
        child: InkWell(borderRadius: radius, onTap: onTap, child: body),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: Semantics(button: onTap != null, child: muted ? Opacity(opacity: .62, child: card) : card),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.fg, required this.bg});

  final String label;
  final Color fg, bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppBorder.focus, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppType.overline(context).copyWith(color: fg, fontWeight: FontWeight.w700, letterSpacing: 0)),
      );
}

/// "On now" with the pulsing dot; it joins the class.
class _LiveChip extends StatelessWidget {
  const _LiveChip({this.onJoin});

  final VoidCallback? onJoin;

  @override
  Widget build(BuildContext context) {
    final live = context.colors.kit.live;
    final shape = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: onJoin != null,
      label: 'sc_sch_join'.tr,
      child: Material(
        color: Color.lerp(live.tint, live.color, .12),
        borderRadius: shape,
        child: InkWell(
          borderRadius: shape,
          onTap: onJoin,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppBorder.focus, vertical: AppSpace.xxs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              HomePulseDot(color: live.color),
              const SizedBox(width: AppSpace.xxs),
              Flexible(
                child: Text('sc2_live'.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.overline(context).copyWith(color: live.ink, fontWeight: FontWeight.w800, letterSpacing: 0)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The dashed "Free day" plate.
class StuFreeDay extends StatelessWidget {
  const StuFreeDay({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: CustomPaint(
        foregroundPainter: _Dashed(c.divider, AppRadius.block),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
          child: Text('sc2_free_day'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
        ),
      ),
    );
  }
}

class _Dashed extends CustomPainter {
  _Dashed(this.color, this.radius);

  final Color color;
  final double radius;

  static const double _dash = 6, _gap = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.strong / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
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
  bool shouldRepaint(_Dashed old) => old.color != color || old.radius != radius;
}

/// The web side column's "Invitation for you": the first meeting waiting for an answer.
class StuInviteCard extends StatelessWidget {
  const StuInviteCard({super.key, required this.count, required this.title, required this.when, this.from, required this.onOpen});

  final int count;
  final String title, when;
  final String? from;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pink = c.kit.accent(AppAccent.pink);
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Semantics(header: true, child: Text('sc2_invite_title'.tr, style: AppType.section(context)))),
          _Chip(label: '$count', fg: pink.ink, bg: pink.tint),
        ]),
        const SizedBox(height: AppSpace.sm),
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [pink.tint, c.cardBg], begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd),
            borderRadius: BorderRadius.circular(AppRadius.block),
            border: Border.all(color: pink.tint, width: AppBorder.strong),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
            if (from != null && from!.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xs),
              Text(from!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ],
            const SizedBox(height: AppSpace.xs),
            Text(when, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            const SizedBox(height: AppSpace.sm),
            AppButton.primary(label: 'sc2_invite_open'.tr, onPressed: onOpen, size: AppButtonSize.sm),
          ]),
        ),
      ]),
    );
  }
}

/// One kind of the "What shows in your schedule" card (plain values).
class StuKind {
  const StuKind({required this.keyName, required this.label, required this.color, required this.icon, required this.on, required this.onChanged});

  final String keyName, label;
  final Color color;
  final IconData icon;
  final bool on;
  final ValueChanged<bool> onChanged;
}

/// The web side column's "What shows in your schedule": a coloured icon box, the kind and its switch (Stu2Schedule
/// `.sd-kinds`).
class StuKindsCard extends StatelessWidget {
  const StuKindsCard({super.key, required this.kinds});

  final List<StuKind> kinds;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Semantics(header: true, child: Text('sp_sch_kinds_title'.tr, style: AppType.section(context))),
        const SizedBox(height: AppSpace.sm),
        for (final k in kinds)
          Padding(
            key: ValueKey('cal.filter.${k.keyName}'),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs + AppBorder.focus),
            child: Row(children: [
              AppIconBox(icon: k.icon, tone: KitTone(k.color, Color.lerp(c.cardBg, k.color, .14)!, k.color), size: AppSpace.xl),
              const SizedBox(width: AppSpace.sm),
              Expanded(child: Text(k.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700))),
              AppSwitch(value: k.on, onChanged: k.onChanged, semanticLabel: k.label),
            ]),
          ),
      ]),
    );
  }
}

/// The values of one row, from the page's event.
({String time, String length, String kind, KitTone kindTone, Color bar, IconData icon, Color tint, String? line, StuSchState state})
    stuSchRowOf(BuildContext context, CalEvent e, DateTime nowUtc, {Set<String> liveKeys = const {}}) {
  final c = context.colors;
  final kit = c.kit;
  final exam = e.source == 'exam';
  final meeting = e.isMeeting;
  final sep = AppConfig.lang == 'ar' ? '، ' : ', ';
  final where = switch (e.mode) {
    'online' => 'sa_home_mode_online'.tr,
    'offline' || 'in_person' => 'sa_home_mode_in_person'.tr,
    _ => '',
  };
  final pending = meeting && e.myStatus == 'pending';
  final line = [
    if ((e.subtitle ?? '').trim().isNotEmpty) e.subtitle!.trim(),
    if (meeting && e.isOwner) 'sc2_you_organise'.tr,
    if (pending) 'sc2_not_answered'.tr else if (!exam && where.isNotEmpty) where,
  ].join(sep);
  final subject = kit.subject(courseSubjectKeyOf(e.title)).tone;
  final pink = kit.accent(AppAccent.pink);
  final sun = kit.accent(AppAccent.sun);
  final minutes = e.end.difference(e.start).inMinutes;
  final state = calIsLive(e, nowUtc, liveKeys: liveKeys) || (!meeting && !exam && calRunning(e, nowUtc) && e.courseId != null && liveKeys.contains(calLiveKeyCourse(e.courseId!)))
      ? StuSchState.live
      : calIsOver(e, nowUtc, liveKeys: liveKeys)
          ? StuSchState.ended
          : pending
              ? StuSchState.waiting
              : StuSchState.none;
  return (
    time: AppTime.time(e.start),
    length: exam ? 'sc2_closes'.tr : (minutes > 0 ? 'sa_home_minutes'.tr.replaceAll('{n}', '$minutes') : ''),
    kind: exam ? 'sa_home_tag_exam'.tr : meeting ? 'sc2_tag_meeting'.tr : 'sc2_tag_class'.tr,
    kindTone: exam ? kit.accent(AppAccent.sun) : meeting ? pink : kit.accent(AppAccent.sky),
    bar: meeting ? pink.color : exam ? sun.color : subject.color,
    icon: exam ? Icons.check_box_outlined : meeting ? Icons.groups_outlined : Icons.videocam_outlined,
    tint: meeting ? pink.tint : exam ? sun.tint : subject.tint,
    line: line.isEmpty ? null : line,
    state: state,
  );
}
