// lib/features/courses/projects/prj_models.dart — course projects («مشاريع الدورة», D-2760 …): the plain values the
// screens draw, parsed from the server's answers (contract: D:/platform/PROJECTS_CONTRACT.md, real payloads in
// test/fixtures/payloads/project_*.json). Pure Dart: no provider, no widget.
//
// A project the student has not unlocked is a [PrjLockedCard]: it has NO title, brief, deadline, mode or files (the
// server sends none), so a locked card cannot show what it does not have. The tolerant readers never throw on a
// missing key; a missing list is empty and a missing time is null.
library;

import 'package:flutter_education_app/features/admin/admin_common.dart' show asBool, asDouble, asInt, asMap, asMapList, asStr, asStrOrNull;

/// Kill switches (../back/features/platform/feature_catalog.py).
const kPrjFeatureKey = 'course.projects';
const kPrjCodeFeatureKey = 'course.projects.code';
const kPrjAutogradeFeatureKey = 'course.projects.autograde';
const kPrjSimilarityFeatureKey = 'course.projects.similarity';

/// Help ids of the three pages.
const kPrjHelpList = 'course.projects';
const kPrjHelpWorkspace = 'course.project.workspace';
const kPrjHelpGrading = 'course.project.grading';

/// A server time (`…Z`, an offset, or naive = UTC) as a UTC instant, or null.
DateTime? prjTime(dynamic v) {
  if (v is! String || v.trim().isEmpty) return null;
  final s = v.trim();
  final zoned = RegExp(r'(Z|[+-]\d{2}:?\d{2})$', caseSensitive: false).hasMatch(s);
  return DateTime.tryParse(zoned ? s : '${s}Z')?.toUtc();
}

String? _iso(DateTime? t) => t == null ? null : t.toUtc().toIso8601String();

List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) => [for (final x in asMapList(v)) f(x)];

// ── enums ────────────────────────────────────────────────────────────────────

enum PrjMode {
  individual,
  group;

  static PrjMode of(dynamic v) => '$v' == 'group' ? group : individual;
}

/// published | closed for students; draft | published | closed | archived for staff.
enum PrjStatus {
  draft,
  published,
  closed,
  archived;

  static PrjStatus of(dynamic v) => switch ('$v') {
        'draft' => draft,
        'closed' => closed,
        'archived' => archived,
        _ => published,
      };
}

enum PrjTeamFormation {
  teacher,
  self,
  random;

  static PrjTeamFormation of(dynamic v) => switch ('$v') {
        'self' => self,
        'random' => random,
        _ => teacher,
      };
}

enum PrjLatePolicy {
  none,
  accept,
  penalty;

  static PrjLatePolicy of(dynamic v) => switch ('$v') {
        'accept' => accept,
        'penalty' => penalty,
        _ => none,
      };
}

/// The student's own state of a project (`graded` = a PUBLISHED grade).
enum PrjState {
  notSubmitted('not_submitted'),
  submitted('submitted'),
  returned('returned'),
  graded('graded');

  const PrjState(this.wire);
  final String wire;
  static PrjState of(dynamic v) => values.firstWhere((s) => s.wire == '$v', orElse: () => notSubmitted);
}

/// A team's state on the staff side (`published` = grades published).
enum PrjTeamStatus {
  notSubmitted('not_submitted'),
  submitted('submitted'),
  returned('returned'),
  graded('graded'),
  published('published');

  const PrjTeamStatus(this.wire);
  final String wire;
  static PrjTeamStatus of(dynamic v) => values.firstWhere((s) => s.wire == '$v', orElse: () => notSubmitted);
}

/// The grading queue filter / a row's `grade_state`.
enum PrjGradeState {
  awaiting,
  returned,
  graded,
  published,
  notSubmitted;

  String get wire => switch (this) {
        awaiting => 'awaiting',
        returned => 'returned',
        graded => 'graded',
        published => 'published',
        notSubmitted => 'not_submitted',
      };
  static PrjGradeState of(dynamic v) => values.firstWhere((s) => s.wire == '$v', orElse: () => notSubmitted);
}

enum PrjRequirementKind {
  examFinished('exam_finished'),
  examPassed('exam_passed'),
  sessionCompleted('session_completed'),
  materialCompleted('material_completed'),
  opensAt('opens_at');

  const PrjRequirementKind(this.wire);
  final String wire;
  static PrjRequirementKind? of(dynamic v) {
    for (final k in values) {
      if (k.wire == '$v') return k;
    }
    return null;
  }
}

// ── requirements ─────────────────────────────────────────────────────────────

/// What a requirement line opens: an exam, a lesson or a material (null target = a generic line).
class PrjTarget {
  const PrjTarget({required this.type, this.examId, this.sessionId, this.materialId});

  /// `exam` | `session` | `material`.
  final String type;
  final int? examId;
  final int? sessionId;
  final int? materialId;

  static PrjTarget? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    int? id(String k) => j[k] == null ? null : asInt(j[k]);
    return PrjTarget(type: asStr(j['type']), examId: id('exam_id'), sessionId: id('session_id'), materialId: id('material_id'));
  }
}

/// One line of «ما يجب إنجازه أولًا». Student view: [done]; staff view: [id], [through], [position] (no [done]).
class PrjRequirement {
  const PrjRequirement({
    required this.kind,
    this.id,
    this.refId,
    this.through = false,
    this.position = 0,
    this.done = false,
    this.labelAr = '',
    this.labelEn = '',
    this.target,
    this.at,
  });

  final PrjRequirementKind kind;
  final int? id;
  final int? refId;

  /// Staff only: «كل ما قبله أيضًا» (the lessons up to this one).
  final bool through;
  final int position;
  final bool done;
  final String labelAr;
  final String labelEn;
  final PrjTarget? target;

  /// `opens_at` only.
  final DateTime? at;

  String label(bool ar) {
    final s = ar ? labelAr : labelEn;
    return s.isNotEmpty ? s : (ar ? labelEn : labelAr);
  }

  /// The body a create / PUT sends.
  Map<String, dynamic> toBody() => {'kind': kind.wire, 'ref_id': refId, 'through': through};

  static PrjRequirement? fromJson(Map<String, dynamic> j) {
    final k = PrjRequirementKind.of(j['kind']);
    if (k == null) return null;
    return PrjRequirement(
      kind: k,
      id: j['id'] == null ? null : asInt(j['id']),
      refId: j['ref_id'] == null ? null : asInt(j['ref_id']),
      through: asBool(j['through']),
      position: asInt(j['position']),
      done: asBool(j['done']),
      labelAr: asStr(j['label_ar']),
      labelEn: asStr(j['label_en']),
      target: PrjTarget.fromJson(j['target']),
      at: prjTime(j['at']),
    );
  }
}

List<PrjRequirement> _reqs(dynamic v) => [for (final x in asMapList(v)) ?PrjRequirement.fromJson(x)];

// ── cards (the student's list) ───────────────────────────────────────────────

/// A project row of the student's list: [PrjLockedCard] or [PrjUnlockedCard].
sealed class PrjCard {
  const PrjCard({required this.id, required this.position});
  final int id;
  final int position;

  bool get locked;

  static PrjCard fromJson(Map<String, dynamic> j) =>
      j['locked'] == true ? PrjLockedCard.fromJson(j) : PrjUnlockedCard.fromJson(j);
}

/// A locked project: ONLY the requirements and how many are done. Nothing else is ever sent.
class PrjLockedCard extends PrjCard {
  const PrjLockedCard({
    required super.id,
    required super.position,
    this.requirements = const [],
    this.unlockedCount = 0,
    this.totalCount = 0,
  });

  final List<PrjRequirement> requirements;
  final int unlockedCount;
  final int totalCount;

  @override
  bool get locked => true;

  /// The opening time when a requirement is «يفتح في …».
  DateTime? get opensAt {
    for (final r in requirements) {
      if (r.kind == PrjRequirementKind.opensAt && r.at != null) return r.at;
    }
    return null;
  }

  factory PrjLockedCard.fromJson(Map<String, dynamic> j) => PrjLockedCard(
        id: asInt(j['id']),
        position: asInt(j['position']),
        requirements: _reqs(j['requirements']),
        unlockedCount: asInt(j['unlocked_count']),
        totalCount: asInt(j['total_count']),
      );
}

/// A published grade as the student sees it on a card.
class PrjCardGrade {
  const PrjCardGrade({required this.finalPoints, required this.maxPoints});
  final double finalPoints;
  final double maxPoints;

  static PrjCardGrade? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    return PrjCardGrade(finalPoints: asDouble(j['final']), maxPoints: asDouble(j['max_points']));
  }
}

class PrjCardTeam {
  const PrjCardTeam({required this.id, required this.number, required this.name});
  final int id;
  final int number;
  final String name;

  static PrjCardTeam? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    return PrjCardTeam(id: asInt(j['id']), number: asInt(j['number']), name: asStr(j['name']));
  }
}

class PrjUnlockedCard extends PrjCard {
  const PrjUnlockedCard({
    required super.id,
    required super.position,
    required this.title,
    this.brief = '',
    this.mode = PrjMode.individual,
    this.status = PrjStatus.published,
    this.dueAt,
    this.dueEffective,
    this.state = PrjState.notSubmitted,
    this.grade,
    this.team,
  });

  final String title;
  final String brief;
  final PrjMode mode;
  final PrjStatus status;
  final DateTime? dueAt;
  final DateTime? dueEffective;
  final PrjState state;
  final PrjCardGrade? grade;
  final PrjCardTeam? team;

  @override
  bool get locked => false;

  factory PrjUnlockedCard.fromJson(Map<String, dynamic> j) => PrjUnlockedCard(
        id: asInt(j['id']),
        position: asInt(j['position']),
        title: asStr(j['title']),
        brief: asStr(j['brief']),
        mode: PrjMode.of(j['mode']),
        status: PrjStatus.of(j['status']),
        dueAt: prjTime(j['due_at']),
        dueEffective: prjTime(j['due_effective']),
        state: PrjState.of(j['state']),
        grade: PrjCardGrade.fromJson(j['grade']),
        team: PrjCardTeam.fromJson(j['team']),
      );
}

/// `GET /courses/{cid}/projects` for a student.
class PrjStudentList {
  const PrjStudentList({this.items = const [], this.canManage = false});
  final List<PrjCard> items;
  final bool canManage;

  factory PrjStudentList.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjStudentList(items: _list(j['items'], PrjCard.fromJson), canManage: asBool(j['can_manage']));
  }
}

// ── staff list ───────────────────────────────────────────────────────────────

class PrjCounts {
  const PrjCounts({this.unlocked = 0, this.teams = 0, this.submitted = 0, this.graded = 0, this.published = 0});
  final int unlocked;
  final int teams;
  final int submitted;
  final int graded;
  final int published;

  factory PrjCounts.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjCounts(
      unlocked: asInt(j['unlocked']),
      teams: asInt(j['teams']),
      submitted: asInt(j['submitted']),
      graded: asInt(j['graded']),
      published: asInt(j['published']),
    );
  }
}

class PrjStaffItem {
  const PrjStaffItem({
    required this.id,
    required this.title,
    required this.status,
    required this.mode,
    this.dueAt,
    this.position = 0,
    this.lockedVisibility = 'card',
    this.counts = const PrjCounts(),
  });

  final int id;
  final String title;
  final PrjStatus status;
  final PrjMode mode;
  final DateTime? dueAt;
  final int position;

  /// `card` | `hidden`.
  final String lockedVisibility;
  final PrjCounts counts;

  /// Teams waiting for a grade.
  int get awaiting => (counts.submitted - counts.graded).clamp(0, 1 << 30);

  factory PrjStaffItem.fromJson(Map<String, dynamic> j) => PrjStaffItem(
        id: asInt(j['id']),
        title: asStr(j['title']),
        status: PrjStatus.of(j['status']),
        mode: PrjMode.of(j['mode']),
        dueAt: prjTime(j['due_at']),
        position: asInt(j['position']),
        lockedVisibility: asStr(j['locked_visibility'], 'card'),
        counts: PrjCounts.fromJson(j['counts']),
      );
}

class PrjStaffList {
  const PrjStaffList({this.items = const [], this.canManage = false});
  final List<PrjStaffItem> items;
  final bool canManage;

  factory PrjStaffList.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjStaffList(items: _list(j['items'], PrjStaffItem.fromJson), canManage: asBool(j['can_manage']));
  }
}

/// Either list: [student] when the caller is a student, [staff] when the answer has `counts` in its items.
class PrjList {
  const PrjList({this.student = const PrjStudentList(), this.staff = const PrjStaffList(), this.isStaff = false});
  final PrjStudentList student;
  final PrjStaffList staff;
  final bool isStaff;

  bool get canManage => isStaff ? staff.canManage : student.canManage;
  bool get isEmpty => isStaff ? staff.items.isEmpty : student.items.isEmpty;

  factory PrjList.fromJson(dynamic v) {
    final j = asMap(v);
    final items = j['items'];
    // a staff row has `counts`; a student card has `locked`; an empty list is read as the viewer's `can_manage`
    final staff = items is List && items.isNotEmpty ? (items.first is Map && (items.first as Map).containsKey('counts')) : asBool(j['can_manage']);
    return staff
        ? PrjList(staff: PrjStaffList.fromJson(j), isStaff: true)
        : PrjList(student: PrjStudentList.fromJson(j));
  }
}

// ── the project ──────────────────────────────────────────────────────────────

class PrjCriterion {
  const PrjCriterion({this.id, required this.title, this.description, required this.points, this.position = 0});
  final int? id;
  final String title;
  final String? description;
  final double points;
  final int position;

  Map<String, dynamic> toBody() => {'title': title, 'description': description, 'points': points};

  factory PrjCriterion.fromJson(Map<String, dynamic> j) => PrjCriterion(
        id: j['id'] == null ? null : asInt(j['id']),
        title: asStr(j['title']),
        description: asStrOrNull(j['description']),
        points: asDouble(j['points']),
        position: asInt(j['position']),
      );
}

class PrjAttachment {
  const PrjAttachment({required this.id, required this.name, this.mime = '', this.size = 0, this.position = 0});
  final int id;
  final String name;
  final String mime;
  final int size;
  final int position;

  factory PrjAttachment.fromJson(Map<String, dynamic> j) => PrjAttachment(
        id: asInt(j['id']),
        name: asStr(j['name']),
        mime: asStr(j['mime']),
        size: asInt(j['size']),
        position: asInt(j['position']),
      );
}

class PrjStarterFile {
  const PrjStarterFile({required this.path, this.language = '', this.content = ''});
  final String path;
  final String language;
  final String content;

  Map<String, dynamic> toBody() => {'path': path, 'language': language, 'content': content};

  factory PrjStarterFile.fromJson(Map<String, dynamic> j) =>
      PrjStarterFile(path: asStr(j['path']), language: asStr(j['language']), content: asStr(j['content']));
}

/// A project: the staff object (every field) or the student's `project` (no starter files, requirements, version,
/// counts). The student view has [version] 0 and [lockedVisibility] `card`.
class PrjProject {
  const PrjProject({
    required this.id,
    this.courseId = 0,
    this.title = '',
    this.brief = '',
    this.description = '',
    this.status = PrjStatus.draft,
    this.mode = PrjMode.individual,
    this.teamMin = 1,
    this.teamMax = 1,
    this.teamFormation = PrjTeamFormation.teacher,
    this.teamLockAt,
    this.workspaceKinds = const ['document'],
    this.starterFiles = const [],
    this.opensAt,
    this.dueAt,
    this.latePolicy = PrjLatePolicy.none,
    this.latePenaltyPct,
    this.lateCutoffAt,
    this.maxPoints = 0,
    this.gradeModeSame = true,
    this.showRubric = true,
    this.lockedVisibility = 'card',
    this.position = 0,
    this.version = 0,
    this.publishedAt,
    this.requirements = const [],
    this.criteria = const [],
    this.attachments = const [],
    this.counts = const PrjCounts(),
    this.canManage = false,
    this.canGrade = false,
  });

  final int id;
  final int courseId;
  final String title;
  final String brief;
  final String description;
  final PrjStatus status;
  final PrjMode mode;
  final int teamMin;
  final int teamMax;
  final PrjTeamFormation teamFormation;
  final DateTime? teamLockAt;

  /// `python` | `cpp` | `document` | `files`.
  final List<String> workspaceKinds;
  final List<PrjStarterFile> starterFiles;
  final DateTime? opensAt;
  final DateTime? dueAt;
  final PrjLatePolicy latePolicy;
  final double? latePenaltyPct;
  final DateTime? lateCutoffAt;
  final double maxPoints;

  /// `grade_mode: same` (one grade for the whole team) or `individual`.
  final bool gradeModeSame;
  final bool showRubric;
  final String lockedVisibility;
  final int position;

  /// The optimistic-lock version a PUT must send back.
  final int version;
  final DateTime? publishedAt;
  final List<PrjRequirement> requirements;
  final List<PrjCriterion> criteria;
  final List<PrjAttachment> attachments;
  final PrjCounts counts;
  final bool canManage;
  final bool canGrade;

  bool get isGroup => mode == PrjMode.group;
  double get criteriaTotal => criteria.fold(0.0, (a, c) => a + c.points);

  /// The grade's maximum: the criteria's sum, or [maxPoints] when there are none.
  double get effectiveMax => criteria.isEmpty ? maxPoints : criteriaTotal;

  factory PrjProject.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjProject(
      id: asInt(j['id']),
      courseId: asInt(j['course_id']),
      title: asStr(j['title']),
      brief: asStr(j['brief']),
      description: asStr(j['description']),
      status: PrjStatus.of(j['status']),
      mode: PrjMode.of(j['mode']),
      teamMin: asInt(j['team_min'], 1),
      teamMax: asInt(j['team_max'], 1),
      teamFormation: PrjTeamFormation.of(j['team_formation']),
      teamLockAt: prjTime(j['team_lock_at']),
      workspaceKinds: [for (final k in (j['workspace_kinds'] is List ? j['workspace_kinds'] as List : const [])) '$k'],
      starterFiles: _list(j['starter_files'], PrjStarterFile.fromJson),
      opensAt: prjTime(j['opens_at']),
      dueAt: prjTime(j['due_at']),
      latePolicy: PrjLatePolicy.of(j['late_policy']),
      latePenaltyPct: j['late_penalty_pct'] == null ? null : asDouble(j['late_penalty_pct']),
      lateCutoffAt: prjTime(j['late_cutoff_at']),
      maxPoints: asDouble(j['max_points']),
      gradeModeSame: asStr(j['grade_mode'], 'same') != 'individual',
      showRubric: j['show_rubric'] == null ? true : asBool(j['show_rubric']),
      lockedVisibility: asStr(j['locked_visibility'], 'card'),
      position: asInt(j['position']),
      version: asInt(j['version']),
      publishedAt: prjTime(j['published_at']),
      requirements: _reqs(j['requirements']),
      criteria: _list(j['criteria'], PrjCriterion.fromJson),
      attachments: _list(j['attachments'], PrjAttachment.fromJson),
      counts: PrjCounts.fromJson(j['counts']),
      canManage: asBool(j['can_manage']),
      canGrade: asBool(j['can_grade']),
    );
  }
}

/// The create / PUT body (WHOLE object, every field) built from the editor's draft. [version] is sent on a PUT.
class PrjDraft {
  const PrjDraft({
    this.title = '',
    this.brief = '',
    this.description = '',
    this.mode = PrjMode.individual,
    this.teamMin = 2,
    this.teamMax = 4,
    this.teamFormation = PrjTeamFormation.self,
    this.teamLockAt,
    this.workspaceKinds = const ['document'],
    this.starterFiles = const [],
    this.requirements = const [],
    this.opensAt,
    this.dueAt,
    this.latePolicy = PrjLatePolicy.none,
    this.latePenaltyPct,
    this.lateCutoffAt,
    this.criteria = const [],
    this.maxPoints = 100,
    this.gradeModeSame = true,
    this.showRubric = true,
    this.lockedVisibility = 'card',
  });

  final String title;
  final String brief;
  final String description;
  final PrjMode mode;
  final int teamMin;
  final int teamMax;
  final PrjTeamFormation teamFormation;
  final DateTime? teamLockAt;
  final List<String> workspaceKinds;
  final List<PrjStarterFile> starterFiles;
  final List<PrjRequirement> requirements;
  final DateTime? opensAt;
  final DateTime? dueAt;
  final PrjLatePolicy latePolicy;
  final double? latePenaltyPct;
  final DateTime? lateCutoffAt;
  final List<PrjCriterion> criteria;
  final double maxPoints;
  final bool gradeModeSame;
  final bool showRubric;
  final String lockedVisibility;

  /// A draft that starts from an existing project (the editor of a saved one).
  factory PrjDraft.from(PrjProject p) => PrjDraft(
        title: p.title,
        brief: p.brief,
        description: p.description,
        mode: p.mode,
        teamMin: p.teamMin,
        teamMax: p.teamMax,
        teamFormation: p.teamFormation,
        teamLockAt: p.teamLockAt,
        workspaceKinds: p.workspaceKinds,
        starterFiles: p.starterFiles,
        requirements: p.requirements,
        opensAt: p.opensAt,
        dueAt: p.dueAt,
        latePolicy: p.latePolicy,
        latePenaltyPct: p.latePenaltyPct,
        lateCutoffAt: p.lateCutoffAt,
        criteria: p.criteria,
        maxPoints: p.maxPoints,
        gradeModeSame: p.gradeModeSame,
        showRubric: p.showRubric,
        lockedVisibility: p.lockedVisibility,
      );

  Map<String, dynamic> toBody({int? version}) => {
        'title': title.trim(),
        'brief': brief.trim(),
        'description': description,
        'mode': mode.name,
        'team_min': mode == PrjMode.group ? teamMin : 1,
        'team_max': mode == PrjMode.group ? teamMax : 1,
        'team_formation': teamFormation.name,
        'team_lock_at': _iso(teamLockAt),
        'workspace_kinds': workspaceKinds,
        'starter_files': [for (final f in starterFiles) f.toBody()],
        'requirements': [for (final r in requirements) r.toBody()],
        'opens_at': _iso(opensAt),
        'due_at': _iso(dueAt),
        'late_policy': latePolicy.name,
        'late_penalty_pct': latePolicy == PrjLatePolicy.penalty ? latePenaltyPct : null,
        'late_cutoff_at': latePolicy == PrjLatePolicy.penalty ? _iso(lateCutoffAt) : null,
        'criteria': [for (final c in criteria) c.toBody()],
        'max_points': maxPoints,
        'grade_mode': gradeModeSame ? 'same' : 'individual',
        'show_rubric': showRubric,
        'locked_visibility': lockedVisibility,
        'version': ?version,
      };
}

// ── teams ────────────────────────────────────────────────────────────────────

class PrjMember {
  const PrjMember({required this.id, required this.name, this.avatar, this.role = 'member', this.unlocked = true});
  final int id;
  final String name;
  final String? avatar;

  /// `leader` | `member` (an unassigned student has none).
  final String role;
  final bool unlocked;
  bool get isLeader => role == 'leader';

  factory PrjMember.fromJson(Map<String, dynamic> j) => PrjMember(
        id: asInt(j['id']),
        name: asStr(j['name']),
        avatar: asStrOrNull(j['avatar']),
        role: asStr(j['role'], 'member'),
        unlocked: j['unlocked'] == null ? true : asBool(j['unlocked']),
      );
}

/// A team: the student's own (`join_code` while joining is open) or a row of the staff's teams page.
class PrjTeam {
  const PrjTeam({
    required this.id,
    this.number = 0,
    this.name = '',
    this.solo = false,
    this.locked = false,
    this.members = const [],
    this.joinCode,
    this.dueOverrideAt,
    this.reopenUntil,
    this.status = PrjTeamStatus.notSubmitted,
  });

  final int id;
  final int number;
  final String name;
  final bool solo;
  final bool locked;
  final List<PrjMember> members;
  final String? joinCode;
  final DateTime? dueOverrideAt;
  final DateTime? reopenUntil;
  final PrjTeamStatus status;

  /// «فريق ٢» when the team has no name.
  String displayName(String Function(int n) unnamed) => name.trim().isEmpty ? unnamed(number) : name.trim();

  static PrjTeam? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    return PrjTeam(
      id: asInt(j['id']),
      number: asInt(j['number']),
      name: asStr(j['name']),
      solo: asBool(j['solo']),
      locked: asBool(j['locked']),
      members: _list(j['members'], PrjMember.fromJson),
      joinCode: asStrOrNull(j['join_code']),
      dueOverrideAt: prjTime(j['due_override_at']),
      reopenUntil: prjTime(j['reopen_until']),
      status: PrjTeamStatus.of(j['status']),
    );
  }
}

/// `GET …/teams` (and `random` / `lock`).
class PrjTeamsBody {
  const PrjTeamsBody({this.teams = const [], this.unassigned = const []});
  final List<PrjTeam> teams;
  final List<PrjMember> unassigned;

  factory PrjTeamsBody.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjTeamsBody(
      teams: [for (final x in asMapList(j['teams'])) ?PrjTeam.fromJson(x)],
      unassigned: _list(j['unassigned'], (m) => PrjMember.fromJson({...m, 'role': 'member'})),
    );
  }
}

// ── the student's page ───────────────────────────────────────────────────────

class PrjWorkspaceFile {
  const PrjWorkspaceFile({
    required this.path,
    this.kind = 'code',
    this.language = '',
    this.rev = 0,
    this.size = 0,
    this.updatedBy,
    this.updatedAt,
    this.mime,
  });
  final String path;

  /// `code` | `doc` (`.md`) | `upload`.
  final String kind;
  final String language;
  final int rev;
  final int size;
  final int? updatedBy;
  final DateTime? updatedAt;

  /// An upload's type (null for code / doc).
  final String? mime;

  bool get isUpload => kind == 'upload';
  bool get isDoc => kind == 'doc';
  bool get isCode => kind == 'code';

  /// The last segment of [path].
  String get name => path.contains('/') ? path.substring(path.lastIndexOf('/') + 1) : path;

  PrjWorkspaceFile copyWith({String? path, int? rev, int? size, DateTime? updatedAt, String? language, String? kind}) => PrjWorkspaceFile(
        path: path ?? this.path,
        kind: kind ?? this.kind,
        language: language ?? this.language,
        rev: rev ?? this.rev,
        size: size ?? this.size,
        updatedBy: updatedBy,
        updatedAt: updatedAt ?? this.updatedAt,
        mime: mime,
      );

  factory PrjWorkspaceFile.fromJson(Map<String, dynamic> j) => PrjWorkspaceFile(
        path: asStr(j['path']),
        kind: asStr(j['kind'], 'code'),
        language: asStr(j['language']),
        rev: asInt(j['rev']),
        size: asInt(j['size']),
        updatedBy: j['updated_by'] == null ? null : asInt(j['updated_by']),
        updatedAt: prjTime(j['updated_at']),
        mime: asStrOrNull(j['mime']),
      );
}

/// A submission. `status`: submitted | superseded | returned | graded.
class PrjSubmission {
  const PrjSubmission({
    required this.id,
    this.number = 1,
    this.submittedAt,
    this.submittedBy,
    this.lateDays = 0,
    this.status = 'submitted',
    this.note,
    this.returnNote,
    this.reopenUntil,
  });
  final int id;
  final int number;
  final DateTime? submittedAt;
  final int? submittedBy;
  final int lateDays;
  final String status;
  final String? note;
  final String? returnNote;
  final DateTime? reopenUntil;

  bool get isLate => lateDays > 0;

  /// The queue's `latest_submission` names the time `at`.
  factory PrjSubmission.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjSubmission(
      id: asInt(j['id']),
      number: asInt(j['number'], 1),
      submittedAt: prjTime(j['submitted_at'] ?? j['at']),
      submittedBy: j['submitted_by'] == null ? null : asInt(j['submitted_by']),
      lateDays: asInt(j['late_days']),
      status: asStr(j['status'], 'submitted'),
      note: asStrOrNull(j['note']),
      returnNote: asStrOrNull(j['return_note']),
      reopenUntil: prjTime(j['reopen_until']),
    );
  }
}

/// The student's PUBLISHED grade (`scores` is null when the rubric is hidden).
class PrjMyGrade {
  const PrjMyGrade({this.scores, this.subtotal = 0, this.penalty = 0, this.finalPoints = 0, this.maxPoints = 0, this.feedback = '', this.publishedAt});
  final Map<int, double>? scores;
  final double subtotal;
  final double penalty;
  final double finalPoints;
  final double maxPoints;
  final String feedback;
  final DateTime? publishedAt;

  static PrjMyGrade? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    return PrjMyGrade(
      scores: j['scores'] is Map ? _scores(j['scores']) : null,
      subtotal: asDouble(j['subtotal']),
      penalty: asDouble(j['penalty']),
      finalPoints: asDouble(j['final']),
      maxPoints: asDouble(j['max_points']),
      feedback: asStr(j['feedback']),
      publishedAt: prjTime(j['published_at']),
    );
  }
}

Map<int, double> _scores(dynamic v) => {
      for (final e in asMap(v).entries)
        if (int.tryParse(e.key) != null) int.parse(e.key): asDouble(e.value),
    };

/// `GET …/{pid}/me`: [PrjMeLocked] (the card, nothing else) or [PrjMeUnlocked].
sealed class PrjMe {
  const PrjMe();

  static PrjMe fromJson(dynamic v) {
    final j = asMap(v);
    return j['locked'] == true ? PrjMeLocked(PrjLockedCard.fromJson(j)) : PrjMeUnlocked.fromJson(j);
  }
}

class PrjMeLocked extends PrjMe {
  const PrjMeLocked(this.card);
  final PrjLockedCard card;
}

class PrjMeUnlocked extends PrjMe {
  const PrjMeUnlocked({
    required this.project,
    this.team,
    this.workspaceKinds = const [],
    this.files = const [],
    this.submissions = const [],
    this.grade,
    this.canSubmit = false,
    this.submitBlock,
    this.dueEffective,
    this.state = PrjState.notSubmitted,
  });

  final PrjProject project;
  final PrjTeam? team;
  final List<String> workspaceKinds;
  final List<PrjWorkspaceFile> files;

  /// Newest first.
  final List<PrjSubmission> submissions;
  final PrjMyGrade? grade;
  final bool canSubmit;

  /// A code (`deadline_passed`, `team_too_small`, …) when [canSubmit] is false.
  final String? submitBlock;
  final DateTime? dueEffective;
  final PrjState state;

  PrjSubmission? get latest => submissions.isEmpty ? null : submissions.first;

  factory PrjMeUnlocked.fromJson(dynamic v) {
    final j = asMap(v);
    final ws = asMap(j['workspace']);
    return PrjMeUnlocked(
      project: PrjProject.fromJson(j['project']),
      team: PrjTeam.fromJson(j['team']),
      workspaceKinds: [for (final k in (ws['kinds'] is List ? ws['kinds'] as List : const [])) '$k'],
      files: _list(ws['files'], PrjWorkspaceFile.fromJson),
      submissions: [for (final x in asMapList(j['submissions'])) PrjSubmission.fromJson(x)],
      grade: PrjMyGrade.fromJson(j['grade']),
      canSubmit: asBool(j['can_submit']),
      submitBlock: asStrOrNull(j['submit_block']),
      dueEffective: prjTime(j['due_effective']),
      state: PrjState.of(j['state']),
    );
  }
}

/// `POST …/me/submit` → the new submission and the refreshed `/me` body.
class PrjSubmitResult {
  const PrjSubmitResult({required this.submission, required this.me});
  final PrjSubmission submission;
  final PrjMe me;

  factory PrjSubmitResult.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjSubmitResult(submission: PrjSubmission.fromJson(j['submission']), me: PrjMe.fromJson(j['me']));
  }
}

/// A link to an attachment / a file (`GET …/attachments/{aid}/link`).
class PrjFileLink {
  const PrjFileLink({required this.url, this.name = '', this.mime = '', this.size = 0});
  final String url;
  final String name;
  final String mime;
  final int size;

  factory PrjFileLink.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjFileLink(url: asStr(j['url']), name: asStr(j['name']), mime: asStr(j['mime']), size: asInt(j['size']));
  }
}

// ── grading ──────────────────────────────────────────────────────────────────

class PrjQueueCounts {
  const PrjQueueCounts({this.awaiting = 0, this.returned = 0, this.graded = 0, this.published = 0, this.notSubmitted = 0});
  final int awaiting;
  final int returned;
  final int graded;
  final int published;
  final int notSubmitted;

  int of(PrjGradeState s) => switch (s) {
        PrjGradeState.awaiting => awaiting,
        PrjGradeState.returned => returned,
        PrjGradeState.graded => graded,
        PrjGradeState.published => published,
        PrjGradeState.notSubmitted => notSubmitted,
      };

  factory PrjQueueCounts.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjQueueCounts(
      awaiting: asInt(j['awaiting']),
      returned: asInt(j['returned']),
      graded: asInt(j['graded']),
      published: asInt(j['published']),
      notSubmitted: asInt(j['not_submitted']),
    );
  }
}

/// A member's final score on the latest submission (a draft too: [published] false), from the grading queue.
class PrjFinalScore {
  const PrjFinalScore({required this.studentId, required this.finalPoints, this.published = false});
  final int studentId;
  final double finalPoints;
  final bool published;

  factory PrjFinalScore.fromJson(Map<String, dynamic> j) => PrjFinalScore(
        studentId: asInt(j['student_id']),
        finalPoints: (j['final'] is num) ? (j['final'] as num).toDouble() : 0,
        published: asBool(j['published']),
      );
}

class PrjQueueItem {
  const PrjQueueItem({required this.team, this.latest, this.state = PrjGradeState.notSubmitted, this.finalScores = const []});
  final PrjTeam team;
  final PrjSubmission? latest;
  final PrjGradeState state;

  /// Each member's final score (empty until graded).
  final List<PrjFinalScore> finalScores;

  PrjFinalScore? scoreOf(int studentId) {
    for (final f in finalScores) {
      if (f.studentId == studentId) return f;
    }
    return null;
  }

  factory PrjQueueItem.fromJson(Map<String, dynamic> j) => PrjQueueItem(
        team: PrjTeam.fromJson(j['team']) ?? const PrjTeam(id: 0),
        latest: j['latest_submission'] is Map ? PrjSubmission.fromJson(j['latest_submission']) : null,
        state: PrjGradeState.of(j['grade_state']),
        finalScores: _list(j['final_scores'], PrjFinalScore.fromJson),
      );
}

/// `GET …/grading` (50 per page; [nextCursor] null = the last page).
class PrjQueue {
  const PrjQueue({this.counts = const PrjQueueCounts(), this.items = const [], this.nextCursor, this.maxPoints = 0});
  final PrjQueueCounts counts;

  /// The project's total points (the export's «من»).
  final double maxPoints;
  final List<PrjQueueItem> items;
  final String? nextCursor;

  factory PrjQueue.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjQueue(
      counts: PrjQueueCounts.fromJson(j['counts']),
      items: _list(j['items'], PrjQueueItem.fromJson),
      nextCursor: asStrOrNull(j['next_cursor']),
      maxPoints: j['max_points'] is num ? (j['max_points'] as num).toDouble() : 0,
    );
  }
}

/// The rubric block of a review.
class PrjRubric {
  const PrjRubric({
    this.criteria = const [],
    this.maxPoints = 0,
    this.gradeModeSame = true,
    this.showRubric = true,
    this.latePolicy = PrjLatePolicy.none,
    this.latePenaltyPct,
  });
  final List<PrjCriterion> criteria;
  final double maxPoints;
  final bool gradeModeSame;
  final bool showRubric;
  final PrjLatePolicy latePolicy;
  final double? latePenaltyPct;

  factory PrjRubric.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjRubric(
      criteria: _list(j['criteria'], PrjCriterion.fromJson),
      maxPoints: asDouble(j['max_points']),
      gradeModeSame: asStr(j['grade_mode'], 'same') != 'individual',
      showRubric: j['show_rubric'] == null ? true : asBool(j['show_rubric']),
      latePolicy: PrjLatePolicy.of(j['late_policy']),
      latePenaltyPct: j['late_penalty_pct'] == null ? null : asDouble(j['late_penalty_pct']),
    );
  }
}

/// A file of a review: [content] for text, [link] for a binary.
class PrjReviewFile {
  const PrjReviewFile({required this.path, this.kind = 'code', this.language = '', this.size = 0, this.content, this.link});
  final String path;
  final String kind;
  final String language;
  final int size;
  final String? content;
  final String? link;

  factory PrjReviewFile.fromJson(Map<String, dynamic> j) => PrjReviewFile(
        path: asStr(j['path']),
        kind: asStr(j['kind'], 'code'),
        language: asStr(j['language']),
        size: asInt(j['size']),
        content: j['content'] == null ? null : '${j['content']}',
        link: asStrOrNull(j['link']),
      );
}

class PrjContribution {
  const PrjContribution({
    required this.studentId,
    required this.name,
    this.avatar,
    this.saves = 0,
    this.runs = 0,
    this.files = 0,
    this.versions = 0,
    this.submissions = 0,
    this.lastAt,
  });
  final int studentId;
  final String name;
  final String? avatar;
  final int saves;
  final int runs;
  final int files;
  final int versions;
  final int submissions;
  final DateTime? lastAt;

  factory PrjContribution.fromJson(Map<String, dynamic> j) {
    final s = asMap(j['student']);
    return PrjContribution(
      studentId: asInt(s['id']),
      name: asStr(s['name']),
      avatar: asStrOrNull(s['avatar']),
      saves: asInt(j['saves']),
      runs: asInt(j['runs']),
      files: asInt(j['files']),
      versions: asInt(j['versions']),
      submissions: asInt(j['submissions']),
      lastAt: prjTime(j['last_at']),
    );
  }
}

/// One student's grade row in a review (every field, including the private note).
class PrjGradeRow {
  const PrjGradeRow({
    required this.studentId,
    this.scores = const {},
    this.subtotal = 0,
    this.penaltyAuto = 0,
    this.penalty = 0,
    this.penaltyOverrideReason,
    this.finalPoints = 0,
    this.feedback = '',
    this.privateNote = '',
    this.gradedAt,
    this.publishedAt,
  });
  final int studentId;
  final Map<int, double> scores;
  final double subtotal;
  final double penaltyAuto;
  final double penalty;
  final String? penaltyOverrideReason;
  final double finalPoints;
  final String feedback;
  final String privateNote;
  final DateTime? gradedAt;
  final DateTime? publishedAt;

  bool get published => publishedAt != null;

  /// A project with no criteria keeps its total under the key `total`.
  double? get total => scores.isEmpty ? null : scores.values.fold<double>(0, (a, b) => a + b);

  factory PrjGradeRow.fromJson(Map<String, dynamic> j) => PrjGradeRow(
        studentId: asInt(j['student_id']),
        scores: j['scores'] is Map ? _scores(j['scores']) : const {},
        subtotal: asDouble(j['subtotal']),
        penaltyAuto: asDouble(j['penalty_auto']),
        penalty: asDouble(j['penalty']),
        penaltyOverrideReason: asStrOrNull(j['penalty_override_reason']),
        finalPoints: asDouble(j['final']),
        feedback: asStr(j['feedback']),
        privateNote: asStr(j['private_note']),
        gradedAt: prjTime(j['graded_at']),
        publishedAt: prjTime(j['published_at']),
      );
}

/// `GET …/teams/{tid}/review` (also what `PUT …/grade` and `POST …/return` answer).
class PrjReview {
  const PrjReview({
    this.rubric = const PrjRubric(),
    required this.team,
    this.submission,
    this.files = const [],
    this.history = const [],
    this.contribution = const [],
    this.grades = const [],
    this.suggestedPenalty = 0,
    this.version = 0,
  });
  final PrjRubric rubric;
  final PrjTeam team;
  final PrjSubmission? submission;
  final List<PrjReviewFile> files;
  final List<PrjSubmission> history;
  final List<PrjContribution> contribution;
  final List<PrjGradeRow> grades;
  final double suggestedPenalty;

  /// The optimistic-lock version a grade PUT must send back.
  final int version;

  PrjGradeRow? gradeOf(int studentId) {
    for (final g in grades) {
      if (g.studentId == studentId) return g;
    }
    return null;
  }

  factory PrjReview.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjReview(
      rubric: PrjRubric.fromJson(j['project_rubric']),
      team: PrjTeam.fromJson(j['team']) ?? const PrjTeam(id: 0),
      submission: j['submission'] is Map ? PrjSubmission.fromJson(j['submission']) : null,
      files: _list(j['files'], PrjReviewFile.fromJson),
      history: [for (final x in asMapList(j['history'])) PrjSubmission.fromJson(x)],
      contribution: _list(j['contribution'], PrjContribution.fromJson),
      grades: _list(j['grades'], PrjGradeRow.fromJson),
      suggestedPenalty: asDouble(j['suggested_penalty']),
      version: asInt(j['version']),
    );
  }
}

/// One member of a grade PUT.
class PrjMemberGrade {
  const PrjMemberGrade({required this.studentId, this.scores, this.penaltyOverride, this.reason, this.privateNote});
  final int studentId;

  /// criterion id → points (key `total` for a project with no criteria).
  final Map<String, double>? scores;
  final double? penaltyOverride;
  final String? reason;
  final String? privateNote;

  Map<String, dynamic> toBody() => {
        'student_id': studentId,
        'scores': ?scores,
        'penalty_override': ?penaltyOverride,
        'reason': ?reason,
        'private_note': ?privateNote,
      };
}

/// `POST …/grades/publish` → how many students and teams.
class PrjPublishResult {
  const PrjPublishResult({this.students = 0, this.teams = 0});
  final int students;
  final int teams;

  factory PrjPublishResult.fromJson(dynamic v) {
    final j = asMap(v);
    int n(dynamic x) => x is List ? x.length : asInt(x);
    return PrjPublishResult(students: n(j['published']), teams: n(j['teams']));
  }
}

// ── workspace (B2) and runs (B3) ─────────────────────────────────────────────

/// A person as the workspace names them (`by`, `created_by`).
class PrjPerson {
  const PrjPerson({required this.id, this.name = '', this.avatar});
  final int id;
  final String name;
  final String? avatar;

  static PrjPerson? fromJson(dynamic v) {
    if (v is! Map) return null;
    final j = asMap(v);
    return PrjPerson(id: asInt(j['id']), name: asStr(j['name']), avatar: asStrOrNull(j['avatar']));
  }
}

/// `GET …/me/files` → the team's files and the quota.
class PrjFilesBody {
  const PrjFilesBody({this.files = const [], this.usedBytes = 0, this.maxFiles = 20, this.maxBytes = 300 * 1024 * 1024});
  final List<PrjWorkspaceFile> files;
  final int usedBytes;
  final int maxFiles;
  final int maxBytes;

  factory PrjFilesBody.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjFilesBody(
      files: _list(j['files'], PrjWorkspaceFile.fromJson),
      usedBytes: asInt(j['used_bytes']),
      maxFiles: asInt(j['max_files'], 20),
      maxBytes: asInt(j['max_bytes'], 300 * 1024 * 1024),
    );
  }
}

/// `GET …/me/files?path=` → the meta and the text ([content] is null for an upload: open it through its link).
class PrjFileContent {
  const PrjFileContent({required this.file, this.content});
  final PrjWorkspaceFile file;
  final String? content;

  factory PrjFileContent.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjFileContent(file: PrjWorkspaceFile.fromJson(j), content: j['content'] == null ? null : '${j['content']}');
  }
}

/// `PUT …/me/files` → the stored revision.
class PrjFileSaved {
  const PrjFileSaved({required this.path, required this.rev, this.size = 0, this.updatedAt});
  final String path;
  final int rev;
  final int size;
  final DateTime? updatedAt;

  factory PrjFileSaved.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjFileSaved(path: asStr(j['path']), rev: asInt(j['rev']), size: asInt(j['size']), updatedAt: prjTime(j['updated_at']));
  }
}

/// The body of a 409 `file_changed`: the stored revision a teammate wrote (or [deleted]).
class PrjFileConflict {
  const PrjFileConflict({required this.rev, this.by, this.content, this.updatedAt, this.deleted = false});
  final int rev;
  final PrjPerson? by;
  final String? content;
  final DateTime? updatedAt;
  final bool deleted;

  /// From the `detail` map of the 409 (`apiErrorDetail(e)`).
  factory PrjFileConflict.fromDetail(Map<String, dynamic> d) => PrjFileConflict(
        rev: asInt(d['rev']),
        by: PrjPerson.fromJson(d['by']),
        content: d['content'] == null ? null : '${d['content']}',
        updatedAt: prjTime(d['updated_at']),
        deleted: asBool(d['deleted']),
      );
}

/// A saved version of the team's files («النسخ السابقة»).
class PrjVersion {
  const PrjVersion({required this.id, this.label = '', this.auto = false, this.createdAt, this.createdBy, this.files = 0, this.size = 0});
  final int id;
  final String label;

  /// Made by the server (a submission, an hour of changes, before a restore), not by a person's «احفظ نسخة».
  final bool auto;
  final DateTime? createdAt;
  final PrjPerson? createdBy;
  final int files;
  final int size;

  factory PrjVersion.fromJson(Map<String, dynamic> j) => PrjVersion(
        id: asInt(j['id']),
        label: asStr(j['label']),
        auto: asBool(j['auto']),
        createdAt: prjTime(j['created_at']),
        createdBy: PrjPerson.fromJson(j['created_by']),
        files: asInt(j['files']),
        size: asInt(j['size']),
      );
}

/// `GET …/me/versions` (newest first) and the cap.
class PrjVersionsBody {
  const PrjVersionsBody({this.items = const [], this.max = 50});
  final List<PrjVersion> items;
  final int max;

  factory PrjVersionsBody.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjVersionsBody(items: _list(j['items'], PrjVersion.fromJson), max: asInt(j['max'], 50));
  }
}

/// A file of a version: text in [content], an upload through [url].
class PrjVersionFile {
  const PrjVersionFile({required this.path, this.kind = 'code', this.language = '', this.size = 0, this.mime, this.content, this.url});
  final String path;
  final String kind;
  final String language;
  final int size;
  final String? mime;
  final String? content;
  final String? url;

  factory PrjVersionFile.fromJson(Map<String, dynamic> j) => PrjVersionFile(
        path: asStr(j['path']),
        kind: asStr(j['kind'], 'code'),
        language: asStr(j['language']),
        size: asInt(j['size']),
        mime: asStrOrNull(j['mime']),
        content: j['content'] == null ? null : '${j['content']}',
        url: asStrOrNull(j['url']),
      );
}

/// `GET …/me/versions/{vid}` → the version and its manifest (no contents).
class PrjVersionDetail {
  const PrjVersionDetail({required this.version, this.manifest = const []});
  final PrjVersion version;
  final List<PrjVersionFile> manifest;

  factory PrjVersionDetail.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjVersionDetail(version: PrjVersion.fromJson(j), manifest: _list(j['manifest'], PrjVersionFile.fromJson));
  }
}

/// `POST …/me/uploads/presign` → where to PUT the bytes (with EXACTLY [contentType]), then confirm [objectKey].
class PrjPresign {
  const PrjPresign({required this.uploadUrl, required this.objectKey, this.contentType = 'application/octet-stream', this.expiresIn = 0});
  final String uploadUrl;
  final String objectKey;
  final String contentType;
  final int expiresIn;

  factory PrjPresign.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjPresign(
      uploadUrl: asStr(j['upload_url']),
      objectKey: asStr(j['object_key']),
      contentType: asStr(j['content_type'], 'application/octet-stream'),
      expiresIn: asInt(j['expires_in']),
    );
  }
}

/// A run's languages (B3).
enum PrjRunLanguage {
  python,
  cpp;

  String get wire => name;

  /// The language of a project's workspace kinds a file at [path] runs with, or null when it is not runnable.
  static PrjRunLanguage? forPath(String path, List<String> kinds) {
    final p = path.toLowerCase();
    if (kinds.contains('python') && p.endsWith('.py')) return python;
    if (kinds.contains('cpp') && (p.endsWith('.cpp') || p.endsWith('.cc') || p.endsWith('.cxx') || p.endsWith('.h') || p.endsWith('.hpp'))) return cpp;
    return null;
  }
}

/// An unsaved editor buffer sent with a run (not saved by it).
class PrjRunFile {
  const PrjRunFile(this.path, this.content);
  final String path;
  final String content;
  Map<String, dynamic> toBody() => {'path': path, 'content': content};
}

/// `POST …/me/run` / `…/teams/{tid}/run`.
class PrjRunRequest {
  const PrjRunRequest({required this.language, this.entry, this.stdin = '', this.overrides = const [], this.onlyOverrides = false});
  final PrjRunLanguage language;

  /// Python's entry file (the server defaults to `main.py`); C++ compiles every source and takes none.
  final String? entry;
  final String stdin;
  final List<PrjRunFile> overrides;

  /// Staff only: run exactly [overrides] (a submission's frozen files).
  final bool onlyOverrides;

  Map<String, dynamic> toBody() => {
        'language': language.wire,
        if (entry != null && language == PrjRunLanguage.python) 'entry': entry,
        'stdin': stdin,
        'overrides': [for (final f in overrides) f.toBody()],
        if (onlyOverrides) 'only_overrides': true,
      };
}

enum PrjRunStatus {
  ok,
  compileError,
  runtimeError,
  timeout,
  memory,
  outputLimit;

  static PrjRunStatus of(dynamic v) => switch ('$v') {
        'compile_error' => compileError,
        'runtime_error' => runtimeError,
        'timeout' => timeout,
        'memory' => memory,
        'output_limit' => outputLimit,
        _ => ok,
      };
}

/// A run's answer: what the program printed and how it ended.
class PrjRunResult {
  const PrjRunResult({
    this.status = PrjRunStatus.ok,
    this.stdout = '',
    this.stderr = '',
    this.compileOutput = '',
    this.exitCode,
    this.timeMs = 0,
    this.truncated = false,
  });
  final PrjRunStatus status;
  final String stdout;
  final String stderr;
  final String compileOutput;

  /// 128 + n for a signal; null when nothing ran (a compile error).
  final int? exitCode;
  final int timeMs;
  final bool truncated;

  /// Everything the console shows, in the order it happened.
  String get console => [
        if (compileOutput.trim().isNotEmpty) compileOutput.trimRight(),
        if (stdout.isNotEmpty) stdout.trimRight(),
        if (stderr.trim().isNotEmpty) stderr.trimRight(),
      ].join('\n');

  factory PrjRunResult.fromJson(dynamic v) {
    final j = asMap(v);
    return PrjRunResult(
      status: PrjRunStatus.of(j['status']),
      stdout: asStr(j['stdout']),
      stderr: asStr(j['stderr']),
      compileOutput: asStr(j['compile_output']),
      exitCode: j['exit_code'] == null ? null : asInt(j['exit_code']),
      timeMs: asInt(j['time_ms']),
      truncated: asBool(j['truncated']),
    );
  }
}
