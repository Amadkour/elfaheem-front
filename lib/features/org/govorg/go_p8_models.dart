// lib/features/org/govorg/go_p8_models.dart — gov-org Phase 8 payloads of the screens added after the hubs:
// wallets, entitlement cards and sheets, fee schedules, authority limits (B2) and career decisions, promotion cases,
// performance reports, attendance sheets (B1). Back: features/org/govorg/finance/service.py and staff/service.py.
library;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

List<String> _strs(dynamic v) => v is List ? [for (final x in v) '$x'] : const [];

// ═════ B2 ═════

class GoWallet {
  const GoWallet({required this.id, this.kind = '', this.name = '', this.status = '', this.legalRef, this.income = 0, this.spending = 0, this.spendable, this.shares = const []});

  factory GoWallet.fromJson(Map<String, dynamic> j) => GoWallet(
        id: asInt(j['id']),
        kind: asStr(j['kind']),
        name: asStr(j['name']),
        status: asStr(j['status']),
        legalRef: asStrOrNull(j['legal_ref']),
        income: asDouble(j['income']),
        spending: asDouble(j['spending']),
        spendable: j['spendable'] == null ? null : asDouble(j['spendable']),
        shares: [for (final s in asMapList(j['shares'])) '${asStr(s['party'])} ${asInt(s['pct'])}%'],
      );

  final int id;
  final String kind, name, status;
  final String? legalRef;
  final double income, spending;
  final double? spendable;
  final List<String> shares;

  /// The status moves the server allows (`wallet_status`).
  List<String> get moves => switch (status) {
        'draft' => const ['active'],
        'active' => const ['suspended', 'closed'],
        'suspended' => const ['active', 'closed'],
        _ => const [],
      };
}

class GoCard {
  const GoCard({required this.id, this.key = '', this.name = '', this.sentence, this.formula = '', this.rates = const {}, this.cap, this.legalBasis, this.approvalRef, this.status = '', this.emptyRate});

  factory GoCard.fromJson(Map<String, dynamic> j) => GoCard(
        id: asInt(j['id']),
        key: asStr(j['key']),
        name: asStr(j['name_ar']),
        sentence: asStrOrNull(j['sentence_ar']),
        formula: asStr(j['formula']),
        rates: {for (final e in asMap(j['rates']).entries) e.key: asDouble(e.value)},
        cap: j['cap'] == null ? null : asDouble(j['cap']),
        legalBasis: asStrOrNull(j['legal_basis']),
        approvalRef: asStrOrNull(j['approval_ref']),
        status: asStr(j['status']),
        emptyRate: asStrOrNull(j['empty_rate_ar']),
      );

  final int id;
  final String key, name, formula, status;
  final String? sentence, legalBasis, approvalRef, emptyRate;
  final Map<String, double> rates;
  final double? cap;
}

class GoSheetRow {
  const GoSheetRow({this.name = '', this.basis = const [], this.net = 0, this.exception = false});

  factory GoSheetRow.fromJson(Map<String, dynamic> j) => GoSheetRow(name: asStr(j['name']), basis: _strs(j['basis']), net: asDouble(j['net']), exception: asBool(j['exception']));

  final String name;
  final List<String> basis;
  final double net;
  final bool exception;
}

class GoSheet {
  const GoSheet({required this.id, this.period = '', this.status = '', this.total = 0, this.rows = const [], this.spendFileId, this.note = ''});

  factory GoSheet.fromJson(Map<String, dynamic> j) => GoSheet(
        id: asInt(j['id']),
        period: asStr(j['period']),
        status: asStr(j['status']),
        total: asDouble(j['total']),
        rows: [for (final r in asMapList(j['rows'])) GoSheetRow.fromJson(r)],
        spendFileId: j['spend_file_id'] == null ? null : asInt(j['spend_file_id']),
        note: asStr(j['note_ar']),
      );

  final int id;
  final String period, status, note;
  final double total;
  final List<GoSheetRow> rows;
  final int? spendFileId;

  /// The actions of the sheet's own state machine (the server checks who).
  List<String> get actions => switch (status) {
        'draft' => const ['submit'],
        'in_review' => const ['pass', 'return'],
        'returned' => const ['redraft'],
        'approved' => const ['send'],
        _ => const [],
      };
}

class GoFeeItem {
  const GoFeeItem({this.key = '', this.name = '', this.amount = 0});

  factory GoFeeItem.fromJson(Map<String, dynamic> j) => GoFeeItem(key: asStr(j['key']), name: asStr(j['name_ar']), amount: asDouble(j['amount']));

  final String key, name;
  final double amount;
}

class GoFeeSchedule {
  const GoFeeSchedule({required this.id, this.programme, this.level, this.yearLabel = '', this.items = const [], this.blockRegistration = false});

  factory GoFeeSchedule.fromJson(Map<String, dynamic> j) => GoFeeSchedule(
        id: asInt(j['id']),
        programme: asStrOrNull(j['programme']),
        level: asStrOrNull(j['level']),
        yearLabel: asStr(j['year_label']),
        items: [for (final i in asMapList(j['items'])) GoFeeItem.fromJson(i)],
        blockRegistration: asBool(j['block_registration']),
      );

  final int id;
  final String? programme, level;
  final String yearLabel;
  final List<GoFeeItem> items;
  final bool blockRegistration;
}

class GoLimit {
  const GoLimit({required this.id, this.name = '', this.ceiling = 0, this.chapters = const [], this.decisionRef = ''});

  factory GoLimit.fromJson(Map<String, dynamic> j) => GoLimit(
        id: asInt(j['id']),
        name: asStr(j['name']),
        ceiling: asDouble(j['ceiling']),
        chapters: [for (final c in (j['chapters'] is List ? j['chapters'] as List : const [])) '$c'],
        decisionRef: asStr(j['decision_ref']),
      );

  final int id;
  final String name, decisionRef;
  final double ceiling;
  final List<String> chapters;
}

// ═════ B1 ═════

class GoDecision {
  const GoDecision({required this.id, this.kind = '', this.number = '', this.issuedOn, this.authority, this.persons = const [], this.status = '', this.supersedesId, this.scanUrl});

  factory GoDecision.fromJson(Map<String, dynamic> j) => GoDecision(
        id: asInt(j['id']),
        kind: asStr(j['kind']),
        number: asStr(j['number']),
        issuedOn: asStrOrNull(j['issued_on']),
        authority: asStrOrNull(j['authority']),
        persons: [for (final p in asMapList(j['persons'])) asStr(p['name'])],
        status: asStr(j['status']),
        supersedesId: j['supersedes_id'] == null ? null : asInt(j['supersedes_id']),
        scanUrl: asStrOrNull(j['scan_url']),
      );

  final int id;
  final String kind, number, status;
  final String? issuedOn, authority, scanUrl;
  final List<String> persons;
  final int? supersedesId;

  bool get superseded => status == 'superseded';
}

class GoPromotion {
  const GoPromotion({required this.id, this.name = '', this.targetAr = '', this.status = '', this.statusAr = '', this.eligibleOn, this.ringLabel = '', this.ringState = '', this.research = const [], this.missing = const [], this.completeness = 0, this.canSubmit = false, this.blocked, this.stages = const [], this.history = const []});

  factory GoPromotion.fromJson(Map<String, dynamic> j) => GoPromotion(
        id: asInt(j['id']),
        name: asStr(j['name']),
        targetAr: asStr(j['target_ar']),
        status: asStr(j['status']),
        statusAr: asStr(j['status_ar']),
        eligibleOn: asStrOrNull(j['eligible_on']),
        ringLabel: asStr(asMap(j['ring'])['label_ar']),
        ringState: asStr(asMap(j['ring'])['state']),
        research: [for (final r in asMapList(j['research'])) asStr(r['title'])],
        missing: _strs(j['missing']),
        completeness: asInt(j['completeness']),
        canSubmit: asBool(j['can_submit']),
        blocked: asStrOrNull(j['submit_blocked_ar']),
        stages: [for (final s in asMapList(j['stages'])) (key: asStr(s['key']), label: asStr(s['label_ar']))],
        history: [for (final h in asMapList(j['history'])) (status: asStr(h['status']), on: asStr(h['on']))],
      );

  final int id, completeness;
  final String name, targetAr, status, statusAr, ringLabel, ringState;
  final String? eligibleOn, blocked;
  final List<String> research, missing;
  final bool canSubmit;
  final List<({String key, String label})> stages;
  final List<({String status, String on})> history;

  /// `PROMO_FLOW` of the server: the next stages from [status].
  List<String> get moves => switch (status) {
        'preparing' => const ['submitted', 'withdrawn'],
        'submitted' => const ['department_council', 'returned', 'withdrawn'],
        'department_council' => const ['at_scientific_committee', 'returned', 'withdrawn'],
        'at_scientific_committee' => const ['report_received', 'withdrawn'],
        'report_received' => const ['department_council_2'],
        'department_council_2' => const ['faculty_council'],
        'faculty_council' => const ['university_council'],
        'university_council' => const ['granted', 'not_qualified'],
        'returned' => const ['preparing'],
        _ => const [],
      };
}

class GoPerfReport {
  const GoPerfReport({required this.id, this.name = '', this.year = 0, this.status = '', this.interim1, this.interim2, this.gradeAr, this.daysLeft});

  factory GoPerfReport.fromJson(Map<String, dynamic> j) => GoPerfReport(
        id: asInt(j['id']),
        name: asStr(j['name']),
        year: asInt(j['year']),
        status: asStr(j['status']),
        interim1: asStrOrNull(j['interim_1']),
        interim2: asStrOrNull(j['interim_2']),
        gradeAr: asStrOrNull(j['grade_ar']),
        daysLeft: j['grievance_days_left'] == null ? null : asInt(j['grievance_days_left']),
      );

  final int id, year;
  final String name, status;
  final String? interim1, interim2, gradeAr;
  final int? daysLeft;

  /// The actions of the head (`interim`, `final`, `notify`, `close`) and of the employee (`grievance`).
  List<String> actions({required bool own}) => own
      ? [if (status == 'notified') 'grievance']
      : switch (status) {
          'draft' || 'interim_1' => const ['interim'],
          'interim_2' => const ['final'],
          'final_approved' => const ['notify'],
          'notified' || 'grievance_decided' => const ['close'],
          'grievance_open' => const ['grievance_decide'],
          _ => const [],
        };
}

class GoAttendanceSheet {
  const GoAttendanceSheet({this.month = '', this.status = '', this.exceptions = const [], this.members = const [], this.leaves = const [], this.reopenReason});

  factory GoAttendanceSheet.fromJson(Map<String, dynamic> j) => GoAttendanceSheet(
        month: asStr(j['month']),
        status: asStr(j['status']),
        exceptions: [for (final e in asMapList(j['exceptions'])) (userId: asInt(e['user_id']), day: asStr(e['day']), note: asStr(e['note']))],
        members: [for (final m in asMapList(j['members'])) (userId: asInt(m['user_id']), name: asStr(m['name']))],
        leaves: [for (final l in asMapList(j['leaves'])) (name: asStr(l['name']), type: asStr(l['type_ar']), from: asStr(l['starts_on']), to: asStr(l['ends_on']))],
        reopenReason: asStrOrNull(j['reopen_reason']),
      );

  final String month, status;
  final String? reopenReason;
  final List<({int userId, String day, String note})> exceptions;
  final List<({int userId, String name})> members;
  final List<({String name, String type, String from, String to})> leaves;

  String nameOf(int uid) => members.where((m) => m.userId == uid).map((m) => m.name).firstOrNull ?? '$uid';
}
