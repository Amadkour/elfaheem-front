// lib/features/org/govorg/go_hr_models.dart — gov-org Phase 8 payloads, B1 Staff Services (D-2620 – D-2629).
// Back: features/org/govorg/staff/service.py (my_home, leave_cards, leave_json, registry, career_road, board, radar).
library;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

/// The top strip of «خدماتي الوظيفية»: the rank (or job title) and the status.
class GoHrStrip {
  const GoHrStrip({this.rankAr = '', this.status = '', this.statusAr = '', this.category = ''});

  factory GoHrStrip.fromJson(Map<String, dynamic> j) => GoHrStrip(
        rankAr: asStr(j['rank_ar']),
        status: asStr(j['status']),
        statusAr: asStr(j['status_ar']),
        category: asStr(j['category']),
      );

  final String rankAr, status, statusAr, category;
}

class GoHrTile {
  const GoHrTile({required this.key, required this.label, this.count});

  factory GoHrTile.fromJson(Map<String, dynamic> j) =>
      GoHrTile(key: asStr(j['key']), label: asStr(j['label_ar']), count: j['count'] == null ? null : asInt(j['count']));

  final String key, label;
  final int? count;
}

/// A leave record (approved, running, overstayed, …).
class GoLeave {
  const GoLeave({required this.id, this.typeKey = '', this.typeAr = '', this.startsOn = '', this.endsOn = '', this.days = 0, this.returnOn, this.status = '', this.substitute, this.name});

  factory GoLeave.fromJson(Map<String, dynamic> j) => GoLeave(
        id: asInt(j['id']),
        typeKey: asStr(j['type_key']),
        typeAr: asStr(j['type_ar']),
        startsOn: asStr(j['starts_on']),
        endsOn: asStr(j['ends_on']),
        days: asDouble(j['days']),
        returnOn: asStrOrNull(j['return_on']),
        status: asStr(j['status']),
        substitute: asStrOrNull(j['substitute']),
        name: asStrOrNull(j['name']),
      );

  final int id;
  final String typeKey, typeAr, startsOn, endsOn, status;
  final double days;
  final String? returnOn, substitute, name;
}

class GoHrHome {
  const GoHrHome({this.strip, this.tiles = const [], this.leaves = const [], this.isHr = false, this.empty});

  factory GoHrHome.fromJson(Map<String, dynamic> j) => GoHrHome(
        strip: j['record'] is Map ? GoHrStrip.fromJson(asMap(j['record'])) : null,
        tiles: [for (final t in asMapList(j['tiles'])) GoHrTile.fromJson(t)],
        leaves: [for (final l in asMapList(j['leaves'])) GoLeave.fromJson(l)],
        isHr: asBool(j['is_hr']),
        empty: asStrOrNull(j['empty_ar']),
      );

  /// null: the caller has no service file yet.
  final GoHrStrip? strip;
  final List<GoHrTile> tiles;
  final List<GoLeave> leaves;
  final bool isHr;
  final String? empty;
}

/// One leave type card of the wizard: the balance, the one-line rule, or disabled with the reason and the date.
class GoLeaveCard {
  const GoLeaveCard({required this.key, required this.name, this.unit = 'day', this.rule, this.available = true, this.reason, this.opensOn, this.left, this.total, this.line, this.substituteRequired = false, this.offer});

  factory GoLeaveCard.fromJson(Map<String, dynamic> j) {
    final b = j['balance'] is Map ? asMap(j['balance']) : null;
    return GoLeaveCard(
      key: asStr(j['key']),
      name: asStr(j['name_ar']),
      unit: asStr(j['unit'], 'day'),
      rule: asStrOrNull(j['rule']),
      available: j['available'] != false,
      reason: asStrOrNull(j['reason_ar']),
      opensOn: asStrOrNull(j['opens_on']),
      left: b == null ? null : asDouble(b['left']),
      total: b == null ? null : asDouble(b['entitled']) + asDouble(b['carried']),
      line: asStrOrNull(j['line_ar']),
      substituteRequired: asBool(j['substitute_required']),
      offer: asStrOrNull(j['offer']),
    );
  }

  final String key, name, unit;
  final String? rule, reason, opensOn, line, offer;
  final bool available, substituteRequired;
  final double? left, total;
}

class GoLeaveCards {
  const GoLeaveCards({this.strip = const GoHrStrip(), this.cards = const []});

  factory GoLeaveCards.fromJson(Map<String, dynamic> j) => GoLeaveCards(
        strip: GoHrStrip.fromJson(asMap(j['record'])),
        cards: [for (final c in asMapList(j['cards'])) GoLeaveCard.fromJson(c)],
      );

  final GoHrStrip strip;
  final List<GoLeaveCard> cards;
}

/// The answer of `POST /hr/leaves/check`.
class GoLeaveCheck {
  const GoLeaveCheck({this.days = 0, this.returnOn = '', this.warnings = const []});

  factory GoLeaveCheck.fromJson(Map<String, dynamic> j) => GoLeaveCheck(
        days: asDouble(j['days']),
        returnOn: asStr(j['return_on']),
        warnings: [
          for (final w in (j['warnings'] is List ? j['warnings'] as List : const []))
            w is Map ? asStr(w['text_ar'] ?? w['message']) : '$w',
        ],
      );

  final double days;
  final String returnOn;
  final List<String> warnings;
}

/// A row of the staff registry.
class GoStaffRow {
  const GoStaffRow({required this.id, required this.userId, this.name = '', this.category = '', this.rankAr, this.status = '', this.statusAr = ''});

  factory GoStaffRow.fromJson(Map<String, dynamic> j) => GoStaffRow(
        id: asInt(j['id']),
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        category: asStr(j['category']),
        rankAr: asStrOrNull(j['rank_ar']),
        status: asStr(j['status']),
        statusAr: asStr(j['status_ar']),
      );

  final int id, userId;
  final String name, category, status, statusAr;
  final String? rankAr;
}

/// A DeadlineItem of the radar or an upcoming rung of the Career Road.
class GoDeadline {
  const GoDeadline({required this.id, this.name = '', this.kind = '', this.kindAr = '', this.dueOn = '', this.status = ''});

  factory GoDeadline.fromJson(Map<String, dynamic> j) => GoDeadline(
        id: asInt(j['id']),
        name: asStr(j['name']),
        kind: asStr(j['kind']),
        kindAr: asStr(j['kind_ar']),
        dueOn: asStr(j['due_on']),
        status: asStr(j['status']),
      );

  final int id;
  final String name, kind, kindAr, dueOn, status;
}

/// A past rung of the Career Road: a valid CareerDecision.
class GoRung {
  const GoRung({this.kind = '', this.kindAr = '', this.number = '', this.issuedOn = ''});

  factory GoRung.fromJson(Map<String, dynamic> j) => GoRung(
        kind: asStr(j['kind']),
        kindAr: asStr(j['kind_ar'], asStr(j['kind'])),
        number: asStr(j['number']),
        issuedOn: asStr(j['issued_on']),
      );

  final String kind, kindAr, number, issuedOn;
}

class GoCareerRoad {
  const GoCareerRoad({this.name = '', this.rankAr, this.past = const [], this.upcoming = const []});

  factory GoCareerRoad.fromJson(Map<String, dynamic> j) {
    final r = j['record'] is Map ? asMap(j['record']) : const <String, dynamic>{};
    return GoCareerRoad(
      name: asStr(r['name']),
      rankAr: asStrOrNull(r['rank_ar']),
      past: [for (final x in asMapList(j['past'])) GoRung.fromJson(x)],
      upcoming: [for (final x in asMapList(j['upcoming'])) GoDeadline.fromJson(x)],
    );
  }

  final String name;
  final String? rankAr;
  final List<GoRung> past;
  final List<GoDeadline> upcoming;
}

/// «ملفات لدى الجامعة»: an external referral waiting for the university's decision.
class GoExtFile {
  const GoExtFile({required this.itemId, this.number = '', this.title = '', this.person, this.target, this.sentOn = '', this.days = 0, this.followupDue, this.followups = 0});

  factory GoExtFile.fromJson(Map<String, dynamic> j) => GoExtFile(
        itemId: asInt(j['item_id']),
        number: asStr(j['number']),
        title: asStr(j['title']),
        person: asStrOrNull(j['person']),
        target: asStrOrNull(j['target']),
        sentOn: asStr(j['sent_on']),
        days: asInt(j['days']),
        followupDue: asStrOrNull(j['followup_due']),
        followups: j['followups'] is List ? (j['followups'] as List).length : 0,
      );

  final int itemId, days, followups;
  final String number, title, sentOn;
  final String? person, target, followupDue;
}
