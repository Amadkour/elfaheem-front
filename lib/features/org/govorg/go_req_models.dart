// lib/features/org/govorg/go_req_models.dart — the gov-org request engine payloads, Phase 2 (D-2520 – D-2532).
// Shapes: back `features/org/govorg/api/govorg_requests_router.py` and FLUTTER_API_CHANGES.md (2026-12-16, Phase 2).
// Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/design/gov/gov_blocks.dart';

import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

/// The server's chip category (UX-R20) → the block's enum; an unknown one is inactive.
GovChipCategory goChip(String c) => switch (c) {
      'with_unit' => GovChipCategory.withUnit,
      'waiting_applicant' => GovChipCategory.waitingApplicant,
      'with_other' => GovChipCategory.withOther,
      'positive' => GovChipCategory.positive,
      'negative' => GovChipCategory.negative,
      _ => GovChipCategory.inactive,
    };

List<String> _strs(Object? v) => v is List ? [for (final x in v) '$x'] : const [];

class GoServiceDoc {
  const GoServiceDoc({required this.key, required this.name, this.mandatory = false, this.walletKind});

  factory GoServiceDoc.fromJson(Map<String, dynamic> j) => GoServiceDoc(
        key: asStr(j['key']),
        name: asStr(j['name_ar']),
        mandatory: asBool(j['mandatory']),
        walletKind: asStrOrNull(j['wallet_kind']),
      );

  final String key;
  final String name;
  final bool mandatory;
  final String? walletKind;
}

class GoField {
  const GoField({required this.key, required this.label, this.type = 'text', this.required = false});

  factory GoField.fromJson(Map<String, dynamic> j) => GoField(
        key: asStr(j['key']),
        label: asStr(j['label_ar'], asStr(j['key'])),
        type: asStr(j['type'], 'text'),
        required: asBool(j['required']),
      );

  final String key;
  final String label;

  /// text · long_text · date · number · person · choice …
  final String type;
  final bool required;

  bool get multiline => type == 'long_text' || type == 'text_long' || key == 'details' || key == 'grounds';
}

/// A request type as a service (GET /services and /services/{key}).
class GoService {
  const GoService({
    required this.key,
    required this.name,
    this.summary = '',
    this.category = 'request',
    this.slaDays,
    this.sensitivity = 'open',
    this.anonymousAllowed = false,
    this.guestAllowed = false,
    this.chooseUnit = false,
    this.documents = const [],
    this.fields = const [],
    this.steps = const [],
    this.basis = '',
    this.unitId,
    this.unitName,
    this.holds = const [],
    this.wallet = const [],
    this.canApply = true,
    this.status = 'published',
  });

  factory GoService.fromJson(Map<String, dynamic> j) {
    final sw = asMap(j['switches']);
    final unit = asMap(j['unit']);
    return GoService(
      key: asStr(j['key']),
      name: asStr(j['name_ar']),
      summary: asStr(j['summary_ar']),
      category: asStr(j['category'], 'request'),
      slaDays: j['sla_days'] == null ? null : asInt(j['sla_days']),
      sensitivity: asStr(j['sensitivity'], 'open'),
      anonymousAllowed: asBool(sw['anonymous_allowed']),
      guestAllowed: asBool(sw['guest_allowed']),
      chooseUnit: asBool(sw['choose_unit']),
      documents: [for (final d in asMapList(j['documents'])) GoServiceDoc.fromJson(d)],
      fields: [for (final f in asMapList(j['fields'])) GoField.fromJson(f)],
      steps: [for (final s in asMapList(j['steps'])) asStr(s['label_ar'])],
      basis: asStr(j['basis_ar']),
      unitId: unit.isEmpty ? null : asInt(unit['id']),
      unitName: unit.isEmpty ? null : asStr(unit['name_ar']),
      holds: [for (final h in asMapList(j['holds'])) GoHold.fromJson(h)],
      wallet: asMapList(j['wallet']),
      canApply: j['can_apply'] == null || asBool(j['can_apply']),
      status: asStr(j['status'], 'published'),
    );
  }

  final String key;
  final String name;
  final String summary;
  final String category;
  final int? slaDays;
  final String sensitivity;
  final bool anonymousAllowed;
  final bool guestAllowed;
  final bool chooseUnit;
  final List<GoServiceDoc> documents;
  final List<GoField> fields;
  final List<String> steps;
  final String basis;
  final int? unitId;
  final String? unitName;
  final List<GoHold> holds;

  /// The verified wallet documents the server pre-attaches ({key, wallet_id, url, …}).
  final List<Map<String, dynamic>> wallet;
  final bool canApply;

  /// draft · published · retired (the builder list)
  final String status;
}

class GoServiceGroup {
  const GoServiceGroup({required this.unitId, required this.unitName, required this.services});

  factory GoServiceGroup.fromJson(Map<String, dynamic> j) {
    final u = asMap(j['unit']);
    return GoServiceGroup(
      unitId: asInt(u['id']),
      unitName: asStr(u['name_ar']),
      services: [for (final s in asMapList(j['services'])) GoService.fromJson(s)],
    );
  }

  final int unitId;
  final String unitName;
  final List<GoService> services;
}

/// Who holds the request now (REQ-R1). Staff see the person; the applicant sees the unit only.
class GoReqHolder {
  const GoReqHolder({this.kind = 'unit', this.unit, this.labelAr, this.userId, this.name, this.days = 0});

  factory GoReqHolder.fromJson(Map<String, dynamic> j) => GoReqHolder(
        kind: asStr(j['kind'], 'unit'),
        unit: asStrOrNull(j['unit']),
        labelAr: asStrOrNull(j['label_ar']),
        userId: j['user_id'] == null ? null : asInt(j['user_id']),
        name: asStrOrNull(j['name']),
        days: asInt(j['days']),
      );

  final String kind;
  final String? unit;
  final String? labelAr;
  final int? userId;
  final String? name;
  final int days;

  /// The chip's «لدى …» text: the person for staff, else the unit.
  String get text => [name ?? unit ?? '', if (labelAr != null) '($labelAr)'].where((s) => s.isNotEmpty).join(' ');
}

class GoEvent {
  const GoEvent({required this.kind, this.text = '', this.internal = false, this.actor, this.at});

  factory GoEvent.fromJson(Map<String, dynamic> j) => GoEvent(
        kind: asStr(j['kind']),
        text: asStr(j['text']),
        internal: asBool(j['internal']),
        actor: asStrOrNull(j['actor']),
        at: asStrOrNull(j['at']),
      );

  final String kind;
  final String text;
  final bool internal;
  final String? actor;
  final String? at;
}

class GoPathStep {
  const GoPathStep({required this.no, required this.label, this.state = 'todo'});

  factory GoPathStep.fromJson(Map<String, dynamic> j) =>
      GoPathStep(no: asInt(j['no']), label: asStr(j['label_ar']), state: asStr(j['state'], 'todo'));

  final int no;
  final String label;

  /// done · current · todo
  final String state;
}

class GoReferral {
  const GoReferral({required this.id, required this.purpose, required this.status, this.targetDeptId, this.targetName, this.reply, this.dueOn});

  factory GoReferral.fromJson(Map<String, dynamic> j) => GoReferral(
        id: asInt(j['id']),
        purpose: asStr(j['purpose']),
        status: asStr(j['status']),
        targetDeptId: j['target_dept_id'] == null ? null : asInt(j['target_dept_id']),
        targetName: asStrOrNull(j['target_name']),
        reply: asStrOrNull(j['reply']),
        dueOn: asStrOrNull(j['due_on']),
      );

  final int id;
  final String purpose;

  /// sent · received · answered · declined · recalled · auto_returned
  final String status;
  final int? targetDeptId;
  final String? targetName;
  final String? reply;
  final String? dueOn;

  bool get open => status == 'sent' || status == 'received';
}

class GoClearanceLine {
  const GoClearanceLine({required this.id, this.unitId, this.unitName, this.template, this.status = 'pending', this.auto = false, this.note});

  factory GoClearanceLine.fromJson(Map<String, dynamic> j) => GoClearanceLine(
        id: asInt(j['id']),
        unitId: j['unit_id'] == null ? null : asInt(j['unit_id']),
        unitName: asStrOrNull(j['unit_name']),
        template: asStrOrNull(j['template']),
        status: asStr(j['status'], 'pending'),
        auto: asBool(j['auto']),
        note: asStrOrNull(j['note']),
      );

  final int id;
  final int? unitId;
  final String? unitName;
  final String? template;

  /// pending · cleared · has_dues
  final String status;
  final bool auto;
  final String? note;
}

/// A request: the list row (summary) or the full workspace (detail).
class GoRequest {
  const GoRequest({
    required this.id,
    this.number,
    this.typeKey = '',
    this.typeName = '',
    this.category = 'request',
    this.status = 'draft',
    this.statusAr = '',
    this.chip = 'inactive',
    this.unitId,
    this.unitName,
    this.holder,
    this.dueOn,
    this.overdue = false,
    this.anonymous = false,
    this.role = 'applicant',
    this.applicantName,
    this.bannerAr,
    this.flagAr,
    this.answers = const {},
    this.documents = const [],
    this.timeline = const [],
    this.path = const [],
    this.actions = const [],
    this.returned = const [],
    this.requiredNow,
    this.referrals = const [],
    this.clearance = const [],
    this.followCode,
    this.followCodeNote,
  });

  factory GoRequest.fromJson(Map<String, dynamic> j) {
    final unit = asMap(j['unit']);
    final h = asMap(j['holder']);
    final app = asMap(j['applicant']);
    return GoRequest(
      id: asInt(j['id']),
      number: asStrOrNull(j['number']),
      typeKey: asStr(j['type_key']),
      typeName: asStr(j['type_name']),
      category: asStr(j['category'], 'request'),
      status: asStr(j['status'], 'draft'),
      statusAr: asStr(j['status_ar']),
      chip: asStr(j['chip'], 'inactive'),
      unitId: unit.isEmpty ? null : asInt(unit['id']),
      unitName: unit.isEmpty ? null : asStr(unit['name_ar']),
      holder: h.isEmpty ? null : GoReqHolder.fromJson(h),
      dueOn: asStrOrNull(j['due_on']),
      overdue: asBool(j['overdue']),
      anonymous: asBool(j['anonymous']),
      role: asStr(j['role'], 'applicant'),
      applicantName: app.isEmpty ? null : asStrOrNull(app['name']),
      bannerAr: asStrOrNull(j['banner_ar']),
      flagAr: asStrOrNull(j['flag_ar']),
      answers: asMap(j['answers']),
      documents: asMapList(j['documents']),
      timeline: [for (final e in asMapList(j['timeline'])) GoEvent.fromJson(e)],
      path: [for (final s in asMapList(j['path'])) GoPathStep.fromJson(s)],
      actions: _strs(j['actions']),
      returned: _strs(j['returned']),
      requiredNow: asStrOrNull(j['required_now']),
      referrals: [for (final r in asMapList(j['referrals'])) GoReferral.fromJson(r)],
      clearance: [for (final c in asMapList(j['clearance'])) GoClearanceLine.fromJson(c)],
      followCode: asStrOrNull(j['follow_code']),
      followCodeNote: asStrOrNull(j['follow_code_note_ar']),
    );
  }

  final int id;
  final String? number;
  final String typeKey;
  final String typeName;
  final String category;
  final String status;
  final String statusAr;
  final String chip;
  final int? unitId;
  final String? unitName;
  final GoReqHolder? holder;
  final String? dueOn;
  final bool overdue;
  final bool anonymous;

  /// applicant · holder · staff · reader
  final String role;
  final String? applicantName;
  final String? bannerAr;
  final String? flagAr;
  final Map<String, dynamic> answers;
  final List<Map<String, dynamic>> documents;
  final List<GoEvent> timeline;
  final List<GoPathStep> path;
  final List<String> actions;
  final List<String> returned;
  final String? requiredNow;
  final List<GoReferral> referrals;
  final List<GoClearanceLine> clearance;

  /// Only once, on creating an anonymous request.
  final String? followCode;
  final String? followCodeNote;

  bool get isStaff => role == 'staff' || role == 'holder';
  bool get isDraft => status == 'draft';
  GovChipCategory get chipCategory => goChip(chip);
  bool can(String action) => actions.contains(action);
}

class GoInbox {
  const GoInbox({this.view = 'new', this.items = const [], this.counts = const {}, this.canOnBehalf = false});

  factory GoInbox.fromJson(Map<String, dynamic> j) => GoInbox(
        view: asStr(j['view'], 'new'),
        items: [for (final i in asMapList(j['items'])) GoRequest.fromJson(i)],
        counts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
        canOnBehalf: asBool(j['can_on_behalf']),
      );

  final String view;
  final List<GoRequest> items;
  final Map<String, int> counts;
  final bool canOnBehalf;
}

class GoHold {
  const GoHold({required this.id, this.kind = 'financial', this.unitName, this.message, this.status = 'active'});

  factory GoHold.fromJson(Map<String, dynamic> j) => GoHold(
        id: asInt(j['id']),
        kind: asStr(j['kind'], 'financial'),
        unitName: asStrOrNull(j['unit'] is Map ? asMap(j['unit'])['name_ar'] : (j['unit_name'] ?? j['unit'])),
        message: asStrOrNull(j['message_ar'] ?? j['message']),
        status: asStr(j['status'], 'active'),
      );

  final int id;
  final String kind;
  final String? unitName;
  final String? message;
  final String status;
}

class GoWalletDoc {
  const GoWalletDoc({required this.id, required this.kind, this.number, this.status = 'pending', this.expiresOn, this.fileUrl});

  factory GoWalletDoc.fromJson(Map<String, dynamic> j) => GoWalletDoc(
        id: asInt(j['id']),
        kind: asStr(j['kind']),
        number: asStrOrNull(j['number']),
        status: asStr(j['status'], 'pending'),
        expiresOn: asStrOrNull(j['expires_on']),
        fileUrl: asStrOrNull(j['file_url']),
      );

  final int id;
  final String kind;
  final String? number;

  /// pending · verified · rejected · expired
  final String status;
  final String? expiresOn;
  final String? fileUrl;
}

/// The unit's Regulation & Guide: stored prose plus the automatic blocks (services, documents, durations).
class GoGuide {
  const GoGuide({this.prose = const {}, this.status = 'starter', this.version = 0, this.services = const [], this.documents = const [], this.canEdit = false, this.draft});

  factory GoGuide.fromJson(Map<String, dynamic> j) => GoGuide(
        prose: {for (final e in asMap(j['prose']).entries) e.key: '${e.value ?? ''}'},
        status: asStr(j['status'], 'starter'),
        version: asInt(j['version']),
        services: asMapList(j['services']),
        documents: asMapList(j['documents']),
        canEdit: asBool(j['can_edit']),
        draft: j['draft'] == null ? null : {for (final e in asMap(j['draft']).entries) e.key: '${e.value ?? ''}'},
      );

  final Map<String, String> prose;

  /// starter · published
  final String status;
  final int version;

  /// [{key, name_ar, summary_ar, sla_days, category}]
  final List<Map<String, dynamic>> services;

  /// [{service, name_ar, mandatory}]
  final List<Map<String, dynamic>> documents;
  final bool canEdit;
  final Map<String, String>? draft;
}

class GoServed {
  const GoServed({required this.userId, this.name = '', this.type, this.requests = 0, this.open = 0, this.last});

  factory GoServed.fromJson(Map<String, dynamic> j) => GoServed(
        userId: asInt(j['user_id']),
        name: asStr(j['name']),
        type: asStrOrNull(j['type'] ?? j['role']),
        requests: asInt(j['requests']),
        open: asInt(j['open']),
        last: asStrOrNull(j['last']),
      );

  final int userId;
  final String name;
  final String? type;
  final int requests;
  final int open;
  final String? last;
}

class GoSection360 {
  const GoSection360({required this.key, required this.title, this.sensitivity = 'open', this.locked = false, this.items});

  factory GoSection360.fromJson(Map<String, dynamic> j) => GoSection360(
        key: asStr(j['key']),
        title: asStr(j['title_ar']),
        sensitivity: asStr(j['sensitivity'], 'open'),
        locked: asBool(j['locked']),
        items: j['items'],
      );

  final String key;
  final String title;
  final String sensitivity;
  final bool locked;

  /// identity: a map; the others: a list (null while locked).
  final Object? items;

  List<Map<String, dynamic>> get list => asMapList(items);
  Map<String, dynamic> get map => asMap(items);
}

class GoPerson360 {
  const GoPerson360({required this.userId, this.name = '', this.type = 'external', this.holds = const [], this.sections = const [], this.self = false, this.canBreakGlass = false});

  factory GoPerson360.fromJson(Map<String, dynamic> j) {
    final p = asMap(j['person']);
    return GoPerson360(
      userId: asInt(p['user_id']),
      name: asStr(p['name']),
      type: asStr(p['type'], 'external'),
      holds: [for (final h in asMapList(j['holds'])) GoHold.fromJson(h)],
      sections: [for (final s in asMapList(j['sections'])) GoSection360.fromJson(s)],
      self: asBool(j['self']),
      canBreakGlass: asBool(j['can_break_glass']),
    );
  }

  final int userId;
  final String name;
  final String type;
  final List<GoHold> holds;
  final List<GoSection360> sections;
  final bool self;
  final bool canBreakGlass;
}
