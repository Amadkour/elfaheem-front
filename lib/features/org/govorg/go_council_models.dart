// lib/features/org/govorg/go_council_models.dart — the gov-org Phase 3 payloads (D-2540 – D-2551): delegations,
// councils and their sittings, memos, rotation proposals and correspondence.
// Shapes: back `features/org/govorg/api/govorg_councils_router.py` and FLUTTER_API_CHANGES.md (Phase 3).
// Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

// ═════ delegations ═════

class GoDelegation {
  const GoDelegation({
    required this.id,
    this.toId = 0,
    this.toName = '',
    this.fromName = '',
    this.fromTitle = '',
    this.unitId,
    this.unitName = '',
    this.bundles = const [],
    this.startsOn,
    this.endsOn,
    this.reason,
    this.decisionNo,
    this.status = 'active',
    this.statusAr = '',
    this.band = '',
  });

  factory GoDelegation.fromJson(Map<String, dynamic> j) {
    final to = asMap(j['to']);
    final from = asMap(j['from']);
    final unit = asMap(j['unit']);
    return GoDelegation(
      id: asInt(j['id']),
      toId: asInt(to['user_id']),
      toName: asStr(to['name']),
      fromName: asStr(from['name']),
      fromTitle: asStr(from['title_ar']),
      unitId: _intOrNull(unit['id']),
      unitName: asStr(unit['name_ar']),
      bundles: [for (final b in (j['bundles'] is List ? j['bundles'] as List : const [])) '$b'],
      startsOn: asStrOrNull(j['starts_on']),
      endsOn: asStrOrNull(j['ends_on']),
      reason: asStrOrNull(j['reason']),
      decisionNo: asStrOrNull(j['decision_no']),
      status: asStr(j['status'], 'active'),
      statusAr: asStr(j['status_ar']),
      band: asStr(j['band_ar']),
    );
  }

  final int id;
  final int toId;
  final String toName;
  final String fromName;
  final String fromTitle;
  final int? unitId;
  final String unitName;
  final List<String> bundles;
  final String? startsOn;
  final String? endsOn;
  final String? reason;
  final String? decisionNo;

  /// active | scheduled | expired | suspended | revoked
  final String status;
  final String statusAr;

  /// «هذا الإجراء بالتفويض عن عميد الكلية — المخازن» (GOV-AC8).
  final String band;

  bool get live => status == 'active' || status == 'scheduled';
}

class GoDelegations {
  const GoDelegations({this.given = const [], this.received = const [], this.canCreate = false});

  factory GoDelegations.fromJson(Map<String, dynamic> j) => GoDelegations(
        given: [for (final d in asMapList(j['given'])) GoDelegation.fromJson(d)],
        received: [for (final d in asMapList(j['received'])) GoDelegation.fromJson(d)],
        canCreate: asBool(j['can_create']),
      );

  final List<GoDelegation> given;
  final List<GoDelegation> received;

  /// GOV-AC9: false for a delegate or an acting holder (no «تفويض جديد»).
  final bool canCreate;
}

// ═════ councils ═════

class GoCouncilRef {
  const GoCouncilRef({required this.id, this.deptId = 0, this.name = '', this.level = '', this.members = 0, this.canManage = false});

  factory GoCouncilRef.fromJson(Map<String, dynamic> j) => GoCouncilRef(
        id: asInt(j['id']),
        deptId: asInt(j['dept_id']),
        name: asStr(j['name_ar']),
        level: asStr(j['level']),
        members: asInt(j['members']),
        canManage: asBool(j['can_manage']),
      );

  final int id;
  final int deptId;
  final String name;

  /// faculty | department | board | committee
  final String level;
  final int members;
  final bool canManage;
}

class GoFollowup {
  const GoFollowup({required this.sessionId, this.task = '', this.signedOn = '', this.dueOn = '', this.overdue = false, this.daysLate = 0});

  factory GoFollowup.fromJson(Map<String, dynamic> j) => GoFollowup(
        sessionId: asInt(j['session_id']),
        task: asStr(j['task_ar']),
        signedOn: asStr(j['signed_on']),
        dueOn: asStr(j['due_on']),
        overdue: asBool(j['overdue']),
        daysLate: asInt(j['days_late']),
      );

  final int sessionId;
  final String task;
  final String signedOn;
  final String dueOn;
  final bool overdue;
  final int daysLate;
}

class GoSessionRef {
  const GoSessionRef({required this.id, this.title = '', this.number = 0, this.phase = 'draft', this.scheduledAt});

  factory GoSessionRef.fromJson(Map<String, dynamic> j) => GoSessionRef(
        id: asInt(j['id']),
        title: asStr(j['title']),
        number: asInt(j['number']),
        phase: asStr(j['phase'], 'draft'),
        scheduledAt: asStrOrNull(j['scheduled_at']),
      );

  final int id;
  final String title;
  final int number;
  final String phase;
  final String? scheduledAt;
}

class GoCouncil {
  const GoCouncil({required this.ref, this.chairName = '', this.sessions = const [], this.followups = const []});

  factory GoCouncil.fromJson(Map<String, dynamic> j) => GoCouncil(
        ref: GoCouncilRef.fromJson(j),
        chairName: asStr(asMap(j['chair'])['name']),
        sessions: [for (final s in asMapList(j['sessions'])) GoSessionRef.fromJson(s)],
        followups: [for (final f in asMapList(j['followups'])) GoFollowup.fromJson(f)],
      );

  final GoCouncilRef ref;
  final String chairName;
  final List<GoSessionRef> sessions;
  final List<GoFollowup> followups;
}

class GoQuorum {
  const GoQuorum({this.members = 0, this.present = 0, this.needed = 0, this.met = false});

  factory GoQuorum.fromJson(Map<String, dynamic> j) => GoQuorum(
        members: asInt(j['members']),
        present: asInt(j['present']),
        needed: asInt(j['needed']),
        met: asBool(j['met']),
      );

  final int members;
  final int present;
  final int needed;
  final bool met;
}

class GoSeat {
  const GoSeat({required this.userId, this.name = '', this.capacity, this.rank, this.attendance});

  factory GoSeat.fromJson(Map<String, dynamic> j) => GoSeat(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        capacity: asStrOrNull(j['capacity']),
        rank: asStrOrNull(j['rank']),
        attendance: asStrOrNull(j['attendance']),
      );

  final int userId;
  final String name;
  final String? capacity;
  final String? rank;

  /// present | absent | excused | null (not marked)
  final String? attendance;

  bool get present => attendance == 'present';
}

class GoDecision {
  const GoDecision({this.number = '', this.outcome = '', this.outcomeAr = '', this.text = '', this.votesFor = 0, this.votesAgainst = 0, this.votesAbstain = 0, this.chairCasting = false});

  factory GoDecision.fromJson(Map<String, dynamic> j) => GoDecision(
        number: asStr(j['number']),
        outcome: asStr(j['outcome']),
        outcomeAr: asStr(j['outcome_ar']),
        text: asStr(j['text']),
        votesFor: asInt(j['for']),
        votesAgainst: asInt(j['against']),
        votesAbstain: asInt(j['abstain']),
        chairCasting: asBool(j['chair_casting']),
      );

  final String number;
  final String outcome;
  final String outcomeAr;
  final String text;
  final int votesFor;
  final int votesAgainst;
  final int votesAbstain;
  final bool chairCasting;
}

class GoAgendaItem {
  const GoAgendaItem({required this.id, this.order = 0, this.summary = '', this.source = 'manual', this.requestId, this.restrictedRanks = const [], this.eligible = 0, this.notAttending = const [], this.decision});

  factory GoAgendaItem.fromJson(Map<String, dynamic> j) => GoAgendaItem(
        id: asInt(j['id']),
        order: asInt(j['order']),
        summary: asStr(j['summary']),
        source: asStr(j['source'], 'manual'),
        requestId: _intOrNull(j['request_id']),
        restrictedRanks: [for (final r in (j['restricted_ranks'] is List ? j['restricted_ranks'] as List : const [])) '$r'],
        eligible: asInt(j['eligible']),
        notAttending: [for (final x in asMapList(j['not_attending'])) asInt(x['user_id'])],
        decision: j['decision'] is Map ? GoDecision.fromJson(asMap(j['decision'])) : null,
      );

  final int id;
  final int order;
  final String summary;

  /// manual | memo
  final String source;
  final int? requestId;
  final List<String> restrictedRanks;
  final int eligible;

  /// GOV-AC14: present members outside the item's ranks, shown «لا يحضر هذا الموضوع».
  final List<int> notAttending;
  final GoDecision? decision;
}

class GoSession {
  const GoSession({
    required this.id,
    this.councilId = 0,
    this.number = 0,
    this.year = '',
    this.title = '',
    this.phase = 'draft',
    this.place,
    this.quorum = const GoQuorum(),
    this.members = const [],
    this.items = const [],
    this.minutesSignedAt,
    this.notifiedAt,
    this.canManage = false,
    this.isChair = false,
  });

  factory GoSession.fromJson(Map<String, dynamic> j) => GoSession(
        id: asInt(j['id']),
        councilId: asInt(j['council_id']),
        number: asInt(j['number']),
        year: asStr(j['year']),
        title: asStr(j['title']),
        phase: asStr(j['phase'], 'draft'),
        place: asStrOrNull(j['place']),
        quorum: GoQuorum.fromJson(asMap(j['quorum'])),
        members: [for (final m in asMapList(j['members'])) GoSeat.fromJson(m)],
        items: [for (final i in asMapList(j['items'])) GoAgendaItem.fromJson(i)],
        minutesSignedAt: asStrOrNull(j['minutes_signed_at']),
        notifiedAt: asStrOrNull(j['notified_at']),
        canManage: asBool(j['can_manage']),
        isChair: asBool(j['is_chair']),
      );

  final int id;
  final int councilId;
  final int number;
  final String year;
  final String title;

  /// draft → agenda_approved → open → closed → minutes_signed → notified
  final String phase;
  final String? place;
  final GoQuorum quorum;
  final List<GoSeat> members;
  final List<GoAgendaItem> items;
  final String? minutesSignedAt;
  final String? notifiedAt;
  final bool canManage;
  final bool isChair;

  String nameOf(int userId) {
    for (final m in members) {
      if (m.userId == userId) return m.name;
    }
    return '';
  }

  /// The one next step of the sitting for its managers (UX: one primary action), null when none is left.
  String? get nextOp => switch (phase) {
        'draft' => items.isEmpty ? null : 'approve-agenda',
        'agenda_approved' => 'open',
        'open' => items.every((i) => i.decision != null) ? 'close' : null,
        'closed' => 'sign-minutes',
        'minutes_signed' => 'notify',
        _ => null,
      };
}

class GoMemo {
  const GoMemo({required this.id, this.text = '', this.status = 'draft', this.agendaItemId});

  factory GoMemo.fromJson(Map<String, dynamic> j) => GoMemo(
        id: asInt(j['id']),
        text: asStr(j['text']),
        status: asStr(j['status'], 'draft'),
        agendaItemId: _intOrNull(j['agenda_item_id']),
      );

  final int id;
  final String text;

  /// draft | approved | decided
  final String status;
  final int? agendaItemId;
}

// ═════ correspondence ═════

class GoLetter {
  const GoLetter({required this.id, this.direction = 'in', this.number = '', this.datedOn = '', this.subject = '', this.party, this.theirRef, this.unitName = '', this.status = 'registered', this.archiveRef, this.circulated = 0, this.read = 0});

  factory GoLetter.fromJson(Map<String, dynamic> j) => GoLetter(
        id: asInt(j['id']),
        direction: asStr(j['direction'], 'in'),
        number: asStr(j['number']),
        datedOn: asStr(j['dated_on']),
        subject: asStr(j['subject']),
        party: asStrOrNull(j['party']),
        theirRef: asStrOrNull(j['their_ref']),
        unitName: asStr(asMap(j['unit'])['name_ar']),
        status: asStr(j['status'], 'registered'),
        archiveRef: asStrOrNull(j['archive_ref']),
        circulated: asMapList(j['circulation']).length,
        read: asInt(j['read']),
      );

  final int id;

  /// in | out
  final String direction;
  final String number;
  final String datedOn;
  final String subject;
  final String? party;
  final String? theirRef;
  final String unitName;

  /// registered | circulated | archived
  final String status;
  final String? archiveRef;
  final int circulated;
  final int read;
}
