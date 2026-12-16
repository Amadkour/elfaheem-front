// lib/features/org/govorg/go_fin_models.dart — gov-org Phase 8 payloads, B2 Financial Affairs (D-2630 – D-2639).
// Back: features/org/govorg/finance/service.py (overview, jars, line_json, file_json, journey, advance_json,
// card_json, charge_json, my_dues, dean_page, rec_json). Every amount is «للمتابعة فقط — المرجع الرسمي GFMIS».
library;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

class GoFinTile {
  const GoFinTile({required this.key, required this.label, this.count = 0});

  factory GoFinTile.fromJson(Map<String, dynamic> j) => GoFinTile(key: asStr(j['key']), label: asStr(j['label_ar']), count: asInt(j['count']));

  final String key, label;
  final int count;
}

class GoFinOverview {
  const GoFinOverview({this.tiles = const [], this.empty, this.yearLabel, this.desks = const [], this.isHead = false, this.note = ''});

  factory GoFinOverview.fromJson(Map<String, dynamic> j) => GoFinOverview(
        tiles: [for (final t in asMapList(j['tiles'])) GoFinTile.fromJson(t)],
        empty: asStrOrNull(j['empty_ar']),
        yearLabel: j['fiscal_year'] is Map ? asStrOrNull(asMap(j['fiscal_year'])['label']) : null,
        desks: [for (final d in (j['desks'] is List ? j['desks'] as List : const [])) '$d'],
        isHead: asBool(j['is_head']),
        note: asStr(j['note_ar']),
      );

  final List<GoFinTile> tiles;
  final String? empty, yearLabel;
  final List<String> desks;
  final bool isHead;
  final String note;
}

/// A BudgetLine with its four layers (FIN-R18) and the light colour.
class GoFinLine {
  const GoFinLine({required this.id, this.chapter = 0, this.code, this.name = '', this.control = 'warn', this.allocated = 0, this.reserved = 0, this.committed = 0, this.spent = 0, this.available = 0, this.color = 'green'});

  factory GoFinLine.fromJson(Map<String, dynamic> j) => GoFinLine(
        id: asInt(j['id']),
        chapter: asInt(j['chapter']),
        code: asStrOrNull(j['code']),
        name: asStr(j['name_ar']),
        control: asStr(j['control'], 'warn'),
        allocated: asDouble(j['allocated']),
        reserved: asDouble(j['reserved']),
        committed: asDouble(j['committed']),
        spent: asDouble(j['spent']),
        available: asDouble(j['available']),
        color: asStr(j['color'], 'green'),
      );

  final int id, chapter;
  final String? code;
  final String name, control, color;
  final double allocated, reserved, committed, spent, available;
}

/// One chapter jar («أبواب الموازنة»).
class GoJar {
  const GoJar({required this.chapter, this.name = '', this.allocated = 0, this.reserved = 0, this.committed = 0, this.spent = 0, this.available = 0, this.lines = const []});

  factory GoJar.fromJson(Map<String, dynamic> j) => GoJar(
        chapter: asInt(j['chapter']),
        name: asStr(j['name_ar']),
        allocated: asDouble(j['allocated']),
        reserved: asDouble(j['reserved']),
        committed: asDouble(j['committed']),
        spent: asDouble(j['spent']),
        available: asDouble(j['available']),
        lines: [for (final l in asMapList(j['lines'])) GoFinLine.fromJson(l)],
      );

  final int chapter;
  final String name;
  final double allocated, reserved, committed, spent, available;
  final List<GoFinLine> lines;
}

class GoJars {
  const GoJars({this.yearLabel, this.jars = const [], this.banner, this.yearEndDays, this.note = ''});

  factory GoJars.fromJson(Map<String, dynamic> j) => GoJars(
        yearLabel: j['fiscal_year'] is Map ? asStrOrNull(asMap(j['fiscal_year'])['label']) : null,
        jars: [for (final x in asMapList(j['jars'])) GoJar.fromJson(x)],
        banner: asStrOrNull(j['reconcile_banner_ar']),
        yearEndDays: j['year_end_days'] == null ? null : asInt(j['year_end_days']),
        note: asStr(j['note_ar']),
      );

  final String? yearLabel, banner;
  final List<GoJar> jars;
  final int? yearEndDays;
  final String note;
}

/// A SpendFile on its journey (FIN-R3, R7 – R9, R19, R22).
class GoSpendFile {
  const GoSpendFile({required this.id, this.title = '', this.status = '', this.statusAr = '', this.estimate = 0, this.actual, this.reserved = 0, this.committed = 0, this.spent = 0, this.daysWaiting = 0, this.holder, this.routeTo, this.clockDays, this.clockColor, this.preparer, this.returns = const [], this.actions = const [], this.official});

  factory GoSpendFile.fromJson(Map<String, dynamic> j) {
    final clock = j['clock'] is Map ? asMap(j['clock']) : null;
    final refs = asMap(j['refs']);
    return GoSpendFile(
      id: asInt(j['id']),
      title: asStr(j['title']),
      status: asStr(j['status']),
      statusAr: asStr(j['status_ar']),
      estimate: asDouble(j['estimate']),
      actual: j['actual'] == null ? null : asDouble(j['actual']),
      reserved: asDouble(j['reserved']),
      committed: asDouble(j['committed']),
      spent: asDouble(j['spent']),
      daysWaiting: asInt(j['days_waiting']),
      holder: asStrOrNull(j['holder_ar']),
      routeTo: asStrOrNull(j['route_to']),
      clockDays: clock == null ? null : asInt(clock['days']),
      clockColor: clock == null ? null : asStr(clock['color']),
      preparer: asStrOrNull(j['preparer']),
      returns: [for (final r in asMapList(j['returns'])) asStr(r['reason'])],
      actions: [for (final a in (j['actions'] is List ? j['actions'] as List : const [])) '$a'],
      official: asStrOrNull(refs['official']),
    );
  }

  final int id, daysWaiting;
  final String title, status, statusAr;
  final double estimate, reserved, committed, spent;
  final double? actual;
  final String? holder, routeTo, clockColor, preparer, official;
  final int? clockDays;
  final List<String> returns, actions;

  bool get atUniversity => routeTo == 'university';
}

class GoJourneyColumn {
  const GoJourneyColumn({required this.key, this.label = '', this.count = 0, this.oldestDays = 0, this.files = const []});

  factory GoJourneyColumn.fromJson(Map<String, dynamic> j) => GoJourneyColumn(
        key: asStr(j['key']),
        label: asStr(j['label_ar']),
        count: asInt(j['count']),
        oldestDays: asInt(j['oldest_days']),
        files: [for (final f in asMapList(j['files'])) GoSpendFile.fromJson(f)],
      );

  final String key, label;
  final int count, oldestDays;
  final List<GoSpendFile> files;
}

class GoJourney {
  const GoJourney({this.columns = const [], this.checklist = const []});

  factory GoJourney.fromJson(Map<String, dynamic> j) => GoJourney(
        columns: [for (final c in asMapList(j['columns'])) GoJourneyColumn.fromJson(c)],
        checklist: [for (final c in asMapList(j['checklist'])) (reason: asStr(c['reason']), count: asInt(c['count']))],
      );

  final List<GoJourneyColumn> columns;

  /// The most common return reasons (FIN-AC6): what to check before sending.
  final List<({String reason, int count})> checklist;
}

class GoAdvance {
  const GoAdvance({required this.id, this.holder = '', this.amount = 0, this.purpose = '', this.status = '', this.statusAr = '', this.dueOn, this.daysLeft, this.remaining = 0, this.overdueNotice});

  factory GoAdvance.fromJson(Map<String, dynamic> j) => GoAdvance(
        id: asInt(j['id']),
        holder: asStr(j['holder']),
        amount: asDouble(j['amount']),
        purpose: asStr(j['purpose']),
        status: asStr(j['status']),
        statusAr: asStr(j['status_ar']),
        dueOn: asStrOrNull(j['due_on']),
        daysLeft: j['days_left'] == null ? null : asInt(j['days_left']),
        remaining: asDouble(j['remaining']),
        overdueNotice: asStrOrNull(j['overdue_notice_ar']),
      );

  final int id;
  final String holder, purpose, status, statusAr;
  final double amount, remaining;
  final String? dueOn, overdueNotice;
  final int? daysLeft;
}

class GoCharge {
  const GoCharge({required this.id, this.name = '', this.amount = 0, this.paid = 0, this.refunded = 0, this.remaining = 0, this.status = '', this.statusAr = '', this.instalments = const []});

  factory GoCharge.fromJson(Map<String, dynamic> j) {
    final plan = j['plan'] is Map ? asMap(j['plan']) : const <String, dynamic>{};
    return GoCharge(
      id: asInt(j['id']),
      name: asStr(j['name_ar']),
      amount: asDouble(j['amount']),
      paid: asDouble(j['paid']),
      refunded: asDouble(j['refunded']),
      remaining: asDouble(j['remaining']),
      status: asStr(j['status']),
      statusAr: asStr(j['status_ar']),
      instalments: [
        for (final i in asMapList(plan['instalments'])) (dueOn: asStr(i['due_on']), amount: asDouble(i['amount']), paid: asDouble(i['paid'])),
      ],
    );
  }

  final int id;
  final String name, status, statusAr;
  final double amount, paid, refunded, remaining;
  final List<({String dueOn, double amount, double paid})> instalments;
}

/// «مستحقاتي»: entitlements, advances, fees and the clearance state.
class GoDues {
  const GoDues({this.entitlements = const [], this.advances = const [], this.charges = const [], this.cleared = true, this.note = ''});

  factory GoDues.fromJson(Map<String, dynamic> j) => GoDues(
        entitlements: [
          for (final e in asMapList(j['entitlements'])) (card: asStr(e['card']), period: asStr(e['period']), net: asDouble(e['net']), status: asStr(e['status'])),
        ],
        advances: [for (final a in asMapList(j['advances'])) GoAdvance.fromJson(a)],
        charges: [for (final c in asMapList(j['charges'])) GoCharge.fromJson(c)],
        cleared: asStr(j['clearance'], 'cleared') == 'cleared',
        note: asStr(j['note_ar']),
      );

  final List<({String card, String period, double net, String status})> entitlements;
  final List<GoAdvance> advances;
  final List<GoCharge> charges;
  final bool cleared;
  final String note;
}

class GoRecon {
  const GoRecon({required this.id, this.on = '', this.status = '', this.reason, this.rows = const []});

  factory GoRecon.fromJson(Map<String, dynamic> j) => GoRecon(
        id: asInt(j['id']),
        on: asStr(j['on']),
        status: asStr(j['status']),
        reason: asStrOrNull(j['reason']),
        rows: [
          for (final r in asMapList(j['rows'])) (chapter: asInt(r['chapter']), official: asDouble(r['official']), platform: asDouble(r['platform']), drift: asDouble(r['drift']), note: asStr(r['note'])),
        ],
      );

  final int id;
  final String on, status;
  final String? reason;
  final List<({int chapter, double official, double platform, double drift, String note})> rows;

  bool get officialBalance => (reason ?? '').startsWith('official_balance:');
}

/// «صفحة العميد المالية».
class GoDeanMoney {
  const GoDeanMoney({this.income = 0, this.allocated = 0, this.committed = 0, this.spent = 0, this.sentences = const [], this.awaitingMe = const [], this.stuck = const [], this.overdue = const [], this.nearEmpty = const [], this.actions = const [], this.note = ''});

  factory GoDeanMoney.fromJson(Map<String, dynamic> j) {
    final f = asMap(j['flow']);
    return GoDeanMoney(
      income: asDouble(f['income']),
      allocated: asDouble(f['allocated']),
      committed: asDouble(f['committed']),
      spent: asDouble(f['spent']),
      sentences: [for (final s in (j['sentences'] is List ? j['sentences'] as List : const [])) '$s'],
      awaitingMe: [for (final x in asMapList(j['awaiting_me'])) GoSpendFile.fromJson(x)],
      stuck: [for (final x in asMapList(j['stuck'])) GoSpendFile.fromJson(x)],
      overdue: [for (final x in asMapList(j['overdue_advances'])) GoAdvance.fromJson(x)],
      nearEmpty: [for (final x in asMapList(j['near_empty'])) GoFinLine.fromJson(x)],
      actions: [for (final x in asMapList(j['official_balance_actions'])) GoRecon.fromJson(x)],
      note: asStr(j['note_ar']),
    );
  }

  final double income, allocated, committed, spent;
  final List<String> sentences;
  final List<GoSpendFile> awaitingMe, stuck;
  final List<GoAdvance> overdue;
  final List<GoFinLine> nearEmpty;
  final List<GoRecon> actions;
  final String note;
}

/// An amount as the pages print it: no trailing «.0», thousands grouped.
String goMoney(double v) {
  final neg = v < 0;
  final whole = v.abs().truncate();
  final frac = ((v.abs() - whole) * 100).round();
  final s = whole.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '${neg ? '-' : ''}$s${frac == 0 ? '' : '.${frac.toString().padLeft(2, '0')}'}';
}
