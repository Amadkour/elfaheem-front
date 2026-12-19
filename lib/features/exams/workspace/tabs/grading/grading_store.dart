// The التصحيح tab's data (exams redesign P5): what `grading_tab.dart` and the now card above the tabs both draw, read
// once. [GradingStore.hold] hands the same store to every holder of one exam and frees it with the last one.
//
// First wave, in parallel:  GET …/grading (policy + counts) · …/review?state (the queue, every page of it) ·
//   …/appeals?state=all · …/attempts (who is marked: `attemptMarked`, D-2820; the information fields) and, for a paper
//   exam, …/review-items?status=open · …/omr/batches · …/scans?status=unmatched.
// Then, only when something is open: the students' names and the questions' numbers.
//
// A mark takes its answer out of the list without a reload, so the pane moves straight to the next one.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, asMapList;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ExamView;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal, ExamInsightsApi;
import 'package:flutter_education_app/features/exams/exam_quick.dart' show ResultRow;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrReviewApi, OmrReviewList;
import 'package:flutter_education_app/features/exams/paper/scan/omr_scan.dart' show OmrBatchList, OmrScanApi;
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';

/// What the pane under the queue shows.
sealed class GradingPick {
  const GradingPick(this.questionId);
  final int questionId;
}

class PickAnswer extends GradingPick {
  const PickAnswer(super.questionId, this.answerId);
  final int answerId;
}

class PickAppeals extends GradingPick {
  const PickAppeals(super.questionId);
}

class GradingStore extends ChangeNotifier {
  GradingStore(this.examId, {required this.paper, this.sections, ExamReviewApi? review, ExamInsightsApi? insights, ExamAuthoringApi? authoring, OmrReviewApi? omr, OmrScanApi? scan})
      : _review = review ?? ExamReviewApi(),
        _insights = insights ?? ExamInsightsApi(),
        _authoring = authoring ?? ExamAuthoringApi(),
        _omr = omr ?? OmrReviewApi(),
        _scan = scan ?? OmrScanApi();

  static final Map<int, GradingStore> _live = {};
  int _holders = 0;

  /// The exam's one store; call [release] when done with it.
  static GradingStore hold(int examId, {required bool paper, Object? sections}) {
    final s = _live[examId] ??= GradingStore(examId, paper: paper, sections: sections);
    s._holders++;
    return s;
  }

  void release() {
    if (--_holders > 0) return;
    if (identical(_live[examId], this)) _live.remove(examId);
    dispose();
  }

  final int examId;
  final bool paper;

  /// The exam's `sections` when its dict carries them (the questions' numbers without a request).
  final Object? sections;

  final ExamReviewApi _review;
  final ExamInsightsApi _insights;
  final ExamAuthoringApi _authoring;
  final OmrReviewApi _omr;
  final OmrScanApi _scan;

  ExamReviewApi get reviewApi => _review;
  ExamInsightsApi get insightsApi => _insights;

  // ── what was read ──

  ReviewQueue? queue;
  Map<String, int> _answers = {};
  Map<String, dynamic> policy = const {};
  List<ResultRow> sitters = const [];

  /// Every appeal, decided ones too; null = not readable (a grader who may not manage the exam).
  List<Appeal>? appeals;
  ScanQueue scans = const ScanQueue();

  /// student id → name · question id → its number · attempt id → the information fields in one line.
  final Map<int, String> names = {};
  Map<int, int> places = const {};
  Map<int, String> info = const {};

  String? error;

  /// The engine is not routed here: the tab shows the legacy entry.
  bool unavailable = false;
  bool _loading = false, _again = false, _disposed = false;
  Future<void>? _first;

  bool get ready => queue != null;

  /// open | all (marked answers too).
  String state = 'open';

  // ── what is decided from it ──

  GradingTotals get totals => GradingTotals.of(_answers, sitters);
  List<AnswerGroup> get groups => groupAnswers(queue?.items ?? const [], places);
  List<AppealGroup> get appealGroups => groupAppeals(appeals ?? const []);
  int get openAppeals => (appeals ?? const []).where((a) => a.open).length;
  double get threshold => queue?.threshold ?? 0.95;
  bool get doubleMarking => policy['double_marking'] == true;

  GradingNow get now {
    final open = [for (final i in queue?.items ?? const <ReviewItem>[]) if (i.isOpen) i];
    return gradingNow(totals,
        appeals: openAppeals,
        paper: paper,
        scans: scans,
        essays: open.isNotEmpty && open.every((i) => i.type == 'essay'),
        proposals: open.any((i) => i.hasProposal));
  }

  /// Something changes by itself: answers with the grader, pages being read, a paper exam's readings.
  bool get moving => totals.queued > 0 || scans.reading > 0;

  // ── the pane ──

  GradingPick? pick;

  /// Goes up when the pane must come into view (the now card, a «راجِع»).
  int showPane = 0;

  AnswerGroup? get pickedGroup {
    final p = pick;
    return p is PickAnswer ? groups.where((g) => g.questionId == p.questionId).firstOrNull : null;
  }

  AppealGroup? get pickedAppeals {
    final p = pick;
    return p is PickAppeals ? appealGroups.where((g) => g.questionId == p.questionId).firstOrNull : null;
  }

  void openGroup(int questionId, {bool show = true}) {
    final g = groups.where((g) => g.questionId == questionId).firstOrNull;
    if (g == null) return;
    pick = PickAnswer(questionId, (g.open.firstOrNull ?? g.items.first).answerId);
    if (show) showPane++;
    _tell();
  }

  void openAppealsOf(int questionId) {
    pick = PickAppeals(questionId);
    showPane++;
    _tell();
  }

  /// The now card's button: the first thing that waits.
  void openFirst() {
    final g = groups.where((g) => g.open.isNotEmpty).firstOrNull;
    if (g != null) return openGroup(g.questionId);
    final a = appealGroups.firstOrNull;
    if (a != null) openAppealsOf(a.questionId);
  }

  List<ReviewItem> get _line => [for (final g in groups) ...g.items];

  int get _at {
    final p = pick;
    return p is PickAnswer ? _line.indexWhere((i) => i.answerId == p.answerId) : -1;
  }

  bool get hasNext => _at >= 0 && _at + 1 < _line.length;
  bool get hasPrevious => _at > 0;

  void step(int by) {
    final line = _line, to = _at + by;
    if (_at < 0 || to < 0 || to >= line.length) return;
    pick = PickAnswer(line[to].questionId, line[to].answerId);
    _tell();
  }

  void _keepPick() {
    final p = pick;
    if (p is PickAnswer && _line.any((i) => i.answerId == p.answerId)) return;
    if (p is PickAppeals && appealGroups.any((g) => g.questionId == p.questionId)) return;
    if (p is PickAnswer) {
      final same = groups.where((g) => g.questionId == p.questionId).firstOrNull;
      if (same != null) {
        pick = PickAnswer(same.questionId, (same.open.firstOrNull ?? same.items.first).answerId);
        return;
      }
    }
    final g = groups.firstOrNull;
    final a = appealGroups.firstOrNull;
    pick = g != null ? PickAnswer(g.questionId, g.items.first.answerId) : (a != null ? PickAppeals(a.questionId) : null);
  }

  // ── reading ──

  /// The first read; the tab and the now card may both ask.
  Future<void> ensure() => _first ??= load();

  Future<void> load() async {
    if (_loading) {
      _again = true;
      return;
    }
    _loading = true;
    do {
      _again = false;
      await _fetch();
    } while (_again && !_disposed);
    _loading = false;
  }

  Future<ReviewQueue?> _readQueue(List<EngineResult> failed) async {
    final r = await _review.review(examId, state: state, limit: _page);
    if (!r.ok) {
      failed.add(r);
      return null;
    }
    final q = ReviewQueue.fromJson(r.map);
    final items = [...q.items];
    // a large class: the groups need every answer, not the first page
    while (items.length < q.total && items.length < _page * 10) {
      final more = await _review.review(examId, state: state, limit: _page, offset: items.length);
      final next = more.ok ? ReviewQueue.fromJson(more.map).items : const <ReviewItem>[];
      if (next.isEmpty) break;
      items.addAll(next);
    }
    return ReviewQueue(items: items, total: q.total, counts: q.counts, threshold: q.threshold, policy: q.policy);
  }

  static const _page = 500;

  Future<void> _fetch() async {
    final failed = <EngineResult>[];
    final queueF = _readQueue(failed);
    final gradingF = _review.grading(examId);
    final appealsF = _insights.examAppeals(examId, state: 'all');
    final attemptsF = _review.attempts(examId);
    final scansF = paper ? _readScans() : Future.value(const ScanQueue());
    final q = await queueF;
    final g = await gradingF;
    final ap = await appealsF;
    final at = await attemptsF;
    final sc = await scansF;
    if (_disposed) return;
    if (q == null) {
      final r = failed.first;
      unavailable = r.unavailable;
      error = examCodeText(r.code ?? r.message);
      return _tell();
    }
    error = null;
    unavailable = false;
    queue = q;
    policy = g.ok ? asMap(g.map['policy']) : q.policy;
    _answers = g.ok ? {for (final e in asMap(g.map['answers']).entries) e.key: (e.value as num?)?.toInt() ?? 0} : Map.of(q.counts);
    appeals = ap.ok ? asMapList(ap.map['items']).map(Appeal.fromJson).toList() : null;
    if (at.ok) {
      sitters = ResultRow.fromAttempts(at.map, names);
      final rows = {for (final s in sitters) if (s.info.isNotEmpty) s.attemptId: s.info};
      for (final a in asMapList(at.map['items'])) {
        final n = '${a['student_name'] ?? ''}'.trim();
        if (n.isNotEmpty && a['student_id'] is int) names[a['student_id'] as int] = n;
      }
      final cols = infoColumnsOf(const [], rows.values);
      info = {for (final e in rows.entries) e.key: infoSummary(cols, e.value)};
    }
    if (paper) scans = sc;
    if (places.isEmpty) places = _placesOf(sections);
    _keepPick();
    _tell();
    await _decorate();
  }

  Future<ScanQueue> _readScans() async {
    final itemsF = _omr.items(examId);
    final batchesF = _scan.batches(examId, limit: 20);
    final pagesF = _review.scans(examId, status: 'unmatched');
    final i = await itemsF, b = await batchesF, p = await pagesF;
    return ScanQueue(
      items: i.ok ? OmrReviewList.fromJson(i.map).items : const [],
      batches: b.ok ? OmrBatchList.fromJson(b.map).items : const [],
      unmatchedPages: p.ok ? asMapList(p.map['items']).map(ScanPageInfo.fromJson).where((x) => x.unmatched).length : 0,
    );
  }

  static Map<int, int> _placesOf(Object? sections) {
    if (sections is! List || sections.isEmpty) return const {};
    var n = 0;
    return {for (final s in ExamView.fromJson({'sections': sections}).sections) for (final q in s.questions) q.questionId: ++n};
  }

  bool _placesAsked = false;

  /// Names and question numbers: they arrive after the list is on screen.
  Future<void> _decorate() async {
    final want = {
      for (final i in queue?.items ?? const <ReviewItem>[]) ?i.studentId,
      for (final a in appeals ?? const <Appeal>[]) if (a.open) ?a.studentId,
    }..removeWhere((id) => (names[id] ?? '').isNotEmpty);
    final jobs = <Future<void>>[
      if (want.isNotEmpty) loadExamStudentNames(examId, want, names),
      if (places.isEmpty && !_placesAsked && (queue?.items.isNotEmpty ?? false)) _readPlaces(),
    ];
    if (jobs.isEmpty) return;
    await Future.wait(jobs);
    _tell();
  }

  Future<void> _readPlaces() async {
    _placesAsked = true;
    final r = await _authoring.exam(examId);
    if (r.ok) places = _placesOf(r.map['sections']);
  }

  void show(String v) {
    if (state == v) return;
    state = v;
    load();
    _tell();
  }

  // ── changing ──

  /// Marks one answer; null = done, else the reason it was refused. The pane moves on by itself.
  Future<String?> mark(ReviewItem it, {double? score, Map<String, double>? criteria, String? comment, bool accept = false}) async {
    final r = await _review.mark(it.answerId, score: score, criteria: criteria, comment: comment, accept: accept);
    if (!r.ok) {
      load(); // someone else may have marked it
      return examCodeText(r.code ?? r.message);
    }
    final now = '${r.map['review_state'] ?? 'reviewed'}';
    final i = _at, line = _line;
    if (i >= 0 && line[i].answerId == it.answerId) {
      final n = i + 1 < line.length ? line[i + 1] : (state == 'open' && i > 0 ? line[i - 1] : null);
      if (n != null) pick = PickAnswer(n.questionId, n.answerId);
    }
    final q = queue;
    if (q != null && state == 'open' && !kOpenAnswerStates.contains(now)) {
      queue = ReviewQueue(items: [for (final x in q.items) if (x.answerId != it.answerId) x], total: q.total - 1, counts: q.counts, threshold: q.threshold, policy: q.policy);
      if (it.reviewState != now) {
        _answers = {..._answers, it.reviewState: ((_answers[it.reviewState] ?? 1) - 1).clamp(0, 1 << 30), now: (_answers[now] ?? 0) + 1};
      }
      _keepPick();
      _tell();
    } else {
      // a first mark under double marking, or the list of every answer: the server's word
      _tell();
      await load();
    }
    return null;
  }

  /// «اعتمد الواثقة»: exactly [ids] (never an empty list: the server would take every sure answer of the exam).
  Future<(int, String?)> approve(List<int> ids) async {
    if (ids.isEmpty) return (0, null);
    final r = await _review.bulkApprove(examId, minConfidence: threshold, answerIds: ids);
    if (!r.ok) return (0, examCodeText(r.code ?? r.message));
    await load();
    return ((r.map['approved'] as num?)?.toInt() ?? ids.length, null);
  }

  /// Saves one policy switch; null = saved, else why not (the switch goes back).
  Future<String?> setPolicy(String key, bool value) async {
    final before = policy;
    policy = {...policy, key: value, if (key == 'double_marking' && value) 'auto_accept': false};
    _tell();
    final r = await _review.setPolicy(examId, {key: value});
    policy = r.ok ? asMap(r.map['policy']) : before;
    _tell();
    return r.ok ? null : examCodeText(r.code ?? r.message);
  }

  /// The student in words: the name, the pseudonym under anonymous marking, else «الطالب رقم ١٢».
  String who(int? studentId, String? code) {
    if (studentId == null) return code ?? '—';
    final n = (names[studentId] ?? '').trim();
    return n.isNotEmpty ? n : xwFill('xw_p5_student_n', {'n': '$studentId'});
  }

  /// The open answers' questions, for the answer memory sheet.
  Map<int, String> get writtenQuestions => {
        for (final i in queue?.items ?? const <ReviewItem>[])
          if (i.auto != null || i.type == 'short_answer' || i.type == 'essay') i.questionId: i.prompt,
      };

  /// Every written question of the exam (nothing waits any more): read from the exam itself.
  Future<Map<int, String>> allWrittenQuestions() async {
    final open = writtenQuestions;
    if (open.isNotEmpty) return open;
    Object? s = sections;
    if (s is! List || s.isEmpty) {
      final r = await _authoring.exam(examId);
      s = r.ok ? r.map['sections'] : null;
    }
    if (s is! List) return const {};
    return {
      for (final x in ExamView.fromJson({'sections': s}).sections)
        for (final q in x.questions)
          if (q.type == 'short_answer' || q.type == 'essay') q.questionId: q.prompt,
    };
  }

  void _tell() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
