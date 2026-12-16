// lib/features/org/govorg/go_prw_models.dart — the gov-org Phase 9 payloads (B3: warehouses, custody, stocktakes,
// needs and procurement cases; D-2640 – D-2646). Shapes: back `features/org/govorg/api/govorg_prw_router.py` and
// FLUTTER_API_CHANGES.md (Phase 9). Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart' show GovChipCategory;

import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _intOrNull(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
List<int> _ints(Object? v) => [for (final x in (v is List ? v : const [])) ?_intOrNull(x)];

/// A quantity without a needless ".0".
String pwQty(double q) => q == q.roundToDouble() ? '${q.toInt()}' : '$q';

/// The chip category of a voucher, custody record, stocktake, case or need-line status.
GovChipCategory pwChip(String s) => switch (s) {
      'active' || 'approved' || 'issued' || 'posted' || 'acknowledged' || 'closed' || 'completed' || 'from_stock' || 'received' || 'in_custody' =>
        GovChipCategory.positive,
      'rejected' || 'cancelled' || 'declined' || 'reversed' || 'dropped' || 'written_off' || 'disposed' || 'missing' || 'closed_rejected' =>
        GovChipCategory.negative,
      'submitted' || 'unit_approved' || 'pending_ack' || 'counting' || 'review' || 'provisional' || 'decided' || 'sourcing' || 'awarded' || 'ordered' || 'receiving' =>
        GovChipCategory.withUnit,
      'on_hold' || 'closing' || 'ready' || 'to_purchase' || 'in_plan' || 'in_case' || 'scrap_proposed' => GovChipCategory.withOther,
      'draft' || 'planned' || 'pending_stock_check' || 'stock_cleared' || 'budget_confirmed' || 'method_approved' => GovChipCategory.waitingApplicant,
      _ => GovChipCategory.inactive,
    };

// ═════ home ═════

class PwTile {
  const PwTile({required this.key, this.label = '', this.count});

  final String key;
  final String label;
  final int? count;

  factory PwTile.fromJson(Map<String, dynamic> j) => PwTile(key: asStr(j['key']), label: asStr(j['label_ar']), count: _intOrNull(j['count']));
}

class PwHome {
  const PwHome({this.big = const [], this.small = const [], this.today = const [], this.emptyText, this.head = false, this.storekeeper = false});

  final List<PwTile> big;
  final List<PwTile> small;
  final List<(String, String)> today;
  final String? emptyText;
  final bool head;
  final bool storekeeper;

  factory PwHome.fromJson(Map<String, dynamic> j) {
    final r = asMap(j['roles']);
    return PwHome(
      big: [for (final t in asMapList(j['big'])) PwTile.fromJson(t)],
      small: [for (final t in asMapList(j['small'])) PwTile.fromJson(t)],
      today: [for (final t in asMapList(j['today'])) (asStr(t['key']), asStr(t['text_ar']))],
      emptyText: asStrOrNull(j['empty_ar']),
      head: asBool(r['head']),
      storekeeper: asBool(r['storekeeper']),
    );
  }
}

// ═════ shelves ═════

class PwItemBox {
  const PwItemBox({required this.id, this.code = '', this.name = '', this.uom = '', this.cls = 'consumable', this.balance = 0, this.level = 'green', this.photo});

  final int id;
  final String code;
  final String name;
  final String uom;
  final String cls;
  final double balance;
  final String level;
  final String? photo;

  factory PwItemBox.fromJson(Map<String, dynamic> j) => PwItemBox(
        id: asInt(j['id']),
        code: asStr(j['code']),
        name: asStr(j['name']),
        uom: asStr(j['uom']),
        cls: asStr(j['cls'], 'consumable'),
        balance: asDouble(j['balance']),
        level: asStr(j['level'], 'green'),
        photo: asStrOrNull(j['photo']),
      );
}

class PwShelves {
  const PwShelves({this.warehouses = const [], this.warehouseId, this.rows = const [], this.emptyText});

  final List<(int, String)> warehouses;
  final int? warehouseId;
  final List<(String, List<PwItemBox>)> rows;
  final String? emptyText;

  factory PwShelves.fromJson(Map<String, dynamic> j) => PwShelves(
        warehouses: [for (final w in asMapList(j['warehouses'])) (asInt(w['id']), asStr(w['name']))],
        warehouseId: _intOrNull(j['warehouse_id']),
        rows: [
          for (final r in asMapList(j['rows'])) (asStr(asMap(r['shelf'])['label']), [for (final i in asMapList(r['items'])) PwItemBox.fromJson(i)]),
        ],
        emptyText: asStrOrNull(j['empty_ar']),
      );
}

// ═════ issue ═════

class PwIssueLine {
  const PwIssueLine({required this.catalogId, this.name = '', this.uom = '', this.qty = 0, this.issued = 0, this.available});

  final int catalogId;
  final String name;
  final String uom;
  final double qty;
  final double issued;
  final double? available;

  double get remaining => qty - issued;

  factory PwIssueLine.fromJson(Map<String, dynamic> j) => PwIssueLine(
        catalogId: asInt(j['catalog_id']),
        name: asStr(j['name']),
        uom: asStr(j['uom']),
        qty: asDouble(j['qty']),
        issued: asDouble(j['issued']),
        available: j['available'] == null ? null : asDouble(j['available']),
      );
}

class PwIssue {
  const PwIssue({required this.id, this.status = 'submitted', this.number, this.lines = const [], this.custodian, this.space, this.sentence = '', this.requester});

  final int id;
  final String status;
  final String? number;
  final List<PwIssueLine> lines;
  final String? custodian;
  final String? space;
  final String sentence;
  final String? requester;

  factory PwIssue.fromJson(Map<String, dynamic> j) => PwIssue(
        id: asInt(j['id']),
        status: asStr(j['status'], 'submitted'),
        number: asStrOrNull(j['number']),
        lines: [for (final l in asMapList(j['lines'])) PwIssueLine.fromJson(l)],
        custodian: asStrOrNull(asMap(j['custodian'])['name']),
        space: asStrOrNull(asMap(j['space'])['name']),
        sentence: asStr(j['sentence']),
        requester: asStrOrNull(j['requester']),
      );
}

// ═════ custody ═════

class PwCustody {
  const PwCustody({
    required this.id,
    this.kind = 'personal',
    this.status = 'active',
    this.qty = 1,
    this.person,
    this.itemName = '',
    this.uom = '',
    this.assetId,
    this.tag,
    this.serial,
    this.photo,
    this.position,
    this.condition,
    this.space,
    this.spaceId,
    this.canAck = false,
    this.mine = false,
  });

  final int id;
  final String kind;
  final String status;
  final double qty;
  final String? person;
  final String itemName;
  final String uom;
  final int? assetId;
  final String? tag;
  final String? serial;
  final String? photo;
  final String? position;
  final String? condition;
  final String? space;
  final int? spaceId;
  final bool canAck;
  final bool mine;

  factory PwCustody.fromJson(Map<String, dynamic> j) {
    final a = asMap(j['asset']);
    final i = asMap(j['item']);
    final s = asMap(j['space']);
    return PwCustody(
      id: asInt(j['id']),
      kind: asStr(j['kind'], 'personal'),
      status: asStr(j['status'], 'active'),
      qty: asDouble(j['qty'], 1),
      person: asStrOrNull(asMap(j['person'])['name']),
      itemName: asStr(i['name']),
      uom: asStr(i['uom']),
      assetId: _intOrNull(a['id']),
      tag: asStrOrNull(a['tag']),
      serial: asStrOrNull(a['serial']),
      photo: asStrOrNull(a['photo']),
      position: asStrOrNull(a['position']),
      condition: asStrOrNull(a['condition']),
      space: asStrOrNull(s['name']),
      spaceId: _intOrNull(s['id']),
      canAck: asBool(j['can_ack']),
      mine: asBool(j['mine']),
    );
  }
}

class PwCustodyGroup {
  const PwCustodyGroup({this.title = '', this.spaceId, this.items = const []});

  final String title;
  final int? spaceId;
  final List<PwCustody> items;
}

class PwMyCustody {
  const PwMyCustody({this.groups = const [], this.pending = 0, this.mySpaces = const []});

  final List<PwCustodyGroup> groups;
  final int pending;
  final List<(int, String)> mySpaces;

  factory PwMyCustody.fromJson(Map<String, dynamic> j) => PwMyCustody(
        groups: [
          for (final g in asMapList(j['groups']))
            PwCustodyGroup(
              title: asStr(asMap(g['space'])['name']),
              spaceId: _intOrNull(asMap(g['space'])['id']),
              items: [for (final r in asMapList(g['items'])) PwCustody.fromJson(r)],
            ),
        ],
        pending: asInt(j['pending']),
        mySpaces: [for (final s in asMapList(j['my_spaces'])) (asInt(s['id']), asStr(s['name']))],
      );
}

/// «العهد» by people / places: groups of records; the pending tab is a flat list.
class PwCustodyList {
  const PwCustodyList({this.groups = const [], this.rows = const []});

  final List<PwCustodyGroup> groups;
  final List<PwCustody> rows;

  factory PwCustodyList.fromJson(Map<String, dynamic> j) => PwCustodyList(
        groups: [
          for (final g in asMapList(j['groups'])) PwCustodyGroup(title: asStr(g['name']), items: [for (final r in asMapList(g['rows'])) PwCustody.fromJson(r)]),
        ],
        rows: [for (final r in asMapList(j['rows'])) if (r.containsKey('kind')) PwCustody.fromJson(r)],
      );
}

// ═════ assets ═════

class PwAsset {
  const PwAsset({
    required this.id,
    this.tag = '',
    this.name = '',
    this.status = 'in_stock',
    this.statusText = '',
    this.custodian,
    this.space,
    this.serial,
    this.warrantyEnd,
    this.warrantyDays,
    this.maintenance = const [],
    this.custody = const [],
    this.qr = '',
  });

  final int id;
  final String tag;
  final String name;
  final String status;
  final String statusText;
  final String? custodian;
  final String? space;
  final String? serial;
  final String? warrantyEnd;
  final int? warrantyDays;
  final List<(String, String)> maintenance;
  final List<(String, String)> custody;
  final String qr;

  factory PwAsset.fromJson(Map<String, dynamic> j) => PwAsset(
        id: asInt(j['id']),
        tag: asStr(j['tag']),
        name: asStr(asMap(j['item'])['name']),
        status: asStr(j['status'], 'in_stock'),
        statusText: asStr(j['status_ar']),
        custodian: asStrOrNull(asMap(j['custodian'])['name']),
        space: asStrOrNull(asMap(j['space'])['name']),
        serial: asStrOrNull(j['serial']),
        warrantyEnd: asStrOrNull(j['warranty_end']),
        warrantyDays: _intOrNull(j['warranty_days']),
        maintenance: [for (final m in asMapList(j['maintenance'])) (asStr(m['sector']), asStr(m['status']))],
        custody: [for (final c in asMapList(j['custody_history'])) (asStr(c['person']), asStr(c['status']))],
        qr: asStr(j['qr']),
      );
}

/// The signed-out QR card: name, tag, faculty and the fault button only (PRW-AC13).
class PwPublicAsset {
  const PwPublicAsset({this.org = '', this.tag = '', this.name = '', this.spaceToken});

  final String org;
  final String tag;
  final String name;
  final String? spaceToken;

  factory PwPublicAsset.fromJson(Map<String, dynamic> j) => PwPublicAsset(
        org: asStr(asMap(j['org'])['name_ar']),
        tag: asStr(asMap(j['asset'])['tag']),
        name: asStr(asMap(j['asset'])['name']),
        spaceToken: asStrOrNull(asMap(j['fault'])['space_token']),
      );
}

/// `/gov/asset/<org>/<token>` (with or without the `/app` base) → (org id, token).
(int, String)? goAssetLinkFromRoute(String? name) {
  final u = Uri.tryParse(name ?? '');
  if (u == null) return null;
  var p = u.path;
  if (p.startsWith('/app/')) p = p.substring(4);
  final m = RegExp(r'^/gov/asset/(\d+)/([A-Za-z0-9_-]{6,32})/?$').firstMatch(p);
  if (m == null) return null;
  return (int.parse(m.group(1)!), m.group(2)!);
}

// ═════ stocktake ═════

class PwCountLine {
  const PwCountLine({required this.key, this.name = '', this.book = 0, this.counted, this.variance = 0, this.kind});

  final String key;
  final String name;
  final double book;
  final double? counted;
  final double variance;
  final String? kind;

  factory PwCountLine.fromJson(Map<String, dynamic> j) => PwCountLine(
        key: asStr(j['key']),
        name: asStr(j['name']),
        book: asDouble(j['book']),
        counted: j['counted'] == null ? null : asDouble(j['counted']),
        variance: asDouble(j['variance']),
        kind: asStrOrNull(j['kind']),
      );
}

class PwStocktake {
  const PwStocktake({required this.id, this.type = 'periodic', this.status = 'planned', this.lines = const [], this.done = 0, this.total = 0});

  final int id;
  final String type;
  final String status;
  final List<PwCountLine> lines;
  final int done;
  final int total;

  factory PwStocktake.fromJson(Map<String, dynamic> j) {
    final p = asMap(j['progress']);
    return PwStocktake(
      id: asInt(j['id']),
      type: asStr(j['type'], 'periodic'),
      status: asStr(j['status'], 'planned'),
      lines: [for (final l in asMapList(j['lines'])) PwCountLine.fromJson(l)],
      done: asInt(p['done']),
      total: asInt(p['total']),
    );
  }
}

// ═════ needs basket and cases ═════

class PwBasketLine {
  const PwBasketLine({required this.key, this.name = '', this.uom = '', this.total = 0, this.units = const [], this.urgent = false, this.commonUse = false, this.lineIds = const []});

  final String key;
  final String name;
  final String uom;
  final double total;
  final List<(String, double)> units;
  final bool urgent;
  final bool commonUse;
  final List<int> lineIds;

  factory PwBasketLine.fromJson(Map<String, dynamic> j) => PwBasketLine(
        key: asStr(j['key']),
        name: asStr(j['name']),
        uom: asStr(j['uom']),
        total: asDouble(j['total']),
        units: [for (final u in asMapList(j['units'])) (asStr(u['name']), asDouble(u['qty']))],
        urgent: asBool(j['urgent']),
        commonUse: asBool(j['common_use']),
        lineIds: _ints(j['line_ids']),
      );
}

class PwMethod {
  const PwMethod({required this.method, this.name = '', this.level = 'head', this.justification = false});

  final String method;
  final String name;
  final String level;
  final bool justification;

  factory PwMethod.fromJson(Map<String, dynamic> j) =>
      PwMethod(method: asStr(j['method']), name: asStr(j['name_ar']), level: asStr(j['level'], 'head'), justification: asBool(j['justification']));
}

class PwOffer {
  const PwOffer({required this.id, this.supplier = '', this.total = 0, this.preferred = false, this.egyptian = false});

  final int id;
  final String supplier;
  final double total;
  final bool preferred;
  final bool egyptian;

  factory PwOffer.fromJson(Map<String, dynamic> j) =>
      PwOffer(id: asInt(j['id']), supplier: asStr(j['supplier']), total: asDouble(j['total']), preferred: asBool(j['preferred']), egyptian: asBool(j['egyptian']));
}

class PwCase {
  const PwCase({
    required this.id,
    this.subject = '',
    this.estimate = 0,
    this.status = 'draft',
    this.statusText = '',
    this.method,
    this.steps = const [],
    this.blocked,
    this.budgetLight = 'red',
    this.methods = const [],
    this.mofRep = false,
    this.stateCouncil = false,
    this.offers = const [],
    this.lowestId,
    this.commitment,
  });

  final int id;
  final String subject;
  final double estimate;
  final String status;
  final String statusText;
  final String? method;
  final List<(String, bool, bool)> steps;
  final String? blocked;
  final String budgetLight;
  final List<PwMethod> methods;
  final bool mofRep;
  final bool stateCouncil;
  final List<PwOffer> offers;
  final int? lowestId;
  final String? commitment;

  factory PwCase.fromJson(Map<String, dynamic> j) {
    final adv = asMap(j['advisor']);
    final com = asMap(adv['committees']);
    return PwCase(
      id: asInt(j['id']),
      subject: asStr(j['subject']),
      estimate: asDouble(j['estimate']),
      status: asStr(j['status'], 'draft'),
      statusText: asStr(j['status_ar']),
      method: asStrOrNull(j['method_ar']),
      steps: [for (final s in asMapList(j['steps'])) (asStr(s['label_ar']), asBool(s['done']), asBool(s['current']))],
      blocked: asStrOrNull(j['blocked_ar']),
      budgetLight: asStr(j['budget_light'], 'red'),
      methods: [for (final m in asMapList(adv['methods'])) PwMethod.fromJson(m)],
      mofRep: asBool(com['mof_rep']),
      stateCouncil: asBool(com['state_council']),
      offers: [for (final o in asMapList(j['offers'])) PwOffer.fromJson(o)],
      lowestId: _intOrNull(j['lowest_id']),
      commitment: asStrOrNull(j['commitment_no']),
    );
  }
}

class PwCaseRow {
  const PwCaseRow({required this.id, this.subject = '', this.status = '', this.statusText = '', this.estimate = 0});

  final int id;
  final String subject;
  final String status;
  final String statusText;
  final double estimate;

  factory PwCaseRow.fromJson(Map<String, dynamic> j) =>
      PwCaseRow(id: asInt(j['id']), subject: asStr(j['subject']), status: asStr(j['status']), statusText: asStr(j['status_ar']), estimate: asDouble(j['estimate']));
}

// ═════ receipts, disposals, stagnant ═════

class PwReceipt {
  const PwReceipt({required this.id, this.status = 'provisional', this.source = 'supply_order', this.lines = const [], this.withdrawBy});

  final int id;
  final String status;
  final String source;
  final List<(String, double, double?)> lines;
  final String? withdrawBy;

  factory PwReceipt.fromJson(Map<String, dynamic> j) => PwReceipt(
        id: asInt(j['id']),
        status: asStr(j['status'], 'provisional'),
        source: asStr(j['source'], 'supply_order'),
        lines: [for (final l in asMapList(j['lines'])) (asStr(l['name']), asDouble(l['delivered']), l['accepted'] == null ? null : asDouble(l['accepted']))],
        withdrawBy: asStrOrNull(asMap(j['rejection'])['withdraw_by']),
      );
}

class PwDisposal {
  const PwDisposal({required this.id, this.status = 'proposed', this.cls = 'scrap', this.tags = const []});

  final int id;
  final String status;
  final String cls;
  final List<String> tags;

  factory PwDisposal.fromJson(Map<String, dynamic> j) => PwDisposal(
        id: asInt(j['id']),
        status: asStr(j['status'], 'proposed'),
        cls: asStr(j['cls'], 'scrap'),
        tags: [for (final a in asMapList(j['assets'])) asStr(a['tag'])],
      );
}

class PwStagnant {
  const PwStagnant({this.name = '', this.warehouse = '', this.qty = 0, this.uom = '', this.lastMove = ''});

  final String name;
  final String warehouse;
  final double qty;
  final String uom;
  final String lastMove;

  factory PwStagnant.fromJson(Map<String, dynamic> j) =>
      PwStagnant(name: asStr(j['name']), warehouse: asStr(j['warehouse']), qty: asDouble(j['qty']), uom: asStr(j['uom']), lastMove: asStr(j['last_move']));
}
