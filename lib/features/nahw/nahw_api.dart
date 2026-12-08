// lib/features/nahw/nahw_api.dart — the Arabic grammar (nahw) calls (Learning Hub Phase 6, D-1349; server D-1343).
// Every path is a literal `/api/v1/…` (test/contract/ checks each against the server's routes).
//
//   GET  /api/v1/nahw/levels?stage_id&grade_id        levels with their lessons and my progress (signed in)
//   GET  /api/v1/nahw/lessons/{id}                    the lesson, its exercises WITH the answers, my progress
//   POST /api/v1/nahw/lessons/{id}/attempts           {client_id, score, max_score, answers} → {progress, duplicate}
//                                                     V5 G8: {client_id, stage: practice|test, answers: [{exercise_id,
//                                                     …}]} → {…, stage, score, max_score, passed, results,
//                                                     stage_reached, stages}; 403 stage_locked, 422 nahw_bad_answers
//   POST /api/v1/nahw/lessons/{id}/stages/example/done  the worked examples were viewed → {progress, stage_reached,
//                                                     stages}
//   GET  /api/v1/parent/children/{id}/nahw            the levels shape for a linked child (404 LINK_NOT_FOUND)
//
// Kill switch: `student_tab_nahw` (the tab and the student routes; the server answers 403 feature_disabled too).
// A finished round keeps its `client_id` until the server answers, so a retry after a timeout is the SAME attempt
// and never counts twice. Offline (D-1351): the levels and each opened lesson are kept in ReadCache, and an attempt
// is an outbox op (`nahw_attempt`, its id = the `client_id`); without an outbox it is posted as before.
library;

import 'dart:async';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/offline/sync/offline_reads.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:uuid/uuid.dart';

import 'nahw_models.dart';
import 'package:flutter_education_app/features/games/games_models.dart' show GameBadge;
import 'package:flutter_education_app/features/learn_kit/learn_kit.dart' show learnText;

const String kNahwTabKey = 'student_tab_nahw';

bool nahwOff() => AppConfig.disableList.contains(kNahwTabKey);

String nahwLabel() => t('النحو', 'Grammar');

/// A nahw code's bilingual text (null = not a nahw code).
String? nahwCodeText(String? code) => switch (code) {
      'nahw_lesson_not_found' => t('هذا الدرس غير متاح', 'This lesson is not available'),
      'nahw_bad_score' => t('تعذّر حفظ هذه النتيجة. أعد حل التمارين.', 'This result could not be saved. Do the exercises again.'),
      'LINK_NOT_FOUND' => t('هذا الطالب غير مرتبط بحسابك', 'This student is not linked to your account'),
      _ => lessonPathErrorText(code),
    };

String nahwErrorText(Object e) {
  if (e is TimeoutException) return ApiMessages.timeout;
  final x = ApiException.from(e);
  return nahwCodeText(x.code) ?? apiErrorText(x);
}

/// The server answered (a status): only then is a round's `client_id` dropped.
bool nahwDefiniteAnswer(Object e) => e is ApiException && e.statusCode > 0;

String nahwClientId() => const Uuid().v4();

class NahwAttemptResult {
  const NahwAttemptResult({this.progress, this.duplicate = false});
  final NahwProgress? progress;
  final bool duplicate;
}

/// The server's answer to a stage (an attempt with `stage`, or example/done): the path as it now stands and, for an
/// attempt, the score and one result per exercise.
class NahwStageAnswer {
  const NahwStageAnswer({
    this.progress,
    this.duplicate = false,
    this.stage,
    this.score,
    this.maxScore,
    this.passed,
    this.results = const [],
    this.stageReached,
    this.stages = const [],
    this.next,
    this.badge,
    this.points = 0,
  });

  /// The points this attempt earned, when the server says so (`points_awarded`, as in a game's answer); 0 = none told.
  final int points;

  /// The lesson after this one (null: the last), and the badge this attempt has just earned.
  final ({int id, String name})? next;
  final GameBadge? badge;

  final NahwProgress? progress;
  final bool duplicate;
  final String? stage;
  final int? score, maxScore;
  final bool? passed;
  final List<NahwResult> results;
  final int? stageReached;
  final List<NahwStage> stages;

  static NahwStageAnswer from(dynamic v) {
    final m = v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    int? n(Object? x) => x is num ? x.toInt() : null;
    return NahwStageAnswer(
      progress: NahwProgress.from(m['progress']),
      duplicate: m['duplicate'] == true,
      stage: m['stage'] is String ? m['stage'] as String : null,
      score: n(m['score']),
      maxScore: n(m['max_score']),
      passed: m['passed'] is bool ? m['passed'] as bool : null,
      results: NahwResult.listFrom(m['results']),
      stageReached: n(m['stage_reached']),
      stages: NahwStage.listFrom(m['stages']),
      next: switch (m['next_lesson']) {
        {'id': final num id, 'name': final Object name} && final Map n => (id: id.toInt(), name: learnText('$name', '${n['name_en'] ?? ''}')),
        _ => null,
      },
      points: n(m['points_awarded']) ?? 0,
      badge: m['badge'] is Map ? GameBadge.fromJson(m['badge']) : null,
    );
  }
}

class NahwApi {
  NahwApi({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<List<NahwLevel>> levels({int? stageId, int? gradeId}) async => NahwLevel.listFrom(await readThrough(
      'nahw.levels?${stageId ?? ''}&${gradeId ?? ''}',
      () => _api.get('/api/v1/nahw/levels', queryParams: {'stage_id': ?stageId, 'grade_id': ?gradeId})));

  Future<NahwLesson> lesson(int id) async =>
      NahwLesson.from(await readThrough('nahw.lesson.$id', () => _api.get('/api/v1/nahw/lessons/$id')));

  Future<NahwAttemptResult> attempt(int lessonId,
      {required String clientId, required int score, required int maxScore, List<Object?> answers = const []}) async {
    final r = await _api.post('/api/v1/nahw/lessons/$lessonId/attempts', body: {
      'client_id': clientId,
      'score': score,
      'max_score': maxScore,
      'answers': answers,
    });
    final m = r is Map ? r : const {};
    return NahwAttemptResult(progress: NahwProgress.from(m['progress']), duplicate: m['duplicate'] == true);
  }

  /// V5 G8: one stage's answers, graded by the server.
  Future<NahwStageAnswer> submitStage(int lessonId,
          {required String clientId, required String stage, required List<Map<String, dynamic>> answers, int? score, int? maxScore}) async =>
      NahwStageAnswer.from(await _api.post('/api/v1/nahw/lessons/$lessonId/attempts', body: {
        'client_id': clientId,
        'stage': stage,
        'answers': answers,
        'score': ?score,
        'max_score': ?maxScore,
      }));

  /// V5 G8: the worked examples were viewed (idempotent).
  Future<NahwStageAnswer> exampleDone(int lessonId) async =>
      NahwStageAnswer.from(await _api.post('/api/v1/nahw/lessons/$lessonId/stages/example/done'));

  Future<List<NahwLevel>> child(int studentId) async =>
      NahwLevel.listFrom(await _api.get('/api/v1/parent/children/$studentId/nahw'));
}
