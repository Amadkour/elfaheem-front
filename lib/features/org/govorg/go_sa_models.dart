// lib/features/org/govorg/go_sa_models.dart — the gov-org Phase 4 payloads (B4 Student Affairs; D-2560 – D-2569):
// the unit home, the admission board and cycles, the nomination import preview, the student file with its
// checklist and readiness, the verification queue, enrollment records, status decisions, rollover, the military
// radar, transfers and tasks, the discipline register (`vault`) and the student's own journey.
// Shapes: back `features/org/govorg/api/govorg_students_router.py` and FLUTTER_API_CHANGES.md (Phase 4).
// Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart' show GovChipCategory;

import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
List<String> _strs(Object? v) => [for (final x in (v is List ? v : const [])) '$x'];

/// The six status-chip categories of Part C for a file status, a paper's stamp or an enrollment status.
GovChipCategory goSaChip(String s) => switch (s) {
      'enrolled' || 'accepted' || 'fresh' || 'effective' || 'approved' || 'held' || 'held_elsewhere' => GovChipCategory.positive,
      'returned' || 'missing' || 'refused' || 'rejected' || 'dismissed_academic' || 'dismissed_disciplinary' => GovChipCategory.negative,
      'uploaded' || 'ready_for_desk' || 'data_completed' || 'proposed' || 'requested' => GovChipCategory.withUnit,
      'account_activated' || 'nominated' || 'awaited' => GovChipCategory.waitingApplicant,
      'pending_council' || 'suspended' || 'external' || 'repeating' => GovChipCategory.withOther,
      _ => GovChipCategory.inactive,
    };

// ═════ unit home + board ═════

class GoSaTile {
  const GoSaTile({required this.key, this.label = '', this.count});

  factory GoSaTile.fromJson(Map<String, dynamic> j) => GoSaTile(key: asStr(j['key']), label: asStr(j['label_ar']), count: _intOrNull(j['count']));

  final String key;
  final String label;
  final int? count;
}

class GoSaHome {
  const GoSaHome({this.unitId = 0, this.isHead = false, this.disciplineAccess = false, this.tiles = const []});

  factory GoSaHome.fromJson(Map<String, dynamic> j) => GoSaHome(
        unitId: asInt(j['unit_id']),
        isHead: asBool(j['is_head']),
        disciplineAccess: asBool(j['discipline_access']),
        tiles: [for (final t in asMapList(j['tiles'])) GoSaTile.fromJson(t)],
      );

  final int unitId;
  final bool isHead;
  final bool disciplineAccess;
  final List<GoSaTile> tiles;
}

class GoSaCycle {
  const GoSaCycle({required this.id, this.year = '', this.startsOn, this.status = 'draft', this.files = 0, this.deskCapacity,
      this.selfApply = false, this.joinLink = '', this.pending = 0});

  factory GoSaCycle.fromJson(Map<String, dynamic> j) => GoSaCycle(
        id: asInt(j['id']),
        year: asStr(j['year']),
        startsOn: asStrOrNull(j['starts_on']),
        status: asStr(j['status'], 'draft'),
        files: asInt(j['files']),
        deskCapacity: _intOrNull(j['desk_capacity']),
        selfApply: asBool(j['self_apply']),
        joinLink: asStr(j['join_link']),
        pending: asInt(j['pending']),
      );

  final int id;
  final String year;
  final String? startsOn;
  final String status;
  final int files;
  final int? deskCapacity;

  /// Public applications are on (F1-00), the faculty's shareable page and the applications waiting for the desk.
  final bool selfApply;
  final String joinLink;
  final int pending;
}

class GoSaStation {
  const GoSaStation({required this.key, this.label = '', this.count = 0});

  factory GoSaStation.fromJson(Map<String, dynamic> j) => GoSaStation(key: asStr(j['key']), label: asStr(j['label_ar']), count: asInt(j['count']));

  final String key;
  final String label;
  final int count;
}

class GoSaBoard {
  const GoSaBoard({this.cycle, this.stations = const [], this.queue = 0, this.imported = false, this.mapping = const {}});

  factory GoSaBoard.fromJson(Map<String, dynamic> j) => GoSaBoard(
        cycle: j['cycle'] is Map ? GoSaCycle.fromJson(asMap(j['cycle'])) : null,
        stations: [for (final s in asMapList(j['stations'])) GoSaStation.fromJson(s)],
        queue: asInt(j['queue']),
        imported: asBool(j['imported']),
        mapping: {for (final e in asMap(j['mapping']).entries) e.key: '${e.value}'},
      );

  final GoSaCycle? cycle;
  final List<GoSaStation> stations;
  final int queue;
  final bool imported;
  final Map<String, String> mapping;

  /// The stations before enrollment (the admission funnel) and their total.
  int get inProgress => stations.where((s) => const ['nominated', 'account_activated', 'data_completed', 'ready_for_desk'].contains(s.key)).fold(0, (a, s) => a + s.count);
}

// ═════ import ═════

/// The import fields a column is mapped to (B4 §6.3), in the order the wizard shows them.
const goSaImportFields = ['national_id', 'name_ar', 'seat_no', 'total', 'certificate', 'track', 'nationality', 'passport'];

class GoSaBatchRow {
  const GoSaBatchRow({this.row, this.name = '', this.match = 'new', this.messages = const [], this.last4 = ''});

  factory GoSaBatchRow.fromJson(Map<String, dynamic> j) => GoSaBatchRow(
        row: _intOrNull(j['row']),
        name: asStr(asMap(j['data'])['name_ar']),
        match: asStr(j['match'], 'new'),
        messages: _strs(j['messages']),
        last4: asStr(j['nid_last4']),
      );

  final int? row;
  final String name;
  final String match;
  final List<String> messages;
  final String last4;
}

class GoSaBatch {
  const GoSaBatch({required this.id, this.status = 'previewed', this.counts = const {}, this.rows = const []});

  factory GoSaBatch.fromJson(Map<String, dynamic> j) => GoSaBatch(
        id: asInt(j['id']),
        status: asStr(j['status'], 'previewed'),
        counts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
        rows: [for (final r in asMapList(j['rows'])) GoSaBatchRow.fromJson(r)],
      );

  final int id;
  final String status;
  final Map<String, int> counts;
  final List<GoSaBatchRow> rows;

  int count(String k) => counts[k] ?? 0;
}

/// A CSV / TSV file as rows of cells: commas, semicolons or tabs, double quotes with "" inside, a BOM stripped.
List<List<String>> goParseCsv(String text) {
  var s = text.startsWith('﻿') ? text.substring(1) : text;
  s = s.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  final first = s.split('\n').first;
  final sep = first.contains('\t') ? '\t' : (first.split(';').length > first.split(',').length ? ';' : ',');
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < s.length && s[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      quoted = true;
    } else if (ch == sep) {
      row.add(cell.toString().trim());
      cell.clear();
    } else if (ch == '\n') {
      row.add(cell.toString().trim());
      cell.clear();
      if (row.any((c) => c.isNotEmpty)) rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  row.add(cell.toString().trim());
  if (row.any((c) => c.isNotEmpty)) rows.add(row);
  return rows;
}

/// The rows of a parsed file as maps keyed by the header row.
List<Map<String, String>> goCsvRecords(List<List<String>> rows) {
  if (rows.length < 2) return const [];
  final head = rows.first;
  return [
    for (final r in rows.skip(1)) {for (var i = 0; i < head.length; i++) head[i]: i < r.length ? r[i] : ''},
  ];
}

// ═════ the student file ═════

class GoSaField {
  const GoSaField({required this.key, this.label = '', this.source = 'student', this.value, this.locked = false, this.step, this.required = false, this.byName});

  factory GoSaField.fromJson(Map<String, dynamic> j) => GoSaField(
        key: asStr(j['key']),
        label: asStr(j['label_ar']),
        source: asStr(j['source'], 'student'),
        value: j['value'] == null ? null : '${j['value']}',
        locked: asBool(j['locked']),
        step: asStrOrNull(j['step']),
        required: asBool(j['required']),
        byName: asStrOrNull(j['by_name']),
      );

  final String key;
  final String label;
  final String source;
  final String? value;
  final bool locked;
  final String? step;
  final bool required;
  final String? byName;
}

class GoSaItem {
  const GoSaItem({
    required this.id,
    this.key = '',
    this.name = '',
    this.copies,
    this.suppliedBy = 'student',
    this.mandatory = true,
    this.review = 'missing',
    this.reviewAr = '',
    this.reason,
    this.original = 'not_required',
    this.originalAr = '',
    this.fileUrl,
  });

  factory GoSaItem.fromJson(Map<String, dynamic> j) => GoSaItem(
        id: asInt(j['id']),
        key: asStr(j['key']),
        name: asStr(j['name_ar']),
        copies: _intOrNull(j['copies']),
        suppliedBy: asStr(j['supplied_by'], 'student'),
        mandatory: j['mandatory'] != false,
        review: asStr(j['review'], 'missing'),
        reviewAr: asStr(j['review_ar']),
        reason: asStrOrNull(j['reason']),
        original: asStr(j['original'], 'not_required'),
        originalAr: asStr(j['original_ar']),
        fileUrl: asStrOrNull(j['file_url']),
      );

  final int id;
  final String key;
  final String name;
  final int? copies;
  final String suppliedBy;
  final bool mandatory;
  final String review;
  final String reviewAr;
  final String? reason;
  final String original;
  final String originalAr;
  final String? fileUrl;

  bool get byStudent => suppliedBy == 'student';

  /// The student can (re)upload this sheet now.
  bool get canUpload => byStudent && (review == 'missing' || review == 'returned' || review == 'expired');
}

class GoSaReadiness {
  const GoSaReadiness({this.flags = const {}, this.ready = false, this.chips = const []});

  factory GoSaReadiness.fromJson(Map<String, dynamic> j) => GoSaReadiness(
        flags: {for (final e in asMap(j['flags']).entries) e.key: e.value == true},
        ready: asBool(j['ready']),
        chips: _strs(j['chips']),
      );

  final Map<String, bool> flags;
  final bool ready;
  final List<String> chips;
}

class GoSaFile {
  const GoSaFile({
    required this.id,
    this.fileNo,
    this.status = 'nominated',
    this.statusAr = '',
    this.name = '',
    this.nidMasked = '',
    this.userId,
    this.level,
    this.frozen = false,
    this.fields = const [],
    this.items = const [],
    this.readiness = const GoSaReadiness(),
    this.flags = const {},
    this.seatNo,
    this.total,
    this.mobile,
  });

  factory GoSaFile.fromJson(Map<String, dynamic> j) => GoSaFile(
        id: asInt(j['id']),
        fileNo: asStrOrNull(j['file_no']),
        status: asStr(j['status'], 'nominated'),
        statusAr: asStr(j['status_ar']),
        name: asStr(j['name_ar']),
        nidMasked: asStr(j['nid_masked']),
        userId: _intOrNull(j['user_id']),
        level: asStrOrNull(j['level']),
        frozen: asBool(j['frozen']),
        fields: [for (final f in asMapList(j['fields'])) GoSaField.fromJson(f)],
        items: [for (final i in asMapList(j['items'])) GoSaItem.fromJson(i)],
        readiness: GoSaReadiness.fromJson(asMap(j['readiness'])),
        flags: asMap(j['flags']),
        seatNo: asStrOrNull(j['seat_no']),
        total: asStrOrNull(j['total']),
        mobile: asStrOrNull(j['mobile']),
      );

  final int id;
  final String? fileNo;
  final String status;
  final String statusAr;
  final String name;
  final String nidMasked;
  final int? userId;
  final String? level;

  /// What the desk checks on a public application (staff payload only).
  final String? seatNo;
  final String? total;
  final String? mobile;
  final bool frozen;
  final List<GoSaField> fields;
  final List<GoSaItem> items;
  final GoSaReadiness readiness;
  final Map<String, dynamic> flags;

  /// The originals pocket «جيب الأصول»: what the faculty physically holds.
  List<GoSaItem> get pocket => items.where((i) => i.original == 'held' || i.original == 'held_elsewhere').toList();
  List<GoSaItem> get awaitedOriginals => items.where((i) => i.original == 'awaited').toList();
  List<GoSaField> fieldsOfStep(String step) => fields.where((f) => f.step == step).toList();
  bool get assisted => flags['assisted'] == true;
}

class GoSaQueueNext {
  const GoSaQueueNext({required this.item, required this.file, this.left = 0, this.reasons = const []});

  factory GoSaQueueNext.fromJson(Map<String, dynamic> j) => GoSaQueueNext(
        item: GoSaItem.fromJson(asMap(j['item'])),
        file: GoSaFile.fromJson(asMap(j['file'])),
        left: asInt(j['left']),
        reasons: [for (final r in asMapList(j['reasons'])) (key: asStr(r['key']), label: asStr(r['label_ar']))],
      );

  final GoSaItem item;
  final GoSaFile file;
  final int left;
  final List<({String key, String label})> reasons;
}

// ═════ enrollment, decisions, rollover ═════

class GoSaRecord {
  const GoSaRecord({required this.id, this.userId = 0, this.name = '', this.year = '', this.level = '', this.status = 'fresh', this.statusAr = '', this.attempt = 1, this.excuses = 0, this.result});

  factory GoSaRecord.fromJson(Map<String, dynamic> j) => GoSaRecord(
        id: asInt(j['id']),
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        year: asStr(j['year']),
        level: asStr(j['level']),
        status: asStr(j['status'], 'fresh'),
        statusAr: asStr(j['status_ar']),
        attempt: asInt(j['attempt_no'], 1),
        excuses: asInt(j['excuse_count']),
        result: asStrOrNull(j['result']),
      );

  final int id;
  final int userId;
  final String name;
  final String year;
  final String level;
  final String status;
  final String statusAr;
  final int attempt;
  final int excuses;
  final String? result;
}

class GoSaDecision {
  const GoSaDecision({required this.id, this.name = '', this.target = '', this.targetAr = '', this.status = 'proposed', this.decisionNo, this.needsUc = false, this.reason});

  factory GoSaDecision.fromJson(Map<String, dynamic> j) => GoSaDecision(
        id: asInt(j['id']),
        name: asStr(j['name']),
        target: asStr(j['target']),
        targetAr: asStr(j['target_ar']),
        status: asStr(j['status'], 'proposed'),
        decisionNo: asStrOrNull(j['decision_no']),
        needsUc: asBool(j['needs_uc']),
        reason: asStrOrNull(j['reason']),
      );

  final int id;
  final String name;
  final String target;
  final String targetAr;
  final String status;
  final String? decisionNo;
  final bool needsUc;
  final String? reason;

  bool get open => status == 'proposed' || status == 'pending_council';
}

class GoSaProposal {
  const GoSaProposal({this.recordId = 0, this.name = '', this.fromLevel = '', this.outcome = '', this.level = '', this.exception});

  factory GoSaProposal.fromJson(Map<String, dynamic> j) => GoSaProposal(
        recordId: asInt(j['record_id']),
        name: asStr(j['name']),
        fromLevel: asStr(j['from_level']),
        outcome: asStr(j['outcome']),
        level: asStr(j['level']),
        exception: asStrOrNull(j['exception']),
      );

  final int recordId;
  final String name;
  final String fromLevel;
  final String outcome;
  final String level;
  final String? exception;
}

class GoSaRollover {
  const GoSaRollover({required this.id, this.fromYear = '', this.toYear = '', this.status = 'proposed', this.groups = const {}, this.proposals = const [], this.exceptions = const []});

  factory GoSaRollover.fromJson(Map<String, dynamic> j) => GoSaRollover(
        id: asInt(j['id']),
        fromYear: asStr(j['from_year']),
        toYear: asStr(j['to_year']),
        status: asStr(j['status'], 'proposed'),
        groups: {for (final e in asMap(j['groups']).entries) e.key: asInt(e.value)},
        proposals: [for (final p in asMapList(j['proposals'])) GoSaProposal.fromJson(p)],
        exceptions: [for (final p in asMapList(j['exceptions'])) GoSaProposal.fromJson(p)],
      );

  final int id;
  final String fromYear;
  final String toYear;
  final String status;
  final Map<String, int> groups;
  final List<GoSaProposal> proposals;
  final List<GoSaProposal> exceptions;
}

// ═════ military, transfers, tasks ═════

class GoSaRadarRow {
  const GoSaRadarRow({this.fileId = 0, this.name = '', this.nextLabel = '', this.nextOn, this.daysLeft, this.band, this.extended = false, this.deferralUntil});

  factory GoSaRadarRow.fromJson(Map<String, dynamic> j) {
    final n = asMap(j['next']);
    return GoSaRadarRow(
      fileId: asInt(j['file_id']),
      name: asStr(j['name_ar']),
      nextLabel: asStr(n['label_ar']),
      nextOn: asStrOrNull(n['on']),
      daysLeft: _intOrNull(n['days_left']),
      band: _intOrNull(j['band_months'] ?? j['band']),
      extended: asBool(j['extended']),
      deferralUntil: asStrOrNull(j['deferral_until']),
    );
  }

  final int fileId;
  final String name;
  final String nextLabel;
  final String? nextOn;
  final int? daysLeft;
  final int? band;
  final bool extended;
  final String? deferralUntil;

  /// The colour band of B4 §6.10: 3 months or less → danger, 6 → warning, 12 → notice.
  GovChipCategory get category => switch (band) {
        3 => GovChipCategory.negative,
        6 => GovChipCategory.withOther,
        12 => GovChipCategory.withUnit,
        _ => GovChipCategory.inactive,
      };
}

class GoSaTransfer {
  const GoSaTransfer({required this.id, this.name = '', this.direction = 'out', this.kind = 'transfer', this.counterpart, this.status = 'requested', this.contents = const []});

  factory GoSaTransfer.fromJson(Map<String, dynamic> j) => GoSaTransfer(
        id: asInt(j['id']),
        name: asStr(j['name']),
        direction: asStr(j['direction'], 'out'),
        kind: asStr(j['kind'], 'transfer'),
        counterpart: asStrOrNull(j['counterpart']),
        status: asStr(j['status'], 'requested'),
        contents: _strs(asMap(j['statement'])['contents']),
      );

  final int id;
  final String name;
  final String direction;
  final String kind;
  final String? counterpart;
  final String status;
  final List<String> contents;
}

class GoSaTask {
  const GoSaTask({required this.id, this.title = '', this.dueOn = '', this.overdue = false, this.done = false});

  factory GoSaTask.fromJson(Map<String, dynamic> j) =>
      GoSaTask(id: asInt(j['id']), title: asStr(j['title_ar']), dueOn: asStr(j['due_on']), overdue: asBool(j['overdue']), done: asBool(j['done']));

  final int id;
  final String title;
  final String dueOn;
  final bool overdue;
  final bool done;
}

// ═════ discipline (vault) ═════

class GoSaCase {
  const GoSaCase({required this.id, this.name = '', this.violation = '', this.status = 'reported', this.investigated = false, this.penaltyNo, this.penalty, this.windows = const {}});

  factory GoSaCase.fromJson(Map<String, dynamic> j) => GoSaCase(
        id: asInt(j['id']),
        name: asStr(j['name']),
        violation: asStr(j['violation']),
        status: asStr(j['status'], 'reported'),
        investigated: asBool(j['investigated']),
        penaltyNo: _intOrNull(j['penalty_no']),
        penalty: asStrOrNull(j['penalty_ar']),
        windows: {for (final e in asMap(j['windows']).entries) e.key: '${e.value}'},
      );

  final int id;
  final String name;
  final String violation;
  final String status;
  final bool investigated;
  final int? penaltyNo;
  final String? penalty;
  final Map<String, String> windows;

  /// The one next action of the case (UX: one primary button), or null at the end.
  String? get nextAction => switch (status) {
        'reported' => 'investigate',
        'under_investigation' => 'decide',
        'decided' => 'notify',
        'notified' || 'contested' => 'final',
        _ => null,
      };
}

class GoSaDiscipline {
  const GoSaDiscipline({this.vault = true, this.counts = const {}, this.cases});

  factory GoSaDiscipline.fromJson(Map<String, dynamic> j) => GoSaDiscipline(
        vault: asBool(j['vault']),
        counts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
        cases: j['cases'] is List ? [for (final c in asMapList(j['cases'])) GoSaCase.fromJson(c)] : null,
      );

  final bool vault;
  final Map<String, int> counts;
  final List<GoSaCase>? cases;

  int get total => cases?.length ?? counts.values.fold(0, (a, b) => a + b);
}

// ═════ the student ═════

class GoSaStationState {
  const GoSaStationState({required this.key, this.label = '', this.state = 'todo'});

  factory GoSaStationState.fromJson(Map<String, dynamic> j) =>
      GoSaStationState(key: asStr(j['key']), label: asStr(j['label_ar']), state: asStr(j['state'], 'todo'));

  final String key;
  final String label;
  final String state;
}

class GoSaJourney {
  const GoSaJourney({this.stations = const [], this.side = const [], this.nextKey, this.nextLabel});

  factory GoSaJourney.fromJson(Map<String, dynamic> j) {
    final n = j['next'] is Map ? asMap(j['next']) : null;
    return GoSaJourney(
      stations: [for (final s in asMapList(j['stations'])) GoSaStationState.fromJson(s)],
      side: [for (final s in asMapList(j['side'])) (key: asStr(s['key']), label: asStr(s['label_ar']), done: asBool(s['done']))],
      nextKey: n == null ? null : asStr(n['key']),
      nextLabel: n == null ? null : asStr(n['label_ar']),
    );
  }

  final List<GoSaStationState> stations;
  final List<({String key, String label, bool done})> side;
  final String? nextKey;
  final String? nextLabel;
}

class GoSaMe {
  const GoSaMe({this.file, this.journey, this.record, this.holds = const [], this.steps = const []});

  factory GoSaMe.fromJson(Map<String, dynamic> j) => GoSaMe(
        file: j['file'] is Map ? GoSaFile.fromJson(asMap(j['file'])) : null,
        journey: j['journey'] is Map ? GoSaJourney.fromJson(asMap(j['journey'])) : null,
        record: j['record'] is Map ? GoSaRecord.fromJson(asMap(j['record'])) : null,
        holds: [for (final h in asMapList(j['holds'])) asStr(h['message_ar'], asStr(h['reason']))],
        steps: [for (final s in asMapList(j['steps'])) (key: asStr(s['key']), label: asStr(s['label_ar']))],
      );

  final GoSaFile? file;
  final GoSaJourney? journey;
  final GoSaRecord? record;
  final List<String> holds;
  final List<({String key, String label})> steps;
}
