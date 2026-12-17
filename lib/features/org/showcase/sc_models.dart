// lib/features/org/showcase/sc_models.dart — the pure data of the Projects Showcase (D-2740..; SHOWCASE_PLAN §3 / §5):
// cards, the project page, the main-page bundle, «مشاريعي», the curation board, the settings, the filter and its
// query map, the team line (hidden names stay hidden) and the stage tracker. Parsers are tolerant: a missing key
// becomes a default, so an older or newer server never throws. No widgets, no network.
library;

import '../../../core/plural.dart';
import '../../admin/admin_common.dart' show asBool, asInt, asMap, asMapList, asStr, asStrOrNull, t;
import 'sc_texts.dart';

/// Server dates are naive UTC (`2026-12-01T10:00:00`); read them as UTC.
DateTime? scDate(dynamic v) {
  final s = asStrOrNull(v);
  if (s == null || s.isEmpty) return null;
  final hasZone = s.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s);
  return DateTime.tryParse(hasZone ? s : '${s}Z');
}

List<String> _strings(dynamic v) => v is List ? [for (final e in v) if (e != null) '$e'] : <String>[];

int? _intOrNull(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));

// ── award ───────────────────────────────────────────────────────────────────

/// An award on a highlight: [key] + the organization's names when it renamed it.
class ScAward {
  const ScAward({required this.key, this.labelAr, this.labelEn, this.scope = '', this.year = 0});

  final String key;
  final String? labelAr;
  final String? labelEn;

  /// `org` · `program` · `level` — where it was given (empty on the settings list).
  final String scope;
  final int year;

  String get label => scAwardLabel(key, labelAr: labelAr, labelEn: labelEn);

  factory ScAward.fromJson(dynamic json) {
    final j = json is String ? {'key': json} : asMap(json);
    return ScAward(
      key: asStr(j['key'] ?? j['award_key']),
      labelAr: asStrOrNull(j['label_ar'] ?? j['name_ar']),
      labelEn: asStrOrNull(j['label_en'] ?? j['name_en']),
      scope: asStr(j['scope']),
      year: asInt(j['year']),
    );
  }

  Map<String, dynamic> toJson() => {'key': key, 'label_ar': labelAr, 'label_en': labelEn};
}

// ── team ────────────────────────────────────────────────────────────────────

/// One team member as the server shows them to ME: a hidden name arrives empty (or with `show_name: false`).
class ScMember {
  const ScMember({
    required this.userId,
    this.name = '',
    this.avatar,
    this.kind = 'student',
    this.roleLabel = '',
    this.showName = true,
    this.consent = 'pending',
    this.levelLabel,
    this.hidden = false,
  });

  final int userId;
  final String name;
  final String? avatar;

  /// `student` · `supervisor` (a co-supervisor).
  final String kind;
  final String roleLabel;
  final bool showName;
  final String consent;
  final String? levelLabel;

  /// The server masked this member for me (`hidden: true`, no user id, the name is «عضو في الفريق»).
  final bool hidden;

  bool get isStudent => kind != 'supervisor';

  /// The name may be drawn: the member allowed it, the server did not mask it, and it sent one.
  bool get nameShown => showName && !hidden && name.trim().isNotEmpty;

  /// What to write for this person: their name, or «عضو في الفريق».
  String get displayName => nameShown ? name.trim() : t('عضو في الفريق', 'A team member');

  factory ScMember.fromJson(dynamic json) {
    final j = asMap(json);
    final shown = j['show_name'] is bool ? j['show_name'] as bool : true;
    final hidden = asBool(j['hidden']);
    // a hidden name never reaches the model, even when the server sends it to the team (a PATCH re-sends ids only)
    return ScMember(
      userId: asInt(j['user_id'] ?? j['id']),
      name: hidden || !shown ? '' : asStr(j['name']),
      avatar: hidden ? null : asStrOrNull(j['avatar']),
      kind: asStr(j['kind'], 'student'),
      roleLabel: asStr(j['role_label']),
      showName: shown && !hidden,
      consent: asStr(j['consent'], 'pending'),
      levelLabel: asStrOrNull(j['level_label']),
      hidden: hidden,
    );
  }

  Map<String, dynamic> toBody() => {'user_id': userId, 'role_label': roleLabel, 'show_name': showName, 'kind': kind};
}

/// «عضو في الفريق» for one hidden member, «فريق من N طلاب» when nobody shows a name, else the first two names and
/// «و N آخرين». [students] is the whole student team (hidden names included); [max] names are written.
String scTeamLine(List<ScMember> students, {int max = 2}) {
  if (students.isEmpty) return '';
  final shown = [for (final m in students) if (m.nameShown) m.name.trim()];
  final total = students.length;
  if (shown.isEmpty) {
    return total == 1
        ? t('عضو في الفريق', 'A team member')
        : countText(total,
            ar1: 'فريق من طالب', ar2: 'فريق من طالبين', arFew: 'فريق من {n} طلاب', arMany: 'فريق من {n} طالبًا',
            en1: 'A team of 1 student', en: 'A team of {n} students');
  }
  final head = shown.take(max).join(t('، ', ', '));
  final rest = total - shown.take(max).length;
  if (rest <= 0) return head;
  return t('$head و', '$head and ') +
      countText(rest,
          ar1: 'عضو آخر', ar2: 'عضوين آخرين', arFew: '{n} أعضاء آخرين', arMany: '{n} عضوًا آخرين',
          en1: '1 other', en: '{n} others');
}

/// The masked name the server writes for a hidden member (both languages).
const scHiddenNames = {'عضو في الفريق', 'Team member'};

/// The card's student team. The server sends `team: {count, names[≤6], line_ar, line_en}` (masked names read
/// «عضو في الفريق»); the names become members and hidden ones pad the list up to `count`, so [scTeamLine] counts
/// right. A list of member maps (an older answer, the fake) is read as members.
List<ScMember> scCardStudents(dynamic team) {
  if (team is List) {
    return [for (final m in asMapList(team)) ScMember.fromJson(m)].where((m) => m.isStudent).toList();
  }
  final j = asMap(team);
  if (j.isEmpty) return const [];
  final names = _strings(j['names']);
  final out = [
    for (final n in names)
      scHiddenNames.contains(n.trim())
          ? const ScMember(userId: 0, showName: false, hidden: true, consent: 'accepted')
          : ScMember(userId: 0, name: n, consent: 'accepted'),
  ];
  final count = asInt(j['count'], out.length);
  while (out.length < count) {
    out.add(const ScMember(userId: 0, showName: false, hidden: true, consent: 'accepted'));
  }
  return out;
}

// ── cards ───────────────────────────────────────────────────────────────────

/// A project as the lists draw it (featured row, shelves, grid, «مشاريعي», the curation board).
class ScCard {
  const ScCard({
    required this.id,
    this.title = '',
    this.summary = '',
    this.coverUrl,
    this.programId,
    this.programTitle = '',
    this.levelKey = '',
    this.levelLabel = '',
    this.year = 0,
    this.tags = const [],
    this.likesCount = 0,
    this.savesCount = 0,
    this.viewsCount = 0,
    this.students = const [],
    this.awards = const [],
    this.status = 'approved',
    this.stage = '',
    this.origin = 'self',
    this.liked = false,
    this.saved = false,
    this.featured = false,
    this.hideNames = false,
    this.supervisorName,
    this.hasSupervisor = false,
    this.recommendedToOrg = false,
    this.submittedAt,
    this.approvedAt,
    this.decisionNote = '',
    this.version = 1,
    this.pendingConsents = 0,
  });

  final int id;
  final String title;
  final String summary;
  final String? coverUrl;
  final int? programId;
  final String programTitle;
  final String levelKey;
  final String levelLabel;
  final int year;
  final List<String> tags;
  final int likesCount;
  final int savesCount;
  final int viewsCount;

  /// The student team as shown to me (hidden names carry no name).
  final List<ScMember> students;
  final List<ScAward> awards;
  final String status;
  final String stage;
  final String origin;
  final bool liked;
  final bool saved;
  final bool featured;
  final bool hideNames;
  final String? supervisorName;
  final bool hasSupervisor;
  final bool recommendedToOrg;
  final DateTime? submittedAt;
  final DateTime? approvedAt;
  final String decisionNote;
  final int version;
  final int pendingConsents;

  String get teamLine => scTeamLine(students);
  String get statusLabel => scStatusLabel(status, stage: stage);
  ScAward? get topAward => awards.isEmpty ? null : awards.first;

  /// «قسم · الفرقة · السنة» for the chips; empty parts are left out.
  List<String> get chips => [
        if (programTitle.isNotEmpty) programTitle,
        if (levelLabel.isNotEmpty) levelLabel,
        if (year > 0) _yearLabel(year),
      ];

  factory ScCard.fromJson(dynamic json) {
    final j = asMap(json);
    final review = asMap(j['review']);
    final students = scCardStudents(j['team'] ?? j['members']);
    final sup = asMap(j['supervisor'] ?? review['supervisor']);
    final program = asMap(j['program']);
    final level = j['level'] is Map ? asMap(j['level']) : const <String, dynamic>{};
    final cover = j['cover'];
    return ScCard(
      id: asInt(j['id']),
      title: asStr(j['title']),
      summary: asStr(j['summary']),
      coverUrl: asStrOrNull(j['cover_thumb_url'] ??
          j['cover_url'] ??
          j['cover_thumb'] ??
          (cover is String ? cover : asMap(cover)['thumb_url'])),
      programId: _intOrNull(j['program_id'] ?? program['id']),
      programTitle: _bi(j, 'program_title', program),
      levelKey: asStr(level['key'] ?? j['level_key']),
      levelLabel: level.isNotEmpty ? _bi(level, 'label') : asStr(j['level_label'] ?? (j['level'] is String ? j['level'] : null)),
      year: asInt(j['year']),
      tags: _strings(j['tags']),
      likesCount: asInt(j['likes_count']),
      savesCount: asInt(j['saves_count']),
      viewsCount: asInt(j['views_count']),
      students: students,
      awards: [for (final a in (j['awards'] is List ? j['awards'] as List : const [])) ScAward.fromJson(a)],
      status: asStr(j['status'], 'approved'),
      stage: asStr(j['stage']),
      origin: asStr(j['origin'], 'self'),
      liked: asBool(j['liked']),
      saved: asBool(j['saved']),
      featured: asBool(j['featured']),
      hideNames: asBool(j['hide_names']),
      supervisorName: asStrOrNull(sup['name'] ?? j['supervisor_name']),
      hasSupervisor: sup.isNotEmpty || j['supervisor_id'] != null || asBool(j['has_supervisor']),
      recommendedToOrg: asBool(j['recommended_to_org'] ?? review['recommended_to_org']),
      submittedAt: scDate(j['submitted_at'] ?? review['submitted_at']),
      approvedAt: scDate(j['approved_at']),
      decisionNote: asStr(j['decision_note'] ?? review['decision_note']),
      version: asInt(j['version'], 1),
      pendingConsents: asInt(j['pending_consents']),
    );
  }

  ScCard copyWith({bool? liked, bool? saved, int? likesCount, int? savesCount, String? status, String? stage}) => ScCard(
        id: id,
        title: title,
        summary: summary,
        coverUrl: coverUrl,
        programId: programId,
        programTitle: programTitle,
        levelKey: levelKey,
        levelLabel: levelLabel,
        year: year,
        tags: tags,
        likesCount: likesCount ?? this.likesCount,
        savesCount: savesCount ?? this.savesCount,
        viewsCount: viewsCount,
        students: students,
        awards: awards,
        status: status ?? this.status,
        stage: stage ?? this.stage,
        origin: origin,
        liked: liked ?? this.liked,
        saved: saved ?? this.saved,
        featured: featured,
        hideNames: hideNames,
        supervisorName: supervisorName,
        hasSupervisor: hasSupervisor,
        recommendedToOrg: recommendedToOrg,
        submittedAt: submittedAt,
        approvedAt: approvedAt,
        decisionNote: decisionNote,
        version: version,
        pendingConsents: pendingConsents,
      );
}

/// «2026/2027» from the start year.
String _yearLabel(int y) => '$y/${y + 1}';

String scYearLabel(int y) => _yearLabel(y);

/// The [stem]_ar / [stem]_en of [j] by language (falling back to the other one, then to a plain [stem]); when
/// there is none, the same from a nested map's `title` / `name`.
String _bi(Map<String, dynamic> j, String stem, [Map<String, dynamic> nested = const {}]) {
  final ar = t('ar', 'en') == 'ar';
  String? pick(Map<String, dynamic> m, String k) {
    final a = asStrOrNull(m['${k}_ar']), e = asStrOrNull(m['${k}_en']);
    final v = ar ? (a ?? e) : (e ?? a);
    return v == null || v.isEmpty ? null : v;
  }

  return pick(j, stem) ??
      asStrOrNull(j[stem]) ??
      pick(nested, 'title') ??
      pick(nested, 'name') ??
      asStr(nested['title'] ?? nested['name']);
}

// ── project page ────────────────────────────────────────────────────────────

class ScMedia {
  const ScMedia({
    required this.id,
    this.kind = 'image',
    this.name = '',
    this.caption = '',
    this.thumbUrl,
    this.url,
    this.size = 0,
    this.isCover = false,
  });

  final int id;

  /// `image` · `pdf` · `video`.
  final String kind;
  final String name;
  final String caption;
  final String? thumbUrl;
  final String? url;
  final int size;
  final bool isCover;

  factory ScMedia.fromJson(dynamic json) {
    final j = asMap(json);
    return ScMedia(
      id: asInt(j['id']),
      kind: asStr(j['kind'], 'image'),
      name: asStr(j['name']),
      caption: asStr(j['caption']),
      thumbUrl: asStrOrNull(j['thumb_url']),
      url: asStrOrNull(j['url'] ?? j['link']),
      size: asInt(j['size']),
      isCover: asBool(j['is_cover']),
    );
  }
}

class ScLink {
  const ScLink({this.kind = 'other', required this.url, this.label = ''});

  final String kind;
  final String url;
  final String label;

  factory ScLink.fromJson(dynamic json) {
    final j = asMap(json);
    return ScLink(kind: asStr(j['kind'], 'other'), url: asStr(j['url']), label: asStr(j['label']));
  }

  Map<String, dynamic> toJson() => {'kind': kind, 'url': url, 'label': label};

  /// The server only accepts https links.
  bool get valid => scLinkValid(url);
}

/// An https link with a host; the same rule as the server's `link_invalid`.
bool scLinkValid(String url) {
  final u = Uri.tryParse(url.trim());
  return u != null && u.scheme == 'https' && u.host.contains('.');
}

class ScEvent {
  const ScEvent({required this.kind, this.actorName = '', this.note = '', this.at});

  final String kind;
  final String actorName;
  final String note;
  final DateTime? at;

  String get label => scEventLabel(kind);

  factory ScEvent.fromJson(dynamic json) {
    final j = asMap(json);
    return ScEvent(
        kind: asStr(j['kind']), actorName: asStr(j['actor_name'] ?? j['actor']), note: asStr(j['note']), at: scDate(j['at']));
  }
}

class ScEvaluation {
  const ScEvaluation({this.gradeLabel = '', this.score, this.outOf, this.public = false});

  final String gradeLabel;
  final num? score;
  final num? outOf;
  final bool public;

  bool get isEmpty => gradeLabel.isEmpty && score == null;

  /// «امتياز · 92 / 100».
  String get text {
    final parts = <String>[
      if (gradeLabel.isNotEmpty) gradeLabel,
      if (score != null) outOf == null ? _n(score!) : '${_n(score!)} / ${_n(outOf!)}',
    ];
    return parts.join(' · ');
  }

  factory ScEvaluation.fromJson(dynamic json) {
    final j = asMap(json);
    num? n(dynamic v) => v is num ? v : num.tryParse('${v ?? ''}');
    return ScEvaluation(gradeLabel: asStr(j['grade_label']), score: n(j['score']), outOf: n(j['out_of']), public: asBool(j['public']));
  }

  Map<String, dynamic> toJson() => {'grade_label': gradeLabel, 'score': score, 'out_of': outOf, 'public': public};
}

String _n(num v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// What I may do on this project page.
class ScMe {
  const ScMe({
    this.liked = false,
    this.saved = false,
    this.canEdit = false,
    this.canEndorse = false,
    this.canCurate = false,
    this.myConsent = '',
    this.canSubmit = false,
    this.canWithdraw = false,
    this.canDelete = false,
    this.isTeam = false,
  });

  final bool liked;
  final bool saved;
  final bool canEdit;
  final bool canEndorse;
  final bool canCurate;

  /// `pending` · `accepted` · `declined`, empty when I am not on the team.
  final String myConsent;
  final bool canSubmit;
  final bool canWithdraw;
  final bool canDelete;

  /// The creator, a student on the team or a supervisor (`is_team`).
  final bool isTeam;

  bool get onTeam => isTeam || myConsent.isNotEmpty;

  factory ScMe.fromJson(dynamic json) {
    final j = asMap(json);
    return ScMe(
      liked: asBool(j['liked']),
      saved: asBool(j['saved']),
      canEdit: asBool(j['can_edit']),
      canEndorse: asBool(j['can_endorse']),
      canCurate: asBool(j['can_curate']),
      myConsent: asStr(j['my_consent']),
      canSubmit: asBool(j['can_submit']),
      canWithdraw: asBool(j['can_withdraw']),
      canDelete: asBool(j['can_delete']),
      isTeam: asBool(j['is_team']),
    );
  }
}

/// The full project page: a card plus text, team, media, links, timeline and my rights.
class ScProject {
  const ScProject({
    required this.card,
    this.description = '',
    this.team = const [],
    this.supervisors = const [],
    this.courseId,
    this.courseTitle = '',
    this.media = const [],
    this.links = const [],
    this.evaluation = const ScEvaluation(),
    this.related = const [],
    this.timeline = const [],
    this.me = const ScMe(),
    this.visibility = 'org',
  });

  final ScCard card;
  final String description;

  /// Every student as shown to me.
  final List<ScMember> team;

  /// The supervisor and co-supervisors.
  final List<ScMember> supervisors;
  final int? courseId;
  final String courseTitle;
  final List<ScMedia> media;
  final List<ScLink> links;
  final ScEvaluation evaluation;
  final List<ScCard> related;
  final List<ScEvent> timeline;
  final ScMe me;
  final String visibility;

  int get id => card.id;
  List<ScMedia> get images => [for (final m in media) if (m.kind == 'image') m];
  ScMedia? get pdf => media.where((m) => m.kind == 'pdf').firstOrNull;
  ScMedia? get video => media.where((m) => m.kind == 'video').firstOrNull;

  factory ScProject.fromJson(dynamic json) {
    final j = asMap(json);
    final card = ScCard.fromJson(j);
    final members = [
      for (final m in asMapList(j['team_members'] ?? (j['team'] is List ? j['team'] : null) ?? j['members'])) ScMember.fromJson(m)
    ];
    final course = asMap(j['course']);
    final sup = j['supervisor'] is Map ? [ScMember.fromJson({...asMap(j['supervisor']), 'kind': 'supervisor'})] : <ScMember>[];
    return ScProject(
      card: card,
      description: asStr(j['description']),
      team: [for (final m in members) if (m.isStudent) m],
      supervisors: [...sup, for (final m in members) if (!m.isStudent) m],
      courseId: _intOrNull(j['course_id'] ?? course['id']),
      courseTitle: asStr(course['title'] ?? j['course_title']),
      media: [for (final m in asMapList(j['media'])) ScMedia.fromJson(m)],
      links: [for (final l in asMapList(j['links'])) ScLink.fromJson(l)],
      evaluation: ScEvaluation.fromJson(j['evaluation']),
      related: [for (final c in asMapList(j['related'])) ScCard.fromJson(c)],
      timeline: [for (final e in asMapList(j['timeline'])) ScEvent.fromJson(e)],
      me: ScMe.fromJson(j['me']),
      visibility: asStr(j['visibility'], 'org'),
    );
  }
}

// ── stage tracker ───────────────────────────────────────────────────────────

enum ScStepState { done, current, todo, problem }

class ScTrackerStep {
  const ScTrackerStep(this.key, this.label, this.state);

  /// `draft` · `supervisor` · `curator` · `published`.
  final String key;
  final String label;
  final ScStepState state;

  @override
  bool operator ==(Object other) => other is ScTrackerStep && other.key == key && other.state == state;

  @override
  int get hashCode => Object.hash(key, state);
}

/// «مسودة → لدى المشرف → لدى القسم → منشور». The supervisor step only exists when the project has a supervisor.
/// `changes` puts the problem mark on the draft step (the team edits again), `rejected` on the step that refused,
/// `archived` counts as published.
List<ScTrackerStep> scTracker(String status, {String stage = '', bool hasSupervisor = true}) {
  final keys = ['draft', if (hasSupervisor) 'supervisor', 'curator', 'published'];
  String label(String k) => switch (k) {
        'draft' => scStatusLabel('draft'),
        'supervisor' => scStatusLabel('submitted', stage: 'supervisor'),
        'curator' => scStatusLabel('submitted', stage: 'curator'),
        _ => scStatusLabel('approved'),
      };
  var at = switch (status) {
    'draft' || 'changes' => 0,
    'submitted' || 'rejected' => keys.indexOf(stage == 'supervisor' && hasSupervisor ? 'supervisor' : 'curator'),
    _ => keys.length - 1,
  };
  if (at < 0) at = 0;
  final done = status == 'approved' || status == 'archived';
  return [
    for (var i = 0; i < keys.length; i++)
      ScTrackerStep(
        keys[i],
        label(keys[i]),
        done
            ? ScStepState.done
            : i < at
                ? ScStepState.done
                : i == at
                    ? (status == 'changes' || status == 'rejected' ? ScStepState.problem : ScStepState.current)
                    : ScStepState.todo,
      ),
  ];
}

// ── filter ──────────────────────────────────────────────────────────────────

/// The browse filter ↔ the `/projects` query map. Every field is optional; [sort] is `recent` · `popular` · `featured`.
class ScFilter {
  const ScFilter({
    this.q = '',
    this.programId,
    this.level = '',
    this.year,
    this.courseId,
    this.supervisorId,
    this.tag = '',
    this.award = '',
    this.featured = false,
    this.sort = 'recent',
  });

  final String q;
  final int? programId;
  final String level;
  final int? year;
  final int? courseId;
  final int? supervisorId;
  final String tag;
  final String award;
  final bool featured;
  final String sort;

  static const sorts = ['recent', 'popular', 'featured'];

  /// How many facets (not the search text, not the sort) narrow the list: the badge of the filter button.
  int get activeCount => [
        programId != null,
        level.isNotEmpty,
        year != null,
        courseId != null,
        supervisorId != null,
        tag.isNotEmpty,
        award.isNotEmpty,
        featured,
      ].where((e) => e).length;

  bool get isEmpty => activeCount == 0 && q.trim().isEmpty && sort == 'recent';

  Map<String, String> toQuery({String? cursor, int? limit}) => {
        if (q.trim().isNotEmpty) 'q': q.trim(),
        if (programId != null) 'program_id': '$programId',
        if (level.isNotEmpty) 'level': level,
        if (year != null) 'year': '$year',
        if (courseId != null) 'course_id': '$courseId',
        if (supervisorId != null) 'supervisor_id': '$supervisorId',
        if (tag.isNotEmpty) 'tag': tag,
        if (award.isNotEmpty) 'award': award,
        if (featured) 'featured': '1',
        if (sort != 'recent' && sorts.contains(sort)) 'sort': sort,
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
        if (limit != null) 'limit': '$limit',
      };

  factory ScFilter.fromQuery(Map<String, String> m) => ScFilter(
        q: m['q'] ?? '',
        programId: int.tryParse(m['program_id'] ?? ''),
        level: m['level'] ?? '',
        year: int.tryParse(m['year'] ?? ''),
        courseId: int.tryParse(m['course_id'] ?? ''),
        supervisorId: int.tryParse(m['supervisor_id'] ?? ''),
        tag: m['tag'] ?? '',
        award: m['award'] ?? '',
        featured: m['featured'] == '1',
        sort: sorts.contains(m['sort']) ? m['sort']! : 'recent',
      );

  /// [clear] names facets to drop (a nullable field cannot be cleared through a plain `null`).
  ScFilter copyWith({
    String? q,
    int? programId,
    String? level,
    int? year,
    int? courseId,
    int? supervisorId,
    String? tag,
    String? award,
    bool? featured,
    String? sort,
    Set<String> clear = const {},
  }) =>
      ScFilter(
        q: q ?? this.q,
        programId: clear.contains('program') ? null : (programId ?? this.programId),
        level: clear.contains('level') ? '' : (level ?? this.level),
        year: clear.contains('year') ? null : (year ?? this.year),
        courseId: clear.contains('course') ? null : (courseId ?? this.courseId),
        supervisorId: clear.contains('supervisor') ? null : (supervisorId ?? this.supervisorId),
        tag: clear.contains('tag') ? '' : (tag ?? this.tag),
        award: clear.contains('award') ? '' : (award ?? this.award),
        featured: featured ?? this.featured,
        sort: sort ?? this.sort,
      );

  @override
  bool operator ==(Object other) => other is ScFilter && _mapEq(other.toQuery(), toQuery());

  @override
  int get hashCode => Object.hashAll([for (final e in toQuery().entries) '${e.key}=${e.value}']);
}

bool _mapEq(Map<String, String> a, Map<String, String> b) =>
    a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

String scSortLabel(String sort) => switch (sort) {
      'popular' => t('الأكثر إعجابًا', 'Most liked'),
      'featured' => t('المميّزة', 'Featured'),
      _ => t('الأحدث', 'Newest'),
    };

// ── main page, browse, mine ─────────────────────────────────────────────────

class ScFacet {
  const ScFacet({this.id, this.key = '', this.title = '', this.count = 0});

  final int? id;
  final String key;
  final String title;

  /// Published projects with this value.
  final int count;

  /// Programs `{id, name_ar, name_en, count}`, levels `{key, label_ar, label_en, count}`.
  factory ScFacet.fromJson(dynamic json) {
    final j = asMap(json);
    String title = _bi(j, 'title');
    if (title.isEmpty) title = _bi(j, 'name');
    if (title.isEmpty) title = _bi(j, 'label');
    if (title.isEmpty) title = asStr(j['key']);
    return ScFacet(id: _intOrNull(j['id']), key: asStr(j['key']), title: title, count: asInt(j['count']));
  }
}

class ScShelf {
  const ScShelf({required this.kind, this.id, this.key = '', this.title = '', this.total = 0, this.items = const []});

  /// `program` · `level`.
  final String kind;
  final int? id;
  final String key;
  final String title;
  final int total;
  final List<ScCard> items;

  factory ScShelf.fromJson(dynamic json) {
    final j = asMap(json);
    return ScShelf(
      kind: asStr(j['kind'], 'program'),
      id: _intOrNull(j['id']),
      key: asStr(j['key']),
      title: _bi(j, 'title'),
      total: asInt(j['total']),
      items: [for (final c in asMapList(j['items'])) ScCard.fromJson(c)],
    );
  }
}

class ScSettings {
  const ScSettings({
    this.enabled = true,
    this.allowSubmit = true,
    this.requireSupervisor = false,
    this.publicPage = false,
    this.maxFeatured = 8,
    this.videoMaxMb = 300,
    this.awards = const [],
    this.canEdit = false,
  });

  final bool enabled;
  final bool allowSubmit;
  final bool requireSupervisor;
  final bool publicPage;
  final int maxFeatured;
  final int videoMaxMb;
  final List<ScAward> awards;

  /// `GET S/settings` only: the faculty-wide curator who may save them (not sent back).
  final bool canEdit;

  factory ScSettings.fromJson(dynamic json) {
    final j = asMap(json);
    return ScSettings(
      enabled: j['enabled'] is bool ? j['enabled'] as bool : true,
      allowSubmit: j['allow_student_submit'] is bool
          ? j['allow_student_submit'] as bool
          : (j['allow_submit'] is bool ? j['allow_submit'] as bool : true),
      requireSupervisor: asBool(j['require_supervisor']),
      publicPage: asBool(j['public_page'] ?? j['public_on']),
      maxFeatured: asInt(j['max_featured'], 8),
      videoMaxMb: asInt(j['video_max_mb'], 300),
      awards: [for (final a in (j['awards'] is List ? j['awards'] as List : const [])) ScAward.fromJson(a)],
      canEdit: asBool(j['can_edit']),
    );
  }

  /// The PUT body: the server replaces the whole object, so every field is sent.
  Map<String, dynamic> toBody() => {
        'enabled': enabled,
        'allow_student_submit': allowSubmit,
        'require_supervisor': requireSupervisor,
        'public_page': publicPage,
        'max_featured': maxFeatured,
        'video_max_mb': videoMaxMb,
        'awards': [for (final a in awards) a.toJson()],
      };

  ScSettings copyWith({
    bool? enabled,
    bool? allowSubmit,
    bool? requireSupervisor,
    bool? publicPage,
    int? maxFeatured,
    int? videoMaxMb,
    List<ScAward>? awards,
  }) =>
      ScSettings(
        enabled: enabled ?? this.enabled,
        allowSubmit: allowSubmit ?? this.allowSubmit,
        requireSupervisor: requireSupervisor ?? this.requireSupervisor,
        publicPage: publicPage ?? this.publicPage,
        maxFeatured: maxFeatured ?? this.maxFeatured,
        videoMaxMb: videoMaxMb ?? this.videoMaxMb,
        awards: awards ?? this.awards,
        canEdit: canEdit,
      );
}

/// My place in the showcase (the badges and the primary button).
class ScMeHome {
  const ScMeHome({this.canSubmit = false, this.canNominate = false, this.canCurate = false, this.drafts = 0, this.pendingConsents = 0, this.toEndorse = 0});

  /// A student while the organization takes submissions (`allow_student_submit`, already folded in by the server).
  final bool canSubmit;

  /// A live teacher / teaching assistant: nominates a project for students (and supervises it).
  final bool canNominate;
  final bool canCurate;

  /// «أضف مشروعك» is offered.
  bool get canAdd => canSubmit || canNominate;
  final int drafts;
  final int pendingConsents;
  final int toEndorse;

  int get attention => pendingConsents + toEndorse;

  factory ScMeHome.fromJson(dynamic json) {
    final j = asMap(json);
    return ScMeHome(
      canSubmit: asBool(j['can_submit']),
      canNominate: asBool(j['can_nominate']),
      canCurate: asBool(j['can_curate']),
      drafts: asInt(j['drafts']),
      pendingConsents: asInt(j['pending_consents']),
      toEndorse: asInt(j['to_endorse']),
    );
  }
}

/// `GET /home`: everything the main page draws, in one answer.
class ScHome {
  const ScHome({
    this.settings = const ScSettings(),
    this.featured = const [],
    this.shelves = const [],
    this.programs = const [],
    this.levels = const [],
    this.years = const [],
    this.tags = const [],
    this.awards = const [],
    this.totalProjects = 0,
    this.totalPrograms = 0,
    this.me = const ScMeHome(),
  });

  final ScSettings settings;
  final List<ScCard> featured;
  final List<ScShelf> shelves;
  final List<ScFacet> programs;
  final List<ScFacet> levels;
  final List<int> years;
  final List<String> tags;
  final List<ScAward> awards;
  final int totalProjects;
  final int totalPrograms;
  final ScMeHome me;

  bool get isEmpty => totalProjects == 0 && featured.isEmpty && shelves.every((s) => s.items.isEmpty);

  List<ScShelf> shelvesOf(String kind) => [for (final s in shelves) if (s.kind == kind) s];

  factory ScHome.fromJson(dynamic json) {
    final j = asMap(json);
    final f = asMap(j['facets']);
    final totals = asMap(j['totals']);
    List<ScFacet> facets(dynamic v) => v is List ? [for (final e in v) ScFacet.fromJson(e is Map ? e : {'key': '$e'})] : <ScFacet>[];
    return ScHome(
      settings: ScSettings.fromJson(j['settings']),
      featured: [for (final c in asMapList(j['featured'])) ScCard.fromJson(c)],
      shelves: [for (final s in asMapList(j['shelves'])) ScShelf.fromJson(s)],
      programs: facets(f['programs']),
      levels: facets(f['levels']),
      // years `{year, label, count}`, tags `{tag, count}` (plain values are read too)
      years: [for (final y in (f['years'] is List ? f['years'] as List : const [])) asInt(y is Map ? y['year'] : y)]
        ..removeWhere((y) => y <= 0),
      tags: [
        for (final g in (f['tags'] is List ? f['tags'] as List : const []))
          if (g != null) g is Map ? asStr(g['tag']) : '$g'
      ]..removeWhere((g) => g.isEmpty),
      awards: [for (final a in (f['awards'] is List ? f['awards'] as List : const [])) ScAward.fromJson(a)],
      totalProjects: asInt(totals['projects']),
      totalPrograms: asInt(totals['programs']),
      me: ScMeHome.fromJson(j['me']),
    );
  }
}

/// One page of `/projects` (keyset: pass [nextCursor] back until it is null).
class ScPage {
  const ScPage({this.items = const [], this.nextCursor, this.total = 0});

  final List<ScCard> items;
  final String? nextCursor;
  final int total;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  factory ScPage.fromJson(dynamic json) {
    final j = asMap(json);
    return ScPage(
      items: [for (final c in asMapList(j['items'] ?? j['projects'])) ScCard.fromJson(c)],
      nextCursor: asStrOrNull(j['next_cursor']),
      total: asInt(j['total']),
    );
  }
}

/// A consent card on «مشاريعي»: a project that lists me and waits for my answer.
class ScConsentRequest {
  const ScConsentRequest({required this.card, this.invitedBy = '', this.nominated = false});

  final ScCard card;
  final String invitedBy;
  final bool nominated;

  factory ScConsentRequest.fromJson(dynamic json) {
    final j = asMap(json);
    final c = j['project'] is Map ? asMap(j['project']) : j;
    return ScConsentRequest(
      card: ScCard.fromJson(c),
      invitedBy: asStr(j['invited_by'] ?? j['from_name']),
      nominated: asBool(j['nominated']) || asStr(c['origin']) == 'nominated',
    );
  }
}

/// `GET /mine`.
class ScMine {
  const ScMine({this.projects = const [], this.consents = const [], this.toEndorse = const [], this.saved = const []});

  final List<ScCard> projects;
  final List<ScConsentRequest> consents;
  final List<ScCard> toEndorse;
  final List<ScCard> saved;

  factory ScMine.fromJson(dynamic json) {
    final j = asMap(json);
    List<ScCard> cards(dynamic v) => [for (final c in asMapList(v)) ScCard.fromJson(c)];
    return ScMine(
      projects: cards(j['projects']),
      consents: [for (final c in asMapList(j['consents'])) ScConsentRequest.fromJson(c)],
      toEndorse: cards(j['to_endorse']),
      saved: cards(j['saved']),
    );
  }
}

/// A person of the people picker (members of this organization only).
class ScPerson {
  const ScPerson({required this.userId, this.name = '', this.avatar, this.levelLabel = ''});

  final int userId;
  final String name;
  final String? avatar;
  final String levelLabel;

  factory ScPerson.fromJson(dynamic json) {
    final j = asMap(json);
    return ScPerson(
        userId: asInt(j['user_id'] ?? j['id']), name: asStr(j['name']), avatar: asStrOrNull(j['avatar']), levelLabel: asStr(j['level_label']));
  }
}

// ── draft (create / patch) ──────────────────────────────────────────────────

/// What the wizard sends. [toBody] leaves out nulls so a PATCH only carries what changed.
class ScDraft {
  const ScDraft({
    this.title,
    this.summary,
    this.description,
    this.programId,
    this.levelKey,
    this.courseId,
    this.supervisorId,
    this.year,
    this.tags,
    this.links,
    this.team,
    this.hideNames,
    this.visibility,
    this.nominate = false,
    this.version,
    this.clear = const {},
  });

  final String? title;
  final String? summary;
  final String? description;
  final int? programId;
  final String? levelKey;
  final int? courseId;
  final int? supervisorId;
  final int? year;
  final List<String>? tags;
  final List<ScLink>? links;
  final List<ScMember>? team;
  final bool? hideNames;
  final String? visibility;
  final bool nominate;

  /// The CAS version of the project (PATCH only).
  final int? version;

  /// Fields to empty on a PATCH, sent as an explicit `null` (the server clears a field it receives as null and
  /// leaves an absent one alone): any of [clearable].
  final Set<String> clear;

  static const clearable = {'supervisor_id', 'program_id', 'level_key', 'course_id'};

  /// Tags the server keeps: trimmed, no empties, no duplicates, at most 8.
  static List<String> normaliseTags(Iterable<String> raw) {
    final out = <String>[];
    for (final r in raw) {
      final s = r.trim().replaceFirst(RegExp(r'^#+'), '').trim();
      if (s.isNotEmpty && !out.any((e) => e.toLowerCase() == s.toLowerCase())) out.add(s);
    }
    return out.take(8).toList();
  }

  /// The body of `POST /projects`, or of the PATCH with [patch] (no `nominate`: a project's origin is fixed when
  /// it is created, and the PATCH refuses unknown fields).
  Map<String, dynamic> toBody({bool patch = false}) => {
        if (title != null) 'title': title,
        if (summary != null) 'summary': summary,
        if (description != null) 'description': description,
        if (programId != null) 'program_id': programId else if (patch && clear.contains('program_id')) 'program_id': null,
        if (levelKey != null) 'level_key': levelKey else if (patch && clear.contains('level_key')) 'level_key': null,
        if (courseId != null) 'course_id': courseId else if (patch && clear.contains('course_id')) 'course_id': null,
        if (supervisorId != null) 'supervisor_id': supervisorId else if (patch && clear.contains('supervisor_id')) 'supervisor_id': null,
        if (year != null) 'year': year,
        if (tags != null) 'tags': normaliseTags(tags!),
        if (links != null) 'links': [for (final l in links!.take(6)) l.toJson()],
        if (team != null) 'team': [for (final m in team!) m.toBody()],
        if (hideNames != null) 'hide_names': hideNames,
        if (visibility != null) 'visibility': visibility,
        if (nominate && !patch) 'nominate': true,
        if (version != null) 'version': version,
      };
}

class ScPresign {
  const ScPresign({required this.uploadUrl, required this.objectKey, this.expiresIn = 0});

  final String uploadUrl;
  final String objectKey;
  final int expiresIn;

  factory ScPresign.fromJson(dynamic json) {
    final j = asMap(json);
    return ScPresign(uploadUrl: asStr(j['upload_url']), objectKey: asStr(j['object_key']), expiresIn: asInt(j['expires_in']));
  }
}

// ── staff: board, highlights ────────────────────────────────────────────────

/// The columns of the curation board.
const scBoardColumns = ['review', 'changes', 'recommended', 'published', 'archived'];

String scBoardColumnLabel(String column) => switch (column) {
      'review' => t('بانتظار المراجعة', 'Waiting for review'),
      'changes' => t('مطلوب تعديل', 'Changes requested'),
      'recommended' => t('مرشّحة من الأقسام', 'Recommended by departments'),
      'published' => t('منشورة', 'Published'),
      _ => t('مؤرشفة', 'Archived'),
    };

class ScBoard {
  const ScBoard({this.counts = const {}, this.items = const [], this.nextCursor});

  final Map<String, int> counts;
  final List<ScCard> items;
  final String? nextCursor;

  int countOf(String column) => counts[column] ?? 0;

  factory ScBoard.fromJson(dynamic json) {
    final j = asMap(json);
    return ScBoard(
      counts: {for (final e in asMap(j['counts']).entries) e.key: asInt(e.value)},
      items: [for (final c in asMapList(j['items'])) ScCard.fromJson(c)],
      nextCursor: asStrOrNull(j['next_cursor']),
    );
  }
}

class ScHighlight {
  const ScHighlight({
    required this.id,
    required this.card,
    this.scope = 'org',
    this.programId,
    this.levelKey = '',
    this.year = 0,
    this.awardKey = '',
    this.note = '',
    this.position = 0,
    this.awardLabelAr,
    this.awardLabelEn,
    this.visible = true,
    this.canEdit = true,
  });

  final int id;
  final ScCard card;

  /// `org` · `program` · `level`.
  final String scope;
  final int? programId;
  final String levelKey;
  final int year;
  final String awardKey;
  final String note;
  final int position;
  final String? awardLabelAr;
  final String? awardLabelEn;

  /// False while the project is not published (consent withdrawn, archived): kept, shown nowhere.
  final bool visible;

  /// False for a department curator looking at a faculty (`org`) highlight.
  final bool canEdit;

  ScAward? get award => awardKey.isEmpty
      ? null
      : ScAward(key: awardKey, labelAr: awardLabelAr, labelEn: awardLabelEn, scope: scope, year: year);

  factory ScHighlight.fromJson(dynamic json) {
    final j = asMap(json);
    final award = asMap(j['award']);
    return ScHighlight(
      id: asInt(j['id']),
      card: ScCard.fromJson(j['project'] is Map ? j['project'] : j),
      scope: asStr(j['scope'], 'org'),
      programId: _intOrNull(j['program_id']),
      levelKey: asStr(j['level_key']),
      year: asInt(j['year']),
      awardKey: asStr(j['award_key']),
      note: asStr(j['note']),
      position: asInt(j['position']),
      awardLabelAr: asStrOrNull(award['label_ar']),
      awardLabelEn: asStrOrNull(award['label_en']),
      visible: j['visible'] is bool ? j['visible'] as bool : true,
      canEdit: j['can_edit'] is bool ? j['can_edit'] as bool : true,
    );
  }
}

/// The scope a highlight list or reorder belongs to.
class ScScope {
  const ScScope({this.scope = 'org', this.programId, this.levelKey, required this.year});

  final String scope;
  final int? programId;
  final String? levelKey;
  final int year;

  Map<String, String> toQuery() => {
        'scope': scope,
        if (programId != null) 'program_id': '$programId',
        if (levelKey != null && levelKey!.isNotEmpty) 'level_key': levelKey!,
        'year': '$year',
      };

  Map<String, dynamic> toBody() => {
        'scope': scope,
        if (programId != null) 'program_id': programId,
        if (levelKey != null && levelKey!.isNotEmpty) 'level_key': levelKey,
        'year': year,
      };
}
