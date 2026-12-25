// lib/features/org/govorg/go_ctl_models.dart — the gov-org Phase 7 payloads (B6: exam sessions, Control scopes,
// the war-room board, mark sheets with secret numbers, the result book; the Examinations Unit's timetable, rota and
// «امتحاناتي»; D-2600 – D-2609). Shapes: back `features/org/govorg/control/service.py`, `exams/service.py` and
// FLUTTER_API_CHANGES.md (Phase 7). Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

List<String> _strs(Object? v) => [for (final x in (v is List ? v : const [])) '$x'];

class GoExamSession {
  const GoExamSession({required this.id, this.name = '', this.kind = 'final', this.status = 'draft', this.statusAr = ''});

  final int id;
  final String name;
  final String kind;
  final String status;
  final String statusAr;

  factory GoExamSession.fromJson(Map<String, dynamic> j) => GoExamSession(
        id: asInt(j['id']),
        name: asStr(j['name']),
        kind: asStr(j['kind'], 'final'),
        status: asStr(j['status'], 'draft'),
        statusAr: asStr(j['status_ar']),
      );

  static List<GoExamSession> list(Object? v) => [for (final m in asMapList(v)) GoExamSession.fromJson(m)];
}

/// One Control's scope in a session (CTL-R13).
class GoCtlScope {
  const GoCtlScope({required this.id, this.controlId = 0, this.name = '', this.type = 'regular', this.levels = const [], this.head, this.mine = false, this.gridStatus = 'draft', this.programs = const [], this.depts = const [], this.clerks = const []});

  final int id;
  final int controlId;
  final String name;
  final String type;
  final List<String> levels;
  final String? head;
  final bool mine;
  final String gridStatus;

  /// Sent back unchanged when the levels are edited: the server replaces the whole row.
  final List<Object?> programs;
  final List<Object?> depts;
  final List<Object?> clerks;

  factory GoCtlScope.fromJson(Map<String, dynamic> j) => GoCtlScope(
        id: asInt(j['id']),
        controlId: asInt(j['control_id']),
        name: asStr(j['name']),
        type: asStr(j['type'], 'regular'),
        levels: _strs(j['levels']),
        head: asStrOrNull(asMap(j['head'])['name']),
        mine: asBool(j['mine']),
        gridStatus: asStr(j['grid_status'], 'draft'),
        programs: [if (j['programs'] is List) ...(j['programs'] as List)],
        depts: [if (j['depts'] is List) ...(j['depts'] as List)],
        clerks: [if (j['clerks'] is List) ...(j['clerks'] as List)],
      );
}

/// The setup page: the session, every Control's scope and the coverage map (CTL-AC1).
class GoCtlSetup {
  const GoCtlSetup({required this.session, this.scopes = const [], this.cohorts = const [], this.uncovered = const [], this.overlaps = const [], this.canSetup = true});

  final GoExamSession session;
  final List<GoCtlScope> scopes;
  final List<String> cohorts;
  final List<String> uncovered;
  final List<String> overlaps;

  /// The caller may change the setup (the exams leader); an older server that sends nothing counts as yes.
  final bool canSetup;

  /// The Controls covering a cohort.
  List<GoCtlScope> coveredBy(String cohort) => [for (final s in scopes) if (s.levels.contains(cohort)) s];

  factory GoCtlSetup.fromJson(Map<String, dynamic> j) {
    final cov = asMap(j['coverage']);
    return GoCtlSetup(
      session: GoExamSession.fromJson(asMap(j['session'])),
      scopes: [for (final m in asMapList(j['scopes'])) GoCtlScope.fromJson(m)],
      cohorts: _strs(j['cohorts']),
      uncovered: _strs(cov['uncovered']),
      overlaps: _strs(cov['overlaps']),
      canSetup: j['can_setup'] != false,
    );
  }
}

/// A pipeline lamp (CTL-R16).
class GoLamp {
  const GoLamp({this.key = '', this.label = '', this.on = false});

  final String key;
  final String label;
  final bool on;

  static List<GoLamp> list(Object? v) => [
        for (final m in asMapList(v)) GoLamp(key: asStr(m['key']), label: asStr(m['label_ar']), on: asBool(m['on'])),
      ];
}

class GoBoardRow {
  const GoBoardRow({required this.sheetId, this.course = '', this.component = '', this.stage = '', this.stageAr = '', this.lamps = const [], this.discrepancies = 0, this.exceptions = 0});

  final int sheetId;
  final String course;
  final String component;
  final String stage;
  final String stageAr;
  final List<GoLamp> lamps;
  final int discrepancies;
  final int exceptions;

  factory GoBoardRow.fromJson(Map<String, dynamic> j) => GoBoardRow(
        sheetId: asInt(j['sheet_id']),
        course: asStr(j['course']),
        component: asStr(j['component']),
        stage: asStr(j['stage']),
        stageAr: asStr(j['stage_ar']),
        lamps: GoLamp.list(j['lamps']),
        discrepancies: asInt(j['open_discrepancies']),
        exceptions: asInt(j['exceptions']),
      );
}

/// The war room: the belt (sheets per stage) and one row per sheet.
class GoCtlBoard {
  const GoCtlBoard({required this.scope, this.belt = const [], this.rows = const [], this.emptyAr});

  final GoCtlScope scope;
  final List<({String stage, String label, int count})> belt;
  final List<GoBoardRow> rows;
  final String? emptyAr;

  factory GoCtlBoard.fromJson(Map<String, dynamic> j) => GoCtlBoard(
        scope: GoCtlScope.fromJson(asMap(j['scope'])),
        belt: [for (final m in asMapList(j['belt'])) (stage: asStr(m['stage']), label: asStr(m['label_ar']), count: asInt(m['count']))],
        rows: [for (final m in asMapList(j['rows'])) GoBoardRow.fromJson(m)],
        emptyAr: asStrOrNull(j['empty_ar']),
      );
}

/// One student's line on a sheet: the secret number while the vault is closed, the name once it opens.
class GoSheetRow {
  const GoSheetRow({required this.rowId, this.secretNumber, this.name, this.value, this.status = 'present', this.statusAr = '', this.flagged = false, this.discrepancyId, this.discrepancyValues = const [], this.exception = false});

  final int rowId;
  final String? secretNumber;
  final String? name;
  final double? value;
  final String status;
  final String statusAr;
  final bool flagged;
  final int? discrepancyId;
  final List<String> discrepancyValues;
  final bool exception;

  String get label => name ?? secretNumber ?? '#$rowId';

  factory GoSheetRow.fromJson(Map<String, dynamic> j) {
    final d = j['discrepancy'] == null ? null : asMap(j['discrepancy']);
    return GoSheetRow(
      rowId: asInt(j['row_id']),
      secretNumber: asStrOrNull(j['secret_number']),
      name: asStrOrNull(j['name']),
      value: j['value'] == null ? null : asDouble(j['value']),
      status: asStr(j['status'], 'present'),
      statusAr: asStr(j['status_ar']),
      flagged: asBool(j['flagged']),
      discrepancyId: d == null ? null : asInt(d['id']),
      discrepancyValues: d == null ? const [] : _strs(d['values']),
      exception: asBool(j['exception']),
    );
  }
}

class GoCtlSheet {
  const GoCtlSheet({
    required this.id,
    this.course = '',
    this.component = '',
    this.maxValue,
    this.machine = false,
    this.stage = '',
    this.stageAr = '',
    this.entryOpen = false,
    this.reviewOpen = false,
    this.secretStatus = 'none',
    this.vaultOpen = false,
    this.vaultKeys = 0,
    this.locked = false,
    this.exceptions = 0,
    this.myDuties = const [],
    this.discrepancies = 0,
    this.lamps = const [],
    this.rows,
    this.blind = false,
  });

  final int id;
  final String course;
  final String component;
  final double? maxValue;
  final bool machine;
  final String stage;
  final String stageAr;
  final bool entryOpen;
  final bool reviewOpen;
  final String secretStatus;
  final bool vaultOpen;
  final int vaultKeys;
  final bool locked;
  final int exceptions;
  final List<String> myDuties;
  final int discrepancies;
  final List<GoLamp> lamps;

  /// Null when the caller sees counts only (a clerk or another member).
  final List<GoSheetRow>? rows;
  final bool blind;

  bool get isEntrant => myDuties.any((d) => d.startsWith('entry') || d.startsWith('review'));

  factory GoCtlSheet.fromJson(Map<String, dynamic> j) => GoCtlSheet(
        id: asInt(j['id']),
        course: asStr(j['course']),
        component: asStr(j['component']),
        maxValue: j['max_value'] == null ? null : asDouble(j['max_value']),
        machine: asBool(j['machine']),
        stage: asStr(j['stage']),
        stageAr: asStr(j['stage_ar']),
        entryOpen: asBool(j['entry_open']),
        reviewOpen: asBool(j['review_open']),
        secretStatus: asStr(j['secret_status'], 'none'),
        vaultOpen: asBool(j['vault_open']),
        vaultKeys: asInt(j['vault_keys']),
        locked: asBool(j['locked']),
        exceptions: asInt(j['exceptions']),
        myDuties: _strs(j['my_duties']),
        discrepancies: asInt(j['open_discrepancies']),
        lamps: GoLamp.list(j['lamps']),
        rows: j['rows'] is List ? [for (final m in asMapList(j['rows'])) GoSheetRow.fromJson(m)] : null,
        blind: asBool(j['blind']),
      );
}

/// The result book of a scope (CTL-R22): its version, status, stats and approval chain.
class GoCtlBook {
  const GoCtlBook({required this.id, this.version = 1, this.status = '', this.counted = 0, this.passed = 0, this.passRate = 0, this.approvals = const [], this.resultSetId});

  final int id;
  final int version;
  final String status;
  final int counted;
  final int passed;
  final double passRate;
  final List<String> approvals;
  final int? resultSetId;

  factory GoCtlBook.fromJson(Map<String, dynamic> j) {
    final st = asMap(j['stats']);
    return GoCtlBook(
      id: asInt(j['id']),
      version: asInt(j['version'], 1),
      status: asStr(j['status']),
      counted: asInt(st['counted']),
      passed: asInt(st['passed']),
      passRate: asDouble(st['pass_rate']),
      approvals: [for (final m in asMapList(j['approvals'])) asStr(m['kind'])],
      resultSetId: j['result_set_id'] == null ? null : asInt(j['result_set_id']),
    );
  }
}

// ═════ the Examinations Unit ═════

class GoExSlot {
  const GoExSlot({required this.id, this.courseId = 0, this.course = '', this.date = '', this.start, this.end, this.students = 0});

  final int id;
  final int courseId;
  final String course;
  final String date;
  final String? start;
  final String? end;
  final int students;

  factory GoExSlot.fromJson(Map<String, dynamic> j) => GoExSlot(
        id: asInt(j['id']),
        courseId: asInt(j['course_id']),
        course: asStr(j['course']),
        date: asStr(j['date']),
        start: asStrOrNull(j['start_time']),
        end: asStrOrNull(j['end_time']),
        students: asInt(j['students']),
      );
}

class GoExTimetable {
  const GoExTimetable({required this.id, this.status = 'draft', this.statusAr = '', this.slots = const [], this.clashes = 0});

  final int id;
  final String status;
  final String statusAr;
  final List<GoExSlot> slots;
  final int clashes;

  /// The slots grouped by date, in date order.
  Map<String, List<GoExSlot>> get byDate {
    final out = <String, List<GoExSlot>>{};
    for (final s in [...slots]..sort((a, b) => a.date.compareTo(b.date))) {
      out.putIfAbsent(s.date, () => []).add(s);
    }
    return out;
  }

  factory GoExTimetable.fromJson(Map<String, dynamic> j) => GoExTimetable(
        id: asInt(j['id']),
        status: asStr(j['status'], 'draft'),
        statusAr: asStr(j['status_ar']),
        slots: [for (final m in asMapList(j['slots'])) GoExSlot.fromJson(m)],
        clashes: (j['clashes'] is List) ? (j['clashes'] as List).length : 0,
      );
}

class GoExDuty {
  const GoExDuty({required this.id, this.name = '', this.role = '', this.points = 0, this.status = 'proposed'});

  final int id;
  final String name;
  final String role;
  final double points;
  final String status;

  factory GoExDuty.fromJson(Map<String, dynamic> j) => GoExDuty(
        id: asInt(j['id']),
        name: asStr(j['name']),
        role: asStr(j['role']),
        points: asDouble(j['points']),
        status: asStr(j['status'], 'proposed'),
      );
}

/// A committee with fewer observers than it needs (CTL-R32): the rota can't be published while one exists.
class GoExShortage {
  const GoExShortage({required this.committeeId, this.slotId = 0, this.needed = 0, this.assigned = 0});

  final int committeeId;
  final int slotId;
  final int needed;
  final int assigned;

  factory GoExShortage.fromJson(Map<String, dynamic> j) => GoExShortage(
        committeeId: asInt(j['committee_id']),
        slotId: asInt(j['slot_id']),
        needed: asInt(j['needed']),
        assigned: asInt(j['assigned']),
      );
}

/// The invigilation rota with the fairness meter (CTL-R27).
class GoExRota {
  const GoExRota({this.duties = const [], this.average = 0, this.max = 0, this.spread = 0, this.tolerance = 1, this.within = true, this.shortages = const []});

  final List<GoExShortage> shortages;
  final List<GoExDuty> duties;
  final double average;
  final double max;
  final double spread;
  final double tolerance;
  final bool within;

  factory GoExRota.fromJson(Map<String, dynamic> j) {
    final f = asMap(j['fairness']);
    return GoExRota(
      duties: [for (final m in asMapList(j['duties'])) GoExDuty.fromJson(m)],
      shortages: [for (final m in asMapList(j['shortages'])) GoExShortage.fromJson(m)],
      average: asDouble(f['average']),
      max: asDouble(f['max']),
      spread: asDouble(f['spread']),
      tolerance: asDouble(f['tolerance'], 1),
      within: asBool(f['within'], true),
    );
  }
}

class GoMyExam {
  const GoMyExam({this.course = '', this.date = '', this.start, this.hall, this.committee});

  final String course;
  final String date;
  final String? start;
  final String? hall;
  final String? committee;
}

class GoMyResult {
  const GoMyResult({this.course = '', this.letter, this.percent, this.withheld = false, this.statusAr = ''});

  final String course;
  final String? letter;
  final double? percent;
  final bool withheld;
  final String statusAr;
}

/// «امتحاناتي»: the seat number and exams per published session, and the published results.
class GoMyExams {
  const GoMyExams({this.sessions = const [], this.results = const []});

  final List<({String session, String? seatNo, String timetableAr, List<GoMyExam> exams})> sessions;
  final List<GoMyResult> results;

  bool get isEmpty => sessions.isEmpty && results.isEmpty;

  factory GoMyExams.fromJson(Map<String, dynamic> j) => GoMyExams(
        sessions: [
          for (final m in asMapList(j['sessions']))
            (
              session: asStr(asMap(m['session'])['name']),
              seatNo: asStrOrNull(m['seat_no']),
              timetableAr: asStr(m['timetable_status_ar']),
              exams: [
                for (final e in asMapList(m['exams']))
                  GoMyExam(course: asStr(e['course']), date: asStr(e['date']), start: asStrOrNull(e['start_time']), hall: asStrOrNull(e['hall']), committee: asStrOrNull(e['committee'])),
              ],
            ),
        ],
        results: [
          for (final r in asMapList(j['results']))
            GoMyResult(
              course: asStr(r['course']),
              letter: asStrOrNull(r['letter']),
              percent: r['percent'] == null ? null : asDouble(r['percent']),
              withheld: asBool(r['withheld']),
              statusAr: asStr(r['status_ar']),
            ),
        ],
      );
}
