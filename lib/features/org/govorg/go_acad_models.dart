// lib/features/org/govorg/go_acad_models.dart — the gov-org Phase 5 payloads (B5: registration, advising,
// academic departments, IT custody; D-2580 – D-2589). Shapes: back
// `features/org/govorg/api/govorg_academic_router.py` and FLUTTER_API_CHANGES.md (Phase 5).
// Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart' show GovChipCategory;

import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double? _numOrNull(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));
List<int> _ints(Object? v) => [for (final x in (v is List ? v : const [])) ?_intOrNull(x)];

/// The status-chip category of a registration, an offering, a round or a custody record.
GovChipCategory goAcadChip(String s) => switch (s) {
      'confirmed' || 'approved' || 'enrolled' || 'published' || 'active' || 'received' || 'filed' || 'completed' => GovChipCategory.positive,
      'rejected' || 'refused' || 'expired' || 'cancelled' => GovChipCategory.negative,
      'submitted' || 'proposed' || 'council_approved' || 'department_recommended' || 'computed' || 'handed' => GovChipCategory.withUnit,
      'returned' || 'draft' || 'open' => GovChipCategory.waitingApplicant,
      'waitlisted' || 'pending' || 'closed' => GovChipCategory.withOther,
      _ => GovChipCategory.inactive,
    };

// ═════ terms ═════

class GoTerm {
  const GoTerm({required this.id, this.year = '', this.kind = '', this.window = '', this.channel = 'student_and_counter', this.opensOn, this.closesOn});

  factory GoTerm.fromJson(Map<String, dynamic> j) => GoTerm(
        id: asInt(j['id']),
        year: asStr(j['year']),
        kind: asStr(j['kind']),
        window: asStr(j['window']),
        channel: asStr(j['channel'], 'student_and_counter'),
        opensOn: asStrOrNull(j['opens_on']),
        closesOn: asStrOrNull(j['closes_on']),
      );

  final int id;
  final String year;
  final String kind;
  final String window;
  final String channel;
  final String? opensOn;
  final String? closesOn;

  bool get open => window == 'registration' || window == 'add_drop';
}

class GoTerms {
  const GoTerms({this.terms = const [], this.current});

  factory GoTerms.fromJson(Map<String, dynamic> j) => GoTerms(
        terms: [for (final t in asMapList(j['terms'])) GoTerm.fromJson(t)],
        current: _intOrNull(j['current']),
      );

  final List<GoTerm> terms;
  final int? current;

  GoTerm? get currentTerm {
    for (final t in terms) {
      if (t.id == current) return t;
    }
    return terms.isEmpty ? null : terms.first;
  }
}

// ═════ registration ═════

/// One broken rule: the message, the rule ID and the bylaw article (REG-R22).
class GoRuleBlock {
  const GoRuleBlock({this.code = '', this.message = '', this.rule = '', this.article = '', this.text = '', this.courseId, this.course});

  factory GoRuleBlock.fromJson(Map<String, dynamic> j) => GoRuleBlock(
        code: asStr(j['code']),
        message: asStr(j['message']),
        rule: asStr(j['rule']),
        article: asStr(j['article']),
        text: asStr(j['text']),
        courseId: _intOrNull(j['course_id']),
        course: asStrOrNull(j['course']),
      );

  final String code;
  final String message;
  final String rule;
  final String article;
  final String text;
  final int? courseId;
  final String? course;
}

class GoMeeting {
  const GoMeeting({this.day = '', this.from, this.to, this.room});

  factory GoMeeting.fromJson(Map<String, dynamic> j) =>
      GoMeeting(day: asStr(j['day']), from: asStrOrNull(j['from']), to: asStrOrNull(j['to']), room: asStrOrNull(j['room']));

  final String day;
  final String? from;
  final String? to;
  final String? room;
}

class GoRegLine {
  const GoRegLine({required this.courseId, this.code = '', this.name = '', this.credits, this.state = 'pending', this.meetings = const []});

  factory GoRegLine.fromJson(Map<String, dynamic> j) => GoRegLine(
        courseId: asInt(j['course_id']),
        code: asStr(j['code']),
        name: asStr(j['name_ar']),
        credits: _numOrNull(j['credits']),
        state: asStr(j['state'], 'pending'),
        meetings: [for (final m in asMapList(j['meetings'])) GoMeeting.fromJson(m)],
      );

  final int courseId;
  final String code;
  final String name;
  final double? credits;
  final String state;
  final List<GoMeeting> meetings;
}

class GoRegistration {
  const GoRegistration({
    required this.id,
    this.userId = 0,
    this.name = '',
    this.status = 'draft',
    this.statusAr = '',
    this.origin,
    this.load,
    this.clean = false,
    this.lines = const [],
    this.warnings = const [],
    this.decisionVerdict,
    this.decisionReason,
    this.decisionBy,
    this.counterOfficer,
    this.counterReason,
    this.advisorName,
    this.escalated = false,
    this.canApprove = false,
    this.canEdit = false,
    this.canAppeal = false,
  });

  factory GoRegistration.fromJson(Map<String, dynamic> j) {
    final d = asMap(j['decision']);
    final c = asMap(j['counter']);
    final v = asMap(j['validation']);
    return GoRegistration(
      id: asInt(j['id']),
      userId: asInt(j['user_id']),
      name: asStr(j['name']),
      status: asStr(j['status'], 'draft'),
      statusAr: asStr(j['status_ar']),
      origin: asStrOrNull(j['origin']),
      load: _numOrNull(j['load']),
      clean: asBool(j['clean']),
      lines: [for (final l in asMapList(j['lines'])) GoRegLine.fromJson(l)],
      warnings: [for (final w in asMapList(v['warnings'])) GoRuleBlock.fromJson(w)],
      decisionVerdict: asStrOrNull(d['verdict']),
      decisionReason: asStrOrNull(d['reason']),
      decisionBy: asStrOrNull(d['by_name']),
      counterOfficer: asStrOrNull(c['officer']),
      counterReason: asStrOrNull(c['reason']),
      advisorName: asStrOrNull(asMap(j['advisor'])['name']),
      escalated: asBool(j['escalated']),
      canApprove: asBool(j['can_approve']),
      canEdit: asBool(j['can_edit']),
      canAppeal: asBool(j['can_appeal']),
    );
  }

  final int id;
  final int userId;
  final String name;
  final String status;
  final String statusAr;
  final String? origin;
  final double? load;
  final bool clean;
  final List<GoRegLine> lines;
  final List<GoRuleBlock> warnings;
  final String? decisionVerdict;
  final String? decisionReason;
  final String? decisionBy;
  final String? counterOfficer;
  final String? counterReason;
  final String? advisorName;
  final bool escalated;
  final bool canApprove;
  final bool canEdit;
  final bool canAppeal;
}

class GoPlanCourse {
  const GoPlanCourse({required this.courseId, this.code = '', this.name = '', this.credits = 0, this.ok = true, this.inPlan = false, this.reason = '', this.reasonEn = ''});

  factory GoPlanCourse.fromJson(Map<String, dynamic> j) => GoPlanCourse(
        courseId: asInt(j['course_id']),
        code: asStr(j['code']),
        name: asStr(j['name_ar']),
        credits: _numOrNull(j['credits']) ?? 0,
        ok: asBool(j['ok'], true),
        inPlan: asBool(j['in_plan']),
        reason: asStr(j['reason']),
        reasonEn: asStr(j['reason_en']),
      );

  final int courseId;
  final String code;
  final String name;
  final double credits;
  final bool ok;
  final bool inPlan;

  /// Why the course is not open to the student (empty from an older server).
  final String reason;
  final String reasonEn;
}

class GoHoldChip {
  const GoHoldChip({this.unit, this.message = ''});

  factory GoHoldChip.fromJson(Map<String, dynamic> j) => GoHoldChip(unit: asStrOrNull(j['unit']), message: asStr(j['message']));

  final String? unit;
  final String message;
}

/// «التسجيل»: the student's page (and the counter's view of one student).
class GoRegMe {
  const GoRegMe({
    this.term,
    this.holds = const [],
    this.plan = const [],
    this.min = 0,
    this.max = 0,
    this.available = const [],
    this.registration,
    this.cgpa,
    this.earned = 0,
    this.advisorName,
    this.name,
    this.blocked = false,
  });

  factory GoRegMe.fromJson(Map<String, dynamic> j) {
    final p = asMap(j['plan']);
    final lim = asMap(p['limit']);
    return GoRegMe(
      term: j['term'] is Map ? GoTerm.fromJson(asMap(j['term'])) : null,
      holds: [for (final h in asMapList(j['holds'])) GoHoldChip.fromJson(h)],
      plan: _ints(p['lines']),
      min: asInt(lim['min']),
      max: asInt(lim['max']),
      available: [for (final a in asMapList(p['available'])) GoPlanCourse.fromJson(a)],
      registration: j['registration'] is Map ? GoRegistration.fromJson(asMap(j['registration'])) : null,
      cgpa: _numOrNull(j['cgpa']),
      earned: _numOrNull(j['earned']) ?? 0,
      advisorName: asStrOrNull(asMap(j['advisor'])['name']),
      name: asStrOrNull(j['name']),
      blocked: asBool(j['blocked']),
    );
  }

  final GoTerm? term;
  final List<GoHoldChip> holds;
  final List<int> plan;
  final int min;
  final int max;
  final List<GoPlanCourse> available;
  final GoRegistration? registration;
  final double? cgpa;
  final double earned;
  final String? advisorName;
  final String? name;
  final bool blocked;

  /// The courses the wizard starts from: the saved lines, else the proposed plan.
  List<int> get startLines => registration != null && registration!.lines.isNotEmpty ? [for (final l in registration!.lines) l.courseId] : plan;
}

class GoValidation {
  const GoValidation({this.blocks = const [], this.warnings = const [], this.load = 0, this.min = 0, this.max = 0});

  factory GoValidation.fromJson(Map<String, dynamic> j) => GoValidation(
        blocks: [for (final b in asMapList(j['blocks'])) GoRuleBlock.fromJson(b)],
        warnings: [for (final w in asMapList(j['warnings'])) GoRuleBlock.fromJson(w)],
        load: _numOrNull(j['load']) ?? 0,
        min: asInt(asMap(j['limit'])['min']),
        max: asInt(asMap(j['limit'])['max']),
      );

  final List<GoRuleBlock> blocks;
  final List<GoRuleBlock> warnings;
  final double load;
  final int min;
  final int max;
}

class GoAdvisorQueue {
  const GoAdvisorQueue({this.clean = 0, this.review = 0, this.unregistered = 0, this.rows = const [], this.notRegistered = const []});

  factory GoAdvisorQueue.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['tiles']);
    return GoAdvisorQueue(
      clean: asInt(t['clean']),
      review: asInt(t['review']),
      unregistered: asInt(t['unregistered']),
      rows: [for (final r in asMapList(j['rows'])) GoRegistration.fromJson(r)],
      notRegistered: [for (final u in asMapList(j['unregistered'])) (userId: asInt(u['user_id']), name: asStr(u['name']))],
    );
  }

  final int clean;
  final int review;
  final int unregistered;
  final List<GoRegistration> rows;
  final List<({int userId, String name})> notRegistered;

  bool get isEmpty => rows.isEmpty && notRegistered.isEmpty;
}

// ═════ distribution ═════

class GoPoolBar {
  const GoPoolBar({required this.userId, this.name = '', this.load = 0, this.cap = 0});

  factory GoPoolBar.fromJson(Map<String, dynamic> j) =>
      GoPoolBar(userId: asInt(j['user_id']), name: asStr(j['name']), load: asInt(j['load']), cap: asInt(j['cap']));

  final int userId;
  final String name;
  final int load;
  final int cap;
}

class GoPoolFix {
  const GoPoolFix({required this.key, this.cap, this.count});

  factory GoPoolFix.fromJson(Map<String, dynamic> j) => GoPoolFix(key: asStr(j['key']), cap: _intOrNull(j['cap']), count: _intOrNull(j['count']));

  final String key;
  final int? cap;
  final int? count;
}

class GoPoolPreview {
  const GoPoolPreview({this.year = '', this.status = 'draft', this.cap = 0, this.students = 0, this.unassigned = 0, this.canConfirm = false, this.bars = const [], this.fixes = const []});

  factory GoPoolPreview.fromJson(Map<String, dynamic> j) => GoPoolPreview(
        year: asStr(j['year']),
        status: asStr(j['status'], 'draft'),
        cap: asInt(j['cap']),
        students: asInt(j['students']),
        unassigned: asInt(j['unassigned']),
        canConfirm: asBool(j['can_confirm']),
        bars: [for (final b in asMapList(j['bars'])) GoPoolBar.fromJson(b)],
        fixes: [for (final f in asMapList(j['fixes'])) GoPoolFix.fromJson(f)],
      );

  final String year;
  final String status;
  final int cap;
  final int students;
  final int unassigned;
  final bool canConfirm;
  final List<GoPoolBar> bars;
  final List<GoPoolFix> fixes;
}

// ═════ departments ═════

class GoDeptHome {
  const GoDeptHome({required this.deptId, this.name = '', this.headTitle = '', this.councilTitle = '', this.isHead = false, this.programId, this.tiles = const []});

  factory GoDeptHome.fromJson(Map<String, dynamic> j) => GoDeptHome(
        deptId: asInt(j['dept_id']),
        name: asStr(j['name_ar']),
        headTitle: asStr(j['head_title']),
        councilTitle: asStr(j['council_title']),
        isHead: asBool(j['is_head']),
        programId: _intOrNull(j['program_id']),
        tiles: [for (final t in asMapList(j['tiles'])) (key: asStr(t['key']), label: asStr(t['label_ar']))],
      );

  final int deptId;
  final String name;
  final String headTitle;
  final String councilTitle;
  final bool isHead;
  final int? programId;
  final List<({String key, String label})> tiles;
}

class GoOfferingRow {
  const GoOfferingRow({required this.courseId, this.code = '', this.name = '', this.level, this.eligible = 0, this.sections = 0, this.status});

  factory GoOfferingRow.fromJson(Map<String, dynamic> j) => GoOfferingRow(
        courseId: asInt(j['course_id']),
        code: asStr(j['code']),
        name: asStr(j['name_ar']),
        level: asStrOrNull(j['level']),
        eligible: asInt(j['eligible']),
        sections: asInt(j['sections']),
        status: asStrOrNull(asMap(j['offering'])['status']),
      );

  final int courseId;
  final String code;
  final String name;
  final String? level;
  final int eligible;
  final int sections;
  final String? status;

  /// The next action of the offering state machine (B5 §7), or null when none.
  String? get nextAction => switch (status) {
        null => 'propose',
        'proposed' => 'council_approved',
        'council_approved' => 'published',
        'published' => 'closed',
        _ => null,
      };
}

class GoLoadPerson {
  const GoLoadPerson({required this.userId, this.name = '', this.hours = 0, this.quota, this.excess = 0});

  factory GoLoadPerson.fromJson(Map<String, dynamic> j) => GoLoadPerson(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        hours: _numOrNull(j['hours']) ?? 0,
        quota: _intOrNull(j['quota']),
        excess: _numOrNull(j['excess']) ?? 0,
      );

  final int userId;
  final String name;
  final double hours;
  final int? quota;
  final double excess;
}

// ═════ specialization ═════

class GoRound {
  const GoRound({
    required this.id,
    this.year = '',
    this.status = 'draft',
    this.eligible = 0,
    this.prefs = 0,
    this.placed = const [],
    this.unplaced = const [],
    this.councilRef,
    this.canApprove = false,
    this.canPublish = false,
    this.computed = false,
  });

  factory GoRound.fromJson(Map<String, dynamic> j) {
    final r = asMap(j['result']);
    return GoRound(
      id: asInt(j['id']),
      year: asStr(j['year']),
      status: asStr(j['status'], 'draft'),
      eligible: asInt(j['eligible']),
      prefs: asInt(j['prefs']),
      placed: [for (final p in asMapList(r['placed'])) (name: asStr(p['name']), deptId: asInt(p['dept_id']))],
      unplaced: [for (final u in asMapList(r['unplaced'])) asStr(u['name'])],
      councilRef: asStrOrNull(j['council_ref']),
      canApprove: asBool(j['can_approve']),
      canPublish: asBool(j['can_publish']),
      computed: j['result'] is Map,
    );
  }

  final int id;
  final String year;
  final String status;
  final int eligible;
  final int prefs;
  final List<({String name, int deptId})> placed;
  final List<String> unplaced;
  final String? councilRef;
  final bool canApprove;
  final bool canPublish;
  final bool computed;
}

/// One specialization round as the student sees it (GET /me/spec): the departments on offer, the saved order
/// (first = most wanted) and, once published, the student's own placement.
class GoMyRound {
  const GoMyRound({required this.id, this.year = '', this.status = 'open', this.depts = const [], this.prefs = const [], this.placedDeptId, this.canEdit = false});

  factory GoMyRound.fromJson(Map<String, dynamic> j) => GoMyRound(
        id: asInt(j['id']),
        year: asStr(j['year']),
        status: asStr(j['status'], 'open'),
        depts: [for (final d in asMapList(j['depts'])) (id: asInt(d['id']), name: asStr(d['name']), seats: asInt(d['seats']))],
        prefs: [for (final p in (j['prefs'] is List ? j['prefs'] as List : const [])) asInt(p)],
        placedDeptId: j['placed_dept_id'] == null ? null : asInt(j['placed_dept_id']),
        canEdit: asBool(j['can_edit']),
      );

  final int id;
  final String year;
  final String status;
  final List<({int id, String name, int seats})> depts;
  final List<int> prefs;
  final int? placedDeptId;
  final bool canEdit;

  String deptName(int id) => depts.where((d) => d.id == id).map((d) => d.name).firstOrNull ?? '';

  /// The order to show: the saved one, then every department not yet ranked.
  List<int> get startOrder => [...prefs.where((p) => depts.any((d) => d.id == p)), ...depts.map((d) => d.id).where((d) => !prefs.contains(d))];
}

// ═════ IT custody ═════

class GoResultSet {
  const GoResultSet({required this.id, this.scope = '', this.version = 1, this.rowCount = 0, this.status = 'prepared', this.statusAr = '', this.approvalRef, this.giver, this.receiver});

  factory GoResultSet.fromJson(Map<String, dynamic> j) {
    final t = asMap(j['transfer']);
    return GoResultSet(
      id: asInt(j['id']),
      scope: asStr(j['scope']),
      version: asInt(j['version'], 1),
      rowCount: asInt(j['row_count']),
      status: asStr(j['status'], 'prepared'),
      statusAr: asStr(j['status_ar']),
      approvalRef: asStrOrNull(j['approval_ref']),
      giver: asStrOrNull(t['giver']),
      receiver: asStrOrNull(t['receiver']),
    );
  }

  final int id;
  final String scope;
  final int version;
  final int rowCount;
  final String status;
  final String statusAr;
  final String? approvalRef;
  final String? giver;
  final String? receiver;

  /// The IT Unit's next step on this record (REG-R28), or null when none.
  String? get nextAction => switch (status) {
        'handed' => 'receive',
        'received' => 'file',
        'filed' => 'publish',
        _ => null,
      };
}

/// «بيانات الطلاب والتسجيل»: read-only (REG-AC14).
class GoItStudent {
  const GoItStudent({this.name = '', this.lines = const []});

  factory GoItStudent.fromJson(Map<String, dynamic> j) => GoItStudent(
        name: asStr(j['name']),
        lines: [
          for (final l in asMapList(j['lines'])) (course: asStr(l['course']), status: asStr(l['status']), letter: asStrOrNull(l['letter'])),
        ],
      );

  final String name;
  final List<({String course, String status, String? letter})> lines;
}
