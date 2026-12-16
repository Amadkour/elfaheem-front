// lib/features/org/govorg/go_pg_models.dart — the gov-org Phase 10 payloads (B7: postgraduate files, the thesis
// road and legal clock, supervision seats, the deadline radar, publication rewards with the money trail, mobility
// cases, the library desk; D-2660 – D-2679). Shapes: back `features/org/govorg/api/govorg_postgrad_router.py` and
// FLUTTER_API_CHANGES.md (Phase 10). Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart' show GovChipCategory;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double? _dblOrNull(Object? v) => v == null ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

/// The chip category of an enrollment, committee, claim, mobility case or loan status.
GovChipCategory goPgChip(String s) => switch (s) {
      'awarded' || 'paid' || 'approved' || 'closed' || 'returned' || 'cleared' || 'done' || 'accepted' || 'concluded' || 'active' =>
        GovChipCategory.positive,
      'cancelled' || 'rejected' || 'forfeited' || 'expired' || 'overdue' || 'lost' || 'has_dues' || 'blocked' || 'not_admitted' =>
        GovChipCategory.negative,
      'submitted' || 'verified' || 'payment_requested' || 'proposed' || 'travelling' || 'on_loan' || 'committee_formed' || 'ready_for_defense' =>
        GovChipCategory.withUnit,
      'returned_claim' || 'due' || 'corrections' => GovChipCategory.waitingApplicant,
      'award_in_councils' || 'on_hold_no_funds' => GovChipCategory.withOther,
      'suspended' || 'draft' || 'retired' => GovChipCategory.inactive,
      _ => GovChipCategory.withUnit,
    };

class GoPgPerson {
  const GoPgPerson({this.id = 0, this.userId, this.name = '', this.role = ''});

  final int id;
  final int? userId;
  final String name, role;

  factory GoPgPerson.fromJson(Map<String, dynamic> j) =>
      GoPgPerson(id: asInt(j['id']), userId: _intOrNull(j['user_id']), name: asStr(j['name']), role: asStr(j['role']));
}

/// One row of the postgraduate students table (and the head of the student file).
class GoPgRow {
  const GoPgRow({
    required this.id,
    this.userId = 0,
    this.name = '',
    this.degree = '',
    this.state = '',
    this.atRisk = false,
    this.extended = false,
    this.semester = 0,
    this.maxSemesters = 0,
    this.maxDate,
    this.supervisors = const [],
  });

  final int id, userId, semester, maxSemesters;
  final String name, degree, state;
  final bool atRisk, extended;
  final String? maxDate;
  final List<GoPgPerson> supervisors;

  factory GoPgRow.fromJson(Map<String, dynamic> j) => GoPgRow(
        id: asInt(j['id']),
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        degree: asStr(j['degree']),
        state: asStr(j['state']),
        atRisk: asBool(j['at_risk']),
        extended: asBool(j['extended']),
        semester: asInt(j['semester']),
        maxSemesters: asInt(j['max_semesters']),
        maxDate: asStrOrNull(j['max_date']),
        supervisors: [for (final s in asMapList(j['supervisors'])) GoPgPerson.fromJson(s)],
      );
}

/// A station of the thesis road «طريق الرسالة»: done / due / blocked, a blocked one names what is missing.
class GoPgStation {
  const GoPgStation({required this.key, this.status = 'due', this.missing = const []});

  final String key, status;
  final List<String> missing;

  factory GoPgStation.fromJson(Map<String, dynamic> j) => GoPgStation(
        key: asStr(j['key']),
        status: asStr(j['status'], 'due'),
        missing: [for (final m in asMapList(j['missing'])) '${asStr(m['text'])} (${asStr(m['rule'])})'],
      );
}

class GoPgCheck {
  const GoPgCheck({required this.key, this.ok = false, this.rule = '', this.missing});

  final String key, rule;
  final bool ok;
  final String? missing;

  factory GoPgCheck.fromJson(Map<String, dynamic> j) =>
      GoPgCheck(key: asStr(j['key']), ok: asBool(j['ok']), rule: asStr(j['rule']), missing: asStrOrNull(j['missing']));
}

/// A computed date of the legal clock, with the rule that produced it.
class GoPgMilestone {
  const GoPgMilestone({required this.key, this.due = '', this.rule = '', this.status = 'upcoming', this.overrideReason});

  final String key, due, rule, status;
  final String? overrideReason;

  factory GoPgMilestone.fromJson(Map<String, dynamic> j) => GoPgMilestone(
        key: asStr(j['key']),
        due: asStr(j['due']),
        rule: asStr(j['rule']),
        status: asStr(j['status'], 'upcoming'),
        overrideReason: asStrOrNull(j['override_reason']),
      );
}

class GoPgCommittee {
  const GoPgCommittee({required this.id, this.status = '', this.members = const [], this.chair, this.expiresOn, this.defenseOn, this.outcome, this.entitlements});

  final int id;
  final String status;
  final List<String> members;
  final String? chair, expiresOn, defenseOn, outcome;

  /// The pay lines of the defense; null for the student, the supervisors and anyone outside Financial Affairs (the server hides them).
  final GoPgEntitlements? entitlements;

  factory GoPgCommittee.fromJson(Map<String, dynamic> j) => GoPgCommittee(
        id: asInt(j['id']),
        status: asStr(j['status']),
        members: [for (final m in asMapList(j['members'])) asStr(m['name'])],
        chair: asStrOrNull(j['chair']),
        expiresOn: asStrOrNull(j['expires_on']),
        defenseOn: asStrOrNull(j['defense_on']),
        outcome: asStrOrNull(j['outcome']),
        entitlements: j['entitlements'] is Map ? GoPgEntitlements.fromJson(asMap(j['entitlements'])) : null,
      );
}

/// «مستحقات الإشراف والمناقشة»: one line per supervisor or examiner; where the lines were sent.
class GoPgEntitlements {
  const GoPgEntitlements({this.lines = const [], this.sentTo = ''});

  final List<({String kind, String name})> lines;
  final String sentTo;

  factory GoPgEntitlements.fromJson(Map<String, dynamic> j) => GoPgEntitlements(
        lines: [for (final l in asMapList(j['lines'])) (kind: asStr(l['kind']), name: asStr(l['name']))],
        sentTo: asStr(j['sent_to']),
      );
}

/// The student file: the row, the road, the readiness checklist, the clock, the committees.
class GoPgFile {
  const GoPgFile({
    required this.row,
    this.titleAr,
    this.road = const [],
    this.checklist = const [],
    this.milestones = const [],
    this.clock = const [],
    this.committees = const [],
    this.canManage = false,
    this.profileVersion,
    this.latestProfileVersion,
  });

  final GoPgRow row;
  final String? titleAr;
  final List<GoPgStation> road;
  final List<GoPgCheck> checklist;
  final List<GoPgMilestone> milestones;
  final List<String> clock;
  final List<GoPgCommittee> committees;
  final bool canManage;
  final int? profileVersion, latestProfileVersion;

  bool get onOldProfile => profileVersion != null && latestProfileVersion != null && profileVersion! < latestProfileVersion!;

  factory GoPgFile.fromJson(Map<String, dynamic> j) => GoPgFile(
        row: GoPgRow.fromJson(j),
        titleAr: asStrOrNull(j['title_ar']),
        road: [for (final s in asMapList(j['road'])) GoPgStation.fromJson(s)],
        checklist: [for (final s in asMapList(j['checklist'])) GoPgCheck.fromJson(s)],
        milestones: [for (final s in asMapList(j['milestones'])) GoPgMilestone.fromJson(s)],
        clock: [
          for (final c in asMapList(j['clock'])) '${asStr(c['kind'])} · ${asStr(c['from'], asStr(c['on']))} · ${asStr(c['decision_ref'])}',
        ],
        committees: [for (final c in asMapList(j['committees'])) GoPgCommittee.fromJson(c)],
        canManage: asBool(j['can_manage']),
        profileVersion: _intOrNull(j['profile_version']),
        latestProfileVersion: _intOrNull(j['latest_profile_version']),
      );
}

class GoPgRadarItem {
  const GoPgRadarItem({this.enrollmentId, this.name = '', this.key = '', this.due = '', this.daysLeft, this.atRisk = false});

  final int? enrollmentId, daysLeft;
  final String name, key, due;
  final bool atRisk;

  factory GoPgRadarItem.fromJson(Map<String, dynamic> j) => GoPgRadarItem(
        enrollmentId: _intOrNull(j['enrollment_id']),
        name: asStr(j['name']),
        key: asStr(j['key']),
        due: asStr(j['due']),
        daysLeft: _intOrNull(j['days_left']),
        atRisk: asBool(j['at_risk']),
      );
}

/// The sector home: which of the four areas the caller works in, counts, the radar, memos waiting.
class GoPgHome {
  const GoPgHome({this.can = const {}, this.counts = const {}, this.radar = const [], this.memosWaiting = 0});

  final Map<String, bool> can;
  final Map<String, int> counts;
  final List<GoPgRadarItem> radar;
  final int memosWaiting;

  factory GoPgHome.fromJson(Map<String, dynamic> j) => GoPgHome(
        can: {for (final e in asMap(j['can']).entries) e.key: e.value == true},
        counts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
        radar: [for (final r in asMapList(j['radar'])) GoPgRadarItem.fromJson(r)],
        memosWaiting: asInt(j['memos_waiting']),
      );
}

class GoPgSeat {
  const GoPgSeat({this.userId = 0, this.name = '', this.rank = '', this.used = 0, this.cap = 0, this.students = const []});

  final int userId, used, cap;
  final String name, rank;
  final List<String> students;

  bool get full => cap > 0 && used >= cap;

  factory GoPgSeat.fromJson(Map<String, dynamic> j) => GoPgSeat(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        rank: asStr(j['rank']),
        used: asInt(j['used']),
        cap: asInt(j['cap']),
        students: [for (final s in asMapList(j['students'])) asStr(s['name'])],
      );
}

/// A share of a reward (the caller's own only, for a co-author).
class GoPgShare {
  const GoPgShare({this.name = '', this.amount = 0, this.pct = 0});

  final String name;
  final double amount, pct;

  factory GoPgShare.fromJson(Map<String, dynamic> j) =>
      GoPgShare(name: asStr(j['name']), amount: asDouble(j['amount']), pct: asDouble(j['pct']));
}

class GoPgTrailStep {
  const GoPgTrailStep({required this.status, this.at = '', this.by, this.note});

  final String status, at;
  final String? by, note;

  factory GoPgTrailStep.fromJson(Map<String, dynamic> j) =>
      GoPgTrailStep(status: asStr(j['status']), at: asStr(j['at']), by: asStrOrNull(j['by']), note: asStrOrNull(j['note']));
}

/// A publication reward claim with its money trail «رحلة الصرف».
class GoPgClaim {
  const GoPgClaim({
    required this.id,
    this.status = '',
    this.title = '',
    this.band,
    this.amount,
    this.shares = const [],
    this.trail = const [],
    this.actions = const [],
    this.fundsReason,
    this.paymentRef,
  });

  final int id;
  final String status, title;
  final String? band, fundsReason, paymentRef;
  final double? amount;
  final List<GoPgShare> shares;
  final List<GoPgTrailStep> trail;
  final List<String> actions;

  factory GoPgClaim.fromJson(Map<String, dynamic> j) => GoPgClaim(
        id: asInt(j['id']),
        status: asStr(j['status']),
        title: asStr(asMap(j['publication'])['title']),
        band: asStrOrNull(j['band']),
        amount: _dblOrNull(j['amount']),
        shares: [for (final s in asMapList(j['shares'])) GoPgShare.fromJson(s)],
        trail: [for (final s in asMapList(j['trail'])) GoPgTrailStep.fromJson(s)],
        actions: [for (final a in (j['actions'] is List ? j['actions'] as List : const [])) '$a'],
        fundsReason: asStrOrNull(asMap(j['funds'])['reason']),
        paymentRef: asStrOrNull(j['payment_ref']),
      );
}

/// The reward calculator's answer for one publication under the active scheme.
class GoPgCalc {
  const GoPgCalc({this.band, this.amount = 0, this.shares = const [], this.proofs = const [], this.errors = const []});

  final String? band;
  final double amount;
  final List<GoPgShare> shares;
  final List<String> proofs, errors;

  factory GoPgCalc.fromJson(Map<String, dynamic> j) => GoPgCalc(
        band: asStrOrNull(j['band']),
        amount: asDouble(j['amount']),
        shares: [for (final s in asMapList(j['shares'])) GoPgShare.fromJson(s)],
        proofs: [for (final p in (j['proofs'] is List ? j['proofs'] as List : const [])) '$p'],
        errors: [for (final p in (j['errors'] is List ? j['errors'] as List : const [])) '$p'],
      );
}

class GoPgPublication {
  const GoPgPublication({required this.id, this.title = '', this.venue, this.index, this.quartile, this.year, this.verified = true, this.raw = const {}});

  final int id;
  final String title;
  final String? venue, index, quartile;
  final int? year;

  /// False for a self-declared paper until Research verifies it («بانتظار التحقق»).
  final bool verified;
  final Map<String, dynamic> raw;

  factory GoPgPublication.fromJson(Map<String, dynamic> j) => GoPgPublication(
        id: asInt(j['id']),
        title: asStr(j['title']),
        venue: asStrOrNull(j['venue']),
        index: asStrOrNull(j['index']),
        quartile: asStrOrNull(j['quartile']),
        year: _intOrNull(j['year']),
        verified: j['verified'] != false,
        raw: j,
      );
}

/// A mobility case (mission, study leave, conference …) — the scholar passport «جواز المبعوث».
class GoPgMobility {
  const GoPgMobility({required this.id, this.name = '', this.type = '', this.host, this.from = '', this.to = '', this.status = '', this.nextReportDue, this.nextReportStatus, this.held = false, this.serviceUntil});

  final int id;
  final String name, type, from, to, status;
  final String? host, nextReportDue, nextReportStatus, serviceUntil;
  final bool held;

  factory GoPgMobility.fromJson(Map<String, dynamic> j) => GoPgMobility(
        id: asInt(j['id']),
        name: asStr(j['name']),
        type: asStr(j['type']),
        host: asStrOrNull(j['host']),
        from: asStr(j['from']),
        to: asStr(j['to']),
        status: asStr(j['status']),
        nextReportDue: asStrOrNull(asMap(j['next_report'])['due']),
        nextReportStatus: asStrOrNull(asMap(j['next_report'])['status']),
        held: asBool(j['held']),
        serviceUntil: asStrOrNull(j['service_until']),
      );
}

class GoPgLoan {
  const GoPgLoan({required this.id, this.title = '', this.status = '', this.dueOn = '', this.name = ''});

  final int id;
  final String title, status, dueOn, name;

  factory GoPgLoan.fromJson(Map<String, dynamic> j) =>
      GoPgLoan(id: asInt(j['id']), title: asStr(j['title']), status: asStr(j['status']), dueOn: asStr(j['due_on']), name: asStr(j['name']));
}

/// The library desk: the borrower found, his loans and clearance; the overdue list; the thesis shelf.
class GoPgDesk {
  const GoPgDesk({this.mode = 'platform_ledger', this.borrowerId, this.borrowerName, this.loans = const [], this.clearance, this.dues = const [], this.overdue = const [], this.theses = const []});

  final String mode;
  final int? borrowerId;
  final String? borrowerName, clearance;
  final List<GoPgLoan> loans, overdue;
  final List<String> dues, theses;

  factory GoPgDesk.fromJson(Map<String, dynamic> j) {
    final b = asMap(j['borrower']);
    final cl = asMap(b['clearance']);
    return GoPgDesk(
      mode: asStr(j['mode'], 'platform_ledger'),
      borrowerId: _intOrNull(b['user_id']),
      borrowerName: asStrOrNull(b['name']),
      loans: [for (final l in asMapList(b['loans'])) GoPgLoan.fromJson(l)],
      clearance: asStrOrNull(cl['status']),
      dues: [for (final i in asMapList(cl['items'])) asStr(i['title'])],
      overdue: [for (final l in asMapList(j['overdue'])) GoPgLoan.fromJson(l)],
      theses: [for (final t in asMapList(j['theses'])) '${asStr(t['title'])} · ${asStr(t['user'])} · ${asStr(t['receipt_no'])}'],
    );
  }
}
