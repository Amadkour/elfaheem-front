// lib/features/org/govorg/timetable/go_tt_groups.dart — the coordinator's editor of group (section) sizes.
// Opened from where the notice appears (the data check's «مجموع مجموعات …» line and the publish refusal), it lists the
// version's activities of a course with one size field each, shows the running total against the enrolment, saves with
// PUT /tt/versions/{v}/group-sizes {sizes, allow_mismatch, expected_revision} and re-checks from the answer's findings.
// Back: features/org/govorg/timetable/group_sizes.py (422 group_size_invalid, 409 split_total_mismatch / version_changed).
// The body takes plain values (rows + callbacks) so the layout tests need no server.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show asInt, asMap, asMapList, asStr, t;
import '../../org_providers.dart' show orgBase;
import '../../org_v3.dart' show orgErrorText;
import 'go_tt_build.dart' show goTtS;

/// One activity of the version as the editor needs it.
class GoTtGroupRow {
  const GoTtGroupRow({required this.id, required this.courseId, this.title = '', this.kind = '', this.size = 0, this.groups = const []});

  factory GoTtGroupRow.fromJson(Map<String, dynamic> j) => GoTtGroupRow(
        id: asInt(j['id']),
        courseId: asInt(j['course_id']),
        title: asStr(j['title']),
        kind: asStr(j['kind']),
        size: asInt(j['group_size']),
        groups: [for (final g in (j['groups'] is List ? j['groups'] as List : const [])) '$g'],
      );

  final int id;
  final int courseId;
  final String title;

  /// lecture | section | lab
  final String kind;
  final int size;
  final List<String> groups;

  /// The course name: the title before « — ».
  String get course => title.split(' — ').first;
}

/// The totals of one course: the lecture's enrolment against its sections.
class GoTtGroupTotal {
  const GoTtGroupTotal({required this.courseId, required this.course, this.enrolment = 0, this.sections = 0, this.hasSections = false});

  final int courseId;
  final String course;
  final int enrolment;
  final int sections;
  final bool hasSections;

  /// Sections that exist but do not add up to the enrolment.
  bool get mismatch => hasSections && enrolment > 0 && sections != enrolment;

  /// Positive = the sections hold more students than the lecture.
  int get diff => sections - enrolment;
}

/// Pure: the course totals of [rows] with the edited [sizes] (activity id → size) laid over them.
List<GoTtGroupTotal> goTtGroupTotals(List<GoTtGroupRow> rows, [Map<int, int> sizes = const {}]) {
  final out = <GoTtGroupTotal>[];
  for (final cid in {for (final r in rows) r.courseId}) {
    final of = rows.where((r) => r.courseId == cid).toList();
    int sz(GoTtGroupRow r) => sizes[r.id] ?? r.size;
    final lec = of.where((r) => r.kind == 'lecture').toList();
    final secs = of.where((r) => r.kind == 'section').toList();
    out.add(GoTtGroupTotal(
      courseId: cid,
      course: of.first.course,
      enrolment: lec.isEmpty ? 0 : sz(lec.first),
      sections: secs.fold(0, (a, r) => a + sz(r)),
      hasSections: secs.isNotEmpty && lec.isNotEmpty,
    ));
  }
  return out;
}

/// Parses an edited field: a whole number of at least 1, else null.
int? goTtParseSize(String s) {
  final v = int.tryParse(s.trim());
  return v == null || v < 1 ? null : v;
}

/// One suggested merge of small sibling groups.
class GoTtMerge {
  const GoTtMerge({required this.text, required this.courseId, required this.ids});

  factory GoTtMerge.fromJson(Map<String, dynamic> j) {
    final fix = asMap(j['fix']);
    return GoTtMerge(
      text: t(asStr(j['text_ar']), asStr(j['text_en'])),
      courseId: asInt(fix['course_id']),
      ids: [for (final i in (fix['activity_ids'] is List ? fix['activity_ids'] as List : const [])) asInt(i)],
    );
  }

  final String text;
  final int courseId;
  final List<int> ids;
}

class GoTtGroupsApi {
  GoTtGroupsApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/tt';

  /// The board's activities and revision (the same GET the grid uses).
  Future<({int revision, List<GoTtGroupRow> rows})> load(int vid) async {
    final j = asMap(await _api.get('$base/versions/$vid'));
    return (
      revision: asInt(j['revision'] ?? asMap(j['version'])['revision']),
      rows: [for (final a in asMapList(j['activities'])) GoTtGroupRow.fromJson(a)],
    );
  }

  /// The data check's `merge_suggested` lines: the sentence, the course and the activities to fold.
  Future<List<GoTtMerge>> merges(int vid) async => [
        for (final l in asMapList(asMap(await _api.get('$base/versions/$vid/preflight'))['lines']))
          if (asStr(l['code']) == 'merge_suggested') GoTtMerge.fromJson(l)
      ];

  Future<void> merge(int vid, List<int> activityIds, int revision) async =>
      _api.post('$base/versions/$vid/merge', body: {'activity_ids': activityIds, 'expected_revision': revision});

  /// `PUT /versions/{v}/group-sizes`; answers the new revision, the activities and the findings (the re-check).
  Future<Map<String, dynamic>> save(int vid, Map<int, int> sizes, int revision, {bool allowMismatch = false}) async => asMap(await _api.put(
        '$base/versions/$vid/group-sizes',
        body: {
          'sizes': [for (final e in sizes.entries) {'activity_id': e.key, 'size': e.value}],
          'allow_mismatch': allowMismatch,
          'expected_revision': revision,
        },
      ));
}

/// Opens the editor in a sheet. [courseId] limits it to the course of the notice. [onSaved] runs after a save so the
/// page reloads its board and data check.
Future<void> showGoTtGroupSizes(BuildContext context, {required int orgId, required int versionId, int? courseId, GoTtGroupsApi? api, Future<void> Function()? onSaved}) =>
    showAppSheet<void>(context, (_) => GoTtGroupSizesSheet(api: api ?? GoTtGroupsApi(orgId), versionId: versionId, courseId: courseId, onSaved: onSaved));

/// Loads the rows and saves; keeps the server's refusal text and, for a total that does not add up, offers to allow it.
class GoTtGroupSizesSheet extends StatefulWidget {
  const GoTtGroupSizesSheet({super.key, required this.api, required this.versionId, this.courseId, this.onSaved});

  final GoTtGroupsApi api;
  final int versionId;
  final int? courseId;
  final Future<void> Function()? onSaved;

  @override
  State<GoTtGroupSizesSheet> createState() => _GoTtGroupSizesSheetState();
}

class _GoTtGroupSizesSheetState extends State<GoTtGroupSizesSheet> {
  List<GoTtGroupRow>? _rows;
  int _revision = 0;
  bool _busy = false;
  bool _failed = false;
  String? _error;
  bool _canAllow = false;
  List<String> _left = const [];
  List<GoTtMerge> _merges = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await widget.api.load(widget.versionId);
      if (!mounted) return;
      setState(() {
        _rows = r.rows;
        _revision = r.revision;
        _failed = false;
      });
      try {
        final m = await widget.api.merges(widget.versionId);
        if (mounted) setState(() => _merges = m);
      } on Object catch (_) {
        // the suggestions are extra: the sizes stay editable without them
      }
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _failed = true;
        _error = orgErrorText(ApiException.from(e));
      });
    }
  }

  Future<void> _merge(GoTtMerge m) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.merge(widget.versionId, m.ids, _revision);
      await widget.onSaved?.call();
      await _load();
      showAppNotice(goTtS('gov_tt_gs_merged', 'دُمجت المجموعات. أعد بناء الجدول لتوزيعها.', 'Groups merged. Build again to place them.'));
    } on Object catch (e) {
      if (mounted) setState(() => _error = orgErrorText(ApiException.from(e)));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save(Map<int, int> sizes, bool allow) async {
    setState(() {
      _busy = true;
      _error = null;
      _canAllow = false;
    });
    try {
      final r = await widget.api.save(widget.versionId, sizes, _revision, allowMismatch: allow);
      final left = [for (final l in asMapList(r['findings'])) if (asStr(l['code']) == 'split_mismatch') t(asStr(l['text_ar']), asStr(l['text_en']))];
      await widget.onSaved?.call();
      if (!mounted) return;
      if (left.isEmpty) {
        showAppNotice(goTtS('gov_tt_gs_saved', 'حُفظت الأحجام وأُعيد الفحص: لا فرق في المجموعات.', 'Sizes saved and re-checked: the groups add up.'));
        Navigator.of(context).maybePop();
        return;
      }
      setState(() {
        _busy = false;
        _revision = asInt(r['revision']);
        final upd = {for (final a in asMapList(r['activities'])) asInt(a['id']): GoTtGroupRow.fromJson(a)};
        _rows = [for (final x in _rows!) upd[x.id] ?? x];
        _left = left;
      });
    } on Object catch (e) {
      final ex = ApiException.from(e);
      if (!mounted) return;
      final d = asMap(ApiException.asMap(ex.body)?['detail']);
      setState(() {
        _busy = false;
        _canAllow = (ex.code ?? asStr(d['code'])) == 'split_total_mismatch';
        _error = _canAllow && ex.message.trim().isNotEmpty ? ex.message : orgErrorText(ex);
      });
      if ((ex.code ?? '') == 'version_changed') await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    if (rows == null) {
      return _failed
          ? Padding(padding: const EdgeInsets.all(AppSpace.md), child: AppBanner(icon: Icons.error_outline, text: _error ?? '', color: context.colors.danger, action: AppButton.ghost(label: goTtS('gov_tt_retry', 'جرّب مرة ثانية', 'Retry'), onPressed: _load)))
          : const SizedBox(height: AppSpace.xxxl * 2, child: AppListSkeleton(items: 3, withAvatar: false));
    }
    final shown = widget.courseId == null ? rows : rows.where((r) => r.courseId == widget.courseId).toList();
    final merges = [for (final m in _merges) if (widget.courseId == null || m.courseId == widget.courseId) m];
    return GoTtGroupSizesBody(key: ValueKey('gs-$_revision'), merges: merges, onMerge: _merge, rows: shown, busy: _busy, error: _error, canAllow: _canAllow, remaining: _left, onSave: _save);
  }
}

/// The editor: a size field per activity (grouped by course) with the running total against the enrolment.
class GoTtGroupSizesBody extends StatefulWidget {
  const GoTtGroupSizesBody({super.key, required this.rows, required this.onSave, this.busy = false, this.error, this.canAllow = false, this.remaining = const [], this.merges = const [], this.onMerge});

  final List<GoTtMerge> merges;
  final void Function(GoTtMerge)? onMerge;
  final List<GoTtGroupRow> rows;
  final bool busy;
  final String? error;

  /// The last refusal was a total that does not add up: offer «حفظ مع السماح بالفرق».
  final bool canAllow;

  /// Mismatch lines still reported after an allowed save.
  final List<String> remaining;
  final void Function(Map<int, int> sizes, bool allowMismatch) onSave;

  @override
  State<GoTtGroupSizesBody> createState() => _GoTtGroupSizesBodyState();
}

class _GoTtGroupSizesBodyState extends State<GoTtGroupSizesBody> {
  final _ctl = <int, TextEditingController>{};

  TextEditingController _of(GoTtGroupRow r) => _ctl.putIfAbsent(r.id, () => TextEditingController(text: r.size > 0 ? '${r.size}' : ''));

  @override
  void dispose() {
    for (final c in _ctl.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// The edited sizes (only those that changed) and whether every field holds a valid size.
  ({Map<int, int> changed, Map<int, int> all, bool valid}) _read() {
    final changed = <int, int>{};
    final all = <int, int>{};
    var valid = true;
    for (final r in widget.rows) {
      final v = goTtParseSize(_of(r).text);
      if (v == null) {
        valid = false;
        continue;
      }
      all[r.id] = v;
      if (v != r.size) changed[r.id] = v;
    }
    return (changed: changed, all: all, valid: valid);
  }

  String _kind(String k) => switch (k) {
        'lecture' => goTtS('gov_tt_gs_lecture', 'المحاضرة (عدد الطلاب)', 'Lecture (students)'),
        'section' => goTtS('gov_tt_gs_section', 'مجموعة', 'Group'),
        'lab' => goTtS('gov_tt_gs_lab', 'مجموعة عملي', 'Lab group'),
        _ => k,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final st = _read();
    final totals = goTtGroupTotals(widget.rows, st.all);
    final canSave = st.valid && st.changed.isNotEmpty && !widget.busy;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(goTtS('gov_tt_gs_title', 'أحجام المجموعات', 'Group sizes'), style: AppType.section(context)),
      AppSpace.gapXs,
      Text(goTtS('gov_tt_gs_hint', 'عدّل حجم كل مجموعة؛ لازم يساوي مجموع المجموعات عدد طلاب المحاضرة.', 'Edit each group size; the groups must add up to the lecture\'s students.'), style: AppType.meta(context)),
      AppSpace.gapSm,
      Flexible(
        child: ListView(shrinkWrap: true, children: [
          for (final m in widget.merges)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.sm),
              child: AppBanner(
                icon: Icons.merge_rounded,
                text: m.text,
                color: c.warning,
                action: widget.onMerge == null ? null : AppButton.ghost(label: goTtS('gov_tt_gs_merge', 'ادمج', 'Merge'), onPressed: widget.busy ? null : () => widget.onMerge!(m)),
              ),
            ),
          if (widget.rows.isEmpty) AppEmpty(icon: Icons.groups_outlined, title: goTtS('gov_tt_gs_none', 'ما فيه مجموعات لهذا المقرر.', 'No groups for this course.')),
          for (final tot in totals) ...[
            Text(tot.course, style: AppType.label(context)),
            AppSpace.gapXs,
            for (final r in widget.rows.where((r) => r.courseId == tot.courseId))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: AppField(
                  key: ValueKey('gs-${r.id}'),
                  controller: _of(r),
                  label: r.groups.isEmpty ? _kind(r.kind) : '${_kind(r.kind)} — ${r.groups.join('، ')}',
                  keyboard: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                ),
              ),
            if (tot.hasSections)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: Text(
                  tot.mismatch
                      ? goTtS('gov_tt_gs_off', 'المجموع ${tot.sections} من ${tot.enrolment}: ', 'Total ${tot.sections} of ${tot.enrolment}: ') + (tot.diff > 0 ? goTtS('gov_tt_gs_over', 'زيادة ${tot.diff}', '${tot.diff} too many') : goTtS('gov_tt_gs_short', 'ينقص ${-tot.diff}', '${-tot.diff} missing'))
                      : goTtS('gov_tt_gs_ok', 'المجموع ${tot.sections} = عدد الطلاب', 'Total ${tot.sections} = the students'),
                  style: AppType.meta(context).copyWith(color: tot.mismatch ? c.warning : c.success),
                ),
              ),
          ],
          if (widget.error != null) AppBanner(icon: Icons.error_outline, text: widget.error!, color: c.danger),
          for (final l in widget.remaining) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: AppBanner(icon: Icons.warning_amber_rounded, text: l, color: c.warning)),
        ]),
      ),
      AppSpace.gapSm,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.primary(key: const ValueKey('gs-save'), label: goTtS('gov_tt_gs_save', 'حفظ وإعادة الفحص', 'Save and re-check'), onPressed: canSave ? () => widget.onSave(st.changed, false) : null),
        if (widget.canAllow) AppButton.secondary(key: const ValueKey('gs-allow'), label: goTtS('gov_tt_gs_allow', 'حفظ مع السماح بالفرق', 'Save and allow the difference'), onPressed: canSave ? () => widget.onSave(st.changed, true) : null),
      ]),
    ]);
  }
}
