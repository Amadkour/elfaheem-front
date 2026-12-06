// lib/features/calendar/teacher_schedule_parts.dart
//
// A teacher's week on a phone (Tea2Schedule cal): the week strip, then the chosen day's classes, meetings and exams
// as cards (a live class first, filled), instead of the time grid. The Day view keeps the grid. Plain values: the
// page passes the day's events and wires the taps (the layout tests pass no-ops).
//
//   T3DayLessons(events: calEventsOnDay(shown, day), nowUtc: …, liveKeys: …, actions: …, today: true)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppReveal;
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/schedule_logic.dart';
import 'package:flutter_education_app/features/calendar/schedule_parts.dart';

class T3DayLessons extends StatelessWidget {
  const T3DayLessons({
    super.key,
    required this.events,
    required this.nowUtc,
    this.liveKeys = const {},
    this.actions = const CalTileActions(),
    this.today = false,
    this.padding = const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, AppSpace.xl),
  });

  /// The day's events, in time order.
  final List<CalEvent> events;
  final DateTime nowUtc;
  final Set<String> liveKeys;
  final CalTileActions actions;

  /// The day is today (an empty or finished day says so).
  final bool today;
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
    final color = calEventColor(c, e);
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
        color: c.cardBg,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Opacity(
            opacity: muted ? 0.6 : 1,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.md),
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.pill)),
                        child: Text(calSourceLabelShort(e), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: appInk(context, color))),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        e.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.section(context).copyWith(decoration: struck ? TextDecoration.lineThrough : null, decorationColor: c.textLight),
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
        borderRadius: AppRadius.cardAll,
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
