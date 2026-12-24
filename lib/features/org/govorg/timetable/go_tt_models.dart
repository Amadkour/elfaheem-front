// lib/features/org/govorg/timetable/go_tt_models.dart — the timetable rebuild's payloads (plan §2.2, GOV_TIMETABLE_PLAN.md).
// Back: features/org/govorg/timetable/{ops,legal,fixes,validator}.py. Plain values only, no widgets.
library;

import '../../../admin/admin_common.dart' show t, asBool, asInt, asMap, asMapList, asStr, asStrOrNull;

String _pick(String ar, String en) => en.isEmpty ? ar : t(ar, en);
int? _intOrNull(dynamic v) => v == null ? null : int.tryParse('$v');
List<String> _strs(dynamic v) => v is List ? [for (final x in v) '$x'] : const [];
List<int> _ints(dynamic v) => v is List ? [for (final x in v) asInt(x)] : const [];

/// One finding of the validator: hard = refused, soft = amber.
class GoTtFinding {
  const GoTtFinding({required this.code, this.severity = 'hard', this.textAr = '', this.textEn = '', this.keys = const [], this.day, this.periodIds = const [], this.roomId, this.dates, this.fixes = const [], this.raw = const {}});

  factory GoTtFinding.fromJson(Map<String, dynamic> j) => GoTtFinding(
        code: asStr(j['code']),
        severity: asStr(j['severity']).isEmpty ? 'hard' : asStr(j['severity']),
        textAr: asStr(j['text_ar']),
        textEn: asStr(j['text_en']),
        keys: _strs(j['keys']),
        day: asStrOrNull(j['day']),
        periodIds: _ints(j['period_ids']),
        roomId: _intOrNull(j['room_id']),
        dates: j['dates'] is List ? _strs(j['dates']) : null,
        fixes: [for (final f in asMapList(j['fixes'])) GoTtFix.fromJson(f)],
        raw: j,
      );

  final String code;
  final String severity;
  final String textAr;
  final String textEn;
  final List<String> keys;
  final String? day;
  final List<int> periodIds;
  final int? roomId;
  final List<String>? dates;
  final List<GoTtFix> fixes;

  /// The finding as the server sent it (the body of POST /fixes).
  final Map<String, dynamic> raw;

  /// The course a `split_mismatch` / `open_course` line is about (its `fix.course_id`).
  int? get courseId {
    final v = raw['fix'] is Map ? (raw['fix'] as Map)['course_id'] : raw['course_id'];
    return v is int ? v : int.tryParse('$v');
  }

  bool get hard => severity == 'hard';
  String get text => _pick(textAr, textEn);
}

/// A ready fix: a plain label and the ops that apply it (already validated by the server).
class GoTtFix {
  const GoTtFix({this.kind = '', this.labelAr = '', this.labelEn = '', this.ops = const []});

  factory GoTtFix.fromJson(Map<String, dynamic> j) =>
      GoTtFix(kind: asStr(j['kind']), labelAr: asStr(j['label_ar']), labelEn: asStr(j['label_en']), ops: asMapList(j['ops']));

  final String kind;
  final String labelAr;
  final String labelEn;
  final List<Map<String, dynamic>> ops;

  String get label => _pick(labelAr, labelEn);
}

/// One meeting on the grid. `key` is the server's block key (`ga<activity>.<meeting>`); a meeting spans [periodIds].
class GoTtPlace {
  const GoTtPlace({required this.key, this.slotId, this.activityId = 0, this.title = '', this.kind = '', this.day = '', this.periodIds = const [], this.roomId, this.room, this.locked = false, this.parity, this.groups = const [], this.instructorIds = const []});

  factory GoTtPlace.fromJson(Map<String, dynamic> j) {
    final pids = _ints(j['period_ids']);
    final one = _intOrNull(j['period_id']);
    return GoTtPlace(
      key: asStr(j['key']),
      slotId: _intOrNull(j['slot_id']),
      activityId: asInt(j['activity_id']),
      title: asStr(j['title']),
      kind: asStr(j['kind']),
      day: asStr(j['day']),
      periodIds: pids.isNotEmpty ? pids : (one == null ? const [] : [one]),
      roomId: _intOrNull(j['room_id']),
      room: asStrOrNull(j['room']),
      locked: asBool(j['locked']),
      parity: asStrOrNull(j['parity']),
      groups: _strs(j['groups']),
      instructorIds: _ints(j['instructor_ids']),
    );
  }

  final String key;
  final int? slotId;
  final int activityId;
  final String title;
  final String kind;
  final String day;
  final List<int> periodIds;
  final int? roomId;
  final String? room;
  final bool locked;

  /// null = every week, 'odd' | 'even' (E-parity, back `parity_invalid` on anything else).
  final String? parity;
  final List<String> groups;
  final List<int> instructorIds;

  int get periodId => periodIds.isEmpty ? 0 : periodIds.first;

  GoTtPlace copyWith({String? day, List<int>? periodIds, Object? roomId = _keep, String? room, bool? locked, Object? parity = _keep}) => GoTtPlace(
        key: key, slotId: slotId, activityId: activityId, title: title, kind: kind, groups: groups, instructorIds: instructorIds,
        day: day ?? this.day,
        periodIds: periodIds ?? this.periodIds,
        roomId: identical(roomId, _keep) ? this.roomId : roomId as int?,
        room: room ?? this.room,
        locked: locked ?? this.locked,
        parity: identical(parity, _keep) ? this.parity : parity as String?,
      );
}

const Object _keep = Object();

/// One owning department of the version's courses and its sign-off.
class GoTtDeptSign {
  const GoTtDeptSign({required this.id, this.nameAr = '', this.nameEn = '', this.signed = false, this.canSign = false});

  factory GoTtDeptSign.fromJson(Map<String, dynamic> j) =>
      GoTtDeptSign(id: asInt(j['id']), nameAr: asStr(j['name_ar']), nameEn: asStr(j['name_en']), signed: asBool(j['signed']), canSign: asBool(j['can_sign']));

  final int id;
  final String nameAr;
  final String nameEn;
  final bool signed;
  final bool canSign;

  String get name => _pick(nameAr, nameEn);
}

/// `review` of `GET /tt/versions/{vid}`: who may take which review step now.
class GoTtReview {
  const GoTtReview({this.depts = const [], this.canSubmit = false, this.canToCommittee = false, this.canApprove = false, this.canPublish = false, this.deanAllowed = false});

  factory GoTtReview.fromJson(Map<String, dynamic> j) => GoTtReview(
        depts: [for (final d in asMapList(j['depts'])) GoTtDeptSign.fromJson(d)],
        canSubmit: asBool(j['can_submit']),
        canToCommittee: asBool(j['can_to_committee']),
        canApprove: asBool(j['can_approve']),
        canPublish: asBool(j['can_publish']),
        deanAllowed: asBool(j['dean_allowed']),
      );

  final List<GoTtDeptSign> depts;
  final bool canSubmit;
  final bool canToCommittee;
  final bool canApprove;
  final bool canPublish;
  final bool deanAllowed;

  List<GoTtDeptSign> get waiting => [for (final d in depts) if (!d.signed) d];
}

/// The extended `GET /tt/versions/{vid}` (grid + revision, findings, locks, undo / redo, health).
class GoTtBoard {
  const GoTtBoard({required this.versionId, this.revision = 0, this.status = 'draft', this.days = const [], this.periods = const [], this.places = const [], this.tray = const [], this.findings = const [], this.canUndo = false, this.canRedo = false, this.canEdit = false, this.healthHard = 0, this.healthSoft = 0, this.unplaced = 0, this.ready = false, this.parityEnabled = false, this.councilRef = '', this.councilDate = '', this.review = const GoTtReview(), this.termId});

  factory GoTtBoard.fromJson(Map<String, dynamic> j) {
    final v = asMap(j['version']);
    final h = asMap(j['health']);
    return GoTtBoard(
      versionId: asInt(v['id']),
      revision: asInt(j['revision'] ?? v['revision']),
      status: asStr(v['status']).isEmpty ? 'draft' : asStr(v['status']),
      days: _strs(j['days']),
      periods: [for (final p in asMapList(j['periods'])) (id: asInt(p['id']), label: asStr(p['label']), from: asStr(p['from']), to: asStr(p['to']))],
      places: [for (final p in asMapList(j['placements'])) GoTtPlace.fromJson(p)],
      tray: asMapList(j['tray']),
      findings: [for (final f in asMapList(j['findings'])) GoTtFinding.fromJson(f)],
      canUndo: asBool(j['can_undo'] ?? v['can_undo']),
      canRedo: asBool(j['can_redo'] ?? v['can_redo']),
      canEdit: asBool(j['can_edit']),
      healthHard: asInt(h['hard']), healthSoft: asInt(h['soft']), unplaced: asInt(h['unplaced']), ready: asBool(h['ready']),
      parityEnabled: asBool(j['parity_enabled']),
      councilRef: asStr(v['council_ref']),
      councilDate: asStr(v['council_date']),
      review: GoTtReview.fromJson(asMap(j['review'])),
      termId: _intOrNull(v['term_id']),
    );
  }

  final int versionId;
  final int revision;
  final String status;
  final List<String> days;
  final List<({int id, String label, String from, String to})> periods;
  final List<GoTtPlace> places;
  final List<Map<String, dynamic>> tray;
  final List<GoTtFinding> findings;
  final bool canUndo;
  final bool canRedo;
  final bool canEdit;
  final int healthHard;
  final int healthSoft;
  final int unplaced;

  /// Nothing hard, nothing unplaced: the server says the draft can go to review.
  final bool ready;

  /// The org setting `tt.week_parity` (odd / even week meetings; off by default).
  final bool parityEnabled;

  /// The Faculty Council decision saved at approval (publish needs nothing typed once both are set).
  final String councilRef;
  final String councilDate;

  /// The review steps the signed-in person may take (the server decides; the page draws one button each).
  final GoTtReview review;
  final int? termId;

  bool get isDraft => status == 'draft';
  List<GoTtFinding> get hard => [for (final f in findings) if (f.hard) f];
  List<GoTtFinding> get soft => [for (final f in findings) if (!f.hard) f];

  /// A new [findings] list (the whole list, merged after an op) recounts the health, so «نشر» never waits on a stale count.
  GoTtBoard copyWith({int? revision, List<GoTtPlace>? places, List<GoTtFinding>? findings, bool? canUndo, bool? canRedo, bool? parityEnabled}) => GoTtBoard(
        versionId: versionId, status: status, days: days, periods: periods, tray: tray, canEdit: canEdit, unplaced: unplaced, councilRef: councilRef, councilDate: councilDate, review: review, termId: termId,
        healthHard: findings == null ? healthHard : findings.where((f) => f.hard).length,
        healthSoft: findings == null ? healthSoft : findings.where((f) => !f.hard).length,
        ready: findings == null ? ready : (unplaced == 0 && !findings.any((f) => f.hard)),
        parityEnabled: parityEnabled ?? this.parityEnabled,
        revision: revision ?? this.revision,
        places: places ?? this.places,
        findings: findings ?? this.findings,
        canUndo: canUndo ?? this.canUndo,
        canRedo: canRedo ?? this.canRedo,
      );
}

/// The answer of `POST /ops`, `/undo`, `/redo`: the new revision and what changed.
class GoTtOpsResult {
  const GoTtOpsResult({this.revision = 0, this.changed = const [], this.findings = const [], this.skipped = const [], this.canUndo, this.canRedo});

  factory GoTtOpsResult.fromJson(Map<String, dynamic> j) => GoTtOpsResult(
        revision: asInt(j['revision']),
        changed: _strs(j['changed']),
        findings: [for (final f in asMapList(j['findings'])) GoTtFinding.fromJson(f)],
        skipped: asMapList(j['skipped']),
        canUndo: j.containsKey('can_undo') ? asBool(j['can_undo']) : null,
        canRedo: j.containsKey('can_redo') ? asBool(j['can_redo']) : null,
      );

  final int revision;
  final List<String> changed;
  final List<GoTtFinding> findings;
  final List<Map<String, dynamic>> skipped;
  final bool? canUndo;
  final bool? canRedo;
}

/// One cell of the legal map.
class GoTtCell {
  const GoTtCell({required this.day, required this.periodId, this.status = 'blocked', this.roomId, this.reasons = const []});

  factory GoTtCell.fromJson(Map<String, dynamic> j) => GoTtCell(
        day: asStr(j['day']),
        periodId: asInt(j['period_id']),
        status: asStr(j['status']),
        roomId: _intOrNull(j['room_id']),
        reasons: [for (final r in asMapList(j['reasons'])) _pick(asStr(r['text_ar']), asStr(r['text_en']))],
      );

  final String day;
  final int periodId;

  /// 'ok' | 'warn' | 'blocked'; only ok and warn accept a drop.
  final String status;
  final int? roomId;
  final List<String> reasons;

  bool get accepts => status == 'ok' || status == 'warn';
}

class GoTtLegalMap {
  const GoTtLegalMap({this.revision = 0, this.key, this.cells = const []});

  factory GoTtLegalMap.fromJson(Map<String, dynamic> j) =>
      GoTtLegalMap(revision: asInt(j['revision']), key: asStrOrNull(j['key']), cells: [for (final c in asMapList(j['cells'])) GoTtCell.fromJson(c)]);

  final int revision;
  final String? key;
  final List<GoTtCell> cells;

  GoTtCell? at(String day, int periodId) {
    for (final c in cells) {
      if (c.day == day && c.periodId == periodId) return c;
    }
    return null;
  }
}

/// Server codes of the timetable → فصحى text (merged into `orgErrorText`).
Map<String, String> govTtCodeTexts() => {
      'revision_required': _pick('رقم المراجعة مطلوب؛ حدِّث الصفحة.', 'The revision number is required; reload the page.'),
      'version_changed': _pick('تم تعديل الجدول من مستخدم آخر. حُدِّث العرض.', 'The timetable was changed by someone else. The view was refreshed.'),
      'schedule_govorg_owned': _pick('هذا الجدول تُديره الكلية؛ عدِّله من صفحة جدول الكلية.', 'This schedule is managed by the faculty; edit it from the faculty timetable.'),
      'parity_invalid': _pick('الأسبوع غير صالح؛ اختر فرديًّا أو زوجيًّا.', 'The week is not valid; choose odd or even.'),
      'placement_conflict': _pick('لا يمكن هذا النقل لأنه يُحدث تعارضًا.', 'This move would create a conflict.'),
      'version_not_draft': _pick('يُعدَّل الجدول في المسودة فقط؛ بعد النشر يُغيَّر المكان فقط.', 'Only a draft can be edited; after publishing only the room can change.'),
      'nothing_to_undo': _pick('لا توجد خطوة للتراجع عنها.', 'Nothing to undo.'),
      'nothing_to_redo': _pick('لا توجد خطوة لإعادتها.', 'Nothing to redo.'),
      'placement_locked': _pick('هذا اللقاء مقفل؛ افتح القفل أولًا.', 'This meeting is locked; unlock it first.'),
      'placement_not_found': _pick('التوزيع غير موجود.', 'Placement not found.'),
      'activity_full': _pick('اكتملت لقاءات هذا النشاط.', 'All meetings of this activity are placed.'),
      'no_instructor': _pick('لم يُعيَّن من يدرّس بعض الأنشطة؛ عيِّن المدرّس أولًا.', 'Some activities have nobody assigned to teach them; assign an instructor first.'),
      'instructor_busy_elsewhere': _pick('المحاضر مشغول في هذا الموعد بجدول منشور في جهة أخرى.', 'The instructor already teaches in another organization at this time.'),
      'split_mismatch': _pick('مجموع مجموعات بعض المقررات لا يساوي عدد طلابها؛ صحّح توزيع المجموعات أولًا.', 'Some courses\' groups do not add up to their students; fix the group split first.'),
      'publish_blocked': _pick('لا يمكن نشر الجدول قبل معالجة الملاحظات المانعة.', 'The timetable cannot be published until the blocking issues are fixed.'),
      'council_decision_required': _pick('يلزم قرار مجلس الكلية (أو العميد عند التفويض) قبل النشر.', 'A faculty council decision (or the dean when delegated) is required before publishing.'),
      'import_illegal_rows': _pick('بعض الصفوف غير صالحة؛ راجع المعاينة.', 'Some rows are not valid; review the preview.'),
      'legal_target': _pick('اختر لقاءً أو نشاطًا لعرض المواعيد المتاحة.', 'Choose a meeting or an activity to see the available slots.'),
      'build_not_found': _pick('عملية البناء غير موجودة.', 'Build job not found.'),
      'revision_invalid': _pick('رقم المراجعة غير صالح؛ حدِّث الصفحة.', 'The revision number is not valid; reload the page.'),
      'op_unknown': _pick('عملية غير معروفة.', 'Unknown operation.'),
      'activity_not_found': _pick('النشاط غير موجود.', 'Activity not found.'),
      'day_invalid': _pick('اليوم غير معروف.', 'Unknown day.'),
      'period_not_found': _pick('الفترة غير موجودة.', 'Unknown period.'),
      'room_invalid': _pick('المكان غير صالح.', 'Invalid room.'),
      'room_not_found': _pick('المكان غير موجود.', 'Room not found.'),
      'swap_same': _pick('اختر لقاءين مختلفين.', 'Pick two different meetings.'),
      'finding_invalid': _pick('الملاحظة غير صالحة.', 'Invalid finding.'),
      'ops_invalid': _pick('لا توجد عمليات صالحة.', 'No valid operations.'),
      'build_mode': _pick('طريقة البناء غير معروفة.', 'Unknown build mode.'),
      'build_engine': _pick('نوع البناء غير معروف.', 'Unknown build engine.'),
      'limit_invalid': _pick('العدد المطلوب غير صالح.', 'Invalid limit.'),
      'label_invalid': _pick('وصف الخطوة غير صالح.', 'Invalid step label.'),
      'dry_run_invalid': _pick('قيمة المعاينة غير صالحة.', 'Invalid preview value.'),
      'only_legal_invalid': _pick('قيمة «الصالح فقط» غير صالحة.', 'Invalid “legal only” value.'),
      'rows_too_many': _pick('الملف كبير جدًّا: ألفا صف على الأكثر.', 'Too many rows: 2,000 at most.'),
      'council_date_invalid': _pick('تاريخ قرار المجلس غير صالح.', 'Invalid council decision date.'),
      'council_ref_invalid': _pick('رقم القرار غير صالح.', 'Invalid decision reference.'),
      'dean_ref_invalid': _pick('مرجع اعتماد العميد غير صالح.', "Invalid Dean's reference."),
      'date_invalid': _pick('التاريخ غير صالح.', 'Invalid date.'),
      'signoffs_missing': _pick('لم توقّع كل الأقسام المالكة للمقررات بعد.', 'Not every owning department has signed.'),
      'version_not_clean': _pick('لا تخرج النسخة من المسودة وبها تعارضات حرجة أو لقاءات بلا موعد.', 'Hard conflicts or unplaced meetings remain in the draft.'),
      'version_wrong_state': _pick('لا يمكن نقل النسخة إلى هذه المرحلة الآن.', 'The version cannot move to this stage now.'),
      'dept_decision_required': _pick('أدخل رقم قرار مجلس القسم وتاريخه.', 'Enter the department council decision number and date.'),
      'value_invalid': _pick('قيمة غير صالحة.', 'Invalid value.'),
    };

/// The text of one op the server skipped (`skipped[]` of an auto-place).
String govTtSkippedText(Map<String, dynamic> s) => _pick(asStr(s['text_ar']), asStr(s['text_en']));
