// lib/features/org/govorg/go_prw_more_models.dart — the Phase 9 payloads behind the screens added after the first
// pass (receive wizard, settings, KPIs, committee sessions, suppliers, case actions). Shapes: back
// `features/org/govorg/prw/{stock,procure}.py`. Every reader is tolerant: a missing key gives an empty value.
library;

import 'go_prw_models.dart' show PwReceipt;
import '../../admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

int? _i(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
List<int> _ids(Object? v) => [for (final x in (v is List ? v : const [])) ?_i(x)];

/// What the signed-in person may do in B3 (`GET /roles`).
class PwRoles {
  const PwRoles({this.head = false, this.procurement = false, this.procurementHead = false, this.finance = false, this.dean = false, this.storekeeper = false, this.controllers = const []});

  final bool head;
  final bool procurement;
  final bool procurementHead;
  final bool finance;
  final bool dean;
  final bool storekeeper;
  final List<(int, String)> controllers;

  factory PwRoles.fromJson(Map<String, dynamic> j) {
    final m = asMap(j['me']);
    return PwRoles(
      head: asBool(m['head']),
      procurement: asBool(m['procurement']),
      procurementHead: asBool(m['procurement_head']),
      finance: asBool(m['finance']),
      dean: asBool(m['dean']),
      storekeeper: asBool(m['storekeeper']),
      controllers: [for (final c in asMapList(j['controllers'])) (asInt(c['user_id']), asStr(c['name']))],
    );
  }
}

class PwItem {
  const PwItem({required this.id, this.code = '', this.name = '', this.uom = ''});

  final int id;
  final String code;
  final String name;
  final String uom;

  factory PwItem.fromJson(Map<String, dynamic> j) => PwItem(id: asInt(j['id']), code: asStr(j['code']), name: asStr(j['name']), uom: asStr(j['uom']));
}

/// An open supply order: what the supplier still owes (`qty - received`) per catalog item.
class PwOpenOrder {
  const PwOpenOrder({required this.id, this.caseId, this.supplier = '', this.lines = const []});

  final int id;
  final int? caseId;
  final String supplier;
  final List<(int, double)> lines;

  factory PwOpenOrder.fromJson(Map<String, dynamic> j) => PwOpenOrder(
        id: asInt(j['id']),
        caseId: _i(j['case_id']),
        supplier: asStr(j['supplier']),
        lines: [for (final l in asMapList(j['lines'])) (asInt(l['catalog_id']), asDouble(l['qty']) - asDouble(l['received']))],
      );
}

/// A receipt on the inspection queue, with what the decision step needs.
class PwReceiptDecision {
  const PwReceiptDecision({required this.id, this.status = 'provisional', this.orderId, this.chair, this.members = const [], this.lines = const [], this.inspectionDue});

  final int id;
  final String status;
  final int? orderId;
  final int? chair;
  final List<int> members;
  final List<PwDecisionLine> lines;
  final String? inspectionDue;

  bool get hasCommittee => chair != null;

  factory PwReceiptDecision.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['committee']);
    return PwReceiptDecision(
      id: asInt(j['id']),
      status: asStr(j['status'], 'provisional'),
      orderId: _i(j['order_id']),
      chair: _i(c['chair']),
      members: _ids(c['members']),
      lines: [for (final l in asMapList(j['lines'])) PwDecisionLine.fromJson(l)],
      inspectionDue: asStrOrNull(j['inspection_due']),
    );
  }
}

class PwDecisionLine {
  const PwDecisionLine({required this.catalogId, this.name = '', this.uom = '', this.delivered = 0});

  final int catalogId;
  final String name;
  final String uom;
  final double delivered;

  factory PwDecisionLine.fromJson(Map<String, dynamic> j) =>
      PwDecisionLine(catalogId: asInt(j['catalog_id']), name: asStr(j['name']), uom: asStr(j['uom']), delivered: asDouble(j['delivered']));
}

/// `GET /receipts`: the receipts plus the supply orders that can still be received.
class PwReceiptsData {
  const PwReceiptsData({this.receipts = const [], this.orders = const [], this.list = const []});

  final List<PwReceiptDecision> receipts;
  final List<PwOpenOrder> orders;

  /// The same receipts for the list cards.
  final List<PwReceipt> list;

  factory PwReceiptsData.fromJson(Map<String, dynamic> j) => PwReceiptsData(
        receipts: [for (final r in asMapList(j['receipts'])) PwReceiptDecision.fromJson(r)],
        orders: [for (final o in asMapList(j['open_orders'])) PwOpenOrder.fromJson(o)],
        list: [for (final r in asMapList(j['receipts'])) PwReceipt.fromJson(r)],
      );
}

class PwKpis {
  const PwKpis({this.fromStockPct, this.belowMin = 0, this.unacknowledged = 0, this.openLosses = 0, this.withoutPhoto = 0, this.stagnant = 0});

  final int? fromStockPct;
  final int belowMin;
  final int unacknowledged;
  final int openLosses;
  final int withoutPhoto;
  final int stagnant;

  factory PwKpis.fromJson(Map<String, dynamic> j) => PwKpis(
        fromStockPct: _i(j['needs_from_stock_pct']),
        belowMin: asInt(j['below_min']),
        unacknowledged: asInt(j['unacknowledged']),
        openLosses: asInt(j['open_losses']),
        withoutPhoto: asInt(j['assets_without_photo']),
        stagnant: asInt(j['stagnant']),
      );
}

/// The threshold keys in the order the screen shows them (back `rules.SEED_THRESHOLDS`).
const pwThresholdKeys = [
  'local_tender_max',
  'msme_restrict_max',
  'direct_head_goods',
  'direct_head_works',
  'direct_minister_goods',
  'direct_minister_works',
  'low_value_each',
  'low_value_year',
  'separate_committees_above',
  'mof_rep_above',
  'state_council_above',
  'invite_days',
];

class PwThresholdVersion {
  const PwThresholdVersion({required this.from, this.citation = '', this.values = const {}});

  final String from;
  final String citation;
  final Map<String, double> values;

  factory PwThresholdVersion.fromJson(Map<String, dynamic> j) => PwThresholdVersion(
        from: asStr(j['effective_from']),
        citation: asStr(j['citation']),
        values: {for (final e in asMap(j['values']).entries) e.key: asDouble(e.value)},
      );
}

class PwMatrixRow {
  const PwMatrixRow({required this.id, this.nature = 'goods', this.method = '', this.methodName = '', this.bandMin = 0, this.bandMax, this.approver = 'head', this.delegable = false, this.locked = false, this.citation = ''});

  final int id;
  final String nature;
  final String method;
  final String methodName;
  final double bandMin;
  final double? bandMax;
  final String approver;
  final bool delegable;
  final bool locked;
  final String citation;

  factory PwMatrixRow.fromJson(Map<String, dynamic> j) => PwMatrixRow(
        id: asInt(j['id']),
        nature: asStr(j['nature'], 'goods'),
        method: asStr(j['method']),
        methodName: asStr(j['method_ar']),
        bandMin: asDouble(j['band_min']),
        bandMax: j['band_max'] == null ? null : asDouble(j['band_max']),
        approver: asStr(j['approver'], 'head'),
        delegable: asBool(j['delegable']),
        locked: asBool(j['locked']),
        citation: asStr(j['citation']),
      );
}

class PwSettings {
  const PwSettings({this.versions = const [], this.inForce, this.matrix = const [], this.roles = const PwRoles()});

  final List<PwThresholdVersion> versions;
  final PwThresholdVersion? inForce;
  final List<PwMatrixRow> matrix;
  final PwRoles roles;
}

class PwSupplier {
  const PwSupplier({required this.id, this.name = '', this.taxNo, this.crNo, this.governorate, this.msme = false, this.local = false, this.portalReg});

  final int id;
  final String name;
  final String? taxNo;
  final String? crNo;
  final String? governorate;
  final bool msme;
  final bool local;
  final String? portalReg;

  factory PwSupplier.fromJson(Map<String, dynamic> j) => PwSupplier(
        id: asInt(j['id']),
        name: asStr(j['name']),
        taxNo: asStrOrNull(j['tax_no']),
        crNo: asStrOrNull(j['cr_no']),
        governorate: asStrOrNull(j['governorate']),
        msme: asBool(j['msme']),
        local: asBool(j['local']),
        portalReg: asStrOrNull(j['portal_reg']),
      );
}

class PwSession {
  const PwSession({this.kind = 'opening', this.on = '', this.mofRep, this.stateCouncilRep, this.minutesRef, this.marketCheck = false});

  final String kind;
  final String on;
  final String? mofRep;
  final String? stateCouncilRep;
  final String? minutesRef;
  final bool marketCheck;

  factory PwSession.fromJson(Map<String, dynamic> j) => PwSession(
        kind: asStr(j['kind'], 'opening'),
        on: asStr(j['on']),
        mofRep: asStrOrNull(j['mof_rep']),
        stateCouncilRep: asStrOrNull(j['state_council_rep']),
        minutesRef: asStrOrNull(j['minutes_ref']),
        marketCheck: asBool(j['market_check']),
      );
}

/// The committee members' counts per committee (the server keeps ids only) and what the value requires.
class PwCommittees {
  const PwCommittees({this.counts = const {}, this.separate = false, this.mofRep = false, this.stateCouncil = false});

  final Map<String, int> counts;
  final bool separate;
  final bool mofRep;
  final bool stateCouncil;

  factory PwCommittees.fromJson(Map<String, dynamic> j) {
    final req = asMap(j['requirements']);
    return PwCommittees(
      counts: {for (final k in const ['opening', 'award', 'inspection', 'standing']) k: _ids(j[k]).length},
      separate: asBool(req['separate']),
      mofRep: asBool(req['mof_rep']),
      stateCouncil: asBool(req['state_council']),
    );
  }
}

class PwOrder {
  const PwOrder({required this.id, this.supplier = '', this.status = 'issued', this.deliveryOn, this.warrantyMonths});

  final int id;
  final String supplier;
  final String status;
  final String? deliveryOn;
  final int? warrantyMonths;

  factory PwOrder.fromJson(Map<String, dynamic> j) => PwOrder(
        id: asInt(j['id']),
        supplier: asStr(j['supplier']),
        status: asStr(j['status'], 'issued'),
        deliveryOn: asStrOrNull(j['delivery_on']),
        warrantyMonths: _i(j['warranty_months']),
      );
}

/// The case parts the first pass did not draw: committees, sessions, the award window, the complaint and the orders.
class PwCaseMore {
  const PwCaseMore({this.committees = const PwCommittees(), this.sessions = const [], this.method, this.complaintUntil, this.complaintGrounds, this.complaintReplyBy, this.complaintReply, this.awardOfferId, this.orders = const [], this.lowValueRoom, this.nature = 'goods', this.directCases = const []});

  final PwCommittees committees;
  final List<PwSession> sessions;
  final String? method;
  final String? complaintUntil;
  final String? complaintGrounds;
  final String? complaintReplyBy;
  final String? complaintReply;
  final int? awardOfferId;
  final List<PwOrder> orders;
  final double? lowValueRoom;
  final List<String> directCases;
  final String nature;

  factory PwCaseMore.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['complaint']);
    return PwCaseMore(
      committees: PwCommittees.fromJson(asMap(j['committees'])),
      sessions: [for (final s in asMapList(j['sessions'])) PwSession.fromJson(s)],
      method: asStrOrNull(j['method']),
      complaintUntil: asStrOrNull(j['complaint_until']),
      complaintGrounds: asStrOrNull(c['grounds']),
      complaintReplyBy: asStrOrNull(c['reply_by']),
      complaintReply: asStrOrNull(c['reply']),
      awardOfferId: _i(j['award_offer_id']),
      orders: [for (final o in asMapList(j['orders'])) PwOrder.fromJson(o)],
      lowValueRoom: j['low_value_room'] == null ? null : asDouble(j['low_value_room']),
      nature: asStr(j['nature'], 'goods'),
      directCases: [for (final d in (j['direct_cases'] is List ? j['direct_cases'] as List : const [])) '$d'],
    );
  }
}
