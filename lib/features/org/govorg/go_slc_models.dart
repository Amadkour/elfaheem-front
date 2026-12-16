// lib/features/org/govorg/go_slc_models.dart — gov-org Phase 11 payloads (B9; D-2680 – D-2688): student life,
// clinic, alumni, field training, green office, crisis and protected support. Back:
// features/org/govorg/student_life/service.py (the *_json functions).
library;

import '../../admin/admin_common.dart' show asInt, asMap, asMapList, asStr, asStrOrNull;

List<String> _strs(dynamic v) => v is List ? [for (final x in v) '$x'] : const [];

class GoSlcHome {
  const GoSlcHome({this.units = const {}, this.staff = const {}, this.emergencyTile = false, this.leader = false, this.numbers = const []});

  final Map<String, bool> units;
  final Map<String, bool> staff;
  final bool emergencyTile;
  final bool leader;
  final List<(String, String)> numbers;

  bool on(String key) => units[key] == true;
  bool staffOf(String key) => staff[key] == true;

  factory GoSlcHome.fromJson(Map<String, dynamic> j) => GoSlcHome(
        units: {for (final e in asMap(j['units']).entries) e.key: e.value == true},
        staff: {for (final e in asMap(j['staff']).entries) e.key: e.value == true},
        emergencyTile: j['emergency_tile'] == true,
        leader: j['leader'] == true,
        numbers: goNumbers(j['numbers']),
      );
}

List<(String, String)> goNumbers(dynamic v) => [for (final n in asMapList(v)) (asStr(n['name_ar']), asStr(n['number']))];

class GoSlcEvent {
  const GoSlcEvent({required this.id, required this.title, this.kind = 'seminar', this.committee, this.status = 'draft', this.statusAr = '', this.startsAt, this.venue, this.capacity, this.signed = 0, this.blockers = const [], this.mine, this.offCampus = false});

  final int id;
  final String title;
  final String kind;
  final String? committee;
  final String status;
  final String statusAr;
  final String? startsAt;
  final String? venue;
  final int? capacity;
  final int signed;
  final List<String> blockers;
  final String? mine;
  final bool offCampus;

  bool get open => status == 'open_for_signup';

  factory GoSlcEvent.fromJson(Map<String, dynamic> j) => GoSlcEvent(
        id: asInt(j['id']),
        title: asStr(j['title']),
        kind: asStr(j['kind'], 'seminar'),
        committee: asStrOrNull(j['committee']),
        status: asStr(j['status'], 'draft'),
        statusAr: asStr(j['status_ar']),
        startsAt: asStrOrNull(j['starts_at']),
        venue: asStrOrNull(j['venue']),
        capacity: j['capacity'] == null ? null : asInt(j['capacity']),
        signed: asInt(j['signed']),
        blockers: _strs(j['blockers']),
        mine: asStrOrNull(j['mine']),
        offCampus: j['off_campus'] == true,
      );
}

class GoPassportPage {
  const GoPassportPage({required this.committee, this.stamps = const []});

  final String committee;
  final List<(String, String?)> stamps; // (title, at)

  factory GoPassportPage.fromJson(Map<String, dynamic> j) => GoPassportPage(
        committee: asStr(j['committee']),
        stamps: [for (final s in asMapList(j['stamps'])) (asStr(s['title']), asStrOrNull(s['at']))],
      );
}

class GoCheck {
  const GoCheck({required this.key, required this.label, this.state = 'ok'});

  final String key;
  final String label;
  final String state; // ok | failed | skipped | missing

  factory GoCheck.fromJson(Map<String, dynamic> j) => GoCheck(key: asStr(j['key']), label: asStr(j['label_ar']), state: asStr(j['state'], 'ok'));
}

class GoTurnout {
  const GoTurnout({required this.studyYear, this.eligible = 0, this.voted = 0, this.outcome = '', this.rerunOn, this.rerunThreshold});

  final String studyYear;
  final int eligible;
  final int voted;
  final String outcome;
  final String? rerunOn;
  final int? rerunThreshold;

  /// The share of eligible voters, 0 – 1 (the meter), and the quorum line at one half.
  double get share => eligible <= 0 ? 0 : (voted / eligible).clamp(0, 1).toDouble();
}

class GoElection {
  const GoElection({required this.id, this.year = '', this.stage = 'planned', this.stages = const [], this.turnout = const [], this.appointments = 0, this.candidates = const []});

  final int id;
  final String year;
  final String stage;
  final List<String> stages;
  final List<GoTurnout> turnout;
  final int appointments;
  final List<(String, String, String, List<GoCheck>)> candidates; // (name, committee, status, checks)

  factory GoElection.fromJson(Map<String, dynamic> j) => GoElection(
        id: asInt(j['id']),
        year: asStr(j['year']),
        stage: asStr(j['stage'], 'planned'),
        stages: _strs(j['stages']),
        turnout: [
          for (final e in asMap(j['turnout']).entries)
            GoTurnout(
              studyYear: e.key,
              eligible: asInt(asMap(e.value)['eligible']),
              voted: asInt(asMap(e.value)['rerun_voted'] ?? asMap(e.value)['voted']),
              outcome: asStr(asMap(e.value)['outcome']),
              rerunOn: asStrOrNull(asMap(e.value)['rerun_on']),
              rerunThreshold: asMap(e.value)['rerun_threshold'] == null ? null : asInt(asMap(e.value)['rerun_threshold']),
            ),
        ],
        appointments: (j['appointments'] as List?)?.length ?? 0,
        candidates: [
          for (final c in asMapList(j['candidates'])) (asStr(c['name']), asStr(c['committee']), asStr(c['status']), [for (final x in asMapList(c['checks'])) GoCheck.fromJson(x)]),
        ],
      );
}

class GoSolidarity {
  const GoSolidarity({required this.id, this.year = '', this.aidType = 'tuition', this.status = 'submitted', this.statusAr = '', this.amount, this.noChange = false, this.diff = const [], this.applicant, this.code = ''});

  final int id;
  final String year;
  final String aidType;
  final String status;
  final String statusAr;
  final double? amount;
  final bool noChange;
  final List<String> diff;
  final String? applicant; // null in the committee's view (SLC-R12)
  final String code;

  factory GoSolidarity.fromJson(Map<String, dynamic> j) => GoSolidarity(
        id: asInt(j['id']),
        year: asStr(j['year']),
        aidType: asStr(j['aid_type'], 'tuition'),
        status: asStr(j['status'], 'submitted'),
        statusAr: asStr(j['status_ar']),
        amount: (j['amount'] as num?)?.toDouble(),
        noChange: j['no_change'] == true,
        diff: _strs(j['diff']),
        applicant: asStrOrNull(j['applicant']),
        code: asStr(j['code']),
      );
}

class GoPrecheck {
  const GoPrecheck({this.likely = true, this.reasons = const [], this.documents = const []});

  final bool likely;
  final List<String> reasons;
  final List<String> documents;

  factory GoPrecheck.fromJson(Map<String, dynamic> j) =>
      GoPrecheck(likely: j['result'] == 'likely', reasons: _strs(j['reasons']), documents: _strs(j['documents']));
}

class GoHealthCard {
  const GoHealthCard({this.examStatus = 'not_booked', this.examStatusAr = '', this.slot, this.emergencyContact, this.bloodGroup, this.allergies, this.chronic, this.consentActive = false, this.needsGuardian = false});

  final String examStatus;
  final String examStatusAr;
  final String? slot;
  final String? emergencyContact;
  final String? bloodGroup;
  final String? allergies;
  final String? chronic;
  final bool consentActive;
  final bool needsGuardian;

  bool get canBook => examStatus == 'not_booked';

  factory GoHealthCard.fromJson(Map<String, dynamic> j) => GoHealthCard(
        examStatus: asStr(j['exam_status'], 'not_booked'),
        examStatusAr: asStr(j['exam_status_ar']),
        slot: asStrOrNull(j['exam_slot']),
        emergencyContact: asStrOrNull(j['emergency_contact']),
        bloodGroup: asStrOrNull(j['blood_group']),
        allergies: asStrOrNull(j['allergies']),
        chronic: asStrOrNull(j['chronic']),
        consentActive: j['consent_active'] == true,
        needsGuardian: j['needs_guardian'] == true,
      );
}

class GoClinicQueue {
  const GoClinicQueue({this.protected = true, this.counts = const {}, this.queue = const [], this.canBreakGlass = false});

  final bool protected;
  final Map<String, int> counts;
  final List<(int, String, String?)> queue; // (user id, name, slot)
  final bool canBreakGlass;

  factory GoClinicQueue.fromJson(Map<String, dynamic> j) => GoClinicQueue(
        protected: j['protected'] == true,
        counts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
        queue: [for (final q in asMapList(j['queue'])) (asInt(q['user_id']), asStr(q['name']), asStrOrNull(q['slot']))],
        canBreakGlass: j['can_break_glass'] == true,
      );
}

class GoAlumniView {
  const GoAlumniView({this.total = 0, this.employed = 0, this.shelves = const [], this.directory = const [], this.map = const [], this.canManage = false});

  final int total;
  final int employed;
  final List<(int, int)> shelves; // (year, count)
  final List<(String, String?, int)> directory; // (name, programme, year)
  final List<(String, int, bool)> map; // (city, count, aggregate)
  final bool canManage;

  factory GoAlumniView.fromJson(Map<String, dynamic> j) => GoAlumniView(
        total: asInt(asMap(j['stats'])['total']),
        employed: asInt(asMap(j['stats'])['employed']),
        shelves: [for (final s in asMapList(j['shelves'])) (asInt(s['year']), asInt(s['count']))],
        directory: [for (final d in asMapList(j['directory'])) (asStr(d['name']), asStrOrNull(d['programme']), asInt(d['grad_year']))],
        map: [for (final m in asMapList(j['map'])) (asStr(m['city']), asInt(m['count']), m['aggregate'] == true)],
        canManage: j['can_manage'] == true,
      );
}

class GoPlacement {
  const GoPlacement({required this.id, this.student = '', this.host, this.supervisor, this.status = 'requested', this.statusAr = '', this.hostEvalBy, this.finalGrade, this.locked = false});

  final int id;
  final String student;
  final String? host;
  final String? supervisor;
  final String status;
  final String statusAr;
  final String? hostEvalBy; // link | paper
  final double? finalGrade;
  final bool locked;

  factory GoPlacement.fromJson(Map<String, dynamic> j) => GoPlacement(
        id: asInt(j['id']),
        student: asStr(j['student']),
        host: asStrOrNull(j['host']),
        supervisor: asStrOrNull(j['supervisor']),
        status: asStr(j['status'], 'requested'),
        statusAr: asStr(j['status_ar']),
        hostEvalBy: asStrOrNull(asMap(j['host_eval'])['by']),
        finalGrade: (j['final'] as num?)?.toDouble(),
        locked: j['locked'] == true,
      );
}

/// One leaf of the green tree: `grey` (no reading — never zero), `green` (beat last year), `amber`, `none`.
class GoLeaf {
  const GoLeaf({required this.month, this.state = 'grey', this.value, this.lastYear});

  final String month;
  final String state;
  final double? value;
  final double? lastYear;
}

class GoScoreboard {
  const GoScoreboard({this.year = 0, this.meter = 'electricity', this.leaves = const [], this.compared = 0, this.filled = 0, this.changePct});

  final int year;
  final String meter;
  final List<GoLeaf> leaves;
  final int compared;
  final int filled;
  final double? changePct;

  factory GoScoreboard.fromJson(Map<String, dynamic> j) => GoScoreboard(
        year: asInt(j['year']),
        meter: asStr(j['meter'], 'electricity'),
        leaves: [
          for (final l in asMapList(j['leaves']))
            GoLeaf(month: asStr(l['month']), state: asStr(l['state'], 'grey'), value: (l['value'] as num?)?.toDouble(), lastYear: (l['last_year'] as num?)?.toDouble()),
        ],
        compared: asInt(j['compared_months']),
        filled: asInt(j['filled']),
        changePct: (j['change_pct'] as num?)?.toDouble(),
      );
}

class GoIncident {
  const GoIncident({required this.id, this.kind = 'incident', this.icon = 'other', this.location, this.status = 'reported', this.statusAr = '', this.at, this.text, this.acks = 0, this.allClear = false});

  final int id;
  final String kind;
  final String icon;
  final String? location;
  final String status;
  final String statusAr;
  final String? at;
  final String? text;
  final int acks;
  final bool allClear;

  factory GoIncident.fromJson(Map<String, dynamic> j) => GoIncident(
        id: asInt(j['id']),
        kind: asStr(j['kind'], 'incident'),
        icon: asStr(j['icon'], 'other'),
        location: asStrOrNull(j['location']),
        status: asStr(j['status'], 'reported'),
        statusAr: asStr(j['status_ar']),
        at: asStrOrNull(j['at']),
        text: asStrOrNull(j['text']),
        acks: asInt(j['acks']),
        allClear: j['all_clear'] == true,
      );
}

class GoCrisisBoard {
  const GoCrisisBoard({this.incidents = const [], this.mergeOffers = const [], this.broadcasts = const [], this.canBroadcast = false});

  final List<GoIncident> incidents;
  final List<(int, int)> mergeOffers; // (keep, merge)
  final List<GoIncident> broadcasts;
  final bool canBroadcast;

  factory GoCrisisBoard.fromJson(Map<String, dynamic> j) => GoCrisisBoard(
        incidents: [for (final i in asMapList(j['incidents'])) GoIncident.fromJson(i)],
        mergeOffers: [for (final m in asMapList(j['merge_offers'])) (asInt(m['keep']), asInt(m['merge']))],
        broadcasts: [for (final b in asMapList(j['broadcasts'])) GoIncident.fromJson(b)],
        canBroadcast: j['can_broadcast'] == true,
      );
}

class GoAccommodation {
  const GoAccommodation({required this.id, this.name, this.status = 'requested', this.statusAr = '', this.arrangements = const [], this.extraTime = 25, this.text, this.mine = false});

  final int id;
  final String? name;
  final String status;
  final String statusAr;
  final List<String> arrangements;
  final int extraTime;
  final String? text;
  final bool mine;

  factory GoAccommodation.fromJson(Map<String, dynamic> j) => GoAccommodation(
        id: asInt(j['id']),
        name: asStrOrNull(j['name']),
        status: asStr(j['status'], 'requested'),
        statusAr: asStr(j['status_ar']),
        arrangements: _strs(j['arrangements']),
        extraTime: asInt(j['extra_time'], 25),
        text: asStrOrNull(j['text']),
        mine: j['mine'] == true,
      );
}

class GoCaseMessage {
  const GoCaseMessage({required this.byReporter, required this.text, this.at});

  final bool byReporter;
  final String text;
  final String? at;
}

class GoCase {
  const GoCase({required this.id, this.category = 'other', this.status = 'received', this.risk = 'normal', this.route, this.messages = const [], this.access = const []});

  final int id;
  final String category;
  final String status;
  final String risk;
  final String? route;
  final List<GoCaseMessage> messages;
  final List<String> access; // names on the access list

  factory GoCase.fromJson(Map<String, dynamic> j) => GoCase(
        id: asInt(j['id']),
        category: asStr(j['category'], 'other'),
        status: asStr(j['status'], 'received'),
        risk: asStr(j['risk'], 'normal'),
        route: asStrOrNull(j['route']),
        messages: [for (final m in asMapList(j['messages'])) GoCaseMessage(byReporter: m['by'] == 'reporter', text: asStr(m['text']), at: asStrOrNull(m['at']))],
        access: [for (final a in asMapList(j['access_list'])) asStr(a['name'])],
      );
}

/// One row of the risk register (`GET /crisis/risks`); [score] = likelihood × impact from the server.
class GoSlcRisk {
  const GoSlcRisk({required this.id, required this.hazard, this.location, this.likelihood = 1, this.impact = 1, this.score = 1, this.reviewOn});

  final int id;
  final String hazard;
  final String? location;
  final int likelihood;
  final int impact;
  final int score;
  final String? reviewOn;

  factory GoSlcRisk.fromJson(Map<String, dynamic> j) => GoSlcRisk(
        id: asInt(j['id']),
        hazard: asStr(j['hazard']),
        location: asStrOrNull(j['location']),
        likelihood: asInt(j['likelihood']),
        impact: asInt(j['impact']),
        score: asInt(j['score']),
        reviewOn: asStrOrNull(j['review_on']),
      );
}

/// The risk register with its 5×5 count matrix (rows = likelihood, columns = impact).
class GoSlcRisks {
  const GoSlcRisks({this.risks = const [], this.matrix = const []});

  final List<GoSlcRisk> risks;
  final List<List<int>> matrix;

  factory GoSlcRisks.fromJson(Map<String, dynamic> j) => GoSlcRisks(
        risks: [for (final r in asMapList(j['risks'])) GoSlcRisk.fromJson(r)],
        matrix: [
          for (final row in (j['matrix'] is List ? j['matrix'] as List : const []))
            [for (final c in (row is List ? row : const [])) asInt(c)],
        ],
      );
}

/// A recorded evacuation drill (`GET /crisis/plans` → `drills`).
class GoSlcDrill {
  const GoSlcDrill({required this.id, this.buildingId, this.on, this.details});

  final int id;
  final int? buildingId;
  final String? on;
  final String? details;

  factory GoSlcDrill.fromJson(Map<String, dynamic> j) => GoSlcDrill(
        id: asInt(j['id']),
        buildingId: j['building_id'] == null ? null : asInt(j['building_id']),
        on: asStrOrNull(j['on']),
        details: asStrOrNull(j['details']),
      );
}

/// The emergency-access duration the person typed: whole hours from 1 to 72, else null (the server caps it too).
int? slcParseHours(String? s) {
  final n = int.tryParse((s ?? '').trim());
  return (n == null || n < 1 || n > 72) ? null : n;
}
