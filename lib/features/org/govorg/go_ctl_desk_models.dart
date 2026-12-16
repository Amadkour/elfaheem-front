// lib/features/org/govorg/go_ctl_desk_models.dart — the gov-org Phase 7 desk payloads: the duties grid, the presence
// roster, envelopes with their custody chain, committees, the paper desk and cheating reports (D-2600 – D-2609).
// Shapes: back `features/org/govorg/control/service.py` (`grid`, `presence`, `env_json`) and `exams/service.py`
// (`committee_json`, `paper_json`, `cheat_json`). Every reader is tolerant: a missing key gives an empty value.
library;

import '../../admin/admin_common.dart' show asBool, asInt, asMapList, asStr, asStrOrNull;

List<String> _strs(Object? v) => [for (final x in (v is List ? v : const [])) '$x'];

/// One duty a member could take on one sheet; a disabled one carries the reason (CTL-R14).
class GoGridOption {
  const GoGridOption({required this.duty, this.label = '', this.enabled = true, this.reason});

  final String duty;
  final String label;
  final bool enabled;
  final String? reason;

  factory GoGridOption.fromJson(Map<String, dynamic> j) => GoGridOption(
        duty: asStr(j['duty']),
        label: asStr(j['label_ar'], asStr(j['duty'])),
        enabled: asBool(j['enabled'], true),
        reason: asStrOrNull(j['reason']),
      );
}

class GoGridCell {
  const GoGridCell({required this.userId, this.name = '', this.duties = const [], this.options = const []});

  final int userId;
  final String name;
  final List<String> duties;
  final List<GoGridOption> options;

  factory GoGridCell.fromJson(Map<String, dynamic> j) => GoGridCell(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        duties: _strs(j['duties']),
        options: [for (final m in asMapList(j['options'])) GoGridOption.fromJson(m)],
      );
}

class GoGridSheet {
  const GoGridSheet({required this.sheetId, this.courseId = 0, this.course = '', this.component = 'written', this.cells = const [], this.gaps = const []});

  final int sheetId;
  final int courseId;
  final String course;
  final String component;
  final List<GoGridCell> cells;
  final List<String> gaps;

  factory GoGridSheet.fromJson(Map<String, dynamic> j) => GoGridSheet(
        sheetId: asInt(j['sheet_id']),
        courseId: asInt(j['course_id']),
        course: asStr(j['course']),
        component: asStr(j['component'], 'written'),
        cells: [for (final m in asMapList(j['cells'])) GoGridCell.fromJson(m)],
        gaps: _strs(j['gaps']),
      );

  String key(int userId, String duty) => '$sheetId:$userId:$duty';
}

/// The Control's duties grid: who does what on which sheet, with the state of its approval.
class GoGrid {
  const GoGrid({this.status = 'draft', this.sheets = const []});

  final String status;
  final List<GoGridSheet> sheets;

  factory GoGrid.fromJson(Map<String, dynamic> j) => GoGrid(
        status: asStr(j['status'], 'draft'),
        sheets: [for (final m in asMapList(j['rows'])) GoGridSheet.fromJson(m)],
      );

  /// The keys of every duty held now (the editor starts from these).
  Set<String> get held => {
        for (final s in sheets)
          for (final c in s.cells)
            for (final d in c.duties) s.key(c.userId, d),
      };

  /// The request body of `PUT …/grid` for [selected]: the server replaces the whole grid.
  List<Map<String, dynamic>> cellsFor(Set<String> selected) => [
        for (final s in sheets)
          for (final c in s.cells)
            for (final o in c.options)
              if (selected.contains(s.key(c.userId, o.duty))) {'user_id': c.userId, 'course_id': s.courseId, 'component': s.component, 'duty': o.duty},
      ];

  /// The members (distinct) and the courses (distinct) the grid knows, for pickers on other pages.
  Map<int, String> get members => {for (final s in sheets) for (final c in s.cells) c.userId: c.name};
  Map<int, String> get courses => {for (final s in sheets) s.courseId: s.course};
}

class GoPresenceRow {
  const GoPresenceRow({this.id = 0, required this.userId, this.name = '', required this.day, this.shift = 'morning', this.status = 'planned'});

  final int id;
  final int userId;
  final String name;
  final String day;
  final String shift;
  final String status;

  factory GoPresenceRow.fromJson(Map<String, dynamic> j) => GoPresenceRow(
        id: asInt(j['id']),
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        day: asStr(j['day']),
        shift: asStr(j['shift'], 'morning'),
        status: asStr(j['status'], 'planned'),
      );

  Map<String, dynamic> toBody() => {'user_id': userId, 'day': day, 'shift': shift};
}

/// The attendance roster with the server's one-member-day warnings (the vault needs two present).
class GoPresence {
  const GoPresence({this.rows = const [], this.warnings = const []});

  final List<GoPresenceRow> rows;
  final List<String> warnings;

  factory GoPresence.fromJson(Map<String, dynamic> j) => GoPresence(
        rows: [for (final m in asMapList(j['rows'])) GoPresenceRow.fromJson(m)],
        warnings: [for (final m in asMapList(j['warnings'])) asStr(m['message_ar'])],
      );
}

class GoCustodyEvent {
  const GoCustodyEvent({this.action = '', this.from, this.to, this.given, this.confirmed, this.note, this.at = ''});

  final String action;
  final String? from;
  final String? to;
  final int? given;
  final int? confirmed;
  final String? note;
  final String at;

  factory GoCustodyEvent.fromJson(Map<String, dynamic> j) => GoCustodyEvent(
        action: asStr(j['action']),
        from: asStrOrNull(j['from']),
        to: asStrOrNull(j['to']),
        given: j['given'] == null ? null : asInt(j['given']),
        confirmed: j['confirmed'] == null ? null : asInt(j['confirmed']),
        note: asStrOrNull(j['note']),
        at: asStr(j['at']),
      );
}

class GoEnvelope {
  const GoEnvelope({required this.code, this.course = '', this.kind = 'booklets', this.committee, this.expected = 0, this.status = 'sealed', this.statusAr = '', this.holder, this.mismatch = false, this.chain = const []});

  final String code;
  final String course;
  final String kind;
  final String? committee;
  final int expected;
  final String status;
  final String statusAr;
  final String? holder;
  final bool mismatch;
  final List<GoCustodyEvent> chain;

  /// The one step the custody allows next (the server refuses any other): give → receive → open → reseal → archive → dispose.
  List<String> get nextActions => switch (status) {
        'sealed' => const ['give'],
        'resealed' => const ['give', 'archive'],
        'in_transit' => const ['receive'],
        'received' => const ['open'],
        'opened' => const ['reseal'],
        'archived' => const ['dispose'],
        _ => const [],
      };

  factory GoEnvelope.fromJson(Map<String, dynamic> j) => GoEnvelope(
        code: asStr(j['code']),
        course: asStr(j['course']),
        kind: asStr(j['kind'], 'booklets'),
        committee: asStrOrNull(j['committee']),
        expected: asInt(j['expected']),
        status: asStr(j['status'], 'sealed'),
        statusAr: asStr(j['status_ar']),
        holder: asStrOrNull(j['holder']),
        mismatch: asBool(j['mismatch']),
        chain: [for (final m in asMapList(j['chain'])) GoCustodyEvent.fromJson(m)],
      );
}

class GoCommStudent {
  const GoCommStudent({required this.userId, this.name = '', this.seat, this.attendance, this.flag});

  final int userId;
  final String name;
  final int? seat;
  final String? attendance;
  final String? flag;

  factory GoCommStudent.fromJson(Map<String, dynamic> j) => GoCommStudent(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        seat: j['seat_no'] == null ? null : asInt(j['seat_no']),
        attendance: asStrOrNull(j['attendance']),
        flag: asStrOrNull(j['flag_ar']),
      );
}

class GoCommittee {
  const GoCommittee({required this.id, this.slotId = 0, this.name = '', this.seatFrom, this.seatTo, this.students = const []});

  final int id;
  final int slotId;
  final String name;
  final int? seatFrom;
  final int? seatTo;
  final List<GoCommStudent> students;

  factory GoCommittee.fromJson(Map<String, dynamic> j) => GoCommittee(
        id: asInt(j['id']),
        slotId: asInt(j['slot_id']),
        name: asStr(j['name']),
        seatFrom: j['seat_from'] == null ? null : asInt(j['seat_from']),
        seatTo: j['seat_to'] == null ? null : asInt(j['seat_to']),
        students: [for (final m in asMapList(j['students'])) GoCommStudent.fromJson(m)],
      );

  static List<GoCommittee> list(Object? v) => [for (final m in asMapList(v)) GoCommittee.fromJson(m)];
}

class GoPaper {
  const GoPaper({required this.courseId, this.course = '', this.committee = const [], this.score, this.modelAnswer = false, this.status = 'assigned', this.statusAr = '', this.gaps = const [], this.committeeIds = const [], this.blueprint = const []});

  final int courseId;
  final List<int> committeeIds;

  /// The specification table: `{question, outcome, topic, weight}` rows.
  final List<Map<String, dynamic>> blueprint;
  final String course;
  final List<String> committee;
  final num? score;
  final bool modelAnswer;
  final String status;
  final String statusAr;
  final List<String> gaps;

  bool get sealed => const ['sealed', 'printed', 'loaded', 'delivered', 'sat'].contains(status);

  /// The next physical step once the paper is sealed (CTL-R33).
  String? get nextStep => switch (status) {
        'sealed' => 'printed',
        'printed' => 'loaded',
        'loaded' => 'delivered',
        'delivered' => 'sat',
        _ => null,
      };

  factory GoPaper.fromJson(Map<String, dynamic> j) => GoPaper(
        courseId: asInt(j['course_id']),
        course: asStr(j['course']),
        committee: [for (final m in asMapList(j['committee'])) asStr(m['name'])],
        committeeIds: [for (final m in asMapList(j['committee'])) asInt(m['user_id'])],
        blueprint: asMapList(j['blueprint']),
        score: j['score'] is num ? j['score'] as num : null,
        modelAnswer: asBool(j['model_answer']),
        status: asStr(j['status'], 'assigned'),
        statusAr: asStr(j['status_ar']),
        gaps: _strs(j['gaps']),
      );

  static List<GoPaper> list(Object? v) => [for (final m in asMapList(v)) GoPaper.fromJson(m)];
}

/// The Examinations Unit's paper desk: the papers and the staff who may sit on a paper committee.
class GoPaperDesk {
  const GoPaperDesk({this.papers = const [], this.staff = const {}});

  final List<GoPaper> papers;
  final Map<int, String> staff;

  factory GoPaperDesk.fromJson(Map<String, dynamic> j) => GoPaperDesk(
        papers: GoPaper.list(j['papers']),
        staff: {for (final m in asMapList(j['staff'])) asInt(m['user_id']): asStr(m['name'])},
      );
}

class GoCheat {
  const GoCheat({required this.id, this.name = '', this.course = '', this.status = '', this.statusAr = '', this.signatures = 0, this.description, this.seized, this.statement, this.actions = const []});

  final int id;
  final String name;
  final String course;
  final String status;
  final String statusAr;
  final int signatures;
  final String? description;
  final String? seized;
  final String? statement;

  /// The next steps this person may take (the server decides): sign, send, refer, close, decision.
  final List<String> actions;

  factory GoCheat.fromJson(Map<String, dynamic> j) => GoCheat(
        id: asInt(j['id']),
        name: asStr(j['name']),
        course: asStr(j['course']),
        status: asStr(j['status']),
        statusAr: asStr(j['status_ar']),
        signatures: (j['signatures'] is List) ? (j['signatures'] as List).length : 0,
        description: asStrOrNull(j['description']),
        seized: asStrOrNull(j['seized']),
        statement: asStrOrNull(j['statement']),
        actions: _strs(j['actions']),
      );
}
