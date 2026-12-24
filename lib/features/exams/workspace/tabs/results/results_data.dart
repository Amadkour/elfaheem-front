// The Results tab's data (exams redesign P6, DESIGN T07 / T10). No widgets here.
//
//   ResultsSources              the raw replies one board is built from; `board(period:, pick:)` draws it again on the
//                               device (a period chip, the pick rule), no call
//   ResultsLoader               reads them: the exam, its attempts of the scope, the scanned papers, the imported totals,
//                               the analysis, the names (rosters, then the engine's `people/names`), who was absent
//   PaperOrder                  the table's order, kept per exam while the app runs, so one student's paper (T08) can go
//                               to the previous / next student however it was opened
//   resultBands(stats)          the five bars of the distribution card
//   ArchiveColumns              the export panel's switches applied to the export table
//
// The board itself, its rules and its export are `hub/result/exam_result_data.dart` (reused, never copied).
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_table_export.dart' show AppTableExport;
import 'package:flutter_education_app/features/admin/admin_common.dart' show asDouble, asInt, asMap, asMapList;
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_links.dart' show loadExamLinks;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_widgets.dart' show resultCommonMax;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';

/// What one board is built from.
class ResultsSources {
  const ResultsSources({
    required this.exam,
    this.attempts,
    this.omr,
    this.degrees,
    this.analytics,
    this.hubServer = true,
    this.scope = ResultScope.current,
    this.roundLabels = const {},
    this.questions = true,
    this.names = const {},
  });

  final Map<String, dynamic> exam;
  final Map<String, dynamic>? attempts, omr, degrees, analytics;
  final bool hubServer;
  final ResultScope scope;
  final Map<int, String> roundLabels;
  final Map<int, String> names;

  /// The question analysis is shown (off for periods of more than one round).
  final bool questions;

  ResultsBoard board({String? period, ResultPick? pick}) => ResultsBoard.fromSources(
        exam: exam,
        attempts: attempts,
        omr: omr,
        degrees: degrees,
        analytics: analytics,
        names: names,
        hubServer: hubServer,
        scope: pick == null ? scope : scope.withPick(pick),
        onlyPeriod: period,
        roundLabels: roundLabels,
        withQuestions: questions,
      );

  /// Every attempt of each student in this scope, oldest first: T08's attempt switcher.
  Map<int, List<PaperAttempt>> get siblings {
    final out = <int, List<PaperAttempt>>{};
    for (final a in asMapList(attempts?['items'])) {
      final sid = asInt(a['student_id']);
      if (sid > 0 && '${a['state']}' != 'in_progress') {
        (out[sid] ??= []).add(PaperAttempt(asInt(a['id']), asInt(a['attempt_no'], 1), round: asInt(a['round_no'], 1)));
      }
    }
    for (final l in out.values) {
      l.sort((a, b) => a.id.compareTo(b.id));
    }
    return out;
  }
}

/// A failed read: the code's text (already in words), or «not routed» (the tab then offers the older page).
class ResultsFailure implements Exception {
  const ResultsFailure(this.message, {this.unavailable = false});
  final String message;
  final bool unavailable;
}

/// What the open results tabs show, so the header's «تصدير» writes the same round, course and period. A tab registers
/// itself while it is mounted; [of] waits for a table still loading and throws [ResultsFailure] when it could not be read.
class ResultsOnScreen {
  static final _tabs = <(int, Future<ResultsBoard?> Function())>[];

  static void add(int examId, Future<ResultsBoard?> Function() shown) => _tabs.add((examId, shown));
  static void remove(Future<ResultsBoard?> Function() shown) => _tabs.removeWhere((x) => x.$2 == shown);

  /// The table on screen; null = none (another tab is open, or the archive's list of rounds).
  static Future<ResultsBoard?> of(int examId) async => _tabs.where((x) => x.$1 == examId).lastOrNull?.$2();
}

/// The calls of the tab, with what they remember between two reads (names, the Data Lab's columns, course titles).
class ResultsLoader {
  ResultsLoader(this.examId, {ResultsHubApi? api, ExamWsApi? ws})
      : api = api ?? ResultsHubApi(),
        ws = ws ?? ExamWsApi();

  final int examId;
  final ResultsHubApi api;
  final ExamWsApi ws;
  Map<int, String> names = const {};
  final _rosters = <int>{};

  /// A shared exam's courses (empty: one course).
  List<SharedCourse> courses = const [];

  Future<void> _roster(int courseId) async {
    if (!_rosters.add(courseId)) return;
    final r = await api.courseStudents(courseId);
    final list = r.map['value'] is List ? asMapList(r.map['value']) : asMapList(r.map['items']);
    names = {...names, for (final s in list) if ('${s['name'] ?? ''}'.trim().isNotEmpty) asInt(s['id']): '${s['name']}'};
  }

  Future<void> _shared(int? home, List<int> linked, {required bool withNames}) async {
    if (courses.length != linked.length) {
      var titles = <int, String>{};
      try {
        if (home != null) {
          final links = await loadExamLinks(home);
          for (final l in links.items) {
            if (l.examId == examId) titles = {for (final c in l.sharing.courses) c.id: c.title};
          }
        }
      } catch (_) {/* the filter then names the courses by number */}
      courses = [for (final id in linked) SharedCourse(id: id, title: titles[id] ?? '#$id', home: id == home)];
    }
    if (!withNames) return;
    for (final id in linked) {
      await _roster(id);
    }
  }

  /// The current round's (or one round's) results; [exam] = the exam as it was just read, so it is not asked again.
  /// Throws [ResultsFailure].
  Future<ResultsSources> load({int? courseId, int? round, Map<String, dynamic>? exam}) async {
    final scope = round == null ? ResultScope.current : ResultScope.round(round);
    final res = await Future.wait<EngineResult>([
      exam == null ? api.exam(examId) : Future.value(EngineResult.ok(exam)),
      api.attempts(examId, courseId: courseId, scope: scope),
      api.omrResults(examId, scope: scope),
      api.degrees(examId, scope: scope),
      api.analytics(examId, round: round == null ? 'current' : '$round'),
    ]);
    final ex = res[0], attempts = res[1], degrees = res[3];
    if (!ex.ok) throw ResultsFailure(resultErrorText(ex), unavailable: ex.unavailable);
    if (!attempts.ok) throw ResultsFailure(resultErrorText(attempts), unavailable: attempts.unavailable);
    final named = ex.map['anonymous_grading'] != true;
    final home = ex.map['course_id'] == null ? null : asInt(ex.map['course_id']);
    if (home != null && named) await _roster(home);
    final linked = parseSharedInfo(ex.map).courseIds;
    if (linked.length > 1 && examSharedCoursesOn()) await _shared(home, linked, withNames: named);
    if (named) await _nameAll([...asMapList(attempts.map['items']), ...asMapList(degrees.ok ? degrees.map['items'] : null)]);
    return ResultsSources(
      exam: ex.map,
      attempts: attempts.map,
      omr: res[2].ok ? res[2].map : null,
      degrees: degrees.ok ? degrees.map : null,
      analytics: res[4].ok ? res[4].map : null,
      hubServer: !degrees.unavailable,
      scope: scope,
      names: names,
    );
  }

  /// The ticked periods' results (no imported totals: they have no period; the analysis only inside one round).
  Future<ResultsSources> loadSelection(PeriodSelection sel, {required Map<String, dynamic> exam, RoundsInfo? rounds, ResultPick pick = ResultPick.last}) async {
    final scope = sel.scope(pick: pick);
    final one = sel.rounds.length == 1 ? sel.rounds.first : null;
    final res = await Future.wait<EngineResult>([
      api.attempts(examId, scope: scope),
      api.omrResults(examId, scope: scope),
      if (one != null) api.analytics(examId, round: '$one'),
    ]);
    if (!res[0].ok) throw ResultsFailure(resultErrorText(res[0]), unavailable: res[0].unavailable);
    if (exam['anonymous_grading'] != true) await _nameAll(asMapList(res[0].map['items']));
    return ResultsSources(
      exam: exam,
      attempts: res[0].map,
      omr: res[1].ok ? res[1].map : null,
      analytics: one != null && res[2].ok ? res[2].map : null,
      scope: scope,
      roundLabels: {for (final r in rounds?.rounds ?? const <ExamRound>[]) if (r.label.isNotEmpty) r.no: r.label},
      questions: one != null,
      names: names,
    );
  }

  Future<void> _nameAll(List<Map<String, dynamic>> rows) async {
    final next = {...names};
    await loadExamStudentNames(examId, {for (final x in rows) if (x['student_id'] != null) asInt(x['student_id'])}, next, audience: false, roster: false);
    names = next;
  }

  /// Who was expected and never started, from the board; null when the server cannot say.
  Future<List<String>?> absent({int? round}) async {
    final r = await ws.board(examId, round: round);
    if (!r.ok) return null;
    final b = ExamBoard.fromJson(r.map);
    if (b.anonymous) return null;
    return [for (final x in b.rows) if (x.state == BoardState.notStarted && x.name.trim().isNotEmpty) x.name]..sort();
  }

  /// The Data Lab's number columns the results can be written to.
  Future<List<LabColumnChoice>> labColumns(int courseId) async {
    try {
      final g = await DataLabApi().grid(courseId, limit: 1, lang: AppConfig.lang);
      return [for (final c in g.columns) if (c.isNumber && !c.isCalculated && !c.isLocked) LabColumnChoice(c.key, c.label, c.maxValue)];
    } catch (_) {
      return const []; // the sheet still offers a new column
    }
  }
}

// ── one student's paper: the order ──

/// One attempt of a student.
class PaperAttempt {
  const PaperAttempt(this.id, this.no, {this.round = 1});
  final int id, no, round;
}

/// One student in the table's order.
class PaperStop {
  const PaperStop({required this.attemptId, required this.name, this.studentId});
  final int attemptId;
  final String name;
  final int? studentId;
}

/// The table's order and each student's attempts (see the header).
class PaperOrder {
  const PaperOrder({this.stops = const [], this.siblings = const {}});
  final List<PaperStop> stops;
  final Map<int, List<PaperAttempt>> siblings;

  static final _byExam = <int, PaperOrder>{};
  static PaperOrder? of(int examId) => _byExam[examId];
  static void remember(int examId, PaperOrder o) => _byExam[examId] = o;

  factory PaperOrder.fromBoard(Iterable<ResultEntry> entries, Map<int, List<PaperAttempt>> siblings) => PaperOrder(
        stops: [for (final e in entries) if (e.attemptId != null) PaperStop(attemptId: e.attemptId!, name: e.name, studentId: e.studentId)],
        siblings: siblings,
      );

  List<PaperAttempt> attemptsOf(int attemptId) {
    for (final l in siblings.values) {
      if (l.any((a) => a.id == attemptId)) return l;
    }
    return const [];
  }

  /// Where [attemptId] stands; another attempt of a listed student stands where that student does. -1 = not listed.
  int indexOf(int attemptId) {
    final i = stops.indexWhere((s) => s.attemptId == attemptId);
    if (i >= 0) return i;
    final mine = {for (final a in attemptsOf(attemptId)) a.id};
    return stops.indexWhere((s) => mine.contains(s.attemptId));
  }
}

// ── the distribution ──

class ResultBand {
  const ResultBand(this.label, this.count, {required this.failing});
  final String label;
  final int count;
  final bool failing;
}

const _bandCuts = [0, 50, 65, 80, 95];

/// Five bands: in marks when every paper has the same full mark of at least 10 (0–9 · 10–12 · 13–15 · 16–18 · 19–20
/// for 20), else in percent.
List<ResultBand> resultBands(ResultStats s, {double passing = 50}) {
  final common = resultCommonMax(s);
  final max = common != null && common >= 10 ? common : 100.0;
  final count = List<int>.filled(_bandCuts.length, 0);
  for (final e in s.gradedEntries) {
    count[_bandCuts.lastIndexWhere((x) => e.percent! >= x).clamp(0, _bandCuts.length - 1)]++;
  }
  int from(int i) => (_bandCuts[i] * max / 100).ceil();
  // one mark wide (an exam out of 10): the mark alone
  String span(int a, int b) => a == b ? '$a' : '$a–$b';
  return [
    for (var i = 0; i < _bandCuts.length; i++)
      ResultBand(span(from(i), i == _bandCuts.length - 1 ? max.round() : from(i + 1) - 1), count[i],
          failing: (i == _bandCuts.length - 1 ? 101 : _bandCuts[i + 1]) <= passing),
  ];
}

// ── the export panel ──

class ArchiveColumns {
  const ArchiveColumns({this.questions = true, this.info = true, this.byMark = false});
  final bool questions, info, byMark;

  ArchiveColumns copyWith({bool? questions, bool? info, bool? byMark}) =>
      ArchiveColumns(questions: questions ?? this.questions, info: info ?? this.info, byMark: byMark ?? this.byMark);
}

bool _isQuestion(String id) => RegExp(r'^q\d+$').hasMatch(id);

/// [board] as the export table with the switches applied. Call inside `bilingualExport(() => …)`.
AppTableExport archiveExport(ResultsBoard board, ArchiveColumns want, {ResultStudentData? students}) {
  final x = examHubResultsExport(board, students: students);
  final rows = [...x.rows];
  if (want.byMark) {
    double mark(Map<String, dynamic> r) => r['percentage'] == null ? -1 : asDouble(r['percentage']);
    rows.sort((a, b) => mark(asMap(b)).compareTo(mark(asMap(a))));
  }
  return AppTableExport(
    id: x.id,
    title: x.title,
    fileName: x.fileName,
    subtitle: x.subtitle,
    meta: x.meta,
    columns: [
      for (final c in x.columns)
        if ((want.questions || !_isQuestion(c.id)) && (want.info || !c.id.startsWith('info.'))) c,
    ],
    rows: rows,
  );
}
