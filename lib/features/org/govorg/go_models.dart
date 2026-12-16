// lib/features/org/govorg/go_models.dart — the gov-org (faculty structure) payloads, Phase 1 (D-2500 – D-2509).
// Shapes: back `features/org/govorg/api/govorg_structure_router.py` and FLUTTER_API_CHANGES.md (2026-12-16).
// Every reader is tolerant: a missing key gives an empty value, never a throw.
library;

import 'package:flutter_education_app/config/app_config.dart';

import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

/// A gov-org string from `assets/translation.json` (`gov.<key>`, D-2510: Arabic and English for every key).
String gs(String key) => translate('gov.$key');

/// The Arabic name, or the English one when the app is in English and it has one.
String goName(String ar, String en) => AppConfig.lang == 'en' && en.trim().isNotEmpty ? en : ar;

class GoStatus {
  const GoStatus({this.enabled = false, this.optedIn = false, this.status = 'draft', this.kind = 'faculty', this.wizardStep = 1, this.shortName = ''});

  factory GoStatus.fromJson(Map<String, dynamic> j) => GoStatus(
        enabled: asBool(j['enabled']),
        optedIn: asBool(j['opted_in']),
        status: asStr(j['status'], 'draft'),
        kind: asStr(j['kind'], 'faculty'),
        wizardStep: asInt(j['wizard_step'], 1),
        shortName: asStr(j['short_name']),
      );

  final bool enabled;
  final bool optedIn;

  /// draft · in_setup · active · archived
  final String status;
  final String kind;
  final int wizardStep;
  final String shortName;

  bool get active => status == 'active';
}

class GoHolder {
  const GoHolder({required this.userId, this.name, this.basis = 'appointed', this.decisionNo, this.decisionDate, this.decisionIssuer});

  factory GoHolder.fromJson(Map<String, dynamic> j) => GoHolder(
        userId: asInt(j['user_id']),
        name: asStrOrNull(j['name']),
        basis: asStr(j['basis'], 'appointed'),
        decisionNo: asStrOrNull(j['decision_no']),
        decisionDate: asStrOrNull(j['decision_date']),
        decisionIssuer: asStrOrNull(j['decision_issuer']),
      );

  final int userId;
  final String? name;

  /// appointed · acting · assigned
  final String basis;
  final String? decisionNo;
  final String? decisionDate;
  final String? decisionIssuer;
}

class GoPosition {
  const GoPosition({required this.id, required this.key, this.titleAr = '', this.titleEn = '', this.lane, this.deptId, this.holder});

  factory GoPosition.fromJson(Map<String, dynamic> j) {
    final h = j['holder'];
    return GoPosition(
      id: asInt(j['id']),
      key: asStr(j['key']),
      titleAr: asStr(j['title_ar']),
      titleEn: asStr(j['title_en']),
      lane: asStrOrNull(j['lane']),
      deptId: j['dept_id'] == null ? null : asInt(j['dept_id']),
      holder: h is Map ? GoHolder.fromJson(asMap(h)) : null,
    );
  }

  final int id;
  final String key;
  final String titleAr;
  final String titleEn;
  final String? lane;
  final int? deptId;
  final GoHolder? holder;

  bool get vacant => holder == null;
  String get title => goName(titleAr, titleEn);
}

class GoTab {
  const GoTab(this.key, this.labelAr, {this.badge = false});
  final String key;
  final String labelAr;
  final bool badge;
}

class GoUnit {
  const GoUnit({
    required this.id,
    this.code = '',
    this.nameAr = '',
    this.nameEn = '',
    this.kind = '',
    this.templateKeys = const [],
    this.lane,
    this.parentId,
    this.status = 'active',
    this.restricted = false,
    this.headTitle = '',
    this.mission = '',
    this.headUserId,
    this.headName,
    this.headPositionId,
    this.merged = const [],
    this.tabs = const [],
    this.canManage = false,
    this.children = const [],
    this.peopleVisible = false,
  });

  factory GoUnit.fromJson(Map<String, dynamic> j) {
    final head = asMap(j['head']);
    return GoUnit(
      id: asInt(j['id']),
      code: asStr(j['code']),
      nameAr: asStr(j['name_ar']),
      nameEn: asStr(j['name_en']),
      kind: asStr(j['kind']),
      templateKeys: [for (final k in (j['template_keys'] is List ? j['template_keys'] as List : const [])) '$k'],
      lane: asStrOrNull(j['lane']),
      parentId: j['parent_id'] == null ? null : asInt(j['parent_id']),
      status: asStr(j['status'], 'active'),
      restricted: asBool(j['restricted']),
      headTitle: asStr(j['head_title']),
      mission: asStr(j['mission_ar']),
      headUserId: head['user_id'] == null ? null : asInt(head['user_id']),
      headName: asStrOrNull(head['name']),
      headPositionId: head['position_id'] == null ? null : asInt(head['position_id']),
      merged: [for (final m in asMapList(j['merged'])) asStr(m['name_ar'], asStr(m['key']))],
      tabs: [for (final t in asMapList(j['tabs'])) GoTab(asStr(t['key']), asStr(t['label_ar']), badge: asBool(t['badge']))],
      canManage: asBool(j['can_manage']),
      children: [for (final c in asMapList(j['children'])) GoUnit.fromJson(c)],
      peopleVisible: asBool(j['people_visible']),
    );
  }

  final int id;
  final String code;
  final String nameAr;
  final String nameEn;

  /// The spec's kind: academic_department · administration · special_unit · council · committee · control · …
  final String kind;
  final List<String> templateKeys;
  final String? lane;
  final int? parentId;

  /// active · inactive · archived
  final String status;
  final bool restricted;
  final String headTitle;
  final String mission;
  final int? headUserId;
  final String? headName;
  final int? headPositionId;
  final List<String> merged;
  final List<GoTab> tabs;
  final bool canManage;
  final List<GoUnit> children;
  final bool peopleVisible;

  String get name => goName(nameAr, nameEn);
  bool get vacant => headUserId == null;
  bool get isCouncil => kind == 'council' || kind == 'committee';
}

class GoBand {
  const GoBand({required this.key, this.titleAr = '', this.supervisor, this.units = const []});

  factory GoBand.fromJson(Map<String, dynamic> j) {
    final s = j['supervisor'];
    return GoBand(
      key: asStr(j['key']),
      titleAr: asStr(j['title_ar']),
      supervisor: s is Map ? GoPosition.fromJson(asMap(s)) : null,
      units: [for (final u in asMapList(j['units'])) GoUnit.fromJson(u)],
    );
  }

  /// D · VE · VP · VC · FS · councils
  final String key;
  final String titleAr;
  final GoPosition? supervisor;
  final List<GoUnit> units;
}

class GoStructure {
  const GoStructure({this.status = const GoStatus(), this.bands = const [], this.canManage = false});

  factory GoStructure.fromJson(Map<String, dynamic> j) => GoStructure(
        status: GoStatus.fromJson(asMap(j['status'])),
        bands: [for (final b in asMapList(j['bands'])) GoBand.fromJson(b)],
        canManage: asBool(j['can_manage']),
      );

  final GoStatus status;
  final List<GoBand> bands;
  final bool canManage;
}

/// `GET /me`: the role home.
class GoMe {
  const GoMe({
    this.status = const GoStatus(),
    this.positions = const [],
    this.units = const [],
    this.canAdmin = false,
    this.canSetup = false,
    this.acting = const [],
    this.delegationUnits = const [],
  });

  factory GoMe.fromJson(Map<String, dynamic> j) => GoMe(
        status: GoStatus.fromJson(asMap(j['status'])),
        positions: [for (final p in asMapList(j['positions'])) GoPosition.fromJson(p)],
        units: [for (final u in asMapList(j['units'])) GoUnit.fromJson(u)],
        canAdmin: asBool(j['can_admin']),
        canSetup: asBool(j['can_setup']),
        acting: [for (final x in asMapList(j['acting'])) (title: asStr(x['title_ar']), label: asStr(x['label_ar'], 'قائم بعمل'), to: asStr(x['to']))],
        delegationUnits: [for (final x in asMapList(j['delegations'])) asInt(x['dept_id'])],
      );

  /// Phase 3 (GOV-AC7): the positions held «قائم بعمل» right now (only inside the absence window).
  final List<({String title, String label, String to})> acting;

  /// Phase 3: the units managed now through a live Delegation.
  final List<int> delegationUnits;

  final GoStatus status;
  final List<GoPosition> positions;
  final List<GoUnit> units;
  final bool canAdmin;
  final bool canSetup;
}

/// One catalog row of wizard steps 3 – 6 (form rows, not tiles). Sent back as it is, with the edits.
class GoRow {
  GoRow(this.raw);

  final Map<String, dynamic> raw;

  String get key => asStr(raw['key']);
  String get template => asStr(raw['template']);
  String get nameAr => asStr(raw['name_ar']);
  String? get lane => asStrOrNull(raw['lane']);
  bool get on => asBool(raw['on']);
  bool get locked => asBool(raw['locked']);
  bool get multi => asBool(raw['multi']);
  bool get extra => asBool(raw['extra']);
  int? get headUserId => raw['head_user_id'] == null ? null : asInt(raw['head_user_id']);
  String? get mergeInto => asStrOrNull(raw['merge_into']);
}

class GoStep {
  const GoStep(this.n, this.key, this.titleAr, this.status);
  final int n;
  final String key;
  final String titleAr;

  /// not_started · in_progress · done · blocked
  final String status;
}

class GoWizard {
  const GoWizard({
    this.status = const GoStatus(),
    this.step = 1,
    this.done = const {},
    this.steps = const [],
    this.answers = const {},
    this.leaders = const [],
    this.rows = const {},
    this.warnings = const [],
    this.departmentHeadTitle = '',
  });

  factory GoWizard.fromJson(Map<String, dynamic> j) {
    final rows = asMap(j['rows']);
    return GoWizard(
      status: GoStatus.fromJson(asMap(j['status'])),
      step: asInt(j['step'], 1),
      done: {for (final n in (j['done'] is List ? j['done'] as List : const [])) asInt(n)},
      steps: [for (final s in asMapList(j['steps'])) GoStep(asInt(s['n']), asStr(s['key']), asStr(s['title_ar']), asStr(s['status']))],
      answers: asMap(j['answers']),
      leaders: [for (final p in asMapList(j['leaders'])) GoPosition.fromJson(p)],
      rows: {for (final e in rows.entries) asInt(e.key): [for (final r in asMapList(e.value)) GoRow(r)]},
      warnings: [for (final w in asMapList(asMap(j['review'])['warnings'])) asStr(w['text_ar'])],
      departmentHeadTitle: asStr(j['department_head_title']),
    );
  }

  final GoStatus status;
  final int step;
  final Set<int> done;
  final List<GoStep> steps;
  final Map<String, dynamic> answers;
  final List<GoPosition> leaders;
  final Map<int, List<GoRow>> rows;
  final List<String> warnings;
  final String departmentHeadTitle;

  Map<String, dynamic> answer(int n) => asMap(answers['$n']);
}

class GoMember {
  const GoMember({required this.userId, this.name, this.title, this.isHead = false, this.acting = false, this.isDeputy = false, this.seatBasis});

  factory GoMember.fromJson(Map<String, dynamic> j) => GoMember(
        userId: asInt(j['user_id']),
        name: asStrOrNull(j['name']),
        title: asStrOrNull(j['title']),
        isHead: asBool(j['is_head']),
        acting: asBool(j['acting']),
        isDeputy: asBool(j['is_deputy']),
        seatBasis: asStrOrNull(asMap(j['seat'])['basis']),
      );

  final int userId;
  final String? name;
  final String? title;
  final bool isHead;
  final bool acting;
  final bool isDeputy;

  /// ex_officio · elected · appointed · … (council seats only)
  final String? seatBasis;
}

/// «من يستقبل ماذا»: rows (request types) × members, each cell a set of caps.
class GoMatrix {
  GoMatrix({this.rows = const [], this.members = const [], Map<String, Set<String>>? cells, this.caps = const []}) : cells = cells ?? {};

  factory GoMatrix.fromJson(Map<String, dynamic> j) => GoMatrix(
        rows: [for (final r in asMapList(j['rows'])) (asStr(r['key']), asStr(r['name_ar']))],
        members: [for (final m in asMapList(j['members'])) GoMember.fromJson(m)],
        cells: {for (final c in asMapList(j['cells'])) cellKey(asInt(c['user_id']), asStr(c['type_key'])): {for (final x in (c['caps'] is List ? c['caps'] as List : const [])) '$x'}},
        caps: [for (final c in (j['caps'] is List ? j['caps'] as List : const [])) '$c'],
      );

  static String cellKey(int userId, String typeKey) => '$userId|$typeKey';

  final List<(String, String)> rows;
  final List<GoMember> members;
  final Map<String, Set<String>> cells;
  final List<String> caps;

  Set<String> capsOf(int userId, String typeKey) => cells[cellKey(userId, typeKey)] ?? const {};
  bool get empty => cells.values.every((s) => s.isEmpty);
}

class GoSetting {
  const GoSetting({required this.key, this.tag = '', this.labelAr = '', this.labelEn = '', this.value, this.confidence = ''});

  factory GoSetting.fromJson(Map<String, dynamic> j) => GoSetting(
        key: asStr(j['key']),
        tag: asStr(j['tag']),
        labelAr: asStr(j['label_ar']),
        labelEn: asStr(j['label_en']),
        value: j['value'],
        confidence: asStr(j['source_confidence']),
      );

  final String key;

  /// LAW · DEFAULT · …
  final String tag;
  final String labelAr;
  final String labelEn;
  final dynamic value;
  final String confidence;

  String get label => goName(labelAr, labelEn);
  String get valueText => value is bool ? (value as bool ? gs('yes') : gs('no')) : value is List ? (value as List).join('، ') : '${value ?? '—'}';
}

class GoConfirmItem {
  const GoConfirmItem({required this.key, this.chapter = '', this.questionAr = '', this.questionEn = '', this.state = 'open', this.settings = const []});

  factory GoConfirmItem.fromJson(Map<String, dynamic> j) => GoConfirmItem(
        key: asStr(j['key']),
        chapter: asStr(j['chapter']),
        questionAr: asStr(j['question_ar']),
        questionEn: asStr(j['question_en']),
        state: asStr(j['state'], 'open'),
        settings: [for (final s in asMapList(j['settings'])) GoSetting.fromJson(s)],
      );

  final String key;
  final String chapter;
  final String questionAr;
  final String questionEn;

  /// open · confirmed · edited · deferred
  final String state;
  final List<GoSetting> settings;

  String get question => goName(questionAr, questionEn);
  bool get pending => state == 'open' || state == 'deferred';
}
