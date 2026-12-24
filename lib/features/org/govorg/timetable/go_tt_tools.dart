// lib/features/org/govorg/timetable/go_tt_tools.dart — the two secondary tools of the timetable page (its ⋮ menu):
// a one-date substitute on the published timetable, and the build constraints (a break after a period, an
// instructor's weekly day off). Back: features/org/govorg/timetable/substitute.py · constraints.py.
// The bodies take plain values and callbacks so the layout tests need no server.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr;
import '../../org_page_header.dart' show OrgPushedPage;
import '../../org_providers.dart' show orgBase;
import '../../org_v3.dart' show orgCall, orgErrorText;
import '../go_common.dart' show goPush;
import 'go_tt_build.dart' show goTtS;
import 'go_tt_cell.dart' show goTtDayName;

class GoTtToolsApi {
  GoTtToolsApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/tt';

  Future<Map<String, dynamic>> substitutes(int vid, String date, [String? key]) async =>
      asMap(await _api.get('$base/versions/$vid/substitute', queryParams: {'date': date, 'key': ?key}));

  Future<void> assign(int vid, {required String date, required String key, int? teacherId, String note = ''}) async =>
      _api.post('$base/versions/$vid/substitute', body: {'date': date, 'key': key, 'teacher_id': teacherId, 'note': note});

  Future<Map<String, dynamic>> constraints() async => asMap(await _api.get('$base/constraints'));

  Future<void> saveConstraints(List<int> breaks, List<Map<String, dynamic>> staff) async =>
      _api.put('$base/constraints', body: {'breaks': breaks, 'staff': staff});
}

// ── one-date substitute ──

class GoTtSubMeeting {
  const GoTtSubMeeting({required this.key, this.title = '', this.start = '', this.end = '', this.instructor, this.substitute});

  factory GoTtSubMeeting.fromJson(Map<String, dynamic> j) => GoTtSubMeeting(
        key: asStr(j['key']),
        title: asStr(j['title']),
        start: asStr(j['start']),
        end: asStr(j['end']),
        instructor: j['instructor'] == null ? null : asStr(j['instructor']),
        substitute: j['substitute'] == null ? null : asStr(j['substitute']),
      );

  final String key;
  final String title;
  final String start;
  final String end;
  final String? instructor;
  final String? substitute;

  String get label => '$start–$end · $title';
}

Future<void> showGoTtSubstitute(BuildContext context, {required int orgId, required int versionId, GoTtToolsApi? api}) =>
    showAppSheet<void>(context, (_) => GoTtSubstituteSheet(api: api ?? GoTtToolsApi(orgId), versionId: versionId));

class GoTtSubstituteSheet extends StatefulWidget {
  const GoTtSubstituteSheet({super.key, required this.api, required this.versionId});

  final GoTtToolsApi api;
  final int versionId;

  @override
  State<GoTtSubstituteSheet> createState() => _SubstituteState();
}

class _SubstituteState extends State<GoTtSubstituteSheet> {
  DateTime? _date;
  List<GoTtSubMeeting>? _meetings;
  List<({int id, String name})> _people = const [];
  String? _key;
  int? _teacher;
  bool _busy = false;
  String? _error;

  String get _iso => _date!.toIso8601String().substring(0, 10);

  Future<void> _load({String? key}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.api.substitutes(widget.versionId, _iso, key);
      if (!mounted) return;
      setState(() {
        _meetings = [for (final m in asMapList(r['meetings'])) GoTtSubMeeting.fromJson(m)];
        _people = [for (final p in asMapList(r['substitutes'])) (id: asInt(p['user_id']), name: asStr(p['name']))];
        _busy = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = orgErrorText(ApiException.from(e));
      });
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 1), initialDate: _date ?? now);
    if (d == null || !mounted) return;
    setState(() {
      _date = d;
      _key = _teacher = null;
      _meetings = null;
      _people = const [];
    });
    await _load();
  }

  Future<void> _assign(int? teacher) async {
    setState(() => _busy = true);
    try {
      await widget.api.assign(widget.versionId, date: _iso, key: _key!, teacherId: teacher);
      if (!mounted) return;
      showAppNotice(goTtS('gov_tt_sub_done', 'حُفظ البديل وأُبلغ المعنيّون.', 'Saved; everyone concerned was told.'));
      Navigator.of(context).maybePop();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = orgErrorText(ApiException.from(e));
      });
    }
  }

  @override
  Widget build(BuildContext context) => GoTtSubstituteBody(
        date: _date == null ? null : _iso,
        meetings: _meetings,
        people: _people,
        selected: _key,
        teacher: _teacher,
        busy: _busy,
        error: _error,
        onPickDate: _pickDate,
        onMeeting: (k) {
          setState(() {
            _key = k;
            _teacher = null;
          });
          _load(key: k);
        },
        onTeacher: (t) => setState(() => _teacher = t),
        onAssign: () => _assign(_teacher),
        onRestore: () => _assign(null),
      );
}

class GoTtSubstituteBody extends StatelessWidget {
  const GoTtSubstituteBody({super.key, this.date, this.meetings, this.people = const [], this.selected, this.teacher, this.busy = false, this.error, this.onPickDate, this.onMeeting, this.onTeacher, this.onAssign, this.onRestore});

  final String? date;
  final List<GoTtSubMeeting>? meetings;
  final List<({int id, String name})> people;
  final String? selected;
  final int? teacher;
  final bool busy;
  final String? error;
  final VoidCallback? onPickDate;
  final ValueChanged<String>? onMeeting;
  final ValueChanged<int>? onTeacher;
  final VoidCallback? onAssign;
  final VoidCallback? onRestore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = meetings;
    final cur = list?.where((m) => m.key == selected).firstOrNull;
    return SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(goTtS('gov_tt_sub_title', 'بديل ليوم واحد', 'One-day substitute'), style: AppType.section(context)),
        AppSpace.gapXs,
        Text(goTtS('gov_tt_sub_hint', 'يتغيّر المحاضر في التاريخ المختار فقط، ولا يتغيّر الجدول الأسبوعي.', 'The instructor changes on that date only; the weekly timetable stays.'), style: AppType.meta(context)),
        AppSpace.gapSm,
        AppButton.tonal(key: const ValueKey('sub-date'), label: date ?? goTtS('gov_tt_pick_date', 'اختر التاريخ', 'Pick the date'), icon: Icons.event_rounded, onPressed: onPickDate),
        if (list != null && list.isEmpty) AppEmpty(icon: Icons.event_busy_rounded, title: goTtS('gov_tt_sub_none', 'لا لقاءات في هذا التاريخ.', 'No meetings on this date.')),
        if (list != null && list.isNotEmpty) ...[
          AppSpace.gapSm,
          AppDropdown<String>(
            key: const ValueKey('sub-meeting'),
            value: selected,
            decoration: InputDecoration(labelText: goTtS('gov_tt_sub_meeting', 'اللقاء', 'Meeting')),
            items: [for (final m in list) DropdownMenuItem(value: m.key, child: Text(m.label))],
            onChanged: busy ? null : (v) => v == null ? null : onMeeting?.call(v),
          ),
        ],
        if (cur != null) ...[
          AppSpace.gapXs,
          Text(
            cur.substitute == null
                ? '${goTtS('gov_tt_sub_usual', 'المحاضر', 'Instructor')}: ${cur.instructor ?? '—'}'
                : '${goTtS('gov_tt_sub_now', 'البديل الحالي', 'Current substitute')}: ${cur.substitute}',
            style: AppType.meta(context),
          ),
          AppSpace.gapSm,
          AppDropdown<int>(
            key: const ValueKey('sub-teacher'),
            value: teacher,
            decoration: InputDecoration(labelText: goTtS('gov_tt_sub_who', 'البديل (المتاحون فقط)', 'Substitute (free people only)')),
            items: [for (final p in people) DropdownMenuItem(value: p.id, child: Text(p.name))],
            onChanged: busy ? null : (v) => v == null ? null : onTeacher?.call(v),
          ),
          AppSpace.gapSm,
          AppButton.primary(key: const ValueKey('sub-ok'), label: goTtS('gov_tt_sub_ok', 'عيّن البديل', 'Assign the substitute'), expand: true, busy: busy, onPressed: teacher == null ? null : onAssign),
          if (cur.substitute != null) AppButton.ghost(label: goTtS('gov_tt_sub_back', 'أعد المحاضر الأصلي', 'Restore the usual instructor'), onPressed: busy ? null : onRestore),
        ],
        if (error != null) Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: AppBanner(icon: Icons.error_outline, text: error!, color: c.danger)),
      ]),
    );
  }
}

// ── breaks and days off ──

class GoTtConstraints {
  const GoTtConstraints({this.days = const [], this.periods = const [], this.staff = const []});

  factory GoTtConstraints.fromJson(Map<String, dynamic> j) => GoTtConstraints(
        days: [for (final d in (j['days'] is List ? j['days'] as List : const [])) '$d'],
        periods: [for (final p in asMapList(j['periods'])) (id: asInt(p['id']), label: asStr(p['label']), breakAfter: asBool(p['break_after']))],
        staff: [
          for (final s in asMapList(j['staff']))
            (id: asInt(s['user_id']), name: asStr(s['name']), off: <String>{for (final d in (s['days_off'] is List ? s['days_off'] as List : const [])) '$d'})
        ],
      );

  final List<String> days;
  final List<({int id, String label, bool breakAfter})> periods;
  final List<({int id, String name, Set<String> off})> staff;
}

Future<void> openGoTtConstraints(BuildContext context, int orgId, {GoTtToolsApi? api}) => goPush(
      context,
      OrgPushedPage(title: goTtS('gov_tt_con_title', 'الاستراحات وأيام الراحة', 'Breaks and days off'), child: _ConstraintsPage(api: api ?? GoTtToolsApi(orgId))),
    );

class _ConstraintsPage extends StatefulWidget {
  const _ConstraintsPage({required this.api});

  final GoTtToolsApi api;

  @override
  State<_ConstraintsPage> createState() => _ConstraintsPageState();
}

class _ConstraintsPageState extends State<_ConstraintsPage> {
  GoTtConstraints? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.api.constraints();
      if (mounted) setState(() => _data = GoTtConstraints.fromJson(r));
    } on Object catch (e) {
      if (mounted) setState(() => _error = orgErrorText(ApiException.from(e)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    if (d == null) {
      return _error == null
          ? const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 3, withAvatar: false))
          : AppEmpty(icon: Icons.error_outline, title: _error!);
    }
    return GoTtConstraintsBody(
      data: d,
      onSave: (breaks, staff) => orgCall(() => widget.api.saveConstraints(breaks, staff), ok: goTtS('gov_tt_con_done', 'حُفظ. يُطبَّق عند البناء التالي.', 'Saved; the next build follows it.')),
    );
  }
}

class GoTtConstraintsBody extends StatefulWidget {
  const GoTtConstraintsBody({super.key, required this.data, required this.onSave});

  final GoTtConstraints data;
  final Future<void> Function(List<int> breaks, List<Map<String, dynamic>> staff) onSave;

  @override
  State<GoTtConstraintsBody> createState() => _ConstraintsBodyState();
}

class _ConstraintsBodyState extends State<GoTtConstraintsBody> {
  late final Set<int> _breaks = {for (final p in widget.data.periods) if (p.breakAfter) p.id};
  late final Map<int, Set<String>> _off = {for (final s in widget.data.staff) s.id: {...s.off}};
  final _changed = <int>{};

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(AppSpace.md), children: [
        Text(goTtS('gov_tt_con_breaks', 'استراحة بعد الفترة (لا يمتد لقاء عبرها)', 'Break after a period (no meeting runs across it)'), style: AppType.section(context)),
        for (final p in widget.data.periods)
          AppSwitchTile(
            key: ValueKey('con-break-${p.id}'),
            title: p.label,
            value: _breaks.contains(p.id),
            onChanged: (v) => setState(() => v ? _breaks.add(p.id) : _breaks.remove(p.id)),
          ),
        AppSpace.gapMd,
        Text(goTtS('gov_tt_con_off', 'يوم الراحة الأسبوعي للمحاضرين', 'Weekly days off of instructors'), style: AppType.section(context)),
        AppSpace.gapXs,
        if (widget.data.staff.isEmpty) AppEmpty(icon: Icons.person_off_outlined, title: goTtS('gov_tt_con_nobody', 'لا محاضرين بعد.', 'No instructors yet.')),
        for (final s in widget.data.staff)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.sm),
            child: AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s.name, style: AppType.label(context)),
                Wrap(spacing: AppSpace.xs, children: [
                  for (final day in widget.data.days)
                    AppChip(
                      key: ValueKey('con-${s.id}-$day'),
                      label: goTtDayName(day),
                      selected: _off[s.id]!.contains(day),
                      onTap: () => setState(() {
                        _off[s.id]!.contains(day) ? _off[s.id]!.remove(day) : _off[s.id]!.add(day);
                        _changed.add(s.id);
                      }),
                    ),
                ]),
              ]),
            ),
          ),
        AppButton.primary(
          key: const ValueKey('con-save'),
          label: goTtS('gov_tt_con_save', 'حفظ', 'Save'),
          expand: true,
          onPressed: () => widget.onSave([..._breaks], [for (final id in _changed) {'user_id': id, 'days_off': [..._off[id]!]}]),
        ),
      ]);
}
