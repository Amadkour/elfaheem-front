// lib/features/org/govorg/timetable/go_tt_compare.dart — «مقارنة النسخ» (plan §4.6): two versions, the list of changes
// («نُقل» · «تغيّرت القاعة» · «أُضيف» · «حُذف»). Routes: GET /tt/versions?term_id= and GET /tt/versions/{vid}/diff?against=.
// `a` is the new side, `against` the base (back `diff.py`). The body takes plain values.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show translate;
import 'package:flutter_education_app/design/app_badges.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import '../../../../core/api_client.dart';
import '../../../admin/admin_common.dart' show t, asInt, asMap, asMapList, asStr;
import '../../org_providers.dart' show orgBase;
import '../../org_v3.dart' show orgErrorText;
import '../../org_page_header.dart' show OrgPushedPage;
import 'go_tt_models.dart';

String _s(String key, String ar, String en) {
  final v = translate(key);
  return v == key ? t(ar, en) : v;
}

/// One version of the term (`GET /tt/versions`).
class GoTtVersionRef {
  const GoTtVersionRef({required this.id, this.number = 0, this.status = '', this.name = '', this.revision = 0});

  factory GoTtVersionRef.fromJson(Map<String, dynamic> j) =>
      GoTtVersionRef(id: asInt(j['id']), number: asInt(j['number']), status: asStr(j['status']), name: asStr(j['name']), revision: asInt(j['revision']));

  final int id;
  final int number;
  final String status;
  final String name;
  final int revision;

  String get label => '${_s('gov_tt_cmp_version', 'النسخة', 'Version')} $number · ${statusLabel(status)}';
}

String statusLabel(String s) => switch (s) {
      'draft' => _s('gov_tt_st_draft', 'مسودة', 'Draft'),
      'department_review' => _s('gov_tt_st_dept', 'مراجعة الأقسام', 'Department review'),
      'committee' => _s('gov_tt_st_committee', 'لجنة الجداول', 'Committee'),
      'approved' => _s('gov_tt_st_approved', 'معتمد', 'Approved'),
      'published' => _s('gov_tt_st_published', 'منشور', 'Published'),
      'superseded' => _s('gov_tt_st_superseded', 'مُستبدل', 'Superseded'),
      _ => s,
    };

/// Where a meeting stood on one side of the diff.
class GoTtDiffCell {
  const GoTtDiffCell({this.day = '', this.periodIds = const [], this.roomId});

  static GoTtDiffCell? fromJson(Object? j) {
    if (j is! Map) return null;
    final m = asMap(j);
    final p = m['period_ids'];
    return GoTtDiffCell(day: asStr(m['day']), periodIds: p is List ? [for (final x in p) asInt(x)] : const [], roomId: m['room_id'] == null ? null : asInt(m['room_id']));
  }

  final String day;
  final List<int> periodIds;
  final int? roomId;
}

class GoTtDiffItem {
  const GoTtDiffItem({required this.change, this.title = '', this.meeting = 1, this.before, this.after});

  factory GoTtDiffItem.fromJson(Map<String, dynamic> j) =>
      GoTtDiffItem(change: asStr(j['change']), title: asStr(j['title']), meeting: asInt(j['meeting']), before: GoTtDiffCell.fromJson(j['before']), after: GoTtDiffCell.fromJson(j['after']));

  /// 'added' | 'removed' | 'moved' | 'room_changed'
  final String change;
  final String title;
  final int meeting;
  final GoTtDiffCell? before;
  final GoTtDiffCell? after;
}

class GoTtDiff {
  const GoTtDiff({this.summary = const {}, this.items = const []});

  factory GoTtDiff.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['summary']);
    return GoTtDiff(summary: {for (final e in s.entries) '${e.key}': asInt(e.value)}, items: [for (final x in asMapList(j['items'])) GoTtDiffItem.fromJson(x)]);
  }

  final Map<String, int> summary;
  final List<GoTtDiffItem> items;

  int count(String change) => summary[change] ?? 0;
  int get same => summary['same'] ?? 0;
  bool get identical => items.isEmpty;
}

class GoTtCompareApi {
  GoTtCompareApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get base => '$orgBase/orgs/$orgId/govorg/tt';

  /// The version list lives on the Phase 6 route (`GET /govorg/sp/tt/versions`; /tt has no list of its own).
  Future<List<GoTtVersionRef>> versions({int? termId}) async {
    final r = await _api.get('$orgBase/orgs/$orgId/govorg/sp/tt/versions');
    final list = r is List ? r : (r is Map && r['versions'] is List ? r['versions'] as List : const []);
    return [
      for (final x in list)
        if (termId == null || asMap(x)['term_id'] == null || asMap(x)['term_id'] == termId) GoTtVersionRef.fromJson(asMap(x)),
    ];
  }

  Future<GoTtDiff> diff(int vid, int against) async => GoTtDiff.fromJson(asMap(await _api.get('$base/versions/$vid/diff?against=$against')));
}

/// The pushed page: [versionId] is the new side; the base is picked from [versions] (the others of the term).
class GoTtComparePage extends StatefulWidget {
  const GoTtComparePage({super.key, required this.api, required this.versionId, this.termId, this.periods = const [], this.roomNames = const {}});

  final GoTtCompareApi api;
  final int versionId;
  final int? termId;
  final List<({int id, String label, String from, String to})> periods;
  final Map<int, String> roomNames;

  @override
  State<GoTtComparePage> createState() => _CompareState();
}

class _CompareState extends State<GoTtComparePage> {
  List<GoTtVersionRef> _versions = const [];
  int? _against;
  GoTtDiff? _diff;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final all = await widget.api.versions(termId: widget.termId);
      _versions = [for (final v in all) if (v.id != widget.versionId) v];
      if (_versions.isNotEmpty) {
        _against = _versions.first.id;
        _diff = await widget.api.diff(widget.versionId, _against!);
      }
    } on Object catch (e) {
      _error = orgErrorText(ApiException.from(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pick(int id) async {
    setState(() {
      _against = id;
      _loading = true;
      _error = null;
    });
    try {
      _diff = await widget.api.diff(widget.versionId, id);
    } on Object catch (e) {
      _error = orgErrorText(ApiException.from(e));
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => OrgPushedPage(
        title: _s('gov_tt_cmp_title', 'مقارنة النسخ', 'Compare versions'),
        child: GoTtCompareBody(versions: _versions, against: _against, diff: _diff, loading: _loading, error: _error, periods: widget.periods, roomNames: widget.roomNames, onPick: _pick),
      );
}

class GoTtCompareBody extends StatelessWidget {
  const GoTtCompareBody({super.key, this.versions = const [], this.against, this.diff, this.loading = false, this.error, this.periods = const [], this.roomNames = const {}, this.onPick});

  final List<GoTtVersionRef> versions;
  final int? against;
  final GoTtDiff? diff;
  final bool loading;
  final String? error;
  final List<({int id, String label, String from, String to})> periods;
  final Map<int, String> roomNames;
  final ValueChanged<int>? onPick;

  String _cell(GoTtDiffCell? c) {
    if (c == null) return '';
    final ps = [for (final id in c.periodIds) periods.where((p) => p.id == id).map((p) => p.label).firstOrNull ?? '$id'].join('–');
    final room = c.roomId == null ? '' : (roomNames[c.roomId] ?? '#${c.roomId}');
    return [c.day, ps, room].where((x) => x.isNotEmpty).join(' · ');
  }

  (String, AppTone, IconData) _kind(String c) => switch (c) {
        'added' => (_s('gov_tt_cmp_added', 'أُضيف', 'Added'), AppTone.success, Icons.add_circle_outline_rounded),
        'removed' => (_s('gov_tt_cmp_removed', 'حُذف', 'Removed'), AppTone.danger, Icons.remove_circle_outline_rounded),
        'moved' => (_s('gov_tt_cmp_moved', 'نُقل', 'Moved'), AppTone.info, Icons.swap_horiz_rounded),
        _ => (_s('gov_tt_cmp_room', 'تغيّرت القاعة', 'Room changed'), AppTone.gold, Icons.meeting_room_outlined),
      };

  @override
  Widget build(BuildContext context) {
    final d = diff;
    return ListView(
      padding: const EdgeInsets.all(AppSpace.md),
      children: [
        if (versions.isEmpty && !loading && error == null)
          AppEmpty(icon: Icons.compare_arrows_rounded, title: _s('gov_tt_cmp_none_title', 'لا توجد نسخة أخرى للمقارنة', 'No other version to compare'), message: _s('gov_tt_cmp_none_body', 'تظهر المقارنة بعد وجود نسختين أو أكثر للفصل.', 'The comparison appears once the term has two or more versions.'))
        else ...[
          Text(_s('gov_tt_cmp_against', 'قارن هذه النسخة مع', 'Compare this version with'), style: AppType.label(context)),
          const SizedBox(height: AppSpace.xs),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final v in versions) ChoiceChip(key: ValueKey('gov_tt_cmp_v${v.id}'), label: Text(v.label), selected: v.id == against, onSelected: onPick == null ? null : (_) => onPick!(v.id)),
          ]),
          const SizedBox(height: AppSpace.md),
          if (loading) const AppListSkeleton(),
          if (error != null) AppStatusBadge(label: error!, tone: AppTone.danger, icon: Icons.error_outline_rounded),
          if (!loading && d != null) ...[
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final c in const ['added', 'removed', 'moved', 'room_changed'])
                if (d.count(c) > 0) AppStatusBadge(label: '${_kind(c).$1}: ${d.count(c)}', tone: _kind(c).$2, icon: _kind(c).$3),
              AppStatusBadge(label: '${_s('gov_tt_cmp_same', 'دون تغيير', 'Unchanged')}: ${d.same}', tone: AppTone.neutral),
            ]),
            const SizedBox(height: AppSpace.sm),
            if (d.identical) AppEmpty(icon: Icons.check_circle_outline_rounded, title: _s('gov_tt_cmp_same_title', 'النسختان متطابقتان', 'The versions are identical'), message: ''),
            for (final it in d.items)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.sm),
                child: AppCard(
                  padding: const EdgeInsets.all(AppSpace.md),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text(it.title.isEmpty ? '—' : it.title, style: AppType.bodyStrong(context))),
                      const SizedBox(width: AppSpace.xs),
                      AppStatusBadge(label: _kind(it.change).$1, tone: _kind(it.change).$2, dense: true),
                    ]),
                    if (it.before != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text('${_s('gov_tt_cmp_before', 'قبل', 'Before')}: ${_cell(it.before)}', style: AppType.meta(context))),
                    if (it.after != null) Padding(padding: const EdgeInsets.only(top: AppSpace.xxs), child: Text('${_s('gov_tt_cmp_after', 'بعد', 'After')}: ${_cell(it.after)}', style: AppType.meta(context))),
                  ]),
                ),
              ),
          ],
        ],
      ],
    );
  }
}
