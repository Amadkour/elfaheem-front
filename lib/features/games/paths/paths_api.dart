// lib/features/games/paths/paths_api.dart — the learning paths' calls and models (v5 G7; server: back
// features/games/paths.py, G6). Every path is a literal `/api/v1/…` (test/contract/ checks each).
//
//   GET  /api/v1/games/paths?kind=quran|nahw    the map: paths with their stages, the juz roll-up, the reviews due
//   GET  /api/v1/games/paths/{id}?reciter=      one path + (Quran) its ayat with the recitation, the surah, the
//                                               reciter and the text's attribution
//   POST /api/v1/games/paths/{id}/stages/{n}/done   {client_id, self_check?} memorize (1) and recite (2); the
//                                               other stages are levels, finished by a play
//
// HARD RULE: an ayah's text is the string the server sent (the verified `quran_ayat` row). [PathAyah.text] is kept
// as it arrived and is only ever drawn; nothing here trims, joins or rebuilds it.
// Kill switch: `games.paths` (the server answers 403 `feature_disabled` too).
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/games/core/game_audio.dart' show RecitationSegment;
import 'package:flutter_education_app/features/games/games_api.dart' show gamesErrorText;
import 'package:flutter_education_app/features/learn_kit/learn_grading.dart' show learnText;

/// The paths' kill switch.
const String kGamesPathsFeatureKey = 'games.paths';

bool gamesPathsOff() => AppConfig.disableList.contains(kGamesPathsFeatureKey);

int _i(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
int? _in(Object? v) => v == null ? null : (v is num ? v.toInt() : int.tryParse('$v'));
String _s(Object? v) => v == null ? '' : '$v';
Map<String, dynamic> _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const {};

/// The server stores naive UTC: a stamp without a zone is UTC.
DateTime? _utc(Object? v) {
  if (v is! String || v.isEmpty) return null;
  final d = DateTime.tryParse(v);
  if (d == null) return null;
  return d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second, d.millisecond);
}

/// One stage of a path. Quran keys: memorize · recite · complete · mastery; Nahw: example · practice · test.
class PathStage {
  const PathStage({
    required this.stage,
    required this.key,
    this.gameId,
    this.template,
    this.locked = false,
    this.passed = false,
    this.stars = 0,
    this.count,
    this.skipped = false,
  });

  final int stage;
  final String key;

  /// The level behind the stage (Quran); null for a Nahw stage.
  final int? gameId;

  /// The template of a played stage (complete / mastery); null for memorize and recite.
  final String? template;
  final bool locked, passed;

  /// 0..3.
  final int stars;

  /// Nahw: how many exercises the stage holds; a stage with none is [skipped].
  final int? count;
  final bool skipped;

  /// Open and not passed yet: the learner's next step.
  bool get current => !locked && !passed && !skipped;

  factory PathStage.fromJson(Map<String, dynamic> j) => PathStage(
        stage: _i(j['stage']),
        key: _s(j['key']),
        gameId: _in(j['game_id']),
        template: j['template'] as String?,
        locked: j['locked'] == true,
        passed: j['passed'] == true,
        stars: _i(j['stars']).clamp(0, 3),
        count: _in(j['count']),
        skipped: j['skipped'] == true,
      );
}

class LearnPath {
  const LearnPath({
    required this.id,
    required this.kind,
    this.key = '',
    this.titleAr = '',
    this.titleEn = '',
    this.ref = const {},
    this.juz,
    this.sort = 0,
    this.ayat = 0,
    this.stageReached = 0,
    this.stars = 0,
    this.starsMax = 0,
    this.done = false,
    this.box = 0,
    this.reviewDueAt,
    this.reviewDue = false,
    this.stages = const [],
    this.lessonId,
  });

  final int id;

  /// `quran` or `nahw`.
  final String kind;
  final String key, titleAr, titleEn;
  final Map<String, dynamic> ref;
  final int? juz;
  final int sort, ayat, stageReached, stars, starsMax, box;
  final bool done, reviewDue;

  /// UTC.
  final DateTime? reviewDueAt;
  final List<PathStage> stages;

  /// Nahw: the lesson the path stands for.
  final int? lessonId;

  String get title => learnText(titleAr, titleEn);

  /// The surah's number of a Quran path (0 = unknown).
  int get surah => _i(ref['surah']);

  double get progress => starsMax <= 0 ? 0 : (stars / starsMax).clamp(0.0, 1.0);

  /// The stage to open next: the first open one that is not passed, else the last.
  PathStage? get nextStage {
    for (final s in stages) {
      if (s.current) return s;
    }
    return stages.isEmpty ? null : stages.last;
  }

  PathStage? stageOf(String key) {
    for (final s in stages) {
      if (s.key == key) return s;
    }
    return null;
  }

  factory LearnPath.fromJson(Map<String, dynamic> j) {
    final lesson = _m(j['lesson']);
    final ref = _m(j['ref']);
    return LearnPath(
      id: _i(j['id']),
      kind: _s(j['kind']),
      key: _s(j['key']),
      titleAr: _s(j['title_ar']),
      titleEn: _s(j['title_en']),
      ref: ref,
      juz: _in(j['juz']),
      sort: _i(j['sort']),
      ayat: _i(j['ayat']),
      stageReached: _i(j['stage_reached']),
      stars: _i(j['stars']),
      starsMax: _i(j['stars_max']),
      done: j['done'] == true,
      box: _i(j['box']),
      reviewDueAt: _utc(j['review_due_at']),
      reviewDue: j['review_due'] == true,
      stages: [for (final s in (j['stages'] as List? ?? const [])) PathStage.fromJson(_m(s))],
      lessonId: _in(lesson['id']) ?? _in(ref['lesson_id']),
    );
  }
}

/// A juz' totals over its paths.
class JuzRollup {
  const JuzRollup({required this.juz, this.stars = 0, this.starsMax = 0, this.done = 0, this.total = 0});

  final int juz, stars, starsMax, done, total;

  double get progress => starsMax <= 0 ? 0 : (stars / starsMax).clamp(0.0, 1.0);

  factory JuzRollup.fromJson(Map<String, dynamic> j) => JuzRollup(
        juz: _i(j['juz']),
        stars: _i(j['stars']),
        starsMax: _i(j['stars_max']),
        done: _i(j['done']),
        total: _i(j['total']),
      );
}

class PathList {
  const PathList({required this.kind, this.items = const [], this.juz = const [], this.reviewDue = 0});

  final String kind;
  final List<LearnPath> items;
  final List<JuzRollup> juz;
  final int reviewDue;

  factory PathList.fromJson(Object? raw) {
    final j = _m(raw);
    return PathList(
      kind: _s(j['kind']),
      items: [for (final p in (j['items'] as List? ?? const [])) LearnPath.fromJson(_m(p))],
      juz: [for (final p in (j['juz'] as List? ?? const [])) JuzRollup.fromJson(_m(p))],
      reviewDue: _i(j['review_due']),
    );
  }
}

/// One ayah of a path, as the server sent it.
class PathAyah {
  const PathAyah({required this.surah, required this.ayah, required this.text, this.audio, this.checksum = ''});

  final int surah, ayah;

  /// The stored text, unchanged. Draw it; never edit it.
  final String text;
  final String checksum;

  /// The reciter's audio of this ayah (null = none on the server).
  final RecitationSegment? audio;

  factory PathAyah.fromJson(Map<String, dynamic> j) {
    final surah = _i(j['surah']), ayah = _i(j['ayah']);
    final a = j['audio'];
    return PathAyah(
      surah: surah,
      ayah: ayah,
      text: j['text'] is String ? j['text'] as String : '',
      checksum: _s(j['checksum']),
      audio: a is Map && '${a['url'] ?? ''}'.isNotEmpty ? RecitationSegment.fromJson(_m(a), ref: '$surah:$ayah') : null,
    );
  }
}

/// `GET /games/paths/{id}` of a Quran path.
class PathDetail {
  const PathDetail({
    required this.path,
    this.ayat = const [],
    this.surahNumber = 0,
    this.surahNameAr = '',
    this.surahNameEn = '',
    this.reciterKey,
    this.reciterNameAr = '',
    this.reciterNameEn = '',
    this.attributionText = '',
    this.attributionUrl = '',
    this.basmala,
  });

  final LearnPath path;
  final List<PathAyah> ayat;
  final int surahNumber;
  final String surahNameAr, surahNameEn;
  final String? reciterKey;
  final String reciterNameAr, reciterNameEn;
  final String attributionText, attributionUrl;

  /// The basmala that heads the passage (the stored text of 1:1, unchanged), when it opens a surah other than 1
  /// and 9; null otherwise. It is a header: never an ayah of the passage, never numbered, hidden or checked.
  final String? basmala;

  String get reciterName => learnText(reciterNameAr, reciterNameEn);

  factory PathDetail.fromJson(Object? raw) {
    final j = _m(raw);
    final surah = _m(j['surah']), reciter = _m(j['reciter']), attr = _m(j['attribution']);
    return PathDetail(
      path: LearnPath.fromJson(j),
      ayat: [for (final a in (j['ayat'] as List? ?? const [])) PathAyah.fromJson(_m(a))],
      surahNumber: _i(surah['number']),
      surahNameAr: _s(surah['name_ar']),
      surahNameEn: _s(surah['name_en']),
      reciterKey: reciter['key'] as String?,
      reciterNameAr: _s(reciter['name_ar']),
      reciterNameEn: _s(reciter['name_en']),
      attributionText: _s(attr['text']),
      attributionUrl: _s(attr['url']),
      basmala: j['basmala'] is String && (j['basmala'] as String).isNotEmpty ? j['basmala'] as String : null,
    );
  }
}

/// The answer of `POST …/stages/{n}/done`.
class StageDoneResult {
  const StageDoneResult({
    this.stage = 0,
    this.passed = false,
    this.stageStars = 0,
    this.stageReached = 0,
    this.stars = 0,
    this.starsMax = 0,
    this.done = false,
    this.box = 0,
    this.reviewDueAt,
    this.duplicate = false,
  });

  final int stage, stageStars, stageReached, stars, starsMax, box;
  final bool passed, done, duplicate;
  final DateTime? reviewDueAt;

  factory StageDoneResult.fromJson(Object? raw) {
    final j = _m(raw);
    return StageDoneResult(
      stage: _i(j['stage']),
      passed: j['passed'] == true,
      stageStars: _i(j['stage_stars']).clamp(0, 3),
      stageReached: _i(j['stage_reached']),
      stars: _i(j['stars']),
      starsMax: _i(j['stars_max']),
      done: j['done'] == true,
      box: _i(j['box']),
      reviewDueAt: _utc(j['review_due_at']),
      duplicate: j['duplicate'] == true,
    );
  }
}

/// A paths code's text (null = not one of ours).
String? pathsCodeText(String? code) => switch (code) {
      'stage_locked' => translate('v5_path_locked'),
      'path_not_found' || 'stage_not_found' || 'no_items' => translate('v5_path_gone'),
      'bad_self_check' || 'stage_needs_play' || 'not_a_quran_path' => translate('v5_path_save_failed'),
      _ => null,
    };

String pathsErrorText(Object e) => pathsCodeText(ApiException.from(e).code) ?? gamesErrorText(e);

/// The server switched the paths off (or the whole games tab).
bool pathsDisabled(Object e) => e is ApiException && e.code == 'feature_disabled';

class PathsApi {
  PathsApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<PathList> list({String kind = 'quran'}) async =>
      PathList.fromJson(await _api.get('/api/v1/games/paths', queryParams: {'kind': kind}));

  Future<PathDetail> detail(int id, {String? reciter}) async => PathDetail.fromJson(
      await _api.get('/api/v1/games/paths/$id', queryParams: {'reciter': ?reciter}));

  /// Finishes the memorize or the recite stage. [selfCheck]: one 0 / 1 per ayah, in order (recite only). The same
  /// [clientId] always gets the first answer, so a retry never counts twice.
  Future<StageDoneResult> stageDone(int id, int stage, {required String clientId, List<int>? selfCheck}) async =>
      StageDoneResult.fromJson(await _api.post('/api/v1/games/paths/$id/stages/$stage/done', body: {
        'client_id': clientId,
        'self_check': ?selfCheck,
      }));
}
