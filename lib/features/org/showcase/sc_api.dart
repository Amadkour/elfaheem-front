// lib/features/org/showcase/sc_api.dart — the Projects Showcase's client (SHOWCASE_PLAN §5): `ScApi` is what the
// screens hold, `RemoteScApi` talks to the server (member routes under `/org/public/{org}/showcase`, staff routes
// under `/org/orgs/{org}/showcase`), `FakeScApi` is an in-memory twin for tests and the layout harness. Every method
// throws `ApiException` (wrap calls in `orgCall`); a missing key in an answer is a default (sc_models.dart).
library;

import 'dart:typed_data';

import '../../../core/api_client.dart';
import '../../admin/admin_common.dart' show asMap, asMapList;
import '../org_providers.dart' show orgBase;
import 'sc_models.dart';

abstract class ScApi {
  // ── member side ──────────────────────────────────────────────────────────
  Future<ScHome> home({int? year});
  Future<ScPage> projects(ScFilter filter, {String? cursor, int limit = 24});
  Future<ScProject> project(int id);

  /// Idempotent per user; call it fire-and-forget when the page opens.
  Future<void> markViewed(int id);
  Future<ScCard> setLiked(int id, bool liked);
  Future<ScCard> setSaved(int id, bool saved);
  Future<ScMine> mine();
  Future<List<ScPerson>> people(String q, {String role = 'student'});
  Future<ScProject> create(ScDraft draft);
  Future<ScProject> update(int id, ScDraft draft);
  /// [version] is the project's CAS version (`stale_version` / `already_decided` when it moved on).
  Future<ScProject> submit(int id, {required int version});
  Future<ScProject> withdraw(int id, {required int version});
  Future<void> deleteDraft(int id);
  Future<ScProject> consent(int id, {required bool accept, bool showName = true, bool publicOk = false});
  Future<ScProject> endorse(int id, {required bool endorse, String note = '', ScEvaluation? evaluation, required int version});

  // ── media ────────────────────────────────────────────────────────────────
  Future<ScMedia> uploadMedia(int projectId, {required String name, required Uint8List bytes, bool cover = false});
  Future<ScPresign> presignVideo(int projectId, {required String filename, required String contentType, required int size});
  Future<ScMedia> confirmVideo(int projectId, {required String objectKey, required String name});
  Future<ScMedia> updateMedia(int projectId, int mediaId, {String? caption, bool? isCover});
  Future<void> reorderMedia(int projectId, List<int> ids);
  Future<void> deleteMedia(int projectId, int mediaId);

  /// A fresh (hour-window) link to a private file.
  Future<String> mediaLink(int projectId, int mediaId, {bool inline = true});

  // ── staff side ───────────────────────────────────────────────────────────
  Future<ScBoard> board(String column, {int? programId, String? cursor});

  /// Every academic program of the organization (`GET …/academic/programs`, any staff member), for the curator's
  /// department picker: /home's facets list only the programs that already have published projects.
  Future<List<ScFacet>> programs();
  Future<ScProject> decide(int id, {required String decision, String note = '', required int version});
  Future<ScProject> archive(int id, {required int version});
  Future<ScProject> restore(int id, {required int version});
  Future<ScProject> saveMeta(int id, {int? programId, String? levelKey, int? year, List<String>? tags, int? courseId});
  Future<ScProject> recommend(int id, {String note = ''});
  Future<List<ScHighlight>> highlights(ScScope scope);

  /// `replace: true` takes a unique award (project of the year) away from its current holder (else 409 `award_taken`).
  Future<ScHighlight> addHighlight(int projectId, ScScope scope, {String? awardKey, String note = '', bool replace = false});
  Future<void> removeHighlight(int id);
  Future<void> orderHighlights(ScScope scope, List<int> ids);
  Future<ScSettings> settings();
  Future<ScSettings> saveSettings(ScSettings settings);
}

// ── the server ──────────────────────────────────────────────────────────────

class RemoteScApi implements ScApi {
  RemoteScApi(this.orgId, {ApiClient? client}) : _api = client ?? ApiClient();

  final int orgId;
  final ApiClient _api;

  String get _m => '$orgBase/public/$orgId/showcase';
  String get _s => '$orgBase/orgs/$orgId/showcase';

  @override
  Future<ScHome> home({int? year}) async =>
      ScHome.fromJson(await _api.get('$_m/home', queryParams: {if (year != null) 'year': '$year'}));

  @override
  Future<ScPage> projects(ScFilter filter, {String? cursor, int limit = 24}) async =>
      ScPage.fromJson(await _api.get('$_m/projects', queryParams: filter.toQuery(cursor: cursor, limit: limit)));

  @override
  Future<ScProject> project(int id) async => ScProject.fromJson(await _api.get('$_m/projects/$id'));

  @override
  Future<void> markViewed(int id) async {
    await _api.post('$_m/projects/$id/view');
  }

  @override
  Future<ScCard> setLiked(int id, bool liked) async {
    final r = asMap(liked ? await _api.put('$_m/projects/$id/like') : await _api.delete('$_m/projects/$id/like'));
    return ScCard(id: id, liked: r['liked'] is bool ? r['liked'] as bool : liked, likesCount: _count(r['likes_count']));
  }

  @override
  Future<ScCard> setSaved(int id, bool saved) async {
    final r = asMap(saved ? await _api.put('$_m/projects/$id/save') : await _api.delete('$_m/projects/$id/save'));
    return ScCard(id: id, saved: r['saved'] is bool ? r['saved'] as bool : saved, savesCount: _count(r['saves_count']));
  }

  @override
  Future<ScMine> mine() async => ScMine.fromJson(await _api.get('$_m/mine'));

  @override
  Future<List<ScPerson>> people(String q, {String role = 'student'}) async {
    final r = await _api.get('$_m/people', queryParams: {'q': q.trim(), 'role': role});
    return [for (final p in asMapList(r is List ? r : asMap(r)['items'])) ScPerson.fromJson(p)];
  }

  @override
  Future<ScProject> create(ScDraft draft) async => ScProject.fromJson(await _api.post('$_m/projects', body: draft.toBody()));

  @override
  Future<ScProject> update(int id, ScDraft draft) async =>
      ScProject.fromJson(await _api.patch('$_m/projects/$id', body: draft.toBody(patch: true)));

  @override
  Future<ScProject> submit(int id, {required int version}) async =>
      ScProject.fromJson(await _api.post('$_m/projects/$id/submit', body: {'version': version}));

  @override
  Future<ScProject> withdraw(int id, {required int version}) async =>
      ScProject.fromJson(await _api.post('$_m/projects/$id/withdraw', body: {'version': version}));

  @override
  Future<void> deleteDraft(int id) async {
    await _api.delete('$_m/projects/$id');
  }

  @override
  Future<ScProject> consent(int id, {required bool accept, bool showName = true, bool publicOk = false}) async =>
      ScProject.fromJson(await _api.post('$_m/projects/$id/consent',
          body: {'accept': accept, 'show_name': showName, 'public_ok': publicOk}));

  @override
  Future<ScProject> endorse(int id, {required bool endorse, String note = '', ScEvaluation? evaluation, required int version}) async =>
      ScProject.fromJson(await _api.post('$_m/projects/$id/endorse', body: {
        'decision': endorse ? 'endorse' : 'changes',
        'note': note,
        if (evaluation != null) 'evaluation': evaluation.toJson(),
        'version': version,
      }));

  // ── media ──

  @override
  Future<ScMedia> uploadMedia(int projectId, {required String name, required Uint8List bytes, bool cover = false}) async =>
      ScMedia.fromJson(await _api.postMultipart('$_m/projects/$projectId/media',
          fields: {if (cover) 'is_cover': 'true'}, fileField: 'file', fileName: name, fileBytes: bytes));

  @override
  Future<ScPresign> presignVideo(int projectId, {required String filename, required String contentType, required int size}) async =>
      ScPresign.fromJson(await _api.post('$_m/media/presign',
          body: {'project_id': projectId, 'filename': filename, 'content_type': contentType, 'size': size}));

  @override
  Future<ScMedia> confirmVideo(int projectId, {required String objectKey, required String name}) async =>
      ScMedia.fromJson(
          await _api.post('$_m/media/confirm', body: {'project_id': projectId, 'object_key': objectKey, 'name': name}));

  @override
  Future<ScMedia> updateMedia(int projectId, int mediaId, {String? caption, bool? isCover}) async =>
      ScMedia.fromJson(await _api.patch('$_m/media/$mediaId',
          body: {'project_id': projectId, if (caption != null) 'caption': caption, if (isCover != null) 'is_cover': isCover}));

  @override
  Future<void> reorderMedia(int projectId, List<int> ids) async {
    await _api.put('$_m/media/order', body: {'project_id': projectId, 'ids': ids});
  }

  @override
  Future<void> deleteMedia(int projectId, int mediaId) async {
    await _api.delete('$_m/media/$mediaId', queryParams: {'project_id': '$projectId'});
  }

  @override
  Future<String> mediaLink(int projectId, int mediaId, {bool inline = true}) async {
    final r = asMap(await _api.get('$_m/media/$mediaId/link',
        queryParams: {'project_id': '$projectId', if (inline) 'inline': '1'}));
    return '${r['url'] ?? r['link'] ?? ''}';
  }

  // ── staff ──

  @override
  Future<ScBoard> board(String column, {int? programId, String? cursor}) async => ScBoard.fromJson(await _api.get('$_s/board',
      queryParams: {'column': column, if (programId != null) 'program_id': '$programId', if (cursor != null) 'cursor': cursor}));

  @override
  Future<List<ScFacet>> programs() async {
    final r = await _api.get('$orgBase/orgs/$orgId/academic/programs');
    return [
      for (final p in asMapList(r is List ? r : asMap(r)['items']))
        if (p['is_active'] != false) ScFacet.fromJson(p),
    ];
  }

  @override
  Future<ScProject> decide(int id, {required String decision, String note = '', required int version}) async =>
      ScProject.fromJson(await _api.post('$_s/projects/$id/decide', body: {'decision': decision, 'note': note, 'version': version}));

  @override
  Future<ScProject> archive(int id, {required int version}) async =>
      ScProject.fromJson(await _api.post('$_s/projects/$id/archive', body: {'version': version}));

  @override
  Future<ScProject> restore(int id, {required int version}) async =>
      ScProject.fromJson(await _api.post('$_s/projects/$id/restore', body: {'version': version}));

  @override
  Future<ScProject> saveMeta(int id, {int? programId, String? levelKey, int? year, List<String>? tags, int? courseId}) async =>
      ScProject.fromJson(await _api.put('$_s/projects/$id/meta', body: {
        'program_id': programId,
        'level_key': levelKey,
        'year': year,
        'tags': tags == null ? null : ScDraft.normaliseTags(tags),
        'course_id': courseId,
      }));

  @override
  Future<ScProject> recommend(int id, {String note = ''}) async =>
      ScProject.fromJson(await _api.post('$_s/projects/$id/recommend', body: {'note': note}));

  @override
  Future<List<ScHighlight>> highlights(ScScope scope) async {
    final r = await _api.get('$_s/highlights', queryParams: scope.toQuery());
    return [for (final h in asMapList(r is List ? r : asMap(r)['items'])) ScHighlight.fromJson(h)];
  }

  @override
  Future<ScHighlight> addHighlight(int projectId, ScScope scope, {String? awardKey, String note = '', bool replace = false}) async {
    // → {highlight, replaced_project_id, items}
    final r = asMap(await _api.post('$_s/highlights', body: {
      'project_id': projectId,
      ...scope.toBody(),
      if (awardKey != null && awardKey.isNotEmpty) 'award_key': awardKey,
      'note': note,
      if (replace) 'replace': true,
    }));
    return ScHighlight.fromJson(r['highlight'] is Map ? r['highlight'] : r);
  }

  @override
  Future<void> removeHighlight(int id) async {
    await _api.delete('$_s/highlights/$id');
  }

  @override
  Future<void> orderHighlights(ScScope scope, List<int> ids) async {
    await _api.put('$_s/highlights/order', body: {...scope.toBody(), 'ids': ids});
  }

  @override
  Future<ScSettings> settings() async => ScSettings.fromJson(await _api.get('$_s/settings'));

  @override
  Future<ScSettings> saveSettings(ScSettings settings) async =>
      ScSettings.fromJson(await _api.put('$_s/settings', body: settings.toBody()));
}

int _count(dynamic v) => v is num ? v.toInt() : (int.tryParse('$v') ?? 0);

// ── in-memory twin ──────────────────────────────────────────────────────────

/// An in-memory showcase for tests and the layout harness: the same rules the screens rely on (consents gate the
/// submit, the CAS version, hidden names stay hidden, one project of the year per scope+year), no network.
class FakeScApi implements ScApi {
  FakeScApi({List<ScProject>? projects, ScSettings? settings, this.canCurate = false, this.canNominate = false, this.userId = 1})
      : _projects = {for (final p in projects ?? const <ScProject>[]) p.id: p},
        _settings = settings ?? const ScSettings(),
        _nextId = (projects ?? const <ScProject>[]).fold<int>(100, (m, p) => p.id >= m ? p.id + 1 : m);

  final Map<int, ScProject> _projects;
  ScSettings _settings;
  final bool canCurate;
  final bool canNominate;
  final int userId;
  int _nextId;
  final List<ScHighlight> _highlights = [];
  final List<ScPerson> directory = [];

  /// Calls received, newest last: `like:5`, `view:5`, `submit:7` … (for the tests).
  final List<String> log = [];

  ScProject _get(int id) => _projects[id] ?? (throw _err('project_not_found'));

  bool _published(ScProject p) => p.card.status == 'approved';

  ScProject _put(ScProject p) => _projects[p.id] = p;

  @override
  Future<ScHome> home({int? year}) async {
    final live = [for (final p in _projects.values) if (_published(p)) p.card];
    final programs = <int, ScFacet>{
      for (final c in live) if (c.programId != null) c.programId!: ScFacet(id: c.programId, title: c.programTitle),
    };
    return ScHome(
      settings: _settings,
      featured: [for (final h in _highlights.where((h) => h.scope == 'org')) h.card],
      shelves: [
        for (final f in programs.values)
          ScShelf(
            kind: 'program',
            id: f.id,
            title: f.title,
            total: live.where((c) => c.programId == f.id).length,
            items: live.where((c) => c.programId == f.id).take(10).toList(),
          ),
      ],
      programs: programs.values.toList(),
      years: ({for (final c in live) c.year}.toList()..sort()).reversed.toList(),
      totalProjects: live.length,
      totalPrograms: programs.length,
      me: ScMeHome(
        canSubmit: _settings.allowSubmit,
        canNominate: canNominate,
        canCurate: canCurate,
        drafts: _projects.values.where((p) => p.card.status == 'draft').length,
        pendingConsents: _pendingFor().length,
      ),
    );
  }

  List<ScProject> _pendingFor() => [
        for (final p in _projects.values)
          if (p.me.myConsent == 'pending') p,
      ];

  @override
  Future<ScPage> projects(ScFilter filter, {String? cursor, int limit = 24}) async {
    final q = filter.q.trim().toLowerCase();
    var list = [
      for (final p in _projects.values)
        if (_published(p) &&
            (q.isEmpty || '${p.card.title} ${p.card.summary} ${p.card.tags.join(' ')}'.toLowerCase().contains(q)) &&
            (filter.programId == null || p.card.programId == filter.programId) &&
            (filter.level.isEmpty || p.card.levelKey == filter.level) &&
            (filter.year == null || p.card.year == filter.year) &&
            (filter.tag.isEmpty || p.card.tags.contains(filter.tag)) &&
            (filter.award.isEmpty || p.card.awards.any((a) => a.key == filter.award)) &&
            (!filter.featured || p.card.featured))
          p.card,
    ];
    if (filter.sort == 'popular') list.sort((a, b) => b.likesCount.compareTo(a.likesCount));
    final start = int.tryParse(cursor ?? '') ?? 0;
    final end = (start + limit).clamp(0, list.length);
    return ScPage(items: list.sublist(start.clamp(0, list.length), end), nextCursor: end < list.length ? '$end' : null, total: list.length);
  }

  @override
  Future<ScProject> project(int id) async => _get(id);

  @override
  Future<void> markViewed(int id) async => log.add('view:$id');

  ScProject _patchCard(int id, ScCard Function(ScCard) f, {ScMe? me}) {
    final p = _get(id);
    return _put(ScProject(
      card: f(p.card),
      description: p.description,
      team: p.team,
      supervisors: p.supervisors,
      courseId: p.courseId,
      courseTitle: p.courseTitle,
      media: p.media,
      links: p.links,
      evaluation: p.evaluation,
      related: p.related,
      timeline: p.timeline,
      me: me ?? p.me,
      visibility: p.visibility,
    ));
  }

  @override
  Future<ScCard> setLiked(int id, bool liked) async {
    log.add('like:$id:$liked');
    final p = _get(id);
    if (p.card.liked == liked) return p.card;
    return _patchCard(id, (c) => c.copyWith(liked: liked, likesCount: c.likesCount + (liked ? 1 : -1))).card;
  }

  @override
  Future<ScCard> setSaved(int id, bool saved) async {
    log.add('save:$id:$saved');
    final p = _get(id);
    if (p.card.saved == saved) return p.card;
    return _patchCard(id, (c) => c.copyWith(saved: saved, savesCount: c.savesCount + (saved ? 1 : -1))).card;
  }

  @override
  Future<ScMine> mine() async => ScMine(
        projects: [for (final p in _projects.values) if (p.me.onTeam || p.me.canEdit) p.card],
        consents: [for (final p in _pendingFor()) ScConsentRequest(card: p.card)],
        saved: [for (final p in _projects.values) if (p.card.saved) p.card],
      );

  @override
  Future<List<ScPerson>> people(String q, {String role = 'student'}) async =>
      q.trim().length < 2 ? [] : [for (final p in directory) if (p.name.contains(q.trim())) p];

  @override
  Future<ScProject> create(ScDraft draft) async {
    final id = _nextId++;
    final team = draft.team ?? const [];
    final p = ScProject(
      card: ScCard(
        id: id,
        title: draft.title ?? '',
        summary: draft.summary ?? '',
        programId: draft.programId,
        levelKey: draft.levelKey ?? '',
        year: draft.year ?? 0,
        tags: ScDraft.normaliseTags(draft.tags ?? const []),
        students: team,
        status: 'draft',
        origin: draft.nominate ? 'nominated' : 'self',
        hideNames: draft.hideNames ?? false,
      ),
      team: team,
      links: draft.links ?? const [],
      me: const ScMe(canEdit: true, myConsent: 'accepted'),
    );
    return _put(p);
  }

  @override
  Future<ScProject> update(int id, ScDraft draft) async {
    final p = _get(id);
    if (p.card.status != 'draft' && p.card.status != 'changes') throw _err('not_editable');
    if (draft.version != null && draft.version != p.card.version) throw _err('stale_version');
    final c = p.card;
    final team = draft.team ?? p.team;
    return _put(ScProject(
      card: ScCard(
        id: id,
        title: draft.title ?? c.title,
        summary: draft.summary ?? c.summary,
        coverUrl: c.coverUrl,
        programId: draft.programId ?? c.programId,
        programTitle: c.programTitle,
        levelKey: draft.levelKey ?? c.levelKey,
        levelLabel: c.levelLabel,
        year: draft.year ?? c.year,
        tags: draft.tags == null ? c.tags : ScDraft.normaliseTags(draft.tags!),
        students: team,
        status: c.status,
        origin: c.origin,
        hideNames: draft.hideNames ?? c.hideNames,
        hasSupervisor: draft.supervisorId != null || c.hasSupervisor,
        version: c.version + 1,
      ),
      description: draft.description ?? p.description,
      team: team,
      supervisors: p.supervisors,
      media: p.media,
      links: draft.links ?? p.links,
      me: p.me,
    ));
  }

  @override
  Future<ScProject> submit(int id, {required int version}) async {
    log.add('submit:$id');
    final p = _get(id);
    final c = p.card;
    if (c.title.trim().isEmpty || c.summary.trim().isEmpty) throw _err('data_invalid');
    if (p.media.isEmpty && c.coverUrl == null) throw _err('cover_required');
    if (p.team.isEmpty) throw _err('team_required');
    if (p.team.any((m) => m.consent != 'accepted')) throw _err('consent_pending');
    return _patchCard(id, (x) => x.copyWith(status: 'submitted', stage: x.hasSupervisor ? 'supervisor' : 'curator'));
  }

  @override
  Future<ScProject> withdraw(int id, {required int version}) async => _patchCard(id, (x) => x.copyWith(status: 'draft', stage: ''));

  @override
  Future<void> deleteDraft(int id) async {
    if (_get(id).card.status != 'draft') throw _err('not_editable');
    _projects.remove(id);
  }

  @override
  Future<ScProject> consent(int id, {required bool accept, bool showName = true, bool publicOk = false}) async {
    log.add('consent:$id:$accept');
    return _patchCard(id, (c) => c, me: ScMe(canEdit: _get(id).me.canEdit, myConsent: accept ? 'accepted' : 'declined'));
  }

  @override
  Future<ScProject> endorse(int id, {required bool endorse, String note = '', ScEvaluation? evaluation, required int version}) async {
    final c = _get(id).card;
    if (c.status != 'submitted' || c.stage != 'supervisor') throw _err('already_decided');
    if (version != c.version) throw _err('stale_version');
    return _patchCard(id, (x) => x.copyWith(status: endorse ? 'submitted' : 'changes', stage: endorse ? 'curator' : ''));
  }

  // ── media (the fake keeps no bytes) ──

  @override
  Future<ScMedia> uploadMedia(int projectId, {required String name, required Uint8List bytes, bool cover = false}) async {
    final p = _get(projectId);
    final m = ScMedia(id: _nextId++, kind: name.toLowerCase().endsWith('.pdf') ? 'pdf' : 'image', name: name, size: bytes.length, isCover: cover);
    _put(ScProject(card: p.card, description: p.description, team: p.team, supervisors: p.supervisors, media: [...p.media, m], links: p.links, me: p.me));
    return m;
  }

  @override
  Future<ScPresign> presignVideo(int projectId, {required String filename, required String contentType, required int size}) async =>
      ScPresign(uploadUrl: 'https://upload.invalid/$filename', objectKey: 'showcase/$projectId/$filename', expiresIn: 3600);

  @override
  Future<ScMedia> confirmVideo(int projectId, {required String objectKey, required String name}) async =>
      ScMedia(id: _nextId++, kind: 'video', name: name);

  @override
  Future<ScMedia> updateMedia(int projectId, int mediaId, {String? caption, bool? isCover}) async =>
      _get(projectId).media.firstWhere((m) => m.id == mediaId, orElse: () => throw _err('project_not_found'));

  @override
  Future<void> reorderMedia(int projectId, List<int> ids) async {}

  @override
  Future<void> deleteMedia(int projectId, int mediaId) async {
    final p = _get(projectId);
    _put(ScProject(
        card: p.card,
        description: p.description,
        team: p.team,
        supervisors: p.supervisors,
        media: [for (final m in p.media) if (m.id != mediaId) m],
        links: p.links,
        me: p.me));
  }

  @override
  Future<String> mediaLink(int projectId, int mediaId, {bool inline = true}) async => 'https://files.invalid/$projectId/$mediaId';

  // ── staff ──

  /// Every program the fake knows (any status), plus [extraPrograms].
  final List<ScFacet> extraPrograms = [];

  @override
  Future<List<ScFacet>> programs() async {
    log.add('programs');
    final out = <int, ScFacet>{
      for (final p in _projects.values)
        if (p.card.programId != null) p.card.programId!: ScFacet(id: p.card.programId, title: p.card.programTitle),
      for (final f in extraPrograms) if (f.id != null) f.id!: f,
    };
    return out.values.toList();
  }

  @override
  Future<ScBoard> board(String column, {int? programId, String? cursor}) async {
    bool inColumn(ScCard c) => switch (column) {
          'review' => c.status == 'submitted' && c.stage == 'curator',
          'changes' => c.status == 'changes',
          'recommended' => c.status == 'approved' && c.recommendedToOrg,
          'published' => c.status == 'approved',
          _ => c.status == 'archived',
        };
    final all = [for (final p in _projects.values) p.card];
    return ScBoard(
      counts: {for (final k in scBoardColumns) k: all.where((c) => (programId == null || c.programId == programId) && _col(k, c)).length},
      items: [for (final c in all) if (inColumn(c) && (programId == null || c.programId == programId)) c],
    );
  }

  bool _col(String column, ScCard c) => switch (column) {
        'review' => c.status == 'submitted' && c.stage == 'curator',
        'changes' => c.status == 'changes',
        'recommended' => c.status == 'approved' && c.recommendedToOrg,
        'published' => c.status == 'approved',
        _ => c.status == 'archived',
      };

  @override
  Future<ScProject> decide(int id, {required String decision, String note = '', required int version}) async {
    final c = _get(id).card;
    if (c.status != 'submitted') throw _err('already_decided');
    if (version != c.version) throw _err('stale_version');
    final status = switch (decision) { 'approve' => 'approved', 'changes' => 'changes', _ => 'rejected' };
    return _patchCard(id, (x) => x.copyWith(status: status, stage: ''));
  }

  @override
  Future<ScProject> archive(int id, {required int version}) async => _patchCard(id, (x) => x.copyWith(status: 'archived'));

  @override
  Future<ScProject> restore(int id, {required int version}) async => _patchCard(id, (x) => x.copyWith(status: 'approved'));

  @override
  Future<ScProject> saveMeta(int id, {int? programId, String? levelKey, int? year, List<String>? tags, int? courseId}) async => _get(id);

  @override
  Future<ScProject> recommend(int id, {String note = ''}) async => _get(id);

  @override
  Future<List<ScHighlight>> highlights(ScScope scope) async =>
      [for (final h in _highlights) if (h.scope == scope.scope && h.year == scope.year && h.programId == scope.programId && h.levelKey == (scope.levelKey ?? '')) h];

  @override
  Future<ScHighlight> addHighlight(int projectId, ScScope scope, {String? awardKey, String note = '', bool replace = false}) async {
    if (awardKey == 'best_of_year') {
      final taken = _highlights.where((h) => h.awardKey == awardKey && h.scope == scope.scope && h.year == scope.year).toList();
      if (taken.isNotEmpty && !replace) throw _err('award_taken');
      _highlights.removeWhere(taken.contains);
    }
    final h = ScHighlight(
      id: _nextId++,
      card: _get(projectId).card,
      scope: scope.scope,
      programId: scope.programId,
      levelKey: scope.levelKey ?? '',
      year: scope.year,
      awardKey: awardKey ?? '',
      note: note,
      position: _highlights.length,
    );
    _highlights.add(h);
    return h;
  }

  @override
  Future<void> removeHighlight(int id) async => _highlights.removeWhere((h) => h.id == id);

  @override
  Future<void> orderHighlights(ScScope scope, List<int> ids) async {
    _highlights.sort((a, b) {
      final ia = ids.indexOf(a.id), ib = ids.indexOf(b.id);
      return (ia < 0 ? 1 << 20 : ia).compareTo(ib < 0 ? 1 << 20 : ib);
    });
  }

  @override
  Future<ScSettings> settings() async => _settings;

  @override
  Future<ScSettings> saveSettings(ScSettings settings) async => _settings = settings;
}

ApiException _err(String code) => ApiException(statusCode: 409, message: code, code: code);
