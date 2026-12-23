// lib/features/parent/pa_calendar_page.dart — the parent's calendar (Pa2Shared `screen=calendar`): the month as day
// cells with my own appointments as chips and the children's classes as dots in each child's colour (a switch hides
// them), the picked day's list and my next appointments beside it. My appointments are GET /me/calendar through the one
// CalendarStore; the children's are GET /parent/calendar where the server has it, else the week the overview already
// carries. The day / week grids, invitations and new meetings stay on SchedulePage ("Full calendar").
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/features/calendar/calendar_api.dart';
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart';
import 'package:flutter_education_app/features/calendar/calendar_models.dart';
import 'package:flutter_education_app/features/calendar/recurrence/series_actions.dart';
import 'package:flutter_education_app/features/calendar/schedule_store.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart' show kQuickMeetingFeatureKey;
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import 'pa_kit.dart';
import 'parent_overview.dart';

/// One child's class on the calendar.
typedef PaKidEvent = ({int kid, ParentEventRow row});

class PaCalendarPage extends StatefulWidget {
  const PaCalendarPage({super.key, this.api = const RemoteCalendarApi(), this.store, this.now});

  final CalendarApi api;

  /// Tests / renders: their own cache and a fixed clock (UTC).
  final CalendarStore? store;
  final DateTime? now;

  @override
  State<PaCalendarPage> createState() => _PaCalendarPageState();
}

class _PaCalendarPageState extends State<PaCalendarPage> {
  CalendarStore get _store => widget.store ?? CalendarStore.instance;
  DateTime get _nowUtc => widget.now ?? DateTime.now().toUtc();
  DateTime get _today => calDay(AppTime.toZone(_nowUtc));

  late DateTime _month = DateTime(_today.year, _today.month);
  late DateTime _day = _today;
  List<CalEvent> _mine = const [];
  List<PaKidEvent>? _kidsEvents;
  bool _showKids = true, _loading = true;
  String? _error;
  int _req = 0;

  @override
  void initState() {
    super.initState();
    _store.bind();
    _store.changes.addListener(_load);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _store.changes.removeListener(_load);
    _store.release();
    super.dispose();
  }

  String get _scope {
    int? uid;
    try {
      uid = context.read<MyAuthProvider>().currentUser?.id;
    } catch (_) {
      // no provider above (a test)
    }
    return 'u${uid ?? 0}:me';
  }

  Future<void> _load() async {
    if (!mounted) return;
    final n = ++_req;
    final (s, e) = calFetchRange(CalView.month, _month);
    final kids = _loadKids(s, e);
    try {
      final hit = _store.cached(_scope, s, e);
      final chunk = hit != null && _store.fresh(hit) ? hit : await _store.fetch(widget.api, scope: _scope, start: s, end: e);
      final k = await kids;
      if (!mounted || n != _req) return;
      setState(() {
        _mine = chunk.events;
        _kidsEvents = k;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || n != _req) return;
      setState(() {
        _error = ApiException.from(e).message;
        _loading = false;
      });
    }
  }

  /// The children's month; null when the server has no such route (the overview's week stands in).
  Future<List<PaKidEvent>?> _loadKids(DateTime s, DateTime e) async {
    try {
      final r = await ApiClient().get('/api/v1/parent/calendar', queryParams: {'start': s.toIso8601String(), 'end': e.toIso8601String()});
      if (r is! Map || r['items'] is! List) return null;
      return [
        for (final x in r['items'] as List)
          if (x is Map && x['child_id'] is num) (kid: (x['child_id'] as num).toInt(), row: ParentEventRow.fromJson(Map<String, dynamic>.from(x))),
      ];
    } catch (_) {
      return null;
    }
  }

  List<PaKidEvent> _fromOverview() {
    ParentOverviewData? d;
    try {
      d = context.watch<ParentOverviewProvider>().data;
    } on ProviderNotFoundException {
      return const [];
    }
    final out = <PaKidEvent>[];
    for (final c in d?.children ?? const <ParentChildOverview>[]) {
      final seen = <String>{};
      for (final row in [...c.todaySessions, ...?c.pulse?.upcoming]) {
        if (row.startsAt != null && seen.add('${row.id ?? row.title}|${row.startsAt}')) out.add((kid: c.id, row: row));
      }
    }
    return out;
  }

  void _move(int by) {
    setState(() {
      _month = DateTime(_month.year, _month.month + by);
      _day = _month.year == _today.year && _month.month == _today.month ? _today : _month;
    });
    _load();
  }

  Future<void> _open(CalEvent e) async {
    final bool changed;
    if (e.meetingId != null) {
      changed = await showMeetingSheet(context,
          api: widget.api, meetingId: e.meetingId!, seriesId: e.seriesId, occurrenceDate: e.seriesId == null ? null : seriesDateOf(e));
    } else if (e.seriesId != null) {
      changed = await showSeriesOccurrenceSheet(context, api: widget.api, event: e);
    } else {
      return _full();
    }
    if (changed) {
      _store.invalidate();
      await _load();
    }
  }

  void _full() => Navigator.of(context).pushNamed('/calendar');

  Future<void> _quick() async {
    await startQuickMeeting(context, api: widget.api);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final kids = PaKids.maybeOf(context);
    final all = kids?.kids ?? const <PaKid>[];
    final picked = kids?.selected;
    final kidEvents = [
      for (final e in _kidsEvents ?? _fromOverview())
        if (e.row.startsAt != null && (picked == null || e.kid == picked)) e,
    ]..sort((a, b) => a.row.startsAt!.compareTo(b.row.startsAt!));
    final mine = [for (final e in _mine) if (!e.cancelled && !e.declined) e]..sort((a, b) => a.start.compareTo(b.start));
    final weekEnd = _nowUtc.add(const Duration(days: 7));
    final week = mine.where((e) => e.end.isAfter(_nowUtc) && e.start.isBefore(weekEnd)).length;
    final next = [for (final e in mine) if (e.end.isAfter(_nowUtc) && !e.ended) e].take(4).toList();

    final hero = PaHero(
      kicker: paT('تقويمي', 'My calendar'),
      title: _loading
          ? paT('مواعيدك وحصص أبنائك', "Your appointments and your children's classes")
          : appDigits(countText(week,
              ar0: 'لا مواعيد لك هذا الأسبوع', ar1: 'لديك موعد واحد هذا الأسبوع', ar2: 'لديك موعدان هذا الأسبوع', arFew: 'لديك {n} مواعيد هذا الأسبوع', arMany: 'لديك {n} موعدًا هذا الأسبوع',
              en0: 'Nothing on your calendar this week', en1: 'One appointment this week', en: '{n} appointments this week')),
      subtitle: paT('مواعيدك، ومعها حصص أبنائك بألوانهم إن أردت عرضها.', "Your appointments, with your children's classes in their colours if you want them."),
      action: AppConfig.disableList.contains(kQuickMeetingFeatureKey)
          ? null
          : PaGlassButton(key: const ValueKey('pa.cal.quick'), icon: Icons.videocam_outlined, label: paT('اجتماع سريع', 'Meet now'), onPressed: _quick),
    );

    final month = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: AppSpace.xs, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            AppIconButton(key: const ValueKey('pa.cal.prev'), icon: Icons.chevron_left_rounded, tooltip: paT('الشهر السابق', 'Previous month'), onPressed: () => _move(-1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              child: Text(AppTime.date(AppTime.fromZone(_month), pattern: 'MMMM yyyy'), style: AppType.section(context)),
            ),
            AppIconButton(key: const ValueKey('pa.cal.next'), icon: Icons.chevron_right_rounded, tooltip: paT('الشهر التالي', 'Next month'), onPressed: () => _move(1)),
          ]),
          if (all.isNotEmpty)
            Row(mainAxisSize: MainAxisSize.min, children: [
              AppSwitch(
                key: const ValueKey('pa.cal.kids'),
                value: _showKids,
                semanticLabel: paT('حصص أبنائي', "My children's classes"),
                onChanged: (v) => setState(() => _showKids = v),
              ),
              const SizedBox(width: AppSpace.xs),
              Text(paT('حصص أبنائي', "My children's classes"), style: AppType.label(context)),
            ]),
        ]),
        const SizedBox(height: AppSpace.sm),
        PaMonthGrid(
          month: _month,
          today: _today,
          selected: _day,
          mine: mine,
          kids: _showKids ? kidEvents : const [],
          onPick: (d) => setState(() => _day = d),
        ),
        const SizedBox(height: AppSpace.md),
        Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, children: [
          _Legend(color: AppAreaScope.of(context).a, label: paT('مواعيدي', 'Mine')),
          if (_showKids)
            for (final k in all)
              if (picked == null || k.id == picked) _Legend(color: paKidTone(context, k.id).color, label: k.firstName),
        ]),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppBanner(icon: Icons.cloud_off_rounded, text: _error!, color: context.colors.warning),
        ],
      ]),
    );

    bool on(DateTime? at) => at != null && calDay(AppTime.toZone(at)) == _day;
    final dayRows = <(DateTime, Widget)>[
      for (final e in mine)
        if (on(e.start))
          (
            e.start,
            _DayRow(
              at: e.start,
              color: AppAreaScope.of(context).a,
              title: e.title,
              sub: [if (e.online) 'pa_remote'.tr, if ((e.location ?? '').isNotEmpty) e.location!, if ((e.subtitle ?? '').isNotEmpty) e.subtitle!].join(paT('، ', ', ')),
              onTap: () => _open(e),
            )
          ),
      if (_showKids)
        for (final e in kidEvents)
          if (on(e.row.startsAt))
            (
              e.row.startsAt!,
              _DayRow(
                at: e.row.startsAt!,
                color: paKidTone(context, e.kid).color,
                title: [all.where((k) => k.id == e.kid).firstOrNull?.firstName ?? '', e.row.title].where((x) => x.isNotEmpty).join(paT('، ', ', ')),
                sub: [
                  if (e.row.mode == 'online') 'pa_remote'.tr,
                  if (e.row.mode == 'offline') 'pa_in_person'.tr,
                  if (e.row.endsAt != null && !_nowUtc.isBefore(e.row.startsAt!) && _nowUtc.isBefore(e.row.endsAt!)) 'pa_live_now'.tr,
                ].join(paT('، ', ', ')),
              )
            ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final dayName = AppTime.date(AppTime.fromZone(_day), pattern: 'EEEE d');
    final day = AppCard(
      title: _day == _today ? paT('اليوم، $dayName', 'Today, $dayName') : dayName,
      child: dayRows.isEmpty
          ? Text(paT('لا مواعيد ولا حصص في هذا اليوم.', 'Nothing on this day.'), style: AppType.meta(context))
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, r) in dayRows.indexed) ...[
                if (i > 0) Divider(height: AppSpace.md, color: context.colors.kit.line),
                r.$2,
              ],
            ]),
    );
    final upcoming = AppCard(
      title: paT('مواعيدي القادمة', 'My next appointments'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (next.isEmpty) Text(paT('لا مواعيد قادمة هذا الشهر.', 'Nothing ahead this month.'), style: AppType.meta(context)),
        for (final (i, e) in next.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.md),
          _NextRow(event: e, soon: e.start.difference(_nowUtc) < const Duration(days: 3), onTap: () => _open(e)),
        ],
        const SizedBox(height: AppSpace.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PaTextLink(key: const ValueKey('pa.cal.full'), label: paT('افتح التقويم الكامل', 'Open the full calendar'), onTap: _full),
        ),
      ]),
    );

    return BasePage(
      key: const ValueKey('pa.calendar'),
      appBar: ScreenAppBar(onRefresh: () async { _store.invalidate(); await _load(); }, title: paT('التقويم', 'Calendar'), actions: paBarTools(context)),
      child: PaHeroPage(
        onRefresh: () async {
          _store.invalidate();
          await _load();
        },
        band: all.length > 1 ? const PaSwitcherBand() : null,
        hero: hero,
        body: PaColumns(startFlex: 2, endFlex: 1, start: [month], end: [day, upcoming]),
      ),
    );
  }
}

/// The month's cells (Pa2Shared `.cal`): the date, my appointments as a filled chip (a dot where the cell is narrow), a
/// dot per child with a class. Today is outlined; past days are quiet. Only this month's days are drawn.
class PaMonthGrid extends StatelessWidget {
  const PaMonthGrid({super.key, required this.month, required this.today, required this.selected, required this.mine, required this.kids, required this.onPick});

  final DateTime month, today, selected;
  final List<CalEvent> mine;
  final List<PaKidEvent> kids;
  final ValueChanged<DateTime> onPick;

  static const double _chipFrom = 560;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final roomy = box.maxWidth >= _chipFrom;
        final gap = roomy ? AppSpace.xxs + AppBorder.focus : AppSpace.xxs;
        final days = calVisibleDays(CalView.month, month);
        final rows = [for (var i = 0; i < 6; i++) days.sublist(i * 7, i * 7 + 7)].where((w) => w.any((d) => d.month == month.month)).toList();
        Widget line(List<Widget> cells) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final (i, c) in cells.indexed) ...[if (i > 0) SizedBox(width: gap), Expanded(child: c)],
            ]);
        return Column(children: [
          line([
            for (final d in days.take(7))
              Text(AppTime.date(AppTime.fromZone(d), pattern: 'EEEE'),
                  textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
          ]),
          for (final w in rows) ...[
            SizedBox(height: gap),
            line([for (final d in w) d.month == month.month ? _cell(context, d, roomy) : const SizedBox.shrink()]),
          ],
        ]);
      });

  Widget _cell(BuildContext context, DateTime d, bool roomy) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final own = [for (final e in mine) if (calDay(AppTime.toZone(e.start)) == d) e];
    final who = <int>{for (final e in kids) if (calDay(AppTime.toZone(e.row.startsAt!)) == d) e.kid};
    final isToday = d == today, isPicked = d == selected, past = d.isBefore(today);
    Widget dot(Color color) => Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
    return Semantics(
      button: true,
      selected: isPicked,
      label: [AppTime.date(AppTime.fromZone(d), pattern: 'EEEE d MMMM'), for (final e in own) e.title, if (who.isNotEmpty) appDigits('${who.length}')].join('، '),
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.control),
        onTap: () => onPick(d),
        child: Container(
          constraints: BoxConstraints(minHeight: (roomy ? AppTouch.min * 1.7 : AppTouch.min + AppSpace.xxs) * MediaQuery.textScalerOf(context).scale(1)),
          padding: EdgeInsets.all(roomy ? AppSpace.xs : AppSpace.xxs),
          decoration: BoxDecoration(
            color: isToday ? set.tint : c.kit.well,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: isToday || isPicked ? set.a : c.kit.line, width: isPicked || isToday ? AppBorder.strong : AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(appDigits('${d.day}'),
                style: AppType.label(context).copyWith(fontWeight: past ? FontWeight.w500 : FontWeight.w700, color: isToday ? set.ink : (past ? c.textMedium : c.textDark))),
            const SizedBox(height: AppSpace.xxs),
            if (roomy)
              for (final e in own.take(1))
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: AppSpace.xxs),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.hair),
                  decoration: BoxDecoration(color: c.kit.deep, borderRadius: BorderRadius.circular(AppSpace.xxs + AppBorder.hairline)),
                  child: Text(e.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.overline(context).copyWith(color: c.onHero, letterSpacing: 0)),
                ),
            Wrap(spacing: AppSpace.hair, runSpacing: AppSpace.hair, children: [
              if (own.length > (roomy ? 1 : 0)) dot(set.a),
              for (final k in who) dot(paKidTone(context, k).color),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: AppSpace.xxs),
        Text(label, style: AppType.meta(context)),
      ]);
}

/// One line of the picked day: the time, the owner's colour as a rail, the title and where.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.at, required this.color, required this.title, required this.sub, this.onTap});

  final DateTime at;
  final Color color;
  final String title, sub;
  final VoidCallback? onTap;

  static const double _time = 68;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ConstrainedBox(
                constraints: BoxConstraints(minWidth: _time * MediaQuery.textScalerOf(context).scale(1)),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: 1,
                  child: Text(AppTime.time(at), style: AppType.label(context).copyWith(fontWeight: FontWeight.w700, color: context.colors.textDark)),
                ),
              ),
              Container(
                width: AppBorder.focus * 2,
                margin: const EdgeInsetsDirectional.only(end: AppSpace.sm),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.pill)),
              ),
              Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
                  if (sub.isNotEmpty) Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// One appointment ahead (Pa2Shared `.up`): the date on a filled tile, the title, when and where, Join / Details.
class _NextRow extends StatelessWidget {
  const _NextRow({required this.event, required this.soon, required this.onTap});

  final CalEvent event;
  final bool soon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final on = context.colors.onHero;
    final line = [
      if ((event.subtitle ?? '').isNotEmpty) event.subtitle!,
      '${AppTime.date(event.start, pattern: 'EEEE')} ${AppTime.time(event.start)}',
      if (event.online) 'pa_remote'.tr else if ((event.location ?? '').isNotEmpty) event.location!,
    ].join(paT('، ', ', '));
    return Row(children: [
      Container(
        constraints: const BoxConstraints(minWidth: AppTouch.min, minHeight: AppTouch.min),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.xxs),
        decoration: BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kit.primary, kit.deep]),
          borderRadius: BorderRadius.circular(AppRadius.control),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(AppTime.date(event.start, pattern: 'd'), style: AppType.section(context).copyWith(color: on)),
          Text(AppTime.date(event.start, pattern: 'MMMM'), style: AppType.overline(context).copyWith(color: on, letterSpacing: 0)),
        ]),
      ),
      const SizedBox(width: AppSpace.sm),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(event.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
          Text(line, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ]),
      ),
      const SizedBox(width: AppSpace.xs),
      AppButton.secondary(
        label: event.online && soon ? paT('انضم', 'Join') : paT('التفاصيل', 'Details'),
        size: AppButtonSize.sm,
        onPressed: onTap,
      ),
    ]);
  }
}
