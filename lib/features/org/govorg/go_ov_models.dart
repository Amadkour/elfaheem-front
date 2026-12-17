// lib/features/org/govorg/go_ov_models.dart — the gov-org Phase 12 payloads (A2 §§4.8–4.10 and the leadership views:
// role home «مطلوب مني», bottleneck map, KPIs, the quality shelf, course files, the legal register, the DPO console;
// D-2700 – D-2719). Shapes: back `features/org/govorg/api/govorg_oversight_router.py` and FLUTTER_API_CHANGES.md
// (Phase 12). Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart' show GovChipCategory;

import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

/// The chip category of a course file, case, breach, evidence or improvement-action status.
GovChipCategory goOvChip(String s) => switch (s) {
      'report_approved' || 'approved' || 'verified' || 'closed' || 'decided' || 'done' => GovChipCategory.positive,
      'missing' || 'overdue' => GovChipCategory.negative,
      'spec_submitted' || 'report_submitted' || 'in_progress' || 'memo_submitted' || 'collected' || 'assessed' => GovChipCategory.withUnit,
      'spec_approved' || 'authority_notified' || 'subjects_notified' || 'registered' || 'detected' || 'open' => GovChipCategory.withOther,
      'not_started' => GovChipCategory.waitingApplicant,
      _ => GovChipCategory.inactive,
    };

// ═════ the role home ═════

/// One row of «مطلوب مني»: it opens one record ([linkKind] + [linkId]).
class GoOvNeed {
  const GoOvNeed({required this.kind, required this.title, this.days = 0, this.overdue = false, this.linkKind = '', this.linkId = 0, this.councilId});

  final String kind;
  final String title;
  final int days;
  final bool overdue;
  final String linkKind;
  final int linkId;
  final int? councilId;

  factory GoOvNeed.fromJson(Map<String, dynamic> j) {
    final l = asMap(j['link']);
    return GoOvNeed(
      kind: asStr(j['kind']),
      title: asStr(j['title']),
      days: asInt(j['days']),
      overdue: asBool(j['overdue']),
      linkKind: asStr(l['kind']),
      linkId: asInt(l['id']),
      councilId: _intOrNull(l['council_id']),
    );
  }
}

class GoOvUnitCount {
  const GoOvUnitCount({required this.deptId, required this.name, this.pending = 0, this.stuck = 0});

  final int deptId;
  final String name;
  final int pending;
  final int stuck;

  factory GoOvUnitCount.fromJson(Map<String, dynamic> j) =>
      GoOvUnitCount(deptId: asInt(j['dept_id']), name: asStr(j['name_ar']), pending: asInt(j['pending']), stuck: asInt(j['stuck']));
}

/// A role-home card a later phase fills (the Dean's money page, a Control's war-room board): [pending] until then.
class GoOvCard {
  const GoOvCard({required this.key, required this.title, this.pending = false, this.phase, this.value});

  final String key;
  final String title;
  final bool pending;
  final int? phase;
  final String? value;

  factory GoOvCard.fromJson(Map<String, dynamic> j) => GoOvCard(
        key: asStr(j['key']),
        title: asStr(j['title_ar']),
        pending: asBool(j['pending']),
        phase: _intOrNull(j['phase']),
        value: j['value'] == null ? null : '${j['value']}',
      );
}

class GoLeadHome {
  const GoLeadHome({
    this.needsMe = const [],
    this.isLeader = false,
    this.isHead = false,
    this.isQuality = false,
    this.isDpo = false,
    this.hasLegal = false,
    this.units = const [],
    this.vacantHeads = const [],
    this.expiring = const [],
    this.cards = const [],
  });

  final List<GoOvNeed> needsMe;
  final bool isLeader;
  final bool isHead;
  final bool isQuality;
  final bool isDpo;
  final bool hasLegal;
  final List<GoOvUnitCount> units;

  /// Vacant posts: (position id, title).
  final List<(int, String)> vacantHeads;

  /// Delegations ending within seven days: (to, from, last day).
  final List<(String, String, String)> expiring;
  final List<GoOvCard> cards;

  bool get seesReports => isLeader || isHead;

  factory GoLeadHome.fromJson(Map<String, dynamic> j) => GoLeadHome(
        needsMe: [for (final r in asMapList(j['needs_me'])) GoOvNeed.fromJson(r)],
        isLeader: asBool(j['is_leader']),
        isHead: asBool(j['is_head']),
        isQuality: asBool(j['is_quality']),
        isDpo: asBool(j['is_dpo']),
        hasLegal: asBool(j['has_legal']),
        units: [for (final u in asMapList(j['units'])) GoOvUnitCount.fromJson(u)],
        vacantHeads: [for (final v in asMapList(j['vacant_heads'])) (asInt(v['position_id']), asStr(v['title']))],
        expiring: [for (final d in asMapList(j['expiring_delegations'])) (asStr(d['to']), asStr(d['from']), asStr(d['ends_on']))],
        cards: [for (final c in asMapList(j['cards'])) GoOvCard.fromJson(c)],
      );
}

// ═════ bottleneck map, KPIs ═════

class GoBottleneckRow {
  const GoBottleneckRow({required this.deptId, required this.name, this.cells = const {}, this.total = 0, this.stuck = 0});

  final int deptId;
  final String name;
  final Map<String, int> cells;
  final int total;
  final int stuck;

  factory GoBottleneckRow.fromJson(Map<String, dynamic> j) => GoBottleneckRow(
        deptId: asInt(j['dept_id']),
        name: asStr(j['name_ar']),
        cells: {for (final e in asMap(j['cells']).entries) e.key: asInt(e.value)},
        total: asInt(j['total']),
        stuck: asInt(j['stuck']),
      );
}

class GoBottleneck {
  const GoBottleneck({this.buckets = const ['0-3', '4-7', '8-15', '>15'], this.rows = const []});

  final List<String> buckets;
  final List<GoBottleneckRow> rows;

  factory GoBottleneck.fromJson(Map<String, dynamic> j) {
    final b = [for (final x in (j['buckets'] is List ? j['buckets'] as List : const [])) '$x'];
    return GoBottleneck(buckets: b.isEmpty ? const ['0-3', '4-7', '8-15', '>15'] : b, rows: [for (final r in asMapList(j['units'])) GoBottleneckRow.fromJson(r)]);
  }
}

/// One stuck request in a bottleneck cell.
class GoStuckItem {
  const GoStuckItem({required this.id, this.number, this.title = '', this.holder, this.days = 0, this.overdue = false});

  final int id;
  final String? number;
  final String title;
  final String? holder;
  final int days;
  final bool overdue;

  factory GoStuckItem.fromJson(Map<String, dynamic> j) => GoStuckItem(
        id: asInt(j['id']),
        number: asStrOrNull(j['number']),
        title: asStr(j['title']),
        holder: asStrOrNull(j['holder']),
        days: asInt(j['days']),
        overdue: asBool(j['overdue']),
      );
}

class GoKpi {
  const GoKpi({required this.key, required this.label, this.value, this.unit = '', this.linkKind});

  final String key;
  final String label;
  final String? value;
  final String unit;
  final String? linkKind;

  factory GoKpi.fromJson(Map<String, dynamic> j) => GoKpi(
        key: asStr(j['key']),
        label: asStr(j['label_ar']),
        value: j['value'] == null ? null : '${j['value']}',
        unit: asStr(j['unit']),
        linkKind: asStrOrNull(asMap(j['link'])['kind']),
      );
}

class GoKpiChapter {
  const GoKpiChapter({required this.chapter, this.kpis = const [], this.pending = false, this.phase});

  final String chapter;
  final List<GoKpi> kpis;
  final bool pending;
  final int? phase;

  factory GoKpiChapter.fromJson(Map<String, dynamic> j) => GoKpiChapter(
        chapter: asStr(j['chapter']),
        kpis: [for (final k in asMapList(j['kpis'])) GoKpi.fromJson(k)],
        pending: asBool(j['pending']),
        phase: _intOrNull(j['phase']),
      );
}

// ═════ quality ═════

class GoIndicator {
  const GoIndicator({required this.id, required this.code, required this.title, this.hint, this.state = 'missing', this.evidence = 0});

  final int id;
  final String code;
  final String title;
  final String? hint;
  final String state;
  final int evidence;

  factory GoIndicator.fromJson(Map<String, dynamic> j) => GoIndicator(
        id: asInt(j['id']),
        code: asStr(j['code']),
        title: asStr(j['title_ar']),
        hint: asStrOrNull(j['hint_ar']),
        state: asStr(j['state'], 'missing'),
        evidence: asMapList(j['evidence']).where((e) => asStr(e['status']) != 'outdated').length,
      );
}

class GoStandard {
  const GoStandard({required this.code, required this.title, this.indicators = const []});

  final String code;
  final String title;
  final List<GoIndicator> indicators;

  factory GoStandard.fromJson(Map<String, dynamic> j) =>
      GoStandard(code: asStr(j['code']), title: asStr(j['title_ar']), indicators: [for (final i in asMapList(j['indicators'])) GoIndicator.fromJson(i)]);
}

class GoShelf {
  const GoShelf({this.year = '', this.standards = const [], this.total = 0, this.missing = 0, this.approved = 0, this.completeness = 0, this.canEdit = false});

  final String year;
  final List<GoStandard> standards;
  final int total;
  final int missing;
  final int approved;
  final int completeness;
  final bool canEdit;

  factory GoShelf.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['summary']);
    return GoShelf(
      year: asStr(j['year']),
      standards: [for (final x in asMapList(j['standards'])) GoStandard.fromJson(x)],
      total: asInt(s['indicators']),
      missing: asInt(s['missing']),
      approved: asInt(s['approved']),
      completeness: asInt(s['completeness']),
      canEdit: asBool(j['can_edit']),
    );
  }
}

class GoCourseFile {
  const GoCourseFile({required this.id, this.course = '', this.dept, this.coordinator, this.status = 'not_started', this.complete = false, this.mine = false, this.qualityChecked = false});

  final int id;
  final String course;
  final String? dept;
  final String? coordinator;
  final String status;
  final bool complete;
  final bool mine;
  final bool qualityChecked;

  factory GoCourseFile.fromJson(Map<String, dynamic> j) => GoCourseFile(
        id: asInt(j['id']),
        course: asStr(j['course_name']),
        dept: asStrOrNull(j['dept']),
        coordinator: asStrOrNull(j['coordinator']),
        status: asStr(j['status'], 'not_started'),
        complete: asBool(j['complete']),
        mine: asBool(j['mine']),
        qualityChecked: asBool(j['quality_checked']),
      );

  /// The coordinator's next step on this file, or null.
  String? get submitAction => switch (status) {
        'not_started' => 'submit_spec',
        'spec_approved' => 'submit_report',
        _ => null,
      };

  /// The department head's approval on this file, or null.
  String? get approveAction => switch (status) {
        'spec_submitted' => 'approve_spec',
        'report_submitted' => 'approve_report',
        _ => null,
      };
}

// ═════ legal, data protection ═════

class GoLegalCase {
  const GoLegalCase({required this.id, this.number = '', this.kind = '', this.status = 'registered', this.subject = '', this.persons = const [], this.sessions = const [], this.memo, this.decision});

  final int id;
  final String number;
  final String kind;
  final String status;
  final String subject;
  final List<String> persons;
  final List<String> sessions;
  final String? memo;
  final String? decision;

  factory GoLegalCase.fromJson(Map<String, dynamic> j) => GoLegalCase(
        id: asInt(j['id']),
        number: asStr(j['number']),
        kind: asStr(j['kind']),
        status: asStr(j['status'], 'registered'),
        subject: asStr(j['subject']),
        persons: [for (final p in asMapList(j['persons'])) asStr(p['name'])],
        sessions: [for (final s in asMapList(j['sessions'])) '${asStr(s['on'])} — ${asStr(s['text'])}'],
        memo: asStrOrNull(j['memo']),
        decision: asStrOrNull(j['decision']),
      );
}

class GoBreach {
  const GoBreach({required this.id, this.title = '', this.status = 'detected', this.hoursLeft, this.overdue = false, this.subjectsDue});

  final int id;
  final String title;
  final String status;
  final double? hoursLeft;
  final bool overdue;
  final String? subjectsDue;

  factory GoBreach.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['countdown']);
    final h = c['hours_left'];
    return GoBreach(
      id: asInt(j['id']),
      title: asStr(j['title']),
      status: asStr(j['status'], 'detected'),
      hoursLeft: h is num ? h.toDouble() : null,
      overdue: asBool(c['overdue']),
      subjectsDue: asStrOrNull(j['subjects_due_on']),
    );
  }

  /// The next state of the chain (REQ-R33), or null at the end.
  String? get next => switch (status) {
        'detected' => 'assessed',
        'assessed' => 'authority_notified',
        'authority_notified' => 'subjects_notified',
        'subjects_notified' => 'closed',
        _ => null,
      };
}

class GoDpoConsole {
  const GoDpoConsole({this.breaches = const [], this.breakGlass = const [], this.consentsGiven = 0, this.consentsWithdrawn = 0, this.dsrTotal = 0, this.dsrLate = 0, this.dsrOnTimePct, this.dueForReview = 0, this.dueLetters = const []});

  final List<GoBreach> breaches;

  /// Break-glass entries: (actor, reason, at).
  final List<(String, String, String)> breakGlass;
  final int consentsGiven;
  final int consentsWithdrawn;
  final int dsrTotal;
  final int dsrLate;
  final int? dsrOnTimePct;
  final int dueForReview;

  /// Letters due for review as (number, subject): the subject is null for restricted or vault letters.
  final List<(String, String?)> dueLetters;

  factory GoDpoConsole.fromJson(Map<String, dynamic> j) {
    final d = asMap(j['dsr']);
    final c = asMap(j['consents']);
    return GoDpoConsole(
      breaches: [for (final b in asMapList(j['breaches'])) GoBreach.fromJson(b)],
      breakGlass: [for (final x in asMapList(j['break_glass'])) (asStr(x['actor']), asStr(x['reason']), asStr(x['at']))],
      consentsGiven: asInt(c['given']),
      consentsWithdrawn: asInt(c['withdrawn']),
      dsrTotal: asInt(asMap(d['summary'])['total']),
      dsrLate: asMapList(d['requests']).where((r) => asBool(r['late'])).length,
      dsrOnTimePct: _intOrNull(asMap(d['summary'])['on_time_pct']),
      dueForReview: asMapList(asMap(j['retention'])['due_for_review']).length,
      dueLetters: [for (final x in asMapList(asMap(j['retention'])['due_for_review'])) (asStr(x['number']), asStrOrNull(x['subject']))],
    );
  }
}

// ═════ the improvement board ═════

class GoQaAction {
  const GoQaAction({required this.id, this.title = '', this.dept, this.owner, this.dueOn, this.status = 'open', this.late = false});

  final int id;
  final String title;
  final String? dept;
  final String? owner;
  final String? dueOn;
  final String status;
  final bool late;

  factory GoQaAction.fromJson(Map<String, dynamic> j) => GoQaAction(
        id: asInt(j['id']),
        title: asStr(j['title']),
        dept: asStrOrNull(j['dept']),
        owner: asStrOrNull(j['owner']),
        dueOn: asStrOrNull(j['due_on']),
        status: asStr(j['status'], 'open'),
        late: asBool(j['late']),
      );
}

/// The board's four columns in order: open, in progress, done, verified.
List<(String, List<GoQaAction>)> goQaBoard(Map<String, dynamic> j) {
  final c = asMap(j['columns']);
  return [
    for (final k in const ['open', 'in_progress', 'done', 'verified']) (k, [for (final a in asMapList(c[k])) GoQaAction.fromJson(a)]),
  ];
}

/// A quality audit (board payload `audits`, `POST/PUT /qa/audits`).
class GoAudit {
  const GoAudit({required this.id, this.title = '', this.kind = 'internal', this.dept, this.visitOn, this.reportUrl, this.status = 'planned', this.findings = 0});

  final int id;
  final String title;
  final String kind;
  final String? dept;
  final String? visitOn;
  final String? reportUrl;
  final String status;
  final int findings;

  factory GoAudit.fromJson(Map<String, dynamic> j) => GoAudit(
        id: asInt(j['id']),
        title: asStr(j['title']),
        kind: asStr(j['kind'], 'internal'),
        dept: asStrOrNull(j['dept']),
        visitOn: asStrOrNull(j['visit_on']),
        reportUrl: asStrOrNull(j['report_url']),
        status: asStr(j['status'], 'planned'),
        findings: j['findings'] is List ? (j['findings'] as List).length : 0,
      );
}

List<GoAudit> goAudits(Map<String, dynamic> j) => [for (final a in asMapList(j['audits'])) GoAudit.fromJson(a)];

/// A survey row (`GET /qa/surveys`): `visible` is false under the minimum number of responses.
class GoSurvey {
  const GoSurvey({required this.id, this.title = '', this.status = '', this.responses = 0, this.visible = false});

  final int id;
  final String title;
  final String status;
  final int responses;
  final bool visible;

  factory GoSurvey.fromJson(Map<String, dynamic> j) => GoSurvey(
        id: asInt(j['id']),
        title: asStr(j['title']),
        status: asStr(j['status']),
        responses: asInt(j['responses']),
        visible: asBool(j['visible']),
      );
}
