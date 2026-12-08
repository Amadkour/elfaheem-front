// lib/features/hubs/question_report_api.dart — "hide this question": the student's call and the admins' list. Server:
// R1, ../back/docs/hubs/api_reports.md. The student's sheet is question_report.dart (use that, not this, in a screen).
//
//   POST | DELETE /api/v1/me/question-reports
//   GET  /api/v1/admin/content/question-reports · …/{id} · POST …/{id}/decide      (`learning.manage`)
//
// After a hide the stored offline pools of this phone lose the question too ([LevelCache.hideItems], by `refs`); an undo
// brings it back. Kill switch `games.question_reports`.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/offline/sync/outbox.dart';
import 'package:flutter_education_app/features/games/content/level_cache.dart';

import 'hubs_json.dart';

const String kQuestionReportsFeature = 'games.question_reports';
bool questionReportsOff() => AppConfig.disableList.contains(kQuestionReportsFeature);

/// Why a question is hidden, in the order shown.
const List<String> kQuestionReportReasons = ['wrong_answer', 'unclear', 'typo', 'not_my_level', 'offensive', 'other'];
const int kQuestionReportNoteMax = 300;

/// A question as the report names it.
class QuestionRef {
  const QuestionRef(this.source, this.ref);

  /// `items[].id` of a draw, pool or mix.
  QuestionRef.game(int itemId) : this('game_item', '$itemId');

  /// `exercises[].id` of a grammar lesson.
  QuestionRef.nahw(int exerciseId) : this('nahw_exercise', '$exerciseId');

  /// `questions[].key` of a Quran test.
  const QuestionRef.quran(String key) : this('quran_test', key);

  /// `game_item` | `nahw_exercise` | `quran_test`. A grammar test question brings its own source and ref.
  final String source, ref;
}

/// The answer of a hide or an undo.
class QuestionHide {
  const QuestionHide({required this.source, required this.ref, this.refs = const [], this.hidden = true, this.removed = false});

  factory QuestionHide.fromJson(Object? v) {
    final m = hubMap(v);
    final refs = hubStrs(m['refs']);
    return QuestionHide(
      source: hubStr(m['source']),
      ref: hubStr(m['ref']),
      refs: refs.isEmpty ? [hubStr(m['ref'])] : refs,
      hidden: m['hidden'] == true,
      removed: m['removed'] == true,
    );
  }

  final String source, ref;

  /// Every row of that question (its Arabic and English copies): drop any of them from the round on screen.
  final List<String> refs;

  /// After an undo: true = an admin hid it for everyone meanwhile, so it stays away.
  final bool hidden;
  final bool removed;
}

class QuestionReportsApi {
  QuestionReportsApi({ApiClient? api, LevelCache? cache, Future<int?> Function()? userId})
      : _api = api ?? ApiClient(),
        _cache = cache ?? LevelCache.instance,
        _uid = userId ?? Outbox.instance.currentUserId;
  final ApiClient _api;
  final LevelCache _cache;
  final Future<int?> Function() _uid;

  /// [note] is read by the admins (never who wrote it), at most [kQuestionReportNoteMax] characters.
  Future<QuestionHide> hide(QuestionRef q, {required String reason, String? note}) async {
    final words = note?.trim() ?? '';
    final r = QuestionHide.fromJson(await _api.post('/api/v1/me/question-reports',
        body: {'source': q.source, 'ref': q.ref, 'reason': reason, if (words.isNotEmpty) 'note': words}));
    await _pools(q, r.refs, true);
    return r;
  }

  Future<QuestionHide> undo(QuestionRef q) async {
    final r = QuestionHide.fromJson(await _api.delete('/api/v1/me/question-reports', queryParams: {'source': q.source, 'ref': q.ref}));
    if (!r.hidden) await _pools(q, r.refs, false);
    return r;
  }

  /// A device store that fails never turns a saved report into an error.
  Future<void> _pools(QuestionRef q, List<String> refs, bool hidden) async {
    if (q.source != 'game_item') return;
    try {
      final uid = await _uid();
      if (uid == null) return;
      await _cache.hideItems(uid, [for (final r in refs) ?int.tryParse(r)], hidden: hidden);
    } catch (e) {
      debugPrint('question report: the offline pools were not updated (${e.runtimeType})');
    }
  }
}

// ── the admins ───────────────────────────────────────────────────────────────

/// A reported question. Nobody is told who reported it.
class ReportedQuestion {
  const ReportedQuestion({
    required this.id,
    required this.source,
    required this.ref,
    this.refs = const [],
    this.status = 'open',
    this.reports = 0,
    this.viewers = 0,
    this.share = 0,
    this.reasons = const {},
    this.lastReportAt,
    this.alertedAt,
    this.decision,
    this.reviewedAt,
    this.reviewedBy,
    this.question,
    this.notes = const [],
  });

  factory ReportedQuestion.fromJson(Object? v) {
    final m = hubMap(v);
    return ReportedQuestion(
      id: hubInt(m['id']),
      source: hubStr(m['source']),
      ref: hubStr(m['ref']),
      refs: hubStrs(m['refs']),
      status: hubStrN(m['status']) ?? 'open',
      reports: hubInt(m['reports']),
      viewers: hubInt(m['viewers']),
      share: hubDbl(m['share']),
      reasons: {for (final e in hubMap(m['reasons']).entries) e.key: hubInt(e.value)},
      lastReportAt: hubUtc(m['last_report_at']),
      alertedAt: hubUtc(m['alerted_at']),
      decision: hubStrN(m['decision']),
      reviewedAt: hubUtc(m['reviewed_at']),
      reviewedBy: hubStrN(hubMap(m['reviewed_by'])['name']),
      question: m['question'] is Map ? hubMap(m['question']) : null,
      notes: [for (final n in hubMaps(m['notes'])) (reason: hubStr(n['reason']), note: hubStr(n['note']), day: hubStr(n['at']))],
    );
  }

  final int id, reports, viewers;
  final String source, ref;
  final List<String> refs;

  /// `waiting` (an alert nobody decided on) | `open` | `decided`.
  final String status;

  /// Percent of the students who saw it.
  final double share;

  /// Reason → how many.
  final Map<String, int> reasons;
  final DateTime? lastReportAt, alertedAt, reviewedAt;

  /// `hidden` | `kept` | `edited` | null.
  final String? decision;
  final String? reviewedBy;

  /// Null = the row no longer exists. `game_item`: `{editable, deleted, subject, items: [per language]}`;
  /// `nahw_exercise`: `{…, exercise, lesson}`; `quran_test`: `{editable: false, kind, surah, ayah, ayat, attribution}`.
  final Map<String, dynamic>? question;

  /// The detail only: the newest 100.
  final List<({String reason, String note, String day})> notes;

  /// False: hide or keep, nothing to edit.
  bool get editable => question?['editable'] == true;
  bool get deleted => question?['deleted'] == true;
}

/// One page of the list, with the tab counts and the alert rule.
class ReportedQuestions {
  const ReportedQuestions({required this.page, this.counts = const {}, this.minReports = 3, this.sharePercent = 30});

  factory ReportedQuestions.fromJson(Object? v) {
    final m = hubMap(v), rule = hubMap(m['rule']);
    return ReportedQuestions(
      page: HubPage.of(m, ReportedQuestion.fromJson),
      counts: {for (final e in hubMap(m['counts']).entries) e.key: hubInt(e.value)},
      minReports: hubInt(rule['min_reports'], 3),
      sharePercent: hubInt(rule['share'], 30),
    );
  }

  final HubPage<ReportedQuestion> page;

  /// `waiting` | `open` | `decided`.
  final Map<String, int> counts;
  final int minReports, sharePercent;
}

class QuestionReportsAdminApi {
  QuestionReportsAdminApi({ApiClient? api}) : _api = api ?? ApiClient();
  final ApiClient _api;

  /// [status] `waiting` | `open` | `decided` | `all`; [limit] 1–50.
  Future<ReportedQuestions> list({String status = 'waiting', String? source, String? decision, int skip = 0, int limit = 20}) async =>
      ReportedQuestions.fromJson(await _api.get('/api/v1/admin/content/question-reports',
          queryParams: {'status': status, 'source': ?source, 'decision': ?decision, 'skip': skip, 'limit': limit}));

  Future<ReportedQuestion> detail(int id) async => ReportedQuestion.fromJson(await _api.get('/api/v1/admin/content/question-reports/$id'));

  /// [decision] `hidden` | `kept` | `edited` (save the question in its editor first; 409 `question_not_editable`).
  Future<ReportedQuestion> decide(int id, String decision, {String? note}) async => ReportedQuestion.fromJson(
      await _api.post('/api/v1/admin/content/question-reports/$id/decide', body: {'decision': decision, 'note': ?note}));
}
