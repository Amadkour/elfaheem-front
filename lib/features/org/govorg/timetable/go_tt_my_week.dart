// lib/features/org/govorg/timetable/go_tt_my_week.dart — «جدولي»: the signed-in person's own week (plan §4.8, T10).
// Back: GET /tt/me/week?on= (features/org/govorg/timetable/myweek.py). Read only: the server answers with the person's
// own meetings from the PUBLISHED version, so nothing here edits anything. Times go through AppTime; a student whose
// registration is not final sees the default groups with a «مبدئي» chip; a meeting of an odd / even week carries its label.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../admin/admin_common.dart' show t, asBool, asMap, asMapList, asStr, asStrOrNull;
import '../../org_providers.dart' show orgBase;
import '../go_common.dart';

/// Help page id of the page (exists in the help seed: the timetable's page).
const goTtMyWeekHelpId = 'org.timetable';

String _s(String key, String ar, String en) {
  final v = translate(key);
  return v == key ? t(ar, en) : v;
}

/// One dated meeting of the person's week.
class GoTtMyItem {
  const GoTtMyItem({required this.date, this.day = '', this.start = '', this.end = '', this.title = '', this.room, this.kind = '', this.role = '', this.provisional = false, this.parity, this.exceptionText});

  factory GoTtMyItem.fromJson(Map<String, dynamic> j) {
    final e = j['exception'] is Map ? asMap(j['exception']) : null;
    final ex = e == null ? '' : t(asStr(e['text_ar']), asStr(e['text_en']));
    return GoTtMyItem(
      date: DateTime.tryParse(asStr(j['date'])) ?? DateTime(2000),
      day: asStr(j['day']),
      start: asStr(j['start']),
      end: asStr(j['end']),
      title: asStr(j['title']),
      room: asStrOrNull(j['room']),
      kind: asStr(j['kind']),
      role: asStr(j['role']),
      provisional: asBool(j['provisional']),
      parity: asStrOrNull(j['parity']),
      exceptionText: ex.isEmpty ? null : ex,
    );
  }

  final DateTime date;
  final String day;
  final String start;
  final String end;
  final String title;
  final String? room;
  final String kind;
  final String role;
  final bool provisional;

  /// 'odd' | 'even' | null (every week).
  final String? parity;
  final String? exceptionText;
}

class GoTtMyWeek {
  const GoTtMyWeek({this.on, this.weekStart, this.versionId, this.roles = const [], this.items = const [], this.termStart});

  factory GoTtMyWeek.fromJson(Map<String, dynamic> j) => GoTtMyWeek(
        on: DateTime.tryParse(asStr(j['on'])),
        weekStart: DateTime.tryParse(asStr(j['week_start'])),
        versionId: j['version_id'] == null ? null : int.tryParse('${j['version_id']}'),
        roles: [for (final r in (j['roles'] is List ? j['roles'] as List : const [])) '$r'],
        items: [for (final m in asMapList(j['items'])) GoTtMyItem.fromJson(m)],
        termStart: DateTime.tryParse(asStr(j['term_start'])),
      );

  final DateTime? on;
  final DateTime? weekStart;
  final int? versionId;
  final List<String> roles;
  final List<GoTtMyItem> items;

  /// Set when the week asked for is before the term (T11): the page says when teaching starts and jumps there.
  final DateTime? termStart;

  /// No published version yet (the server answers an empty week with `version_id: null`).
  bool get unpublished => versionId == null;
}

class GoTtMyWeekApi {
  GoTtMyWeekApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  Future<GoTtMyWeek> week(DateTime on) async {
    final d = '${on.year.toString().padLeft(4, '0')}-${on.month.toString().padLeft(2, '0')}-${on.day.toString().padLeft(2, '0')}';
    return GoTtMyWeek.fromJson(asMap(await _api.get('$orgBase/orgs/$orgId/govorg/tt/me/week?on=$d')));
  }
}

/// «جدولي»: loads the week of [initial] (today) and moves by whole weeks.
class GoTtMyWeekPage extends StatefulWidget {
  const GoTtMyWeekPage({super.key, required this.orgId, this.initial, this.api});

  final int orgId;
  final DateTime? initial;
  final GoTtMyWeekApi? api;

  @override
  State<GoTtMyWeekPage> createState() => _GoTtMyWeekPageState();
}

class _GoTtMyWeekPageState extends State<GoTtMyWeekPage> {
  late DateTime _on = widget.initial ?? DateTime.now();
  late final GoTtMyWeekApi _api = widget.api ?? GoTtMyWeekApi(widget.orgId);

  void _move(int days) => setState(() => _on = _on.add(Duration(days: days)));

  @override
  Widget build(BuildContext context) {
    final on = _on;
    return GoLoader<GoTtMyWeek>(
      key: ValueKey('${on.year}-${on.month}-${on.day}'),
      load: () => _api.week(on),
      builder: (context, w, reload) => GoTtMyWeekView(week: w, onPrev: () => _move(-7), onNext: () => _move(7), onToday: () => setState(() => _on = DateTime.now()), onJump: (d) => setState(() => _on = d)),
    );
  }
}

/// Plain-values body (no provider, no request): the harness tests this.
class GoTtMyWeekView extends StatelessWidget {
  const GoTtMyWeekView({super.key, required this.week, this.onPrev, this.onNext, this.onToday, this.onJump});

  final GoTtMyWeek week;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onToday;

  /// Opens the week of a date (the term's first week from the before-the-term notice).
  final ValueChanged<DateTime>? onJump;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final start = week.weekStart;
    final ts = week.termStart;
    final days = <DateTime, List<GoTtMyItem>>{};
    for (final i in week.items) {
      days.putIfAbsent(DateTime(i.date.year, i.date.month, i.date.day), () => []).add(i);
    }
    final keys = days.keys.toList()..sort();
    return ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, crossAxisAlignment: WrapCrossAlignment.center, children: [
          IconButton(tooltip: _s('gov_tt_my_prev', 'الأسبوع السابق', 'Previous week'), onPressed: onPrev, icon: const Icon(Icons.chevron_left_rounded)),
          if (start != null) Text(_s('gov_tt_my_week_of', 'أسبوع', 'Week of') + ' ${AppTime.wall(start, pattern: 'd MMM')}', style: AppType.section(context)),
          IconButton(tooltip: _s('gov_tt_my_next', 'الأسبوع التالي', 'Next week'), onPressed: onNext, icon: const Icon(Icons.chevron_right_rounded)),
          TextButton(onPressed: onToday, child: Text(_s('gov_tt_my_today', 'هذا الأسبوع', 'This week'))),
        ]),
        const SizedBox(height: AppSpace.md),
        if (week.unpublished)
          AppEmpty(icon: Icons.event_busy_rounded, title: _s('gov_tt_my_unpub_title', 'لا يوجد جدول منشور بعد', 'No published timetable yet'), message: _s('gov_tt_my_unpub_body', 'يظهر جدولك هنا فور نشر جدول الكلية.', 'Your week appears here once the faculty publishes its timetable.'))
        else if (keys.isEmpty && ts != null)
          AppEmpty(
            icon: Icons.event_rounded,
            title: _s('gov_tt_my_before_title', 'يبدأ الفصل يوم {d}', 'The term starts on {d}').replaceAll('{d}', AppTime.wall(ts, pattern: 'EEEE d MMM')),
            message: _s('gov_tt_my_before_body', 'لا لقاءات قبل بداية الدراسة.', 'There are no meetings before teaching starts.'),
            actionLabel: onJump == null ? null : _s('gov_tt_my_before_go', 'اذهب إلى أول أسبوع', 'Go to the first week'),
            onAction: onJump == null ? null : () => onJump!(ts),
          )
        else if (keys.isEmpty)
          AppEmpty(icon: Icons.free_breakfast_rounded, title: _s('gov_tt_my_empty_title', 'لا لقاءات في هذا الأسبوع', 'No meetings this week'), message: _s('gov_tt_my_empty_body', 'قد يكون الأسبوع عطلة أو لا تُسجَّل لك لقاءات فيه.', 'It may be a holiday week, or you have no meetings in it.'))
        else
          for (final d in keys) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: Semantics(header: true, child: Text(AppTime.wall(d, pattern: 'EEEE d MMM'), style: AppType.section(context).copyWith(color: c.textDark))),
            ),
            for (final i in days[d]!..sort((a, b) => a.start.compareTo(b.start))) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: _MeetingCard(item: i)),
            const SizedBox(height: AppSpace.sm),
          ],
      ],
    );
  }
}

class _MeetingCard extends StatelessWidget {
  const _MeetingCard({required this.item});

  final GoTtMyItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final teacher = item.role == 'instructor';
    final parity = item.parity;
    final range = AppTime.clockRange(item.start, item.end);
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.schedule_rounded, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(range, style: AppType.bodyStrong(context))),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(item.title, style: AppType.body(context), maxLines: 3, overflow: TextOverflow.ellipsis),
        if (item.room != null && item.room!.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            Icon(Icons.meeting_room_rounded, size: AppIconSize.sm, color: c.textMedium),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(item.room!, style: AppType.meta(context).copyWith(color: c.textMedium), maxLines: 2, overflow: TextOverflow.ellipsis)),
          ]),
        ],
        const SizedBox(height: AppSpace.sm),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppStatusBadge(label: teacher ? _s('gov_tt_my_role_teach', 'أُدرِّس', 'I teach') : _s('gov_tt_my_role_attend', 'أحضر', 'I attend'), tone: teacher ? AppTone.brand : AppTone.info),
          if (item.provisional) AppStatusBadge(label: _s('gov_tt_my_provisional', 'مبدئي', 'Provisional'), tone: AppTone.warning, icon: Icons.hourglass_empty_rounded),
          if (parity == 'odd') AppStatusBadge(label: _s('gov_tt_my_odd', 'أسبوع فردي', 'Odd week'), tone: AppTone.gold),
          if (parity == 'even') AppStatusBadge(label: _s('gov_tt_my_even', 'أسبوع زوجي', 'Even week'), tone: AppTone.gold),
        ]),
        if (item.exceptionText != null) ...[
          const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.info_outline_rounded, size: AppIconSize.sm, color: c.warning),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(item.exceptionText!, style: AppType.meta(context))),
          ]),
        ],
      ]),
    );
  }
}
