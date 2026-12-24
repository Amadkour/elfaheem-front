// The pure half of "Get result" (Exam Hub, F5; back docs/exam_hub/CONTRACT.md 1.3 - 1.6): one board of any exam's results,
// merged from what the server already has, the words that say what publishing will do, the Data Lab and Excel previews,
// the export table and the calls. No widgets here (test/org/exam_hub_f5_test.dart).
//
// One student = one line, by the same rule the server writes to the Data Lab with (services/results_datalab.py): the LAST
// settled attempt when it is graded, else the imported total. So the numbers on the screen are the numbers that get written.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_table_export.dart' show AppColType, AppExportColumn, AppStatusTone, AppTableExport, AppTotal;

import 'package:flutter_education_app/features/admin/admin_common.dart' show asDouble, asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show KeyReleaseState;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examParseUtc;
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_insights.dart';
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart';
import 'package:flutter_education_app/features/exams/exam_quick.dart' show ResultRow;
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse, parseSharedInfo;

const kResultsDataLabKey = 'exam.results.datalab';
const kResultsImportKey = 'exam.results.import';
const kResultsStudioKey = 'export.studio';

enum ResultState { graded, open }

/// One student's mark of one question (a paper exam's `?include=questions`).
class ResultQuestionMark {
  const ResultQuestionMark(this.n, this.score, this.max);
  final int n;
  final double? score;
  final double max;
}

class ResultEntry {
  const ResultEntry({
    required this.key,
    required this.name,
    required this.state,
    this.attemptId,
    this.studentId,
    this.score,
    this.maxScore,
    this.percent,
    this.passed,
    this.imported = false,
    this.form = '',
    this.questions = const [],
    this.info = const {},
    this.keySent = false,
    this.keyWaiting = false,
    this.roundNo = 1,
    this.periodId = '',
    this.periodCount = 1,
    this.submittedAt,
  });

  /// When the attempt behind the line was handed in (null: an imported total, or still open).
  final DateTime? submittedAt;

  final String key;
  final String name;
  final ResultState state;
  final int? attemptId, studentId;
  final double? score, maxScore, percent;
  final bool? passed;

  /// The total came from an Excel sheet (no attempt behind it).
  final bool imported;
  final String form;
  final List<ResultQuestionMark> questions;

  /// The information fields the student filled in (back D-2730), `{key: value}`.
  final Map<String, String> info;

  /// The model answer was sent to this student (`flags.key_sent`) / waits for their marking to finish (`flags.key_waiting`).
  final bool keySent, keyWaiting;

  /// The round «الدفعة» and the period «الفترة» of the attempt behind the line (D-2807); imported totals: 1 and ''.
  final int roundNo;
  final String periodId;

  /// In how many DIFFERENT periods of the view this student sat: above 1 the line carries «في فترتين» (D-2808).
  final int periodCount;
  bool get repeated => periodCount > 1;

  bool get graded => state == ResultState.graded && percent != null;
  bool get open => state == ResultState.open;
}

/// A question most students missed.
class HardQuestion {
  const HardQuestion({required this.n, required this.share, this.prompt = '', this.wrong, this.wrongCount = 0, this.isMeanMark = false});
  final int n;

  /// 0-100: the share who got it right, or the mean mark ([isMeanMark], the analysis snapshot of an online exam).
  final double share;
  final bool isMeanMark;
  final String prompt;
  final String? wrong;
  final int wrongCount;
}

class ResultStats {
  ResultStats(this.entries, {this.openScanItems = 0, this.inProgress = 0});
  final List<ResultEntry> entries;
  final int openScanItems, inProgress;

  late final List<ResultEntry> gradedEntries = [for (final e in entries) if (e.graded) e];
  int get students => entries.length;
  int get graded => gradedEntries.length;
  int get openStudents => entries.where((e) => e.open).length;
  bool get empty => entries.isEmpty;
  bool get partial => openStudents > 0 || openScanItems > 0;

  Iterable<double> get _p => gradedEntries.map((e) => e.percent!);
  double? get average => graded == 0 ? null : _p.reduce((a, b) => a + b) / graded;
  double? get highest => graded == 0 ? null : _p.reduce((a, b) => a > b ? a : b);
  double? get lowest => graded == 0 ? null : _p.reduce((a, b) => a < b ? a : b);

  int get passed => gradedEntries.where((e) => e.passed == true).length;
  int get failed => gradedEntries.where((e) => e.passed == false).length;

  /// null when no result says passed or failed.
  double? get passRate => passed + failed == 0 ? null : passed * 100 / (passed + failed);

  static const _cuts = [0, 25, 40, 50, 60, 75, 85, 95];

  /// Eight bands in marks of [max] (0-4, 5-7, 8-9, 10-11, 12-14 ... for 20), or in percent when [max] is null; `upTo`
  /// is where the band ends in percent.
  List<({String label, double upTo, int count})> bandsOf(double? max) {
    final top = max ?? 100;
    final c = List<int>.filled(_cuts.length, 0);
    for (final p in _p) {
      c[_cuts.lastIndexWhere((x) => p >= x).clamp(0, _cuts.length - 1)]++;
    }
    return [
      for (var i = 0; i < _cuts.length; i++)
        (
          label: i == _cuts.length - 1
              ? '${(_cuts[i] * top / 100).ceil()}–${top.round()}'
              : '${(_cuts[i] * top / 100).ceil()}–${(_cuts[i + 1] * top / 100).ceil() - 1}',
          upTo: i == _cuts.length - 1 ? 100.0 : _cuts[i + 1].toDouble(),
          count: c[i],
        ),
    ];
  }

  /// Ten bins, 0-9 ... 90-100.
  List<({int from, int to, int count})> get bins {
    final c = List<int>.filled(10, 0);
    for (final p in _p) {
      c[(p.clamp(0, 100) ~/ 10).clamp(0, 9)]++;
    }
    return [for (var i = 0; i < 10; i++) (from: i * 10, to: i == 9 ? 100 : i * 10 + 9, count: c[i])];
  }
}

/// What the Data Lab tile can be.
enum LabAccess { hidden, ready, noCourse, anonymous }

LabAccess labAccessOf({required bool hubServer, required Iterable<String> disabled, required int? courseId, required bool anonymous}) {
  if (!hubServer || disabled.contains(kResultsDataLabKey)) return LabAccess.hidden;
  if (courseId == null || courseId <= 0) return LabAccess.noCourse;
  return anonymous ? LabAccess.anonymous : LabAccess.ready;
}

class ResultsBoard {
  ResultsBoard({
    required this.examId,
    required this.title,
    required this.stats,
    this.courseId,
    this.anonymous = false,
    this.status = '',
    this.resultsPolicy = 'when_published',
    this.publishedAt,
    this.parentsTold = false,
    this.dataLabColumn,
    this.isPaper = false,
    this.hubServer = true,
    this.hardest = const [],
    this.keyChecks = const [],
    this.omr,
    this.questionCount = 0,
    this.passingPercent = 50,
    this.courseIds = const [],
    this.infoColumns = const [],
    this.keyRelease = const KeyReleaseState(),
    this.endsAt,
    this.scope = ResultScope.current,
    this.onlyPeriod,
    this.currentRound = 1,
    this.roundOpenedAt,
    this.periods = const [],
    this.roundLabels = const {},
  });

  /// What the board covers (D-2809): the current round (default) or a selection of periods from the archive.
  final ResultScope scope;

  /// The current board's period chip (one period of the current round), null when every period shows.
  final String? onlyPeriod;

  /// The exam's round now (`current_round`, 1 for every exam that never started a new one) and when it opened.
  final int currentRound;
  final DateTime? roundOpenedAt;

  /// The periods the lines come from (grouped by the server's `period_id`, oldest first), and the rounds' own names.
  final List<ExamPeriod> periods;
  final Map<int, String> roundLabels;

  /// More than one round: the page shows «الدفعة الحالية | الأرشيف».
  bool get multiRound => currentRound > 1;

  /// A selection from the archive: publish and the model answer are per round, in the archive list, not here.
  bool get archived => !scope.isCurrent;

  /// The rounds the lines come from.
  Set<int> get roundsShown => {for (final e in stats.entries) if (!e.imported) e.roundNo};

  /// Students who sat in more than one of the periods shown.
  int get repeatedStudents => {for (final e in stats.entries) if (e.repeated) e.studentId ?? e.key}.length;

  /// «الدفعة ٣» or the teacher's name for it.
  String roundNameOf(int no) => roundName(no, roundLabels[no] ?? '');

  /// The period in words for the file and the list («الأحد ١٤ ديسمبر · ٩:٠٠ – ١١:٤٠»), '' when unknown.
  String periodNameOf(String id) {
    for (final p in periods) {
      if (p.id == id) return periodLabel(p, withStudents: false);
    }
    return '';
  }

  /// Where the model answer stands (`settings.key_release` + the attempts' `key_sent` flags), D-2782.
  final KeyReleaseState keyRelease;
  final DateTime? endsAt;

  /// The exam ended (closed / archived, or its end passed): the server refuses to send before this.
  bool get examOver => status == 'closed' || status == 'archived' || (endsAt != null && !endsAt!.isAfter(DateTime.now().toUtc()));

  /// Graded students who have not got the model answer yet / those whose marking is not complete (they get it when it is).
  int get keyRecipients => stats.entries.where((e) => !e.imported && e.graded && !e.keySent).length;
  int get keyWaiting => stats.entries.where((e) => !e.imported && e.open && !e.keySent).length;

  /// The information fields' columns (back D-2730): the exam's list, then keys only old attempts hold.
  final List<InfoColumn> infoColumns;

  /// `[home, …extras]` of a shared exam (empty or one id: not shared): the results can be filtered by course.
  final List<int> courseIds;
  bool get shared => courseIds.length > 1;

  final int examId;
  final String title;
  final int? courseId;
  final bool anonymous;
  final String status;
  final String resultsPolicy;
  final DateTime? publishedAt;
  final bool parentsTold;

  /// The key of the column last written (`settings.data_lab_column`).
  final String? dataLabColumn;

  /// A paper exam (sections on paper, or a paper format): correction means scanning.
  final bool isPaper;

  /// false: a server without the Exam Hub routes; those tiles hide.
  final bool hubServer;
  final ResultStats stats;
  final List<HardQuestion> hardest;

  /// Choice / true-false questions the item analysis flagged: their key may be wrong (D-664).
  final List<KeyFixCandidate> keyChecks;

  /// The per-question detail of a scanned exam, when there is one.
  final OmrResults? omr;
  final int questionCount;
  final double passingPercent;

  bool get published => publishedAt != null;
  bool get publishable => resultsPolicy == 'when_published' && status != 'draft';
  bool get hasAttempts => stats.entries.any((e) => !e.imported);
  bool get onlyImported => stats.entries.isNotEmpty && !hasAttempts;
  int get visibleOnPublish => stats.gradedEntries.where((e) => !e.imported).length;
  int get heldOnPublish => stats.entries.where((e) => e.open).length;

  /// A short word for where the marks came from.
  String get sourceLabel {
    if (onlyImported) return t('درجات مستوردة من Excel', 'Totals from Excel');
    if (isPaper) return t('اختبار ورقي', 'Paper exam');
    return t('اختبار عبر الإنترنت', 'Online exam');
  }

  factory ResultsBoard.fromSources({
    required Map<String, dynamic> exam,
    Map<String, dynamic>? attempts,
    Map<String, dynamic>? omr,
    Map<String, dynamic>? degrees,
    Map<String, dynamic>? analytics,
    Map<int, String> names = const {},
    bool hubServer = true,
    ResultScope scope = ResultScope.current,
    String? onlyPeriod,
    Map<int, String> roundLabels = const {},
    bool withQuestions = true,
  }) {
    final view = ExamView.fromJson(exam);
    final d = view.exam;
    final settings = asMap(exam['settings']);
    final o = omr == null || asMapList(omr['students']).isEmpty && asMapList(omr['questions']).isEmpty ? null : OmrResults.fromJson(omr);
    final omrBy = {for (final s in o?.students ?? const <OmrStudentResult>[]) s.attemptId: s};
    final perQuestion = <int, List<ResultQuestionMark>>{
      for (final x in asMapList(omr?['students']))
        if (x['questions'] is List)
          asInt(x['attempt_id']): [
            for (final q in asMapList(x['questions'])) ResultQuestionMark(asInt(q['n']), q['score'] == null ? null : asDouble(q['score']), asDouble(q['max'])),
          ],
    };

    // the attempts' round / period (D-2807); a period chip of the current round narrows the rows on the device
    final roundOf = <int, int>{}, periodOf = <int, String>{}, startOf = <int, DateTime>{}, doneOf = <int, DateTime>{};
    for (final a in asMapList(attempts?['items'])) {
      final id = asInt(a['id']);
      roundOf[id] = asInt(a['round_no'], 1);
      periodOf[id] = '${a['period_id'] ?? ''}';
      final s = examParseUtc(a['started_at']);
      if (s != null) startOf[id] = s;
      final done = examParseUtc(a['submitted_at']);
      if (done != null) doneOf[id] = done;
    }
    final allRows = attempts == null ? const <ResultRow>[] : ResultRow.fromAttempts(attempts, names);
    final rows = onlyPeriod == null ? allRows : [for (final r in allRows) if (periodOf[r.attemptId] == onlyPeriod) r];
    // the attempts' flags (the model answer sent / waiting): ResultRow is the quick-exam row and does not carry them
    final flagsOf = <int, Map<String, dynamic>>{for (final a in asMapList(attempts?['items'])) asInt(a['id']): asMap(a['flags'])};
    // one line per student by the pick rule (D-2808): the last settled attempt (the Data Lab rule), the best, or every one
    final latest = <Object, ResultRow>{};
    final seenIn = <int, Set<String>>{};
    for (final r in rows) {
      if (!r.finished) continue;
      final sid = r.studentId;
      final k = scope.pick == ResultPick.all || sid == null ? 'a${r.attemptId}' : sid;
      final p = periodOf[r.attemptId] ?? '';
      if (sid != null && p.isNotEmpty) (seenIn[sid] ??= {}).add(p);
      final cur = latest[k];
      final mine = r.percentage ?? -1, theirs = cur?.percentage ?? -1;
      final better = cur == null ||
          (scope.pick == ResultPick.best ? (mine > theirs || mine == theirs && r.attemptId > cur.attemptId) : r.attemptId > cur.attemptId);
      if (better) latest[k] = r;
    }

    final highStakes = exam['high_stakes'] != false; // absent on an older server: hold, as before
    final byKey = <Object, ResultEntry>{};
    final heldKeys = <Object>{};
    latest.forEach((k, r) {
      final s = omrBy[r.attemptId];
      // held as the server holds it (results_visibility.held_attempt_ids): an open mark (no score yet), an open scan item,
      // or — on a high-stakes exam only — a proctoring flag nobody cleared; a class exam's flag does not hide the mark
      final flagHeld = highStakes && !_flagOn(flagsOf[r.attemptId]?['integrity_cleared']);
      final held = r.needsReview && (r.score == null || flagHeld) || (s?.openReview ?? 0) > 0;
      if (held) heldKeys.add(k);
      final pct = r.percentage ?? _pct(r.score, r.maxScore);
      byKey[k] = ResultEntry(
        key: 'a${r.attemptId}',
        attemptId: r.attemptId,
        studentId: r.studentId,
        name: (s?.name ?? '').trim().isNotEmpty || (s?.studentCode ?? '').isNotEmpty ? s!.who : r.name,
        state: r.marked && !held ? ResultState.graded : ResultState.open, // D-2820: an all-objective attempt is marked on submit
        score: r.score,
        maxScore: r.maxScore,
        percent: pct,
        passed: r.passed,
        form: s?.formText == '—' ? '' : (s?.formText ?? ''),
        questions: perQuestion[r.attemptId] ?? const [],
        info: r.info,
        keySent: _flagOn(flagsOf[r.attemptId]?['key_sent']),
        keyWaiting: _flagOn(flagsOf[r.attemptId]?['key_waiting']),
        roundNo: roundOf[r.attemptId] ?? 1,
        periodId: periodOf[r.attemptId] ?? '',
        submittedAt: doneOf[r.attemptId],
        periodCount: r.studentId == null ? 1 : (seenIn[r.studentId!]?.length ?? 1),
      );
    });

    // imported totals have no attempt, so no period: a selection of periods (and a period chip) leaves them out, as the
    // server's Data Lab does; the current board asks `round=current`, so the server sends the current round's only
    final imported = scope.byPeriods || onlyPeriod != null ? const <Map<String, dynamic>>[] : asMapList(degrees?['items']);
    for (final x in imported) {
      final sid = asInt(x['student_id']);
      final cur = byKey[sid];
      if (cur != null && (cur.state == ResultState.graded || heldKeys.contains(sid))) continue; // an attempt still being marked is not replaced
      final score = x['score'] == null ? null : asDouble(x['score']);
      final max = x['max_score'] == null ? null : asDouble(x['max_score']);
      final pct = _pct(score, max);
      final given = '${x['name'] ?? ''}'.trim();
      byKey[sid] = ResultEntry(
        key: 's$sid',
        studentId: sid,
        name: given.isNotEmpty ? given : (names[sid] ?? t('طالب #$sid', 'Student #$sid')),
        state: score == null ? ResultState.open : ResultState.graded,
        score: score,
        maxScore: max,
        percent: pct,
        passed: pct == null ? null : pct >= d.passingPercent,
        imported: true,
      );
    }

    final entries = byKey.values.toList()
      ..sort((a, b) => a.open != b.open ? (a.open ? -1 : 1) : a.name.compareTo(b.name));

    return ResultsBoard(
      examId: asInt(exam['id']),
      title: d.title,
      courseId: d.courseId,
      anonymous: d.anonymousGrading,
      status: d.status,
      resultsPolicy: d.resultsPolicy,
      publishedAt: d.resultsPublishedAt,
      parentsTold: settings['notify_parents'] == true,
      dataLabColumn: settings['data_lab_column']?.toString(),
      isPaper: view.sections.any((s) => s.section.mode == 'paper') || settings['paper_format'] != null,
      hubServer: hubServer,
      stats: ResultStats(entries, openScanItems: o?.openReviewItems ?? 0, inProgress: rows.where((r) => r.state == 'in_progress').length),
      // the question analysis is per round (D-2809): none over periods of several rounds; a key fix is exam-wide, so
      // only the current view offers it
      hardest: withQuestions ? hardestQuestions(view, o, analytics == null ? null : ExamAnalytics.fromJson(analytics)) : const [],
      keyChecks: scope.isCurrent ? keyFixCandidates(view, analytics == null ? null : ExamAnalytics.fromJson(analytics)) : const [],
      omr: o,
      questionCount: view.questionCount,
      passingPercent: d.passingPercent,
      courseIds: parseSharedInfo(exam).courseIds,
      infoColumns: infoColumnsOf(examInfoFieldsOf(settings['info_fields']), [for (final e in entries) e.info]),
      keyRelease: KeyReleaseState.fromSettings(settings['key_release'],
          sentCount: entries.where((e) => e.keySent).length, total: entries.where((e) => !e.imported).length),
      endsAt: examParseUtc(exam['ends_at']),
      scope: scope,
      onlyPeriod: onlyPeriod,
      currentRound: asInt(exam['current_round'], 1) < 1 ? 1 : asInt(exam['current_round'], 1),
      roundOpenedAt: examParseUtc(exam['round_opened_at']),
      periods: _periodsOf(allRows, periodOf, startOf),
      roundLabels: roundLabels,
    );
  }
}

/// The periods of the rows, grouped by the server's `period_id` (never re-cut on the device: a course filter or a
/// selection holds only part of a period), oldest first, with their span of starts and their students.
List<ExamPeriod> _periodsOf(List<ResultRow> rows, Map<int, String> periodOf, Map<int, DateTime> startOf) {
  final from = <String, DateTime>{}, to = <String, DateTime>{};
  final students = <String, Set<Object>>{}, attempts = <String, int>{};
  for (final r in rows) {
    final p = periodOf[r.attemptId] ?? '';
    if (p.isEmpty) continue;
    final s = startOf[r.attemptId];
    if (s != null) {
      if (from[p] == null || s.isBefore(from[p]!)) from[p] = s;
      if (to[p] == null || s.isAfter(to[p]!)) to[p] = s;
    }
    (students[p] ??= {}).add(r.studentId ?? 'a${r.attemptId}');
    attempts[p] = (attempts[p] ?? 0) + 1;
  }
  return [
    for (final p in students.keys) ExamPeriod(id: p, from: from[p], to: to[p], attempts: attempts[p] ?? 0, students: students[p]!.length),
  ]..sort((a, b) => a.roundNo != b.roundNo ? a.roundNo.compareTo(b.roundNo) : a.id.compareTo(b.id));
}

/// A flag the server writes as a string / number / bool: on unless empty, "0" or false.
bool _flagOn(Object? v) => v != null && v != false && '$v'.isNotEmpty && '$v' != '0';

double? _pct(double? score, double? max) => score == null || max == null || max <= 0 ? null : score * 100 / max;

/// Up to three questions with the lowest share right; the scanned exam's live numbers first, else the analysis snapshot.
List<HardQuestion> hardestQuestions(ExamView view, OmrResults? omr, ExamAnalytics? analytics) {
  final placed = [for (final s in view.sections) ...s.questions];
  String prompt(int id) => placed.firstWhereOrNull((q) => q.questionId == id)?.prompt ?? '';
  final out = <HardQuestion>[
    for (final q in omr?.questions ?? const <OmrQuestionStat>[])
      if (q.scored > 0 && q.difficulty != null)
        HardQuestion(n: q.n, share: q.difficulty! * 100, prompt: prompt(q.questionId), wrong: q.mostChosenWrong, wrongCount: q.mostChosenWrongCount),
  ];
  if (out.isEmpty) {
    for (final it in analytics?.items ?? const <ItemStat>[]) {
      if (it.answered <= 0 || it.difficulty == null || it.voided) continue;
      final i = placed.indexWhere((q) => q.questionId == it.questionId);
      if (i >= 0) out.add(HardQuestion(n: i + 1, share: it.difficulty! * 100, prompt: placed[i].prompt, isMeanMark: true));
    }
  }
  out.sort((a, b) => a.share.compareTo(b.share));
  return out.where((q) => q.share < 100).take(3).toList();
}

extension _FirstWhere<T> on Iterable<T> {
  T? firstWhereOrNull(bool Function(T) test) {
    for (final x in this) {
      if (test(x)) return x;
    }
    return null;
  }
}

// ── what publishing will do ─────────────────────────────────────────────────────────────────────────────────────────

/// «٣ فترات».
String resultPeriodsText(int n) => countText(n, ar1: 'فترة واحدة', ar2: 'فترتان', arFew: '{n} فترات', arMany: '{n} فترة', en1: '1 period', en: '{n} periods');

/// The tag of a student who sat in more than one period: «في فترتين» · «في ٣ فترات».
String resultInPeriodsText(int n) =>
    countText(n, ar1: 'في فترة واحدة', ar2: 'في فترتين', arFew: 'في {n} فترات', arMany: 'في {n} فترة', en1: 'In 1 period', en: 'In {n} periods');

String resultStudentsText(int n) => countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');

/// "3 students are still being marked".
String resultStillOpenText(int students, int scanItems) {
  final parts = <String>[
    if (students > 0)
      countText(students,
          ar1: 'طالب واحد لم يكتمل تصحيحه',
          ar2: 'طالبان لم يكتمل تصحيحهما',
          arFew: '{n} طلاب لم يكتمل تصحيحهم',
          arMany: '{n} طالبًا لم يكتمل تصحيحهم',
          en1: '1 student is not fully marked yet',
          en: '{n} students are not fully marked yet'),
    if (scanItems > 0)
      countText(scanItems,
          ar1: 'عنصر واحد من الأوراق ينتظر قرارك',
          ar2: 'عنصران من الأوراق ينتظران قرارك',
          arFew: '{n} عناصر من الأوراق تنتظر قرارك',
          arMany: '{n} عنصرًا من الأوراق ينتظر قرارك',
          en1: '1 scanned item waits for your decision',
          en: '{n} scanned items wait for your decision'),
  ];
  return parts.join(t(' · ', ' · '));
}

class PublishPlan {
  const PublishPlan({required this.text, this.button, this.note});

  /// In one or two sentences: what happens when the button is pressed, or how things stand.
  final String text;

  /// null = there is nothing to press.
  final String? button;

  /// A plain limit worth saying (imported totals, a policy that is not "when published").
  final String? note;
}

PublishPlan publishPlanOf(ResultsBoard b, {required bool students, required bool parents}) {
  final canParents = b.hubServer;
  if (b.onlyImported) {
    return PublishPlan(
      text: t('الدرجات المستوردة لا تظهر في نتائج الاختبار عند الطلاب.', 'Imported totals do not appear in the students\' exam results.'),
      note: t('لتصل إلى الطلاب وأولياء الأمور، اكتبها في عمود من Data Lab واجعل العمود ظاهرًا لهم.', 'To reach students and parents, write them to a Data Lab column and make that column visible to them.'),
    );
  }
  if (!b.publishable) {
    return PublishPlan(
      text: switch (b.resultsPolicy) {
        'after_submit' => t('يرى كل طالب نتيجته تلقائيًا بعد التسليم، فلا حاجة إلى نشر.', 'Each student sees their result right after submitting, so there is nothing to publish.'),
        'hidden' => t('النتائج مخفية عن الطلاب في إعدادات هذا الاختبار.', 'This exam\'s settings hide the results from students.'),
        _ => b.status == 'draft' ? t('انشر الاختبار أولًا.', 'Publish the exam first.') : resultsPolicyLabel(b.resultsPolicy),
      },
    );
  }
  final held = b.heldOnPublish;
  final heldText = held == 0
      ? ''
      : ' ${countText(held, ar1: 'والطالب الذي لم يكتمل تصحيحه تبقى نتيجته مخفية حتى تُصحَّح.', ar2: 'والطالبان اللذان لم يكتمل تصحيحهما تبقى نتيجتاهما مخفيتين حتى تُصحَّحا.', arFew: 'والـ {n} طلاب الذين لم يكتمل تصحيحهم تبقى نتائجهم مخفية حتى تُصحَّح.', arMany: 'والـ {n} طالبًا الذين لم يكتمل تصحيحهم تبقى نتائجهم مخفية حتى تُصحَّح.', en1: 'The 1 student not fully marked stays hidden until marked.', en: 'The {n} students not fully marked stay hidden until marked.')}';
  if (b.published) {
    if (parents && !b.parentsTold && canParents) {
      return PublishPlan(
          text: t('يصل إشعار واحد إلى أولياء أمور الطلاب الذين تظهر لهم النتيجة الآن، ثم إلى من تظهر نتيجته لاحقًا.', 'The parents of every student who can see a result now get one notice, and the rest as their results appear.'),
          button: t('إبلاغ أولياء الأمور', 'Tell the parents'));
    }
    return PublishPlan(text: t('تظهر النتائج للطلاب. أي تصحيح يكتمل لاحقًا يظهر من تلقاء نفسه.', 'Students can see the results. Anything marked later appears by itself.'));
  }
  if (!students) {
    return PublishPlan(text: t('شغّل «الطلاب» لتنشر النتائج. يُبلَّغ أولياء الأمور فقط عندما تظهر النتيجة لأبنائهم.', 'Turn on Students to publish. Parents are told only once their child can see the result.'));
  }
  final seen = countText(b.visibleOnPublish,
      ar1: 'سيرى طالب واحد نتيجته، ولا يرى نتائج غيره.',
      ar2: 'سيرى طالبان نتيجتيهما، ولا يرى أحد نتائج غيره.',
      arFew: 'سيرى {n} طلاب نتائجهم، ولا يرى أحد نتائج غيره.',
      arMany: 'سيرى {n} طالبًا نتائجهم، ولا يرى أحد نتائج غيره.',
      en1: '1 student will see their own result, and nobody else\'s.',
      en: '{n} students will each see their own result, and nobody else\'s.');
  final parentText = !canParents
      ? ''
      : (parents ? ' ${t('ويصل إشعار إلى أولياء أمورهم.', 'Their parents get a notice.')}' : ' ${t('لن يصل إشعار إلى أولياء الأمور.', 'Parents get no notice.')}');
  return PublishPlan(text: '$seen$heldText$parentText', button: held > 0 ? t('نشر المصحّح…', 'Publish what is graded…') : t('نشر النتائج', 'Publish results'));
}

// ── Data Lab ────────────────────────────────────────────────────────────────────────────────────────────────────────

class LabColumnChoice {
  const LabColumnChoice(this.key, this.label, this.max);
  final String key, label;
  final double max;
}

class LabChange {
  const LabChange(this.name, this.oldValue, this.newValue);
  final String name;
  final double? oldValue, newValue;
}

class LabPreviewData {
  const LabPreviewData({
    required this.label,
    required this.max,
    this.key,
    this.scale = 1,
    this.matched = 0,
    this.changes = const [],
    this.unchanged = 0,
    this.held = 0,
    this.unmatched = const [],
    this.courses = const [],
  });

  /// null: a column still to create.
  final String? key;
  final String label;
  final double? max;
  final double scale;
  final int matched, unchanged, held;
  final List<LabChange> changes;
  final List<String> unmatched;

  /// Per course, when several were asked (empty: one course, the fields above are its own).
  final List<LabCoursePreview> courses;

  int get overwrites => changes.where((c) => c.oldValue != null).length;
  bool get scaled => (scale - 1).abs() > 1e-4;

  /// The exam's own full mark, worked back from the column's and the scale.
  double? get examMax => max == null || scale <= 0 ? null : max! / scale;

  /// One course's answer; several courses (`courses`, D-2890) are added up: every course's changes in one list, and
  /// «not in the course» = the students in none of them (`unmatched_all`).
  factory LabPreviewData.fromJson(Map<String, dynamic> j) {
    final c = asMap(j['column']);
    final ar = '${c['label_ar'] ?? ''}'.trim(), en = '${c['label_en'] ?? ''}'.trim();
    List<LabChange> changesOf(Map<String, dynamic> m) => [
          for (final x in asMapList(m['changes']))
            LabChange(_who(x), x['old'] == null ? null : asDouble(x['old']), x['new'] == null ? null : asDouble(x['new'])),
        ];
    final per = j['courses'] is List ? asMapList(j['courses']) : const <Map<String, dynamic>>[];
    final many = per.length > 1;
    int sum(String k) => many ? per.fold(0, (n, m) => n + asInt(m[k])) : asInt(j[k]);
    return LabPreviewData(
      key: c['key']?.toString(),
      label: t(ar.isNotEmpty ? ar : en, en.isNotEmpty ? en : ar),
      max: c['max'] == null ? null : asDouble(c['max']),
      scale: j['scale'] == null ? 1 : asDouble(j['scale']),
      matched: sum('matched'),
      unchanged: sum('unchanged'),
      held: sum('held'),
      changes: many ? [for (final m in per) ...changesOf(m)] : changesOf(j),
      unmatched: [for (final x in asMapList(many ? j['unmatched_all'] : j['unmatched'])) _who(x)],
      courses: [
        if (many)
          for (final m in per)
            LabCoursePreview(
              courseId: asInt(m['course_id']),
              changes: asMapList(m['changes']).length,
              overwrites: asMapList(m['changes']).where((x) => x['old'] != null).length,
              newColumn: asMap(m['column'])['key'] == null,
            ),
      ],
    );
  }
}

String _who(Map<String, dynamic> x) {
  final n = '${x['name'] ?? ''}'.trim();
  return n.isNotEmpty ? n : t('طالب #${asInt(x['student_id'])}', 'Student #${asInt(x['student_id'])}');
}

/// The body of preview and apply: exactly one of [columnKey] and a new column. [courseIds]: a shared exam's courses
/// whose Data Lab gets the column (D-2890); null = the exam's own course, the body an older server knows.
Map<String, dynamic> labBody({String? columnKey, String? newLabel, double? newMax, double? roundingStep, List<int>? courseIds}) => {
      if (columnKey != null) 'column_key': columnKey else 'new_column': {'label_ar': newLabel, 'label_en': newLabel, 'max': newMax},
      'rounding_step': ?roundingStep,
      'course_ids': ?courseIds,
    };

/// The courses the Data Lab sheet asks about: a shared exam's, when the person can name more than one.
List<SharedCourse> labCourseChoices(ResultsBoard b, List<SharedCourse> courses) =>
    b.shared && courses.length > 1 ? [for (final c in courses) if (b.courseIds.contains(c.id)) c] : const [];

/// What one course of a shared exam gets in a preview.
class LabCoursePreview {
  const LabCoursePreview({required this.courseId, this.changes = 0, this.overwrites = 0, this.newColumn = false});
  final int courseId, changes, overwrites;

  /// The column does not exist in this course yet: it is created with the same name.
  final bool newColumn;
}

/// The scope part of a Data Lab preview / apply (D-2809): nothing for the current round (the server's default), the
/// selection of periods with its pick rule for a board opened from the archive.
Map<String, dynamic> resultLabScopeBody(ResultsBoard b) {
  if (b.archived) return b.scope.dataLabBody;
  final p = b.onlyPeriod;
  // the current board with a period chip writes that period only, as the board shows it (imported totals left out)
  return p == null ? const {} : ResultScope.periodIds([p], pick: b.scope.pick).dataLabBody;
}

/// Whose marks the Data Lab writes, said on the sheet when the exam has more than one round; null for one round.
String? resultLabScopeLine(ResultsBoard b) {
  if (b.archived) {
    final rule = switch (b.scope.pick) {
      ResultPick.best => t('أعلى درجة لكل طالب', 'each student\'s best mark'),
      _ => t('آخر محاولة لكل طالب', 'each student\'s last attempt'),
    };
    return t('تُكتب درجات الفترات المحددة من الأرشيف ($rule).', 'The marks of the periods picked in the archive are written ($rule).');
  }
  final p = b.onlyPeriod;
  if (p != null) {
    final name = b.periodNameOf(p);
    return name.isEmpty
        ? t('تُكتب درجات الفترة المختارة فقط.', 'Only the chosen period is written.')
        : t('تُكتب درجات الفترة المختارة فقط ($name).', 'Only the chosen period is written ($name).');
  }
  if (!b.multiRound) return null;
  return t('تُكتب درجات ${b.roundNameOf(b.currentRound)} فقط. لكتابة دفعة سابقة اخترها من الأرشيف.',
      'Only ${b.roundNameOf(b.currentRound)} is written. To write an earlier round, pick it in the archive.');
}

/// The column offered first: the one last written, else one named like the exam, else null (a new column is best).
String? labDefaultColumn(List<LabColumnChoice> columns, {String? lastWritten, String title = ''}) {
  if (columns.any((c) => c.key == lastWritten)) return lastWritten;
  final want = title.trim().toLowerCase();
  if (want.isEmpty) return null;
  for (final c in columns) {
    if (c.label.trim().toLowerCase() == want) return c.key;
  }
  return null;
}

// ── totals from Excel ───────────────────────────────────────────────────────────────────────────────────────────────

// ── server errors in plain words ────────────────────────────────────────────────────────────────────────────────────

String resultErrorText(EngineResult r) {
  final round = roundCodeText(r.code);
  if (round != null) return round;
  final mapped = switch (r.code) {
    'no_course' => t('هذا الاختبار غير مرتبط بمقرر، فلا يوجد Data Lab يُكتب فيه', 'This exam is not linked to a course, so there is no Data Lab to write to'),
    'anonymous_exam' => t('هذا الاختبار مصحَّح بلا أسماء، فلا يمكن كتابة نتائجه باسم كل طالب', 'This exam is marked anonymously, so its results cannot be written by name'),
    'column_locked' => t('هذا العمود مقفل. افتحه من Data Lab أو اختر عمودًا آخر', 'This column is locked. Unlock it in Data Lab or choose another one'),
    'column_not_found' => t('لم يعد هذا العمود موجودًا', 'This column no longer exists'),
    'column_required' => t('اختر عمودًا أو أنشئ عمودًا جديدًا', 'Choose a column or create a new one'),
    'column_label_required' => t('اكتب اسم العمود', 'Enter the column\'s name'),
    'rounding_step_invalid' => t('خطوة التقريب غير صالحة', 'The rounding step is not valid'),
    'feature_disabled' => t('هذه الميزة غير مفعّلة حاليًا', 'This feature is switched off right now'),
    _ => '',
  };
  if (mapped.isNotEmpty) return mapped;
  final en = r.detail['message_en'];
  if (AppConfig.lang == 'en' && en != null && '$en'.isNotEmpty) return '$en';
  return authoringError(r);
}

// ── export ──────────────────────────────────────────────────────────────────────────────────────────────────────────

/// Beyond this many questions the per-question columns start unticked: a page cannot hold them all.
const kExportQuestionsVisible = 20;

/// The results table, with a column per question when the server gave them. Call inside `bilingualExport(() => …)`.
///
/// [students]: the student data the person may add to the file (D-2890): the columns start unticked except the
/// academic ID, the section and a shared exam's course, and the Export Studio's field step ticks the rest.
AppTableExport examHubResultsExport(ResultsBoard b, {ResultStudentData? students}) {
  final s = b.stats;
  final sf = b.anonymous ? null : students;
  final withCourse = sf != null && b.shared && s.entries.any((e) => sf.courseOf(e.studentId).isNotEmpty);
  final withDate = s.entries.any((e) => e.submittedAt != null);
  final numbers = <int>{for (final e in s.entries) for (final q in e.questions) q.n}.toList()..sort();
  final maxOf = <int, double>{for (final e in s.entries) for (final q in e.questions) q.n: q.max};
  final hasForms = s.entries.any((e) => e.form.isNotEmpty);
  String status(ResultEntry e) => e.open ? 'open' : (e.passed == true ? 'passed' : (e.passed == false ? 'failed' : 'graded'));
  // D-2809: the current view is the current round only («… — الدفعة ٣»); earlier students leave only from the archive, with
  // a «الفترة» column when the file holds more than one period and «الدفعة» when more than one round
  final periodIds = <String>{for (final e in s.entries) if (!e.imported && e.periodId.isNotEmpty) e.periodId};
  final withPeriod = periodIds.length > 1;
  final withRound = b.roundsShown.length > 1;
  final base = b.title.isEmpty ? t('نتائج الاختبار', 'Exam results') : b.title;
  final suffix = b.archived ? ' — ${t('الأرشيف', 'Archive')}' : (b.multiRound ? ' — ${b.roundNameOf(b.currentRound)}' : '');
  final roundNames = [for (final r in b.roundsShown.toList()..sort()) b.roundNameOf(r)];
  final scopeLine = b.archived
      ? t('من الأرشيف: ${resultPeriodsText(periodIds.length)} · ${roundNames.join('، ')}', 'From the archive: ${resultPeriodsText(periodIds.length)} · ${roundNames.join(', ')}')
      : (b.multiRound
          ? roundSpanLine(ExamRound(no: b.currentRound, label: b.roundLabels[b.currentRound] ?? '', openedAt: b.roundOpenedAt, periods: b.periods))
          : null);
  return AppTableExport(
    id: 'exam.hub.results',
    title: '$base$suffix',
    fileName: '$base$suffix',
    subtitle: b.sourceLabel,
    meta: [
      ?scopeLine,
      t('الطلاب: ${s.students} · مصحّح: ${s.graded}', 'Students: ${s.students} · graded: ${s.graded}'),
      if (s.average != null) t('المتوسط: ${omrNum(s.average)}%', 'Average: ${omrNum(s.average)}%'),
      if (s.passRate != null) t('نسبة النجاح: ${omrNum(s.passRate)}%', 'Pass rate: ${omrNum(s.passRate)}%'),
    ],
    columns: [
      AppExportColumn('student', b.anonymous ? t('الرمز', 'Code') : t('الطالب', 'Student'), locked: true),
      for (final f in sf?.fields ?? const <ResultStudentField>[]) AppExportColumn('sf.${f.key}', f.label, visible: !f.masked && !kResultContactKeys.contains(f.key)),
      if (withCourse) AppExportColumn('course', t('الدورة', 'Course')),
      if (withRound) AppExportColumn('round', t('الدفعة', 'Round')),
      if (withPeriod) AppExportColumn('period', t('الفترة', 'Period')),
      if (hasForms) AppExportColumn('form', t('النموذج', 'Form')),
      for (final c in b.infoColumns) AppExportColumn('info.${c.key}', c.label),
      AppExportColumn('score', t('الدرجة', 'Score'), type: AppColType.number, decimals: 2),
      AppExportColumn('max', t('من', 'Out of'), type: AppColType.number, decimals: 2),
      AppExportColumn('percentage', t('النسبة', 'Percent'), type: AppColType.percent, total: AppTotal.average),
      if (withDate) AppExportColumn('submitted', t('تاريخ المحاولة', 'Attempt date'), type: AppColType.dateTime, visible: false),
      AppExportColumn('status', t('الحالة', 'Status'), type: AppColType.status, statusLabels: {
        'passed': t('ناجح', 'Passed'),
        'failed': t('لم ينجح', 'Not passed'),
        'open': t('قيد التصحيح', 'Being marked'),
        'graded': t('مصحّح', 'Graded'),
      }, statusTones: const {
        'passed': AppStatusTone.good,
        'failed': AppStatusTone.bad,
        'open': AppStatusTone.warn,
        'graded': AppStatusTone.neutral,
      }),
      for (final n in numbers)
        AppExportColumn('q$n', t('س$n (${omrNum(maxOf[n])})', 'Q$n (${omrNum(maxOf[n])})'), type: AppColType.number, decimals: 2, visible: numbers.length <= kExportQuestionsVisible),
    ],
    rows: [
      for (final e in s.entries)
        {
          'student': e.name,
          for (final f in sf?.fields ?? const <ResultStudentField>[]) 'sf.${f.key}': sf!.valueOf(e.studentId, f.key),
          if (withCourse) 'course': sf.courseOf(e.studentId),
          if (withDate) 'submitted': e.submittedAt,
          if (withRound) 'round': e.imported ? '' : b.roundNameOf(e.roundNo),
          if (withPeriod) 'period': e.imported ? '' : b.periodNameOf(e.periodId),
          if (hasForms) 'form': e.form,
          for (final c in b.infoColumns) 'info.${c.key}': e.info[c.key] ?? '',
          'score': e.score,
          'max': e.maxScore,
          'percentage': e.percent,
          'status': status(e),
          for (final q in e.questions) 'q${q.n}': q.score,
        },
    ],
  );
}

// ── the student data of an export (D-2890) ──────────────────────────────────────────────────────────────────────────

/// E-mail and phone are left for the person to tick, masked or whole (D-2900: whole only while the exam policy
/// allows it): contact data is never in a file by default.
const kResultContactKeys = {'email', 'phone'};

class ResultStudentField {
  const ResultStudentField(this.key, this.labelAr, this.labelEn, {this.masked = false});
  final String key, labelAr, labelEn;

  /// The server shows only the last characters (e-mail, phone, unless the exam policy allows them whole).
  final bool masked;
  String get label => t(labelAr.isNotEmpty ? labelAr : labelEn, labelEn.isNotEmpty ? labelEn : labelAr);
}

/// `GET …/results/student-fields`: what the server holds about the exam's students, and each one's courses.
class ResultStudentData {
  const ResultStudentData({this.fields = const [], this.values = const {}, this.courseIds = const {}, this.courseTitles = const {}});
  final List<ResultStudentField> fields;
  final Map<int, Map<String, String>> values;
  final Map<int, List<int>> courseIds;
  final Map<int, String> courseTitles;

  bool get isEmpty => fields.isEmpty && courseIds.isEmpty;
  String valueOf(int? studentId, String key) => values[studentId]?[key] ?? '';

  /// The courses of the exam this student studies, by name ('' when none has a name here).
  String courseOf(int? studentId) =>
      [for (final c in courseIds[studentId] ?? const <int>[]) if ((courseTitles[c] ?? '').isNotEmpty) courseTitles[c]!].join(t('، ', ', '));

  factory ResultStudentData.fromJson(Map<String, dynamic> j, {Map<int, String> courseTitles = const {}}) => ResultStudentData(
        fields: [
          for (final f in asMapList(j['fields']))
            ResultStudentField('${f['key']}', '${f['label_ar'] ?? ''}'.trim(), '${f['label_en'] ?? ''}'.trim(), masked: f['masked'] == true),
        ],
        values: {
          for (final x in asMapList(j['students']))
            asInt(x['student_id']): {for (final e in asMap(x['values']).entries) if (e.value != null) e.key: '${e.value}'},
        },
        courseIds: {
          for (final x in asMapList(j['students'])) asInt(x['student_id']): [for (final c in (x['course_ids'] as List? ?? const [])) asInt(c)],
        },
        courseTitles: courseTitles,
      );
}

/// The student data for [b]'s export; null when there is none to add (an anonymous exam, no course, an older server,
/// a failed read: the file is then written without it, never refused).
Future<ResultStudentData?> loadResultStudentData(ResultsBoard b, {ResultsHubApi? api, List<SharedCourse> courses = const []}) async {
  if (b.anonymous || !b.hubServer || b.courseId == null || b.stats.entries.isEmpty) return null;
  final r = await (api ?? ResultsHubApi()).studentFields(b.examId);
  if (!r.ok) return null;
  final d = ResultStudentData.fromJson(r.map, courseTitles: {for (final c in courses) if (!c.title.startsWith('#')) c.id: c.title});
  return d.isEmpty ? null : d;
}

// ── calls ───────────────────────────────────────────────────────────────────────────────────────────────────────────

class ResultsHubApi {
  ResultsHubApi([ApiClient? api]) : _api = api ?? ApiClient();
  final ApiClient _api;
  static const base = ExamEngineApi.base;

  Future<EngineResult> exam(int id) => engineCall(() => _api.get('$base/exams/$id'));

  /// The scope's query (D-2809). The page asks `round=current` for its current view: an exam with one round answers
  /// exactly as without it, and an older engine ignores the parameter. null = no parameter (the whole exam).
  static Map<String, dynamic> scopeQuery(ResultScope? scope) => scope == null ? const {} : (scope.isCurrent ? const {'round': 'current'} : scope.query);

  /// [courseId]: only that course's students (a shared exam, SHARED_EXAM_PLAN §3); null = every course. [scope]: the
  /// current round or a selection of periods (rows carry `round_no` and `period_id`).
  Future<EngineResult> attempts(int id, {int? courseId, ResultScope? scope}) {
    final q = {'course_id': ?courseId, ...scopeQuery(scope)};
    return engineCall(() => _api.get('$base/exams/$id/attempts', queryParams: q.isEmpty ? null : q));
  }

  Future<EngineResult> omrResults(int id, {ResultScope? scope}) =>
      engineCall(() => _api.get('$base/exams/$id/omr/results', queryParams: {'include': 'questions', ...scopeQuery(scope)}));
  /// Imported totals, placed by the server in the round they were written in ([scope] `round=current` for the current
  /// board); a period selection leaves them out on the device, so only the round travels.
  Future<EngineResult> degrees(int id, {ResultScope? scope}) {
    final q = scope == null || scope.byPeriods ? const <String, dynamic>{} : scopeQuery(scope);
    return engineCall(() => _api.get('$base/exams/$id/degrees', queryParams: q.isEmpty ? null : q));
  }

  /// [round]: `current`, `all` or one round number (the question analysis is per round, never per period).
  Future<EngineResult> analytics(int id, {String? round}) =>
      engineCall(() => _api.get('$base/exams/$id/analytics', queryParams: round == null ? null : {'round': round}));
  Future<EngineResult> courseStudents(int courseId) => engineCall(() => _api.get('/api/v1/courses/$courseId/students'));

  /// [notifyParents]: also on an exam already published (the server tells only the parents nobody told yet). [round]: an
  /// earlier round from the archive (its own publication); null = the current round.
  Future<EngineResult> publish(int id, {bool gradedOnly = false, bool notifyParents = false, int? round}) => engineCall(() => _api.post('$base/exams/$id/results/publish',
      body: {if (gradedOnly) 'graded_only': true, if (notifyParents) 'notify_parents': true, ...ResultScope.roundBody(round)}));
  Future<EngineResult> unpublish(int id, {int? round}) =>
      engineCall(() => _api.post('$base/exams/$id/results/unpublish', body: round == null ? null : ResultScope.roundBody(round)));

  /// The model answer to every graded student of an earlier [round] (D-2809). While the current round still sits the exam
  /// the server answers 409 `round_running` unless [confirmLeak].
  static Map<String, dynamic> roundKeyBody(int round, {bool explain = true, bool gradedOnly = false, bool confirmLeak = false}) => {
        'all': true,
        'explain': explain,
        if (gradedOnly) 'graded_only': true,
        ...ResultScope.roundBody(round),
        if (confirmLeak) 'confirm_leak': true,
      };
  Future<EngineResult> sendRoundKey(int id, int round, {bool explain = true, bool gradedOnly = false, bool confirmLeak = false}) => engineCall(
      () => _api.post('$base/exams/$id/answer-key/send', body: roundKeyBody(round, explain: explain, gradedOnly: gradedOnly, confirmLeak: confirmLeak)));
  Future<EngineResult> withdrawRoundKey(int id, int round) =>
      engineCall(() => _api.post('$base/exams/$id/answer-key/withdraw', body: {'all': true, ...ResultScope.roundBody(round)}));

  /// The archive: the rounds with their periods (one call), and a round's new name.
  Future<EngineResult> rounds(int id) => ExamRoundsApi(_api).rounds(id);
  Future<EngineResult> renameRound(int id, int no, String label) => ExamRoundsApi(_api).renameRound(id, no, label);

  Future<EngineResult> studentFields(int id) => engineCall(() => _api.get('$base/exams/$id/results/student-fields'));
  Future<EngineResult> labPreview(int id, Map<String, dynamic> body) => engineCall(() => _api.post('$base/exams/$id/results/data-lab/preview', body: body));
  Future<EngineResult> labApply(int id, Map<String, dynamic> body) => engineCall(() => _api.post('$base/exams/$id/results/data-lab/apply', body: body));
}
