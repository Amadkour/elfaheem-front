// lib/features/calendar/teacher_schedule_parts.dart
//
// A teacher's week on a phone (Tea2Schedule cal): the week strip, then the chosen day's classes, meetings and exams
// as cards (a live class first, filled), instead of the time grid. The Day view keeps the grid. Plain values: the
// page passes the day's events and wires the taps (the layout tests pass no-ops).
//
// «القادمة» (R2 "C"): each day's head with its count, the rows on a time rail (a dot in the kind's colour), one
// primary action at most, copy link and details under the row's ⋮.
//
//   T3DayLessons(events: calEventsOnDay(shown, day), nowUtc: …, liveKeys: …, actions: …, today: true)
//   T3DayHead(label: 'Today, Tuesday 24', count: 3) · T3RailRow(event: e, joinable: …, onJoin: …, onCopyLink: …)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/schedule_logic.dart';
import 'package:flutter_education_app/features/calendar/schedule_links.dart' show SchLinkButton;
import 'package:flutter_education_app/features/calendar/schedule_parts.dart';

class T3DayLessons extends StatelessWidget {
  const T3DayLessons({
    super.key,
    required this.events,
    required this.nowUtc,
    this.liveKeys = const {},
    this.actions = const CalTileActions(),
    this.today = false,
    this.inline = false,
    this.padding = const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xl),
  });

  /// The day's events, in time order.
  final List<CalEvent> events;
  final DateTime nowUtc;
  final Set<String> liveKeys;
  final CalTileActions actions;

  /// The day is today (an empty or finished day says so).
  final bool today;

  /// Inside a card of a page that scrolls (no list of its own).
  final bool inline;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final live = [for (final e in events) if (!e.cancelled && calIsLive(e, nowUtc, liveKeys: liveKeys)) e];
    final rest = [for (final e in events) if (!live.contains(e)) e];
    final left = rest.where((e) => !e.cancelled && !calIsOver(e, nowUtc, liveKeys: liveKeys)).length;
    final children = <Widget>[
      for (final e in live)
        T3LiveCard(
          key: ValueKey('t3.day.live.${e.id}'),
          event: e,
          onTap: actions.onTap == null ? null : () => actions.onTap!(e),
          onJoin: actions.onJoin == null ? null : () => actions.onJoin!(e),
        ),
      for (final e in rest)
        T3DayCard(
          key: ValueKey('t3.day.${e.id}'),
          event: e,
          past: calIsOver(e, nowUtc, liveKeys: liveKeys),
          onTap: actions.onTap == null ? null : () => actions.onTap!(e),
        ),
      if (events.isEmpty || (today && live.isEmpty && left == 0))
        CalFreeDay(today: today, done: events.isNotEmpty),
    ];
    if (inline) {
      return Column(key: const ValueKey('t3.day.list'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, w) in children.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.sm), w],
      ]);
    }
    return ListView.separated(
      key: const ValueKey('t3.day.list'),
      padding: padding,
      itemCount: children.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpace.sm),
      itemBuilder: (_, i) => AppReveal(index: i, group: 't3.day', rise: 8, child: children[i]),
    );
  }
}

/// One class, meeting or exam of the day (Tea2Schedule cal): start time and end under it, the kind's rule, then the
/// kind pill, the title and one quiet line.
class T3DayCard extends StatelessWidget {
  const T3DayCard({super.key, required this.event, this.past = false, this.onTap});
  final CalEvent event;
  final bool past;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    final tone = calTeacherTone(context, e);
    final color = tone?.ink ?? calEventColor(c, e);
    final struck = e.cancelled || e.declined;
    final muted = struck || past || e.ended;
    final sub = [
      if ((e.subtitle ?? '').isNotEmpty) e.subtitle!,
      if (e.online) 't5_online'.tr else if ((e.location ?? '').isNotEmpty && e.location != 'online') e.location!,
    ].join(' · ');
    return Semantics(
      button: onTap != null,
      label: '${e.title}, ${AppTime.time(e.start)}',
      child: Material(
        color: c.kit.well,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: muted ? 0.6 : 1,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.sm),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _T3Times(start: AppTime.time(e.start), end: AppTime.time(e.end)),
                  const SizedBox(width: AppSpace.sm),
                  DecoratedBox(
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: const SizedBox(width: AppSpace.xxs),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                      T3KindTag(event: e),
                      const SizedBox(height: AppSpace.xxs),
                      Text(
                        e.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, decoration: struck ? TextDecoration.lineThrough : null, decorationColor: c.textLight),
                      ),
                      if (sub.isNotEmpty) Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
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

class _T3Times extends StatelessWidget {
  const _T3Times({required this.start, required this.end, this.onFill = false});
  final String start, end;
  final bool onFill;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Text(start, maxLines: 1, style: AppType.bodyStrong(context).copyWith(color: onFill ? c.onHero : c.textDark)),
      Text(end, maxLines: 1, style: AppType.meta(context).copyWith(color: onFill ? c.onHeroMuted : c.textLight)),
    ]);
  }
}

/// The class that is running now: a danger-filled card, the live pill, the title, the join button.
class T3LiveCard extends StatelessWidget {
  const T3LiveCard({super.key, required this.event, this.onTap, this.onJoin});
  final CalEvent event;
  final VoidCallback? onTap, onJoin;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    return Semantics(
      button: onTap != null,
      label: '${'t5_live_now'.tr}: ${e.title}',
      child: Material(
        color: c.dangerBase,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(children: [
              _T3Times(start: AppTime.time(e.start), end: AppTime.time(e.end), onFill: true),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                    decoration: BoxDecoration(color: c.onHero.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Text('t5_live_now'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: c.dangerBase)),
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
                  if ((e.subtitle ?? '').isNotEmpty)
                    Text(e.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                ]),
              ),
              if (onJoin != null) ...[
                const SizedBox(width: AppSpace.sm),
                AppButton.primary(key: ValueKey('cal.join.${e.id}'), label: 't5_join'.tr, size: AppButtonSize.sm, onPressed: onJoin),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

String _comma() => AppConfig.lang == 'ar' ? '، ' : ', ';
String _tr(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// What kind of appointment it is, in its tint.
class T3KindTag extends StatelessWidget {
  const T3KindTag({super.key, required this.event});
  final CalEvent event;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    final base = calEventColor(c, e);
    final tone = calTeacherTone(context, e);
    final label = e.ended
        ? _tr('انتهى', 'Ended')
        : switch (e.source) {
            'course_weekly' => _tr('موعد أسبوعي', 'Weekly'),
            'course_session' => _tr('حصة مباشرة', 'Live class'),
            _ => calSourceLabelShort(e),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
      decoration: BoxDecoration(color: e.ended ? c.kit.track : (tone?.tint ?? base.withValues(alpha: .12)), borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600, color: e.ended ? c.textMedium : (tone?.ink ?? appInk(context, base)))),
    );
  }
}

/// The live class above the coming meetings (Tea2Schedule list `.ts-live`): what is on, who is in, back to the room.
class T3LiveBand extends StatelessWidget {
  const T3LiveBand({super.key, required this.event, required this.nowUtc, this.onTap, this.onJoin, this.onCopyLink});
  final CalEvent event;
  final DateTime nowUtc;
  final VoidCallback? onTap, onJoin;

  /// Copies the room's member link (D-2325); null: no button.
  final VoidCallback? onCopyLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    final live = c.dangerBase;
    final mins = nowUtc.difference(e.start).inMinutes;
    final on = mins <= 0
        ? 't5_live_now'.tr
        : countText(mins, ar1: 'مباشر الآن، منذ دقيقة', ar2: 'مباشر الآن، منذ دقيقتين', arFew: 'مباشر الآن، منذ {n} دقائق', arMany: 'مباشر الآن، منذ {n} دقيقة', en1: 'Live now, for a minute', en: 'Live now, for {n} minutes');
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) < 440;
      final back = onJoin == null
          ? null
          : AppButton.secondary(key: ValueKey('cal.join.${e.id}'), label: _tr('العودة إلى القاعة', 'Back to the room'), expand: narrow, onPressed: onJoin);
      return Material(
        color: live,
        borderRadius: AppRadius.cardAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  width: AppSpace.xxl,
                  height: AppSpace.xxl,
                  decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.chip)),
                  child: Icon(Icons.sensors_rounded, color: c.onHero),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(appDigits(on), style: AppType.meta(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                    Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
                    if ((e.subtitle ?? '').isNotEmpty) Text(e.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero)),
                  ]),
                ),
                if (onCopyLink != null) SchLinkButton(onCopy: onCopyLink!, onHero: true),
                if (back != null && !narrow) ...[const SizedBox(width: AppSpace.sm), back],
              ]),
              if (back != null && narrow) ...[const SizedBox(height: AppSpace.sm), back],
            ]),
          ),
        ),
      );
    });
  }
}

/// One appointment of the list (Tea2Schedule list `.ts-row`): the time and its end, the kind's glyph on a roomy card,
/// the title and one line, the kind, Join while its room is open.
class T3ListRow extends StatelessWidget {
  const T3ListRow({super.key, required this.event, this.joinable = false, this.onTap, this.onJoin, this.onCopyLink});
  final CalEvent event;
  final bool joinable;
  final VoidCallback? onTap, onJoin;

  /// Copies the row's member link, before Join (D-2325); null: no button.
  final VoidCallback? onCopyLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = event;
    final struck = e.cancelled || e.declined;
    final sub = [
      if (e.isMeeting && e.isOwner && !e.isPackageClass) _tr('أنت المنظّم', 'You organize it'),
      if ((e.subtitle ?? '').isNotEmpty) e.subtitle!,
      if (e.online) 't5_online'.tr else if ((e.location ?? '').isNotEmpty && e.location != 'online') e.location!,
    ].join(_comma());
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= 440;
      final join = joinable && onJoin != null
          ? AppButton.primary(key: ValueKey('cal.join.${e.id}'), label: 't5_join'.tr, size: AppButtonSize.sm, onPressed: onJoin)
          : null;
      return Material(
        color: e.ended ? c.kit.well : c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Row(crossAxisAlignment: wide ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
              // the times shrink before anything spills (320 px, large text)
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: AppSpace.xxxl, maxWidth: box.maxWidth * .3),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.topStart,
                  child: _T3Times(start: AppTime.time(e.start), end: _tr('حتى ${AppTime.time(e.end)}', 'to ${AppTime.time(e.end)}')),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
              if (wide) ...[AppIconBox(icon: calEventIcon(e), tone: e.ended ? null : calTeacherTone(context, e)), const SizedBox(width: AppSpace.sm)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, decoration: struck ? TextDecoration.lineThrough : null)),
                  if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  if (!wide && join != null) ...[const SizedBox(height: AppSpace.xs), join],
                ]),
              ),
              const SizedBox(width: AppSpace.sm),
              // a phone: the link button under the kind, so the title keeps its room
              Flexible(
                flex: 0,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: box.maxWidth * .3),
                  child: wide || onCopyLink == null
                      ? T3KindTag(event: e)
                      : Column(crossAxisAlignment: CrossAxisAlignment.end, children: [T3KindTag(event: e), SchLinkButton(onCopy: onCopyLink!)]),
                ),
              ),
              if (wide && onCopyLink != null) SchLinkButton(onCopy: onCopyLink!),
              if (wide && join != null) ...[const SizedBox(width: AppSpace.sm), join],
            ]),
          ),
        ),
      );
    });
  }
}

/// A day's line between the rows: "Today, Tuesday 24" and a hairline.
class T3DayLine extends StatelessWidget {
  const T3DayLine({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Row(children: [
        Flexible(flex: 3, child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600))),
        const SizedBox(width: AppSpace.sm),
        Expanded(child: Divider(height: AppBorder.hairline, color: context.colors.kit.line)),
      ]);
}

/// "Invitations waiting for you": who asks, when, I will attend / I apologise / another time.
class T3Invites extends StatelessWidget {
  const T3Invites({super.key, required this.invites, this.actions = const CalTileActions()});
  final List<CalEvent> invites;
  final CalTileActions actions;

  @override
  Widget build(BuildContext context) {
    final set = AppAreaScope.of(context);
    return AppCard(
      title: _tr('دعوات تنتظر ردّك', 'Invitations waiting for you'),
      action: AppStatusBadge(label: appDigits('${invites.length}'), tone: AppTone.warning),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, e) in invites.take(3).indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          Container(
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: Color.alphaBlend(set.tone.tint.withValues(alpha: .5), context.colors.cardBg),
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: set.a.withValues(alpha: .25), width: AppBorder.strong),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InkWell(
                onTap: actions.onTap == null ? null : () => actions.onTap!(e),
                child: Row(children: [
                  AppIconBox(icon: calEventIcon(e), tone: calTeacherTone(context, e)),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                      Text([if ((e.subtitle ?? '').isNotEmpty) e.subtitle!, AppTime.date(e.start, pattern: 'EEEE'), AppTime.time(e.start)].join(_comma()),
                          style: AppType.meta(context)),
                    ]),
                  ),
                ]),
              ),
              if (actions.onRsvp != null) ...[
                const SizedBox(height: AppSpace.sm),
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  AppButton.primary(label: _tr('سأحضر', 'I will attend'), icon: Icons.check_rounded, size: AppButtonSize.sm, onPressed: () => actions.onRsvp!(e, 'accepted')),
                  AppButton.secondary(label: _tr('أعتذر', 'Decline'), size: AppButtonSize.sm, onPressed: () => actions.onRsvp!(e, 'declined')),
                  if (actions.onTap != null)
                    AppButton.secondary(label: _tr('اقترح وقتًا', 'Another time'), size: AppButtonSize.sm, onPressed: () => actions.onTap!(e)),
                ]),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}

/// "Next": the three coming appointments, the kind's rule between the time and the title.
class T3NextCard extends StatelessWidget {
  const T3NextCard({super.key, required this.events, required this.dayOf, this.onTap, this.onAll});
  final List<CalEvent> events;

  /// "Tonight" · "Tomorrow" · "Thursday".
  final String Function(CalEvent e) dayOf;
  final ValueChanged<CalEvent>? onTap;
  final VoidCallback? onAll;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      title: _tr('التالي', 'Next'),
      action: onAll == null ? null : AppButton.ghost(size: AppButtonSize.sm, label: _tr('كل الاجتماعات', 'All meetings'), onPressed: onAll),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, e) in events.indexed) ...[
          if (i > 0) Divider(height: AppSpace.md, thickness: AppBorder.hairline, color: c.kit.line),
          InkWell(
            onTap: onTap == null ? null : () => onTap!(e),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: AppSpace.xxxl),
                  child: _T3Times(start: AppTime.time(e.start), end: dayOf(e)),
                ),
                const SizedBox(width: AppSpace.sm),
                DecoratedBox(
                  decoration: BoxDecoration(color: calTeacherTone(context, e)?.ink ?? calEventColor(c, e), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: const SizedBox(width: AppSpace.xxs),
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(e.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                    Text([calSourceLabelShort(e), if ((e.subtitle ?? '').isNotEmpty) e.subtitle!].join(_comma()),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}

/// "Show": a pill per kind, filled while it is shown.
class T3KindFilters extends StatelessWidget {
  const T3KindFilters({super.key, required this.counts, required this.filters, required this.onCat, this.orgs = const [], this.onOrg});
  final Map<CalCat, int> counts;
  final CalFilters filters;
  final ValueChanged<CalCat> onCat;
  final List<CalOrgOption> orgs;
  final ValueChanged<int>? onOrg;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: AppSpace.xs,
        runSpacing: AppSpace.xs,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(_tr('اعرض:', 'Show:'), style: AppType.meta(context)),
          for (final k in CalCat.values)
            if ((counts[k] ?? 0) > 0 || filters.hiddenCats.contains(k))
              AppChip(
                key: ValueKey('cal.filter.${k.name}'),
                label: '${calCatLabel(k)} ${appDigits('${counts[k] ?? 0}')}',
                selected: !filters.hiddenCats.contains(k),
                onTap: () => onCat(k),
              ),
          if (orgs.length > 1 && onOrg != null)
            for (final o in orgs)
              AppChip(key: ValueKey('cal.org.${o.id}'), label: o.name, selected: !filters.hiddenOrgs.contains(o.id), onTap: () => onOrg!(o.id)),
        ],
      );
}

/// The hours the week shows: from an hour before the first appointment (or now) to an hour after the last, eight at
/// least.
(int, int) calHoursFor(List<CalEvent> events, List<DateTime> days, DateTime nowWall) {
  var from = 24, to = 0;
  for (final d in days) {
    for (final e in calEventsOnDay(events, d)) {
      final s = e.wallStart, dur = e.duration.inMinutes;
      final a = calDay(s) == d ? s.hour : 0;
      final b = calDay(s) == d ? ((s.hour * 60 + s.minute + dur) / 60).ceil() : 24;
      if (a < from) from = a;
      if (b > to) to = b;
    }
    if (d == calDay(nowWall)) {
      if (nowWall.hour < from) from = nowWall.hour;
      if (nowWall.hour + 1 > to) to = nowWall.hour + 1;
    }
  }
  if (from > to) return (9, 17);
  from = (from - 1).clamp(0, 23);
  to = (to + 1).clamp(1, 24);
  if (to - from < 8) from = (to - 8).clamp(0, 16);
  if (to - from < 8) to = (from + 8).clamp(8, 24);
  return (from, to);
}

// ═════════════════════════════════════════════════════════════════════════════
//  «القادمة» on a time rail (R2 "C")
// ═════════════════════════════════════════════════════════════════════════════

/// The colour of an event's dot on the rail: a live class the primary, a meeting the second accent, an exam the
/// warning tone, anything else (a timetable class) its own kind colour.
Color t3RailColor(ThemeConfigProvider c, CalEvent e) => switch (calCatOf(e)) {
      CalCat.live => c.primary,
      CalCat.meetings => c.accent2,
      CalCat.exams => c.warning,
      CalCat.classes => calEventColor(c, e),
    };

/// A day's head in «القادمة»: "Today, Tuesday 24" and its count as a pill.
class T3DayHead extends StatelessWidget {
  const T3DayHead({super.key, required this.label, required this.count, this.today = false});
  final String label;
  final int count;
  final bool today;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        child: Row(children: [
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700))),
          if (count > 0) ...[
            const SizedBox(width: AppSpace.sm),
            AppStatusBadge(
              label: appDigits(countText(count, ar1: 'موعد واحد', ar2: 'موعدان', arFew: '{n} مواعيد', arMany: '{n} موعدًا', en1: '1 event', en: '{n} events')),
              tone: today ? AppTone.brand : AppTone.neutral,
            ),
          ],
        ]),
      );
}

/// One appointment on the time rail: the start and end, a 2 px rail with a dot in the kind's colour, then the card
/// (title, one line, the kind). At most ONE primary action, "Enter" while its room is open; the copy-link and the
/// details sit under the row's ⋮.
class T3RailRow extends StatelessWidget {
  const T3RailRow({super.key, required this.event, this.joinable = false, this.onTap, this.onJoin, this.onCopyLink});
  final CalEvent event;
  final bool joinable;
  final VoidCallback? onTap, onJoin;

  /// Copies the row's member link (D-2325); null: not in the menu.
  final VoidCallback? onCopyLink;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _row(context, box.maxWidth - _timeWidth - _railWidth));

  Widget _row(BuildContext context, double cardWidth) {
    final c = context.colors;
    final e = event;
    // a narrow card puts "Enter" under the text, so the title keeps its room
    final below = cardWidth / MediaQuery.textScalerOf(context).scale(1) < _enterBesideFrom;
    final struck = e.cancelled || e.declined;
    final muted = struck || e.ended;
    final sub = [
      if (e.isMeeting && e.isOwner && !e.isPackageClass) _tr('أنت المنظّم', 'You organize it'),
      if ((e.subtitle ?? '').isNotEmpty) e.subtitle!,
      if (e.online) 't5_online'.tr else if ((e.location ?? '').isNotEmpty && e.location != 'online') e.location!,
    ].join(_comma());
    final enter = joinable && onJoin != null && !struck
        ? AppButton.primary(key: ValueKey('cal.join.${e.id}'), label: 'r2_sch_enter'.tr, icon: Icons.videocam_rounded, size: AppButtonSize.sm, onPressed: onJoin)
        : null;
    final menu = onCopyLink == null && onTap == null
        ? null
        : PopupMenuButton<String>(
            key: ValueKey('cal.row.more.${e.id}'),
            tooltip: _tr('المزيد', 'More'),
            icon: Icon(Icons.more_vert_rounded, color: c.textMedium),
            shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
            onSelected: (v) => v == 'copy' ? onCopyLink?.call() : onTap?.call(),
            itemBuilder: (_) => [
              if (onTap != null) PopupMenuItem(value: 'open', child: Text(_tr('التفاصيل', 'Details'))),
              if (onCopyLink != null) PopupMenuItem(key: ValueKey('cal.row.copy.${e.id}'), value: 'copy', child: Text(_tr('نسخ الرابط', 'Copy the link'))),
            ],
          );
    final card = Material(
      color: e.ended ? c.kit.well : c.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.tile), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.sm, menu == null ? AppSpace.sm : 0, AppSpace.sm),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, decoration: struck ? TextDecoration.lineThrough : null)),
                  if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  const SizedBox(height: AppSpace.xxs),
                  T3KindTag(event: e),
                  if (below && enter != null) ...[const SizedBox(height: AppSpace.xs), enter],
                ]),
              ),
              if (!below && enter != null) ...[const SizedBox(width: AppSpace.sm), enter],
              ?menu,
            ]),
        ),
      ),
    );
    return Semantics(
      container: true,
      // the rail stands behind the row's whole height (a Stack, no intrinsic pass: the card holds a menu button)
      child: Stack(children: [
        PositionedDirectional(
          start: _timeWidth,
          top: 0,
          bottom: 0,
          width: _railWidth,
          child: Stack(alignment: AlignmentDirectional.topCenter, children: [
            Positioned.fill(child: Center(child: Container(width: AppBorder.focus, color: c.kit.line))),
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.md),
              child: Container(
                width: AppSpace.sm,
                height: AppSpace.sm,
                decoration: BoxDecoration(
                  color: muted ? c.textLight : t3RailColor(c, e),
                  shape: BoxShape.circle,
                  border: Border.all(color: c.cardBg, width: AppBorder.strong),
                ),
              ),
            ),
          ]),
        ),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: _timeWidth,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpace.sm),
              child: Align(
                alignment: AlignmentDirectional.topStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.topStart,
                  child: _T3Times(start: AppTime.time(e.start), end: AppTime.time(e.end)),
                ),
              ),
            ),
          ),
          const SizedBox(width: _railWidth),
          Expanded(child: Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: card)),
        ]),
      ]),
    );
  }

  static const double _timeWidth = AppSpace.xxxl;
  static const double _railWidth = AppSpace.lg;

  /// From this card width (before the text scale) "Enter" stands beside the text.
  static const double _enterBesideFrom = AppWidth.phoneMax / 2 + AppSpace.xxxl;
}
