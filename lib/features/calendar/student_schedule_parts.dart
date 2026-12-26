// lib/features/calendar/student_schedule_parts.dart — a student's own schedule: a list-only agenda (D-2200, no calendar
// grid), in plain values: the page (schedule_page.dart) turns its events into these and keeps every action.
//
//   StuSchHero        the date, the class that is on with its hot "Join", else today's count, and on the lower edge "New
//                     meeting" with the page's More menu; no tabs
//   StuNextCard       the ONE card with the next appointment (nothing is on): countdown, when, one action
//   StuInviteCard, StuKindsCard   a wide page's side column: the invitation to answer, what shows
//   StuDayHead        "Today  Tuesday 24 November  2 appointments" with a hairline to the end
//   StuSchRow         one appointment: a big time, the kind chip, the title, the teacher and one state or action
//   StuFreeDay        the dashed "Nothing today" plate
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppBreathe;
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/calendar/schedule_links.dart' show SchLinkButton;
import 'package:flutter_education_app/design/home_kit.dart' show HomePulseDot;
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/schedule_logic.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf;
import 'package:flutter_education_app/features/home/student/home_live.dart' show studentMinutes;

/// The day head's two parts: "Today" / "Tomorrow" / the weekday, then the date.
(String, String) stuSchDayHead(DateTime day, DateTime today) {
  final noon = AppTime.fromZone(DateTime(day.year, day.month, day.day, 12));
  final tomorrow = DateTime(today.year, today.month, today.day + 1);
  if (day == today) return ('today'.tr, AppTime.date(noon, pattern: 'EEEE d MMMM'));
  if (day == tomorrow) return ('sc2_tomorrow'.tr, AppTime.date(noon, pattern: 'EEEE d MMMM'));
  return (AppTime.date(noon, pattern: 'EEEE'), AppTime.date(noon, pattern: 'd MMMM'));
}

/// "2 appointments" for a day head's pill and the hero's count.
String stuSchCount(int n) => countText(n,
    ar1: 'موعد واحد', ar2: 'موعدان', arFew: '{n} مواعيد', arMany: '{n} موعدًا', en1: '1 appointment', en: '{n} appointments');

/// The hero's title: today's count, or "Nothing on today".
String stuSchHeroTitle(int today) => today <= 0
    ? 'p5s_hero_free'.tr
    : countText(today,
        ar1: 'لديك اليوم موعد واحد',
        ar2: 'لديك اليوم موعدان',
        arFew: 'لديك اليوم {n} مواعيد',
        arMany: 'لديك اليوم {n} موعدًا',
        en1: '1 appointment today',
        en: '{n} appointments today');

/// The big countdown of the next card: "On now" · "Starting now" · "In 25 min" · "In 3 hours" · "Tomorrow" · the weekday.
String stuSchCountdown(CalEvent e, DateTime nowUtc, {required bool live}) {
  if (live || calRunning(e, nowUtc)) return 'p5s_now'.tr;
  final m = e.start.difference(nowUtc).inMinutes;
  if (m < 1) return 'p5s_starts_now'.tr;
  if (m < 60) return 'p5s_in'.tr.replaceAll('{t}', studentMinutes(m));
  final day = calDay(AppTime.toZone(e.start)), today = calDay(AppTime.toZone(nowUtc));
  if (day == today) {
    final h = countText((m / 60).round(),
        ar1: 'ساعة', ar2: 'ساعتين', arFew: '{n} ساعات', arMany: '{n} ساعة', en1: '1 hour', en: '{n} hours');
    return 'p5s_in'.tr.replaceAll('{t}', h);
  }
  if (day == DateTime(today.year, today.month, today.day + 1)) return 'sc2_tomorrow'.tr;
  return AppTime.date(AppTime.fromZone(DateTime(day.year, day.month, day.day, 12)), pattern: 'EEEE');
}

/// The state shown at a row's end.
enum StuSchState { none, ended, live, waiting, cancelled }

/// A student's schedule hero (plain values): the date, what is on now or how many appointments today, the hot "Join"
/// while something is on ([onJoin]), and on the lower edge "New meeting" with the page's More menu.
class StuSchHero extends StatelessWidget {
  const StuSchHero({super.key, required this.date, required this.title, this.line, this.joinLabel, this.onJoin, this.onNew, this.menu, this.overlap = false, this.tabs});

  final String date, title;

  /// "Then the functions exam, closes 9:00": under the title on a wide page.
  final String? line;
  final String? joinLabel;
  final VoidCallback? onJoin, onNew;

  /// The page's More menu, drawn on the hero.
  final Widget? menu;

  /// The page's card rides up over the hero's lower edge.
  final bool overlap;

  /// The page's switch on the lower edge, above "New meeting" («جدولي» · «روابطي», D-2325).
  final Widget? tabs;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final join = onJoin == null
        ? null
        : AppBreathe(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: AppButton.hot(
                key: const ValueKey('stu.sch.next.action'),
                label: joinLabel ?? 'p5s_join_class'.tr,
                icon: Icons.play_arrow_rounded,
                expand: false,
                onPressed: onJoin),
          );
    return AppHero(
      overlap: overlap,
      wipe: false,
      kicker: date,
      title: title,
      subtitle: wide ? line : null,
      headAction: wide ? join : null,
      belowTitle: wide || join == null
          ? null
          : Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: Align(alignment: AlignmentDirectional.centerStart, child: join)),
      // a phone stacks the switch over "New meeting"; a wide hero keeps them on one line
      bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (tabs != null && !wide) ...[tabs!, const SizedBox(height: AppSpace.sm)],
        Row(children: [
          if (tabs != null && wide) ...[Flexible(child: tabs!), const SizedBox(width: AppSpace.sm)],
          Expanded(
            child: onNew == null
                ? const SizedBox.shrink()
                : Align(alignment: AlignmentDirectional.centerStart, child: _NewButton(onTap: onNew!)),
          ),
          ?menu,
        ]),
      ]),
    );
  }
}

/// "+ New meeting" on the hero: a card-coloured pill.
class _NewButton extends StatelessWidget {
  const _NewButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = appInk(context, c.primary);
    final shape = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      key: const ValueKey('cal.new_meeting'),
      button: true,
      label: 'p5s_new_meeting'.tr,
      excludeSemantics: true,
      child: Material(
        color: c.cardBg,
        borderRadius: shape,
        child: InkWell(
          borderRadius: shape,
          onTap: onTap,
          child: ConstrainedBox(
            // compact: a quiet pill, not a block (the hero's lower edge keeps its air)
            constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs, minWidth: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm + AppSpace.xxs),
              child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_rounded, size: AppIconSize.md, color: ink),
                const SizedBox(width: AppSpace.xxs),
                Flexible(
                  child: Text('p5s_new_meeting'.tr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Today  Tuesday 24 November  [2 appointments] ───────".
class StuDayHead extends StatelessWidget {
  const StuDayHead({super.key, required this.label, required this.date, this.count, this.today = false});

  final String label, date;
  final String? count;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = today ? appInk(context, AppAreaScope.of(context).tone.color) : c.textDark;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.md, bottom: AppSpace.sm),
      child: Row(children: [
        // on a phone the words share the line before the rule does
        Flexible(
          flex: wide ? 1 : 4,
          child: Semantics(
              header: true,
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: ink))),
        ),
        const SizedBox(width: AppSpace.xs),
        Flexible(flex: wide ? 1 : 4, child: Text(date, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        if (count != null) ...[
          const SizedBox(width: AppSpace.xs),
          Flexible(flex: wide ? 1 : 3, child: _Chip(label: count!, fg: c.textMedium, bg: c.background)),
        ],
        const SizedBox(width: AppSpace.sm),
        Expanded(flex: wide ? 3 : 1, child: Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider)),
      ]),
    );
  }
}

/// How the next card's one action looks.
enum StuNextAction { join, primary, calm }

/// The next (or live) appointment as ONE card: what, when, the countdown, one action (plain values).
class StuNextCard extends StatelessWidget {
  const StuNextCard({
    super.key,
    required this.label,
    required this.live,
    required this.icon,
    required this.tone,
    required this.title,
    this.line,
    required this.countdown,
    required this.when,
    required this.actionLabel,
    this.actionIcon,
    required this.kind,
    this.onAction,
    this.onTap,
  });

  final String label, title, countdown, when, actionLabel;
  final bool live;
  final IconData icon;
  final KitTone tone;
  final String? line;
  final IconData? actionIcon;
  final StuNextAction kind;
  final VoidCallback? onAction, onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final liveTone = c.kit.live;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final radius = BorderRadius.circular(AppRadius.block);
    final inkColor = live ? liveTone.ink : appInk(context, area.tone.color);
    final Widget button = switch (kind) {
      StuNextAction.join => AppBreathe(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: AppButton.hot(key: const ValueKey('stu.sch.next.action'), label: actionLabel, icon: actionIcon, expand: !wide, onPressed: onAction),
        ),
      StuNextAction.primary => AppButton.primary(key: const ValueKey('stu.sch.next.action'), label: actionLabel, icon: actionIcon, expand: !wide, onPressed: onAction),
      StuNextAction.calm => AppButton.tonal(key: const ValueKey('stu.sch.next.action'), label: actionLabel, icon: actionIcon, expand: !wide, onPressed: onAction),
    };
    final figure = FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(countdown, maxLines: 1, style: AppType.figureLarge(context).copyWith(color: c.textDark, fontWeight: FontWeight.w800)),
    );
    final whenText = Text(when, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context));
    final body = Padding(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          if (live) ...[HomePulseDot(color: liveTone.color), const SizedBox(width: AppSpace.xs)],
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.overline(context).copyWith(color: inkColor, fontWeight: FontWeight.w800, letterSpacing: 0)),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIconBox(icon: icon, tone: tone, size: AppTouch.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context)),
              if (line != null && line!.isNotEmpty) ...[
                const SizedBox(height: AppSpace.xxs),
                Text(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textMedium)),
              ],
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [figure, whenText])),
            const SizedBox(width: AppSpace.md),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppTouch.min * 5), child: button),
          ])
        else ...[
          figure,
          whenText,
          const SizedBox(height: AppSpace.sm),
          button,
        ],
      ]),
    );
    return Semantics(
      container: true,
      child: Material(
        color: live ? Colors.transparent : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: live ? Color.lerp(liveTone.tint, liveTone.color, .25)! : area.tone.color, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: live
              ? BoxDecoration(
                  gradient: LinearGradient(colors: [liveTone.tint, c.cardBg], stops: const [0, .7], begin: Alignment.topRight, end: Alignment.bottomLeft))
              : null,
          child: InkWell(borderRadius: radius, onTap: onTap, child: body),
        ),
      ),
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
    this.action,
    this.actionIcon,
    this.onAction,
    this.onTap,
    this.onJoin,
    this.onCopyLink,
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

  /// The row's one action ("Join the class", "See the invitation"); none: the state chip or the chevron.
  final String? action;
  final IconData? actionIcon;
  final VoidCallback? onAction, onTap, onJoin;

  /// Copies the row's member link (D-2325); null: no button.
  final VoidCallback? onCopyLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final kit = c.kit;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final live = state == StuSchState.live;
    final radius = BorderRadius.circular(AppRadius.block);
    final muted = state == StuSchState.ended || state == StuSchState.cancelled || cancelled;
    final titleStyle = AppType.tileTitle(context).copyWith(
      color: muted ? c.textMedium : c.textDark,
      decoration: cancelled || state == StuSchState.cancelled ? TextDecoration.lineThrough : null,
    );
    final Widget? chip = switch (state) {
      StuSchState.ended => _Chip(label: 'sc2_ended'.tr, fg: c.textMedium, bg: c.background),
      StuSchState.cancelled => _Chip(label: 'p5s_cancelled'.tr, fg: c.textMedium, bg: c.background),
      StuSchState.live => _LiveChip(onJoin: onJoin),
      StuSchState.waiting => action != null ? null : _Chip(label: 'sc2_waiting'.tr, fg: kit.accent(AppAccent.pink).ink, bg: kit.accent(AppAccent.pink).tint),
      StuSchState.none => null,
    };
    final Widget? button = action == null
        ? null
        : AppButton.tonal(label: action!, icon: actionIcon, size: AppButtonSize.md, expand: !wide, onPressed: onAction);
    // the link button (D-2325): before the end on a wide row; a phone's takes the chevron's place, sits beside the
    // action under the row, or under the state chip, so the title keeps its room
    final link = onCopyLink == null ? null : SchLinkButton(onCopy: onCopyLink!);
    final Widget? end = chip ??
        (wide ? button : null) ??
        (action == null
            ? (!wide && link != null ? link : ExcludeSemantics(child: Icon(Icons.chevron_right_rounded, color: c.textMedium, size: AppIconSize.md)))
            : null);
    final content = Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      // the big time over the length ("50 min", an exam: "Closes")
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppTouch.min * 1.5),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: AppSpace.xxl),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(time, maxLines: 1, style: AppType.figure(context).copyWith(color: muted ? c.textMedium : c.textDark, fontWeight: FontWeight.w800)),
            ),
            if (length.isNotEmpty)
              Text(length, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
      const SizedBox(width: AppSpace.sm),
      if (wide) ...[
        AppIconBox(icon: icon, tone: KitTone(bar, tint ?? kindTone.tint, bar), size: AppTouch.min),
        const SizedBox(width: AppSpace.sm),
      ],
      Expanded(
        flex: 6,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: titleStyle),
            _Chip(label: kind, fg: kindTone.ink, bg: kindTone.tint, icon: wide ? null : icon),
          ]),
          if (line != null && line!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.xxs),
            Text(line!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ],
        ]),
      ),
      if (wide && link != null) link,
      if (end != null) ...[
        const SizedBox(width: AppSpace.xs),
        if (end is AppButton) end else ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppTouch.min * 2), child: end),
      ],
    ]);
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
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              content,
              if (!wide && button != null && chip == null) ...[
                const SizedBox(height: AppSpace.sm),
                link == null ? button : Row(children: [Expanded(child: button), link]),
              ],
              if (!wide && link != null && chip != null) Align(alignment: AlignmentDirectional.centerEnd, child: link),
            ]),
          ),
        ]),
      ),
    );
    final live0 = kit.live;
    // a card with a 1.5 px line; the live one a tint fading to white with a soft red line; an ended or cancelled one at .62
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
  const _Chip({required this.label, required this.fg, required this.bg, this.icon});

  final String label;
  final Color fg, bg;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppBorder.focus, vertical: AppSpace.xxs),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: fg), const SizedBox(width: AppSpace.xxs)],
          Flexible(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.overline(context).copyWith(color: fg, fontWeight: FontWeight.w700, letterSpacing: 0)),
          ),
        ]),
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
      child: InkWell(
        borderRadius: shape,
        onTap: onJoin,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min, minWidth: AppTouch.min),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppBorder.focus, vertical: AppSpace.xxs),
              decoration: BoxDecoration(color: Color.lerp(live.tint, live.color, .12), borderRadius: shape),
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
      ),
    );
  }
}

/// The dashed "Nothing today" plate.
class StuFreeDay extends StatelessWidget {
  const StuFreeDay({super.key, this.text});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: CustomPaint(
        foregroundPainter: _Dashed(c.divider, AppRadius.block),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
          child: Text(text ?? 'sc2_free_day'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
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

/// The invitation still to answer, in a wide page's side column (Stu2Schedule `.sd-inv`).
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
      title: 'sc2_invite_title'.tr,
      action: Align(alignment: AlignmentDirectional.centerEnd, child: _Chip(label: appNumber(count), fg: pink.ink, bg: pink.tint)),
      padding: const EdgeInsets.all(AppSpace.md),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [pink.tint, c.cardBg], stops: const [0, .7], begin: AlignmentDirectional.topStart, end: AlignmentDirectional.bottomEnd),
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: Color.lerp(pink.tint, pink.color, .15)!, width: AppBorder.strong),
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
          AppButton.primary(label: 'sc2_invite_open'.tr, onPressed: onOpen, size: AppButtonSize.sm, expand: false),
        ]),
      ),
    );
  }
}

/// One switch of [StuKindsCard].
typedef StuKind = ({String keyName, String label, KitTone tone, IconData icon, bool on, ValueChanged<bool> onChanged});

/// "What shows in your schedule": one switch per kind, in a wide page's side column.
class StuKindsCard extends StatelessWidget {
  const StuKindsCard({super.key, required this.kinds});

  final List<StuKind> kinds;

  @override
  Widget build(BuildContext context) => AppCard(
        title: 'sp_sch_kinds_title'.tr,
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final k in kinds)
            Row(key: ValueKey('cal.filter.${k.keyName}'), children: [
              AppIconBox(icon: k.icon, tone: k.tone, size: AppSpace.xl),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                  child: Text(k.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w700))),
              AppSwitch(value: k.on, onChanged: k.onChanged, semanticLabel: k.label),
            ]),
        ]),
      );
}

/// The values of one row, from the page's event.
typedef StuSchRowValues = ({
  String time,
  String length,
  String kind,
  KitTone kindTone,
  Color bar,
  IconData icon,
  Color tint,
  String? line,
  StuSchState state,
  bool joinable,
  bool pending,
});

/// The values of one row, from the page's event.
StuSchRowValues stuSchRowOf(BuildContext context, CalEvent e, DateTime nowUtc, {Set<String> liveKeys = const {}}) {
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
  final state = e.cancelled
      ? StuSchState.cancelled
      : calIsLive(e, nowUtc, liveKeys: liveKeys) || (!meeting && !exam && calRunning(e, nowUtc) && e.courseId != null && liveKeys.contains(calLiveKeyCourse(e.courseId!)))
          ? StuSchState.live
          : calIsOver(e, nowUtc, liveKeys: liveKeys)
              ? StuSchState.ended
              : pending
                  ? StuSchState.waiting
                  : StuSchState.none;
  final icon = switch (e.source) {
    'exam' => Icons.check_box_outlined,
    'meeting' => Icons.groups_outlined,
    'course_session' || 'course_weekly' => Icons.videocam_outlined,
    _ => meeting ? Icons.groups_outlined : Icons.school_outlined,
  };
  return (
    time: AppTime.time(e.start),
    length: exam ? 'sc2_closes'.tr : (minutes > 0 ? appDigits('sa_home_minutes'.tr.replaceAll('{n}', '$minutes')) : ''),
    kind: exam ? 'sa_home_tag_exam'.tr : meeting && !e.isPackageClass ? 'sc2_tag_meeting'.tr : 'sc2_tag_class'.tr,
    kindTone: exam ? kit.accent(AppAccent.sun) : meeting ? pink : kit.accent(AppAccent.sky),
    bar: meeting ? pink.color : exam ? sun.color : subject.color,
    icon: icon,
    tint: meeting ? pink.tint : exam ? sun.tint : subject.tint,
    line: line.isEmpty ? null : line,
    state: state,
    joinable: calJoinable(e, nowUtc, liveKeys: liveKeys),
    pending: pending,
  );
}
