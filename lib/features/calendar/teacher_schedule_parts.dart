// lib/features/calendar/teacher_schedule_parts.dart
//
// A teacher's week on a phone (Tea2Schedule cal): the week strip, then the chosen day's classes, meetings and exams
// as cards (a live class first, filled), instead of the time grid. The Day view keeps the grid. Plain values: the
// page passes the day's events and wires the taps (the layout tests pass no-ops).
//
//   T3DayLessons(events: calEventsOnDay(shown, day), nowUtc: …, liveKeys: …, actions: …, today: true)
library;

import 'package:flutter/material.dart';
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
        CalLiveNowCard(
          key: ValueKey('t3.day.live.${e.id}'),
          event: e,
          nowUtc: nowUtc,
          onTap: actions.onTap == null ? null : () => actions.onTap!(e),
          onJoin: actions.onJoin == null ? null : () => actions.onJoin!(e),
        ),
      for (final e in rest)
        CalAgendaTile(
          key: ValueKey('t3.day.${e.id}'),
          event: e,
          nowUtc: nowUtc,
          joinable: calJoinable(e, nowUtc, liveKeys: liveKeys),
          past: calIsOver(e, nowUtc, liveKeys: liveKeys),
          actions: actions,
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
