// "Get result" (Exam Hub, F5; back docs/exam_hub/CONTRACT.md 1.3 - 1.6): one screen for the results of ANY exam, online, on
// paper, on bubble sheets or totals imported from Excel. The summary first, then what is still open and where the results have
// gone, then the three things to do with them: publish to students and parents, write to a Data Lab column, export.
//
// It reuses the engine's flows instead of forking them: the attempt sheet and the grade log of the results screen, the review
// pages for what is open, `PublishBlockedSheet` for the 409, the shared export page. A server without the Hub routes
// (`GET /degrees` answers FastAPI's bare 404) simply loses the tiles that need them.
library;

import 'package:flutter_education_app/features/exams/exam_live_settings_screen.dart' show ExamSettingsButton, openExamLiveSettings;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show loadDeferredShown;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/design/export_hub/export_flow.dart' deferred as export_flow;
import 'package:flutter_education_app/design/export_layout/layout_page.dart' deferred as export_layout;
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMapList, t;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi, KeySendOutcome, keyCodeText;
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/result_archive.dart';
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAction, ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_grade_log_screen.dart' show ExamGradeLogScreen;
import 'package:flutter_education_app/features/exams/exam_grading.dart' show PublishOutcome, ReviewPending;
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart' show PublishBlockedSheet, PublishChoice;
import 'package:flutter_education_app/features/exams/exam_insights.dart' show ExamInsightsApi;
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show ExamAppealsScreen;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart' show AttemptAnswersSheet, ExamResultsScreen;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show ExamReviewScreen, loadExamStudentNames;
import 'package:flutter_education_app/features/exams/paper/review/omr_results_parts.dart' show OmrQuestionStatsView;
import 'package:flutter_education_app/features/exams/paper/review/omr_review_page.dart' show OmrReviewPage, omrScanWatch;
import 'package:flutter_education_app/features/exams/hub/correct/exam_correct_flow.dart' show openExamCorrection;
import 'package:flutter_education_app/features/exams/hub/hub_degrees_import_sheet.dart' show openHubDegreesImport;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_sheets.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_widgets.dart';
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show KeyFixCandidate;
import 'package:flutter_education_app/features/exams/hub/result/key_fix_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show openExamWorkspace;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsTab;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/exams/exam_links.dart' show loadExamLinks;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show ResultCourseFilter;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show openProctorReport;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import '../../exam_run_control.dart';
import '../tea_sections.dart';

/// An exam's results: its page on the results tab (going back to it when a flow of that page ends here), or this screen
/// while `exam.workspace` is off and for who may only read one course of it ([manages] false).
Future<void> openExamGetResult(BuildContext context, {required int examId, required String title, int? courseId, bool manages = true}) async {
  if (manages && examWorkspaceOn()) return openExamWorkspace(context, examId: examId, tab: WsTab.results, reuse: true);
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamGetResultScreen(examId: examId, title: title, courseId: courseId)));
}

/// The stop / open control in the page's header (D-2800): F2 builds `ExamRunControlButton(exam:, onChanged:)` in
/// exam_run_control.dart and F5 sets this slot, e.g.
///   `ExamGetResultScreen.runControl = (context, exam, onChanged) => ExamRunControlButton(exam: …, onChanged: onChanged);`
/// [exam] is the engine's exam dict the page last read; call [onChanged] after a stop / open so the page reloads (a new
/// round moves the earlier students to the archive).
typedef ResultRunControlBuilder = Widget Function(BuildContext context, Map<String, dynamic> exam, VoidCallback onChanged);

class ExamGetResultScreen extends StatelessWidget {
  const ExamGetResultScreen({super.key, required this.examId, required this.title, this.courseId, this.api});
  final int examId;
  final String title;
  final int? courseId;
  final ResultsHubApi? api;

  /// See [ResultRunControlBuilder]; null draws nothing.
  static ResultRunControlBuilder? runControl;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamGetResultPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamGetResultPage extends StatefulWidget {
  const _ExamGetResultPage(this.page);
  final ExamGetResultScreen page;

  @override
  State<_ExamGetResultPage> createState() => _ExamGetResultScreenState();
}

/// May the teacher send / preview the model answer for this one student from the answers sheet? A marked line
/// (graded, or an all-objective attempt with its score, D-2820) and the switch on.
bool attemptKeyOffered(ResultEntry e) => e.graded && !AppConfig.disableList.contains('exam.answer_key_send');

class _ExamGetResultScreenState extends State<_ExamGetResultPage> {
  late final ResultsHubApi _api = widget.page.api ?? ResultsHubApi();
  final _authoring = ExamAuthoringApi();
  final _keyApi = ExamAnswerKeyApi();
  EventOrPoll? _watch;
  ResultsBoard? _board;
  List<LabColumnChoice> _columns = const [];
  Map<int, String> _names = const {};
  String? _error;
  bool _busy = false, _students = true, _parents = false, _keyBusy = false, _keyMailFailed = false;
  int _appeals = 0;

  /// A shared exam: the linked courses (titles from the home course's exam-links) and the one the results are narrowed to.
  List<SharedCourse> _courses = const [];
  int? _courseFilter;
  final _namesOf = <int>{};

  // ── rounds «الدفعات» (D-2809) ──
  /// What the current view was built from (a period chip rebuilds it on the device, no call).
  _BoardSources? _src;

  /// The current round's period chip (null = every period of the round).
  String? _period;

  /// «الأرشيف» is open; its rounds (one GET, on first open); the ticked periods (remembered per exam).
  bool _archive = false;
  RoundsInfo? _rounds;
  String? _roundsError;
  PeriodSelection _selection = const PeriodSelection();

  /// The board of the ticked periods («عرض المحدد»), what it was built from, and the line rule for a student in two.
  bool _viewing = false;
  ResultsBoard? _selBoard;
  _BoardSources? _selSrc;
  ResultPick _pick = ResultPick.last;
  int? _roundBusy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _watch?.dispose();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    final id = widget.page.examId;
    // the current round only (D-2809): `round=current` is the whole exam while it has one round, and an older engine ignores it
    const scope = ResultScope.current;
    final results = await Future.wait<EngineResult>([
      _api.exam(id),
      _api.attempts(id, courseId: _courseFilter, scope: scope),
      _api.omrResults(id, scope: scope),
      _api.degrees(id, scope: scope),
      _api.analytics(id, round: 'current'),
    ]);
    if (!mounted) return;
    final ex = results[0];
    if (!ex.ok) {
      if (!silent) setState(() => _error = resultErrorText(ex));
      return;
    }
    final courseId = ex.map['course_id'] == null ? widget.page.courseId : asInt(ex.map['course_id']);
    if (_names.isEmpty && courseId != null && ex.map['anonymous_grading'] != true) {
      final r = await _api.courseStudents(courseId);
      final list = r.map['value'] is List ? asMapList(r.map['value']) : asMapList(r.map['items']);
      _names = {for (final s in list) asInt(s['id']): '${s['name'] ?? ''}'};
    }
    final linked = parseSharedInfo(ex.map).courseIds;
    if (linked.length > 1 && examSharedCoursesOn()) await _loadSharedCourses(courseId, linked, withNames: ex.map['anonymous_grading'] != true);
    final attempts = results[1], omr = results[2], degrees = results[3], analytics = results[4];
    if (ex.map['anonymous_grading'] != true) {
      // anyone the rosters did not name (invited, left the course, a guest): the engine names the exam's own people
      final want = {
        for (final x in [...asMapList(attempts.ok ? attempts.map['items'] : null), ...asMapList(degrees.ok ? degrees.map['items'] : null)])
          if (x['student_id'] != null) asInt(x['student_id']),
      };
      final names = {..._names};
      await loadExamStudentNames(id, want, names, audience: false, roster: false);
      if (!mounted) return;
      _names = names;
    }
    final src = _BoardSources(
      exam: ex.map,
      attempts: attempts.ok ? attempts.map : null,
      omr: omr.ok ? omr.map : null,
      degrees: degrees.ok ? degrees.map : null,
      analytics: analytics.ok ? analytics.map : null,
      hubServer: !degrees.unavailable,
    );
    final roundChanged = _src != null && asInt(_src!.exam['current_round'], 1) != asInt(ex.map['current_round'], 1);
    _src = src;
    if (roundChanged) {
      // a new round started (or was undone) since the page opened: the archive and its selection are read again
      _rounds = null;
      _period = null;
      _viewing = false;
      _selBoard = null;
      if (_archive) _loadRounds();
    }
    var board = src.board(names: _names, period: _period);
    if (_period != null && !board.periods.any((p) => p.id == _period)) {
      _period = null;
      board = src.board(names: _names);
    }
    if (!board.multiRound) _archive = false;
    if (_columns.isEmpty && labAccessOf(hubServer: board.hubServer, disabled: AppConfig.disableList, courseId: board.courseId, anonymous: board.anonymous) == LabAccess.ready) {
      await _loadColumns(board.courseId!);
    }
    if (!mounted) return;
    if (board.isPaper) _watch ??= (omrScanWatch(id, () => _load(silent: true))..start());
    setState(() {
      _board = board;
      _error = attempts.ok || silent ? null : resultErrorText(attempts);
    });
    if (!board.stats.empty) await _loadAppeals();
  }

  /// The linked courses' titles (the home course's exam-links, which lists them for staff) and the students of each, so
  /// every row has a name whichever course it is filtered to.
  Future<void> _loadSharedCourses(int? home, List<int> linked, {required bool withNames}) async {
    if (_courses.length != linked.length && home != null) {
      var titles = <int, String>{};
      try {
        final links = await loadExamLinks(home);
        final mine = links.items.where((l) => l.examId == widget.page.examId).firstOrNull;
        titles = {for (final c in mine?.sharing.courses ?? const <SharedCourse>[]) c.id: c.title};
      } catch (_) {/* the filter then names the courses by number */}
      if (!mounted) return;
      _courses = [for (final id in linked) SharedCourse(id: id, title: titles[id] ?? t('دورة #$id', 'Course #$id'), home: id == home)];
    }
    if (withNames) {
      for (final id in linked) {
        if (!_namesOf.add(id) || id == home && _names.isNotEmpty) continue;
        final r = await _api.courseStudents(id);
        final list = r.map['value'] is List ? asMapList(r.map['value']) : asMapList(r.map['items']);
        _names = {..._names, for (final s in list) asInt(s['id']): '${s['name'] ?? ''}'};
      }
    }
  }

  void _filterCourse(int? id) {
    if (id == _courseFilter) return;
    setState(() => _courseFilter = id);
    _load(silent: true);
  }

  // ── the current round's period chips and the archive (D-2807 – D-2809) ──────────────────────────────────────────────

  /// Pull to refresh: the page, and the archive when it is open (a board of ticked periods is read again too).
  Future<void> _refresh() async {
    await _load();
    if (!mounted || !_archive) return;
    _selBoard = null;
    await _loadRounds();
    if (mounted && _viewing) await _showSelected();
  }

  void _filterPeriod(String? id) {
    final s = _src;
    if (s == null || id == _period) return;
    setState(() {
      _period = id;
      _board = s.board(names: _names, period: id);
    });
  }

  String get _selKey => 'exam.result.periods.${widget.page.examId}';

  void _openArchive(bool on) {
    if (on == _archive) return;
    setState(() => _archive = on);
    if (on && _rounds == null) _loadRounds();
  }

  /// One GET fills the archive; the last selection of this exam comes back, less the periods the server no longer lists.
  Future<void> _loadRounds() async {
    setState(() => _roundsError = null);
    final r = await _api.rounds(widget.page.examId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _roundsError = resultErrorText(r));
      return;
    }
    final info = RoundsInfo.fromJson(r.map);
    final ids = [for (final round in info.archived) for (final p in round.periods) p.id];
    var sel = _selection;
    if (sel.isEmpty) {
      try {
        sel = PeriodSelection.decode((await SharedPreferences.getInstance()).getString(_selKey));
      } catch (_) {/* nothing remembered */}
    }
    if (!mounted) return;
    setState(() {
      _rounds = info;
      _selection = sel.prune(ids);
    });
  }

  void _select(PeriodSelection next) {
    setState(() {
      _selection = next;
      _selBoard = null;
      _selSrc = null;
    });
    SharedPreferences.getInstance().then((p) => p.setString(_selKey, next.encode()), onError: (_) {});
  }

  /// The ticked periods' results: the board calls over `periods=` (no imported totals: they have no period), the question
  /// analysis only when the periods are of one round.
  Future<ResultsBoard?> _loadSelection() async {
    final cached = _selBoard;
    if (cached != null) return cached;
    final id = widget.page.examId;
    final scope = _selection.scope(pick: _pick);
    final one = _selection.rounds.length == 1 ? _selection.rounds.first : null;
    final results = await Future.wait<EngineResult>([
      if (_src == null) _api.exam(id) else Future.value(EngineResult.ok(_src!.exam)),
      _api.attempts(id, scope: scope),
      _api.omrResults(id, scope: scope),
      if (one != null) _api.analytics(id, round: '$one'),
    ]);
    if (!mounted) return null;
    final ex = results[0], attempts = results[1];
    if (!ex.ok || !attempts.ok) {
      showAppNotice(resultErrorText(ex.ok ? attempts : ex), error: true);
      return null;
    }
    if (ex.map['anonymous_grading'] != true) {
      final names = {..._names};
      await loadExamStudentNames(id, {for (final x in asMapList(attempts.map['items'])) if (x['student_id'] != null) asInt(x['student_id'])}, names, audience: false, roster: false);
      if (!mounted) return null;
      _names = names;
    }
    final src = _BoardSources(
      exam: ex.map,
      attempts: attempts.map,
      omr: results[2].ok ? results[2].map : null,
      analytics: one != null && results[3].ok ? results[3].map : null,
      hubServer: _src?.hubServer ?? true,
      scope: scope,
      roundLabels: {for (final r in _rounds?.rounds ?? const <ExamRound>[]) if (r.label.isNotEmpty) r.no: r.label},
      questions: one != null,
    );
    _selSrc = src;
    return _selBoard = src.board(names: _names);
  }

  Future<void> _showSelected() async {
    setState(() => _viewing = true);
    final b = await _loadSelection();
    if (!mounted) return;
    setState(() {
      if (b == null) _viewing = false;
    });
  }

  Future<void> _exportSelected() async {
    final b = await _loadSelection();
    if (b == null || !mounted) return;
    setState(() {});
    final students = await loadResultStudentData(b, api: _api, courses: _courses);
    if (!mounted) return;
    showAppExportSheet(context, bilingualExport(() => examHubResultsExport(b, students: students)));
  }

  /// «آخر محاولة · أعلى درجة · كل المحاولات»: the lines are drawn again on the device, no call.
  void _setPick(ResultPick p) {
    final s = _selSrc;
    if (p == _pick) return;
    setState(() {
      _pick = p;
      if (s != null) {
        _selSrc = s.withPick(p);
        _selBoard = _selSrc!.board(names: _names);
      }
    });
  }

  /// A round's ⋯: publish / unpublish its results, send / withdraw its model answer (D-2809), rename it.
  Future<void> _roundAction(ExamRound r, RoundAction a) async {
    if (_roundBusy != null) return;
    final id = widget.page.examId;
    switch (a) {
      case RoundAction.rename:
        final name = await showRenameRoundSheet(context, r);
        if (name == null || !mounted) return;
        await _roundCall(r, () => _api.renameRound(id, r.no, name), t('حُفظ اسم الدفعة', 'Round name saved'));
      case RoundAction.publish:
        await _publishRound(r);
      case RoundAction.unpublish:
        final ok = await appConfirm(context,
            danger: true,
            message: t('تختفي نتائج ${r.name} عن طلابها وأولياء أمورهم فورًا إلى أن تنشرها مرة أخرى. متابعة؟',
                'The students of ${r.name} and their parents stop seeing these results at once, until you publish them again. Continue?'),
            confirmLabel: t('إلغاء النشر', 'Unpublish'));
        if (!ok || !mounted) return;
        await _roundCall(r, () => _api.unpublish(id, round: r.no), t('أُلغي نشر نتائج ${r.name}', '${r.name}: results unpublished'));
      case RoundAction.sendKey:
        await _sendRoundKey(r);
      case RoundAction.withdrawKey:
        final ok = await appConfirm(context,
            danger: true,
            message: t('يختفي نموذج الإجابة عن طلاب ${r.name} فورًا. الإشعارات التي وصلتهم لا تُسترد. متابعة؟',
                'The students of ${r.name} stop seeing the model answer at once. Notices already delivered are not recalled. Continue?'),
            confirmLabel: t('سحب', 'Withdraw'));
        if (!ok || !mounted) return;
        await _roundCall(r, () => _api.withdrawRoundKey(id, r.no), t('انسحب نموذج الإجابة', 'The model answer was withdrawn'));
    }
  }

  /// One call for a round with its busy mark, its notice, and the archive read again.
  /// [own]: the caller reads the failure itself (the 409s of publish and the model answer).
  Future<EngineResult?> _roundCall(ExamRound r, Future<EngineResult> Function() call, String done, {bool notice = true, bool own = false}) async {
    setState(() => _roundBusy = r.no);
    final res = await call();
    if (!mounted) return null;
    setState(() => _roundBusy = null);
    if (!res.ok) {
      if (!own) showAppNotice(resultErrorText(res), error: true);
      return res;
    }
    if (notice) showAppNotice(done);
    await _loadRounds();
    return res;
  }

  Future<void> _publishRound(ExamRound r, {bool gradedOnly = false}) async {
    final res = await _roundCall(r, () => _api.publish(widget.page.examId, round: r.no, gradedOnly: gradedOnly), '', notice: false, own: true);
    if (res == null || !mounted) return;
    final pending = ReviewPending.from(res);
    if (pending != null) {
      final pick = await showAppSheet<PublishChoice>(context, (_) => PublishBlockedSheet(pending: pending));
      if (!mounted || pick == null) return;
      if (pick == PublishChoice.publishReviewed) return _publishRound(r, gradedOnly: true);
      return pending.openItems > 0 ? _openScans() : _openAnswers();
    }
    if (!res.ok) {
      showAppNotice(resultErrorText(res), error: true);
      return;
    }
    showAppNotice(t('نُشرت نتائج ${r.name}', '${r.name}: results published'));
  }

  /// The confirm sheet, then the send; while the current round still sits the exam the server asks first (409
  /// `round_running`): «الدفعة الحالية ما زالت تؤدي الاختبار، وقد يصلها النموذج».
  Future<void> _sendRoundKey(ExamRound r, {bool? explainAgain, bool gradedOnly = false, bool confirmLeak = false}) async {
    var explain = explainAgain ?? true;
    if (explainAgain == null) {
      final pick = await showAppSheet<KeySendChoice>(context, (_) => KeySendSheet(title: r.name, count: r.students, onPreview: examPreviewOpener == null ? null : _previewKey));
      if (pick == null || !mounted) return;
      explain = pick.explain;
    }
    final res = await _roundCall(r, () => _api.sendRoundKey(widget.page.examId, r.no, explain: explain, gradedOnly: gradedOnly, confirmLeak: confirmLeak), '', notice: false, own: true);
    if (res == null || !mounted) return;
    if (res.ok) {
      final o = KeySendOutcome.fromJson(res.map);
      showAppNotice(o.text, error: o.mailFailed);
      return;
    }
    if (res.code == 'round_running' && !confirmLeak) {
      final ok = await appConfirm(context,
          danger: true,
          message: t('الدفعة الحالية ما زالت تؤدي الاختبار، وقد يصلها النموذج. إرساله لطلاب ${r.name} الآن؟',
              'The current round is still sitting the exam, and the model answer may reach it. Send it to ${r.name} now?'),
          confirmLabel: t('أرسل على كل حال', 'Send anyway'));
      if (!ok || !mounted) return;
      return _sendRoundKey(r, explainAgain: explain, gradedOnly: gradedOnly, confirmLeak: true);
    }
    final pending = !gradedOnly ? ReviewPending.from(res) : null;
    if (pending != null) {
      final pick = await showAppSheet<PublishChoice>(context, (_) => PublishBlockedSheet(pending: pending));
      if (!mounted || pick == null) return;
      if (pick == PublishChoice.publishReviewed) return _sendRoundKey(r, explainAgain: explain, gradedOnly: true, confirmLeak: confirmLeak);
      return pending.openItems > 0 ? _openScans() : _openAnswers();
    }
    showAppNotice(keyCodeText(res), error: true);
  }

  Future<void> _loadAppeals() async {
    final r = await ExamInsightsApi().examAppeals(widget.page.examId);
    if (mounted && r.ok) setState(() => _appeals = asMapList(r.map['items']).length);
  }

  Future<void> _loadColumns(int courseId) async {
    try {
      final g = await DataLabApi().grid(courseId, limit: 1, lang: AppConfig.lang);
      _columns = [for (final c in g.columns) if (c.isNumber && !c.isCalculated && !c.isLocked) LabColumnChoice(c.key, c.label, c.maxValue)];
    } catch (_) {
      _columns = const []; // the sheet still offers a new column
    }
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) _load(silent: true);
  }

  void _openScans() => _push(OmrReviewPage(examId: widget.page.examId));
  void _openAnswers() => _push(ExamReviewScreen(examId: widget.page.examId, examTitle: widget.page.title));

  Future<void> _publish({bool gradedOnly = false}) async {
    final b = _board;
    if (b == null) return;
    final telling = _parents && !b.parentsTold;
    setState(() => _busy = true);
    final r = await _api.publish(widget.page.examId, gradedOnly: gradedOnly, notifyParents: telling);
    if (!mounted) return;
    setState(() => _busy = false);
    final pending = ReviewPending.from(r);
    if (pending != null) {
      final pick = await showAppSheet<PublishChoice>(context, (_) => PublishBlockedSheet(pending: pending));
      if (!mounted || pick == null) return;
      if (pick == PublishChoice.publishReviewed) return _publish(gradedOnly: true);
      return pending.openItems > 0 ? _openScans() : _openAnswers();
    }
    if (!r.ok) {
      showAppNotice(resultErrorText(r), error: true);
      return;
    }
    showAppNotice(b.published ? t('سيصل الإشعار إلى أولياء الأمور', 'The parents will be told') : PublishOutcome.fromJson(r.map).text);
    await _load(silent: true);
  }

  Future<void> _setStudents(bool on) async {
    final b = _board;
    if (b == null) return;
    if (!b.published) {
      setState(() {
        _students = on;
        if (!on) _parents = false;
      });
      return;
    }
    if (on) return;
    final ok = await appConfirm(context,
        danger: true,
        message: t('تختفي النتائج عن الطلاب وأولياء الأمور فورًا إلى أن تنشرها مرة أخرى. متابعة؟', 'Students and parents stop seeing these results at once, until you publish them again. Continue?'),
        confirmLabel: t('إلغاء النشر', 'Unpublish'));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final r = await _api.unpublish(widget.page.examId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) {
      showAppNotice(resultErrorText(r), error: true);
      return;
    }
    showAppNotice(t('أُلغي نشر النتائج', 'Results unpublished'));
    await _load(silent: true);
  }

  Future<void> _openDataLab() async {
    final b = _shown;
    if (b == null) return;
    final wrote = await showResultDataLabSheet(context, board: b, columns: _columns, api: _api, courses: _courses);
    if (wrote && mounted) {
      _columns = const [];
      await _load(silent: true);
    }
  }

  Future<void> _import() async {
    if (await openHubDegreesImport(context, examId: widget.page.examId, title: widget.page.title) && mounted) {
      await _load(silent: true);
    }
  }

  void _openAttempt(ResultEntry e) {
    showAppSheet<void>(context, mode: AppSheetMode.side, (_) => AttemptAnswersSheet(attemptId: e.attemptId!, title: e.name, api: _authoring, examId: widget.page.examId, examTitle: widget.page.title, keySent: _board?.keyRelease.all == true || e.keySent, keyWaiting: e.keyWaiting, canSendKey: attemptKeyOffered(e))).then((_) {
      if (mounted) _load(silent: true);
    });
  }

  // ── the model answer (D-2782 – D-2787) ──────────────────────────────────────────────────────────────────────────────

  Future<void> _previewKey() async {
    final open = examPreviewOpener;
    if (open != null) await open(context, examId: widget.page.examId, title: widget.page.title, initialKey: true);
  }

  /// Confirm, then send to everyone (waiting ones follow when their marking is done); the 409s are [runKeySend]'s.
  Future<void> _sendKeyAll({bool notifyAgain = false}) async {
    final b = _board;
    if (b == null || _keyBusy) return;
    var explain = true;
    if (!notifyAgain) {
      final pick = await showAppSheet<KeySendChoice>(
          context,
          (_) => KeySendSheet(
              title: widget.page.title,
              count: b.keyRecipients,
              waiting: b.keyWaiting,
              explain: b.keyRelease.explain || !b.keyRelease.any,
              onPreview: examPreviewOpener == null ? null : _previewKey));
      if (pick == null || !mounted) return;
      explain = pick.explain;
    } else {
      explain = b.keyRelease.explain;
    }
    setState(() => _keyBusy = true);
    final r = await runKeySend(context, examId: widget.page.examId, api: _keyApi, authoring: _authoring, all: true, explain: explain, notifyAgain: notifyAgain, examClosed: b.examOver);
    if (!mounted) return;
    setState(() {
      _keyBusy = false;
      _keyMailFailed = r.outcome?.mailFailed ?? _keyMailFailed;
    });
    if (r.end == KeyFlowEnd.goToReview) {
      return b.stats.openStudents > 0 ? _openAnswers() : _openScans();
    }
    if (r.sent) await _load(silent: true);
  }

  Future<void> _withdrawKey() async {
    if (_keyBusy) return;
    setState(() => _keyBusy = true);
    final done = await runKeyWithdraw(context, examId: widget.page.examId, api: _keyApi, all: true);
    if (!mounted) return;
    setState(() {
      _keyBusy = false;
      if (done) _keyMailFailed = false;
    });
    if (done) await _load(silent: true);
  }

  Future<void> _closeNow() async {
    final ok = await appConfirm(context,
        danger: true,
        message: t('الاختبار بينقفل وما أحد يقدر يبدأه بعدها. تكمّل؟', 'The exam closes and nobody can start it any more. Continue?'),
        confirmLabel: t('أنهِ الاختبار الحين', 'End the exam now'));
    if (!ok || !mounted) return;
    setState(() => _keyBusy = true);
    final r = await _authoring.lifecycle(widget.page.examId, ExamAction.close);
    if (!mounted) return;
    setState(() => _keyBusy = false);
    if (!r.ok) {
      showAppNotice(resultErrorText(r), error: true);
      return;
    }
    await _load(silent: true);
  }

  Future<void> _fixKey(KeyFixCandidate q) async {
    if (await openKeyFix(context, examId: widget.page.examId, question: q) && mounted) await _load(silent: true);
  }

  void _showAllQuestions() {
    final o = _board?.omr;
    if (o == null) return;
    showAppSheet<void>(context, (_) => AppSheetContent(tone: AppTone.info, icon: Icons.insights_rounded, title: t('إحصاءات الأسئلة', 'Question statistics'), children: [OmrQuestionStatsView(questions: o.questions, wide: false)]));
  }

  /// The student data the server holds is offered among the export's fields (D-2890).
  Future<void> _export() async {
    final b = _shown;
    if (b == null) return;
    final students = await loadResultStudentData(b, api: _api, courses: _courses);
    if (mounted) showAppExportSheet(context, bilingualExport(() => examHubResultsExport(b, students: students)));
  }

  /// Export's Design step, before any file is written: the shared export page, or the older flow when `export.layout_v3` is off.
  Future<void> _openStudio() async {
    final b = _shown;
    if (b == null) return;
    final students = await loadResultStudentData(b, api: _api, courses: _courses);
    if (!mounted) return;
    final export = bilingualExport(() => examHubResultsExport(b, students: students));
    export.brandColor ??= (AppAreaScope.of(context).ink.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    if (!await loadDeferredShown('export_flow', export_flow.loadLibrary)) return;
    if (!await loadDeferredShown('export_layout', export_layout.loadLibrary) || !mounted) return;
    if (export_layout.exportLayoutEnabled) {
      await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => export_layout.ExportLayoutPage(export: export, initialStep: 2)));
    } else {
      await showAppSheet<bool>(context, (_) => export_flow.ExportFlowSheet(export: export, initialStep: 3));
    }
  }

  String? _columnLabel(ResultsBoard b) {
    final key = b.dataLabColumn;
    if (key == null) return null;
    for (final c in _columns) {
      if (c.key == key) return c.label;
    }
    return key;
  }

  ResultBoardCallbacks _callbacks(ResultsBoard b) => ResultBoardCallbacks(
        onScans: _openScans,
        onAnswers: _openAnswers,
        onStudents: _setStudents,
        onParents: (v) => setState(() => _parents = v),
        onPublish: () => _publish(),
        onDataLab: _openDataLab,
        onExport: _export,
        onStudio: AppConfig.disableList.contains(kResultsStudioKey) ? null : _openStudio,
        onCorrect: () async {
          await openExamCorrection(context, examId: widget.page.examId, title: widget.page.title, courseId: b.courseId);
          if (mounted) _load(silent: true);
        },
        onImport: !b.hubServer || AppConfig.disableList.contains(kResultsImportKey) ? null : _import,
        onOpenAttempt: _openAttempt,
        onAllQuestions: b.omr == null || b.omr!.questions.isEmpty ? null : _showAllQuestions,
        onAttempts: () => _push(ExamResultsScreen(examId: widget.page.examId, examTitle: widget.page.title, courseId: b.courseId)),
        onGradeLog: () => _push(ExamGradeLogScreen(examId: widget.page.examId, examTitle: widget.page.title)),
        onFixKey: _fixKey,
        onSendKey: _sendKeyAll,
        onWithdrawKey: _withdrawKey,
        onPreviewKey: examPreviewOpener == null ? null : _previewKey,
        onCloseNow: _closeNow,
        onResendKey: () => _sendKeyAll(notifyAgain: true),
        onAppeals: () => _push(ExamAppealsScreen(examId: widget.page.examId, examTitle: widget.page.title)),
      );

  Widget _waiting() {
    if (_error != null) {
      return AppErrorState(key: const ValueKey('result.error'), message: _error, onRetry: () => _load());
    }
    return const AppListSkeleton(key: ValueKey('result.waiting'), items: 5, withAvatar: false);
  }

  /// The board on screen: the current round's, or the ticked periods' once «عرض المحدد» opened them from the archive.
  ResultsBoard? get _shown => _archive ? (_viewing ? _selBoard : null) : _board;

  /// A board opened from the archive: read-only for publish and the model answer (those are per round, in the list).
  ResultBoardCallbacks _archiveCallbacks(ResultsBoard b) => ResultBoardCallbacks(
        onDataLab: _openDataLab,
        onExport: _export,
        onStudio: AppConfig.disableList.contains(kResultsStudioKey) ? null : _openStudio,
        onOpenAttempt: _openAttempt,
        onAllQuestions: b.omr == null || b.omr!.questions.isEmpty || b.hardest.isEmpty ? null : () => _showAllQuestionsOf(b),
        onGradeLog: () => _push(ExamGradeLogScreen(examId: widget.page.examId, examTitle: widget.page.title)),
      );

  void _showAllQuestionsOf(ResultsBoard b) {
    final o = b.omr;
    if (o == null) return;
    showAppSheet<void>(context, (_) => AppSheetContent(tone: AppTone.info, icon: Icons.insights_rounded, title: t('إحصاءات الأسئلة', 'Question statistics'), children: [OmrQuestionStatsView(questions: o.questions, wide: false)]));
  }

  /// The stop / open control of F2 (the slot [ExamGetResultScreen.runControl]); nothing until it is wired.
  Widget? _runControl() {
    final build = ExamGetResultScreen.runControl, exam = _src?.exam;
    if (exam == null) return null;
    if (build != null) return build(context, exam, () => _load(silent: true));
    return ExamRunControlButton(exam: ExamRunInfo.fromJson(exam), onChanged: () => _load(silent: true));
  }

  /// «الدفعة الحالية | الأرشيف»: only for an exam with more than one round (the exam dict says so, no extra call).
  Widget? _roundBar(ResultsBoard? b) {
    // `exam.rounds` off: no bar and no archive; the page still shows the current round only
    if (b == null || !b.multiRound || AppConfig.disableList.contains(kExamRoundsFeatureKey)) return null;
    final students = b.stats.students;
    return ResultRoundBar(
      archive: _archive,
      archiveCount: b.currentRound - 1,
      onArchive: _openArchive,
      line: resultRoundLine(name: b.roundNameOf(b.currentRound), openedAt: b.roundOpenedAt, students: students),
      periods: b.periods,
      period: _period,
      onPeriod: _filterPeriod,
    );
  }

  Widget _archiveBody(bool wide) {
    final info = _rounds;
    if (_viewing) {
      final sb = _selBoard;
      if (sb == null) return const AppListSkeleton(key: ValueKey('result.archive.waiting'), items: 5, withAvatar: false);
      final rounds = [for (final r in sb.roundsShown.toList()..sort()) sb.roundNameOf(r)];
      final line = '${resultPeriodsText(_selection.ids.length)} · ${resultStudentsText(sb.stats.students)}${rounds.isEmpty ? '' : ' · ${rounds.join(t('، ', ', '))}'}';
      return Column(key: const ValueKey('result.archive.board'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ArchiveBoardHead(
          line: line,
          repeated: sb.repeatedStudents,
          pick: _pick,
          onPick: _setPick,
          onBack: () => setState(() => _viewing = false),
          questionsNote: _selection.rounds.length > 1,
        ),
        SizedBox(height: teaGap(context)),
        if (sb.stats.empty)
          AppEmpty(icon: Icons.inbox_outlined, title: t('ما فيه نتائج في الفترات المحددة', 'No results in the ticked periods'))
        else
          ResultBoardView(board: sb, wide: wide, callbacks: _archiveCallbacks(sb), columnLabel: _columnLabel(sb)),
      ]);
    }
    if (_roundsError != null) return AppErrorState(key: const ValueKey('result.archive.error'), message: _roundsError, onRetry: _loadRounds);
    if (info == null) return const AppListSkeleton(key: ValueKey('result.archive.waiting'), items: 4, withAvatar: false);
    return ResultArchiveView(
      info: info,
      selection: _selection,
      onToggle: (id) => _select(_selection.toggle(id)),
      onToggleRound: (r, on) => _select(_selection.withRound(r.periods, on)),
      onShow: _selection.isEmpty ? null : _showSelected,
      onExport: _selection.isEmpty ? null : _exportSelected,
      onRoundAction: _roundAction,
      keyOn: !AppConfig.disableList.contains('exam.answer_key_send'),
      busyRound: _roundBusy,
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = _board;
    final shown = _shown;
    final control = _runControl();
    return T2Scope(
      child: BasePage(
      key: const ValueKey('exam.hub.result'),
      appBar: AppHeader(onRefresh: _refresh, 
        title: t('النتائج', 'Results'),
        actions: [
          ?control,
          ExamSettingsButton(onPressed: () async {
            if (await openExamLiveSettings(context, examId: widget.page.examId, title: widget.page.title)) _load();
          }),
          if (examPreviewOpener != null && !AppConfig.disableList.contains('exam.preview'))
            TextButton.icon(
                key: const ValueKey('result.keyView'),
                onPressed: _previewKey,
                icon: const Icon(Icons.key_rounded),
                label: Text(t('نموذج الإجابة', 'Model answer'), maxLines: 1, overflow: TextOverflow.ellipsis)),
          if (!AppConfig.disableList.contains('exam.proctor.report'))
            // a labelled ghost, not an eye icon nobody read as the report (D-2495)
            TextButton.icon(
                key: const ValueKey('result.proctorReport'),
                onPressed: () => openProctorReport(context, examId: widget.page.examId, examTitle: widget.page.title, currentRound: b?.currentRound),
                icon: const Icon(Icons.shield_outlined),
                label: Text(t('تقرير المراقبة', 'Proctoring report'), maxLines: 1, overflow: TextOverflow.ellipsis)),
        ],
      ),
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= Breakpoints.desktop;
        final cb = shown == null ? null : (shown.archived ? _archiveCallbacks(shown) : _callbacks(shown));
        final bar = _roundBar(b);
        final Widget body = _archive
            ? _archiveBody(wide)
            : (b == null
                ? _waiting()
                : ResultBoardView(key: const ValueKey('result.board'), board: b, wide: wide, callbacks: cb!, students: _students, parents: _parents, busy: _busy, columnLabel: _columnLabel(b), error: _error, appeals: _appeals, courses: _courses, courseFilter: _courseFilter, onCourseFilter: _filterCourse, keyBusy: _keyBusy, keyMailFailed: _keyMailFailed));
        return AppRefresh(
          onRefresh: _refresh,
          child: ResultPage(
            title: widget.page.title,
            board: shown,
            onExport: cb?.onExport,
            onGradeLog: cb?.onGradeLog,
            content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (bar != null) ...[bar, SizedBox(height: teaGap(context))],
              AnimatedSwitcher(
                duration: AppMotion.of(context).base,
                child: KeyedSubtree(key: ValueKey(_archive ? (_viewing ? 'sel' : 'arc') : 'cur'), child: body),
              ),
            ]),
          ),
        );
      }),
      ),
    );
  }
}

/// What one board was built from: the five sources of the page, the scope and its pick rule. Kept so a period chip or a
/// new pick draws the board again on the device.
class _BoardSources {
  const _BoardSources({
    required this.exam,
    this.attempts,
    this.omr,
    this.degrees,
    this.analytics,
    this.hubServer = true,
    this.scope = ResultScope.current,
    this.roundLabels = const {},
    this.questions = true,
  });

  final Map<String, dynamic> exam;
  final Map<String, dynamic>? attempts, omr, degrees, analytics;
  final bool hubServer;
  final ResultScope scope;
  final Map<int, String> roundLabels;

  /// The question analysis is shown (off for periods of more than one round).
  final bool questions;

  _BoardSources withPick(ResultPick p) => _BoardSources(
      exam: exam, attempts: attempts, omr: omr, degrees: degrees, analytics: analytics, hubServer: hubServer, scope: scope.withPick(p), roundLabels: roundLabels, questions: questions);

  ResultsBoard board({required Map<int, String> names, String? period}) => ResultsBoard.fromSources(
        exam: exam,
        attempts: attempts,
        omr: omr,
        degrees: degrees,
        analytics: analytics,
        names: names,
        hubServer: hubServer,
        scope: scope,
        onlyPeriod: period,
        roundLabels: roundLabels,
        withQuestions: questions,
      );
}

class ResultBoardCallbacks {
  const ResultBoardCallbacks({
    this.onScans,
    this.onAnswers,
    this.onStudents,
    this.onParents,
    this.onPublish,
    this.onDataLab,
    this.onExport,
    this.onStudio,
    this.onCorrect,
    this.onImport,
    this.onOpenAttempt,
    this.onAllQuestions,
    this.onAttempts,
    this.onGradeLog,
    this.onFixKey,
    this.onAppeals,
    this.onSendKey,
    this.onWithdrawKey,
    this.onPreviewKey,
    this.onCloseNow,
    this.onResendKey,
  });
  final ValueChanged<KeyFixCandidate>? onFixKey;
  final VoidCallback? onScans, onAnswers, onPublish, onDataLab, onExport, onStudio, onCorrect, onImport, onAllQuestions, onAttempts, onGradeLog, onAppeals;
  final VoidCallback? onSendKey, onWithdrawKey, onPreviewKey, onCloseNow, onResendKey;
  final ValueChanged<bool>? onStudents, onParents;
  final ValueChanged<ResultEntry>? onOpenAttempt;
}

/// The whole page in plain values: one column on a phone; on a desktop the results on the left and the actions in a rail.
class ResultBoardView extends StatelessWidget {
  const ResultBoardView({
    super.key,
    required this.board,
    required this.wide,
    this.callbacks = const ResultBoardCallbacks(),
    this.students = true,
    this.parents = false,
    this.busy = false,
    this.columnLabel,
    this.error,
    this.appeals = 0,
    this.courses = const [],
    this.courseFilter,
    this.onCourseFilter,
    this.keyBusy = false,
    this.keyMailFailed = false,
  });

  /// The model answer's call is running / its e-mails did not go.
  final bool keyBusy, keyMailFailed;

  /// Open appeals on this exam.
  final int appeals;

  /// A shared exam's courses and the one the results are narrowed to (null = all); the filter shows only when shared.
  final List<SharedCourse> courses;
  final int? courseFilter;
  final ValueChanged<int?>? onCourseFilter;

  final ResultsBoard board;
  final bool wide, students, parents, busy;
  final ResultBoardCallbacks callbacks;
  final String? columnLabel, error;

  /// The model-answer card: an exam with attempts (not imported totals) while its kill switch is on.
  bool get _showKey => callbacks.onSendKey != null && board.hasAttempts && !board.onlyImported && !AppConfig.disableList.contains('exam.answer_key_send');

  LabAccess get _lab => labAccessOf(hubServer: board.hubServer, disabled: AppConfig.disableList, courseId: board.courseId, anonymous: board.anonymous);

  @override
  Widget build(BuildContext context) {
    final b = board;
    final s = b.stats;
    final cb = callbacks;
    final banner = error == null ? null : TeaBanner(icon: Icons.error_outline_rounded, color: context.colors.danger, text: error!);
    if (s.empty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ?banner,
        if (courses.length > 1 && examSharedCoursesOn() && onCourseFilter != null) ...[
          ResultCourseFilter(key: const ValueKey('result.courseFilter'), courses: courses, selectedId: courseFilter, onSelect: onCourseFilter!),
          SizedBox(height: teaGap(context)),
        ],
        ResultNothingYet(isPaper: b.isPaper, inProgress: s.inProgress, onCorrect: cb.onCorrect, onImport: cb.onImport),
      ]);
    }
    final gap = SizedBox(height: teaGap(context));
    // Tea2Exams results: the bars and the questions in the main column; publish, what is still open and the tools in
    // the rail; the students under the results
    final sent = !b.archived && (b.published || b.parentsTold || columnLabel != null);
    final results = <Widget>[
      ?banner,
      if (courses.length > 1 && examSharedCoursesOn() && onCourseFilter != null) ...[
        ResultCourseFilter(key: const ValueKey('result.courseFilter'), courses: courses, selectedId: courseFilter, onSelect: onCourseFilter!),
        gap,
      ],
      if (sent) ...[
        ResultStatusStrip(
          published: b.published ? b.publishedAt : null,
          parentsTold: b.parentsTold,
          autoStudents: b.onlyImported ? t('لا تظهر في نتائج الاختبار', 'Not in exam results') : (b.publishable ? null : _policyShort(b.resultsPolicy)),
          dataLab: columnLabel,
          showParents: b.hubServer && b.publishable && !b.onlyImported,
          showDataLab: _lab == LabAccess.ready,
        ),
        gap,
      ],
      if (s.graded > 0) ...[
        ResultBandsCard(stats: s, passing: b.passingPercent),
        gap,
      ],
      if (b.hardest.isNotEmpty) ...[
        if (courseFilter != null) ...[
          Text(t('تحليل الأسئلة لكل الدورات', 'Question analysis is for all courses'), key: const ValueKey('result.allCoursesNote'), style: AppType.meta(context)),
          const SizedBox(height: AppSpace.xs),
        ],
        ResultQuestionsCard(questions: b.hardest, onAll: cb.onAllQuestions),
        gap,
      ],
    ];
    final open = s.partial || b.keyChecks.isNotEmpty || appeals > 0;
    final actions = <Widget>[
      // a board from the archive is read-only for publish and the model answer: those are per round, in the archive list
      if (!b.archived) ...[
        ResultPublishPanel(board: b, students: b.published || students, parents: parents, onParents: cb.onParents, onPublish: cb.onPublish, busy: busy),
        gap,
      ],
      if (open) ...[
        ResultStillOpenCard(students: s.openStudents, scanItems: s.openScanItems, appeals: appeals, keyChecks: b.keyChecks, onScans: cb.onScans, onAnswers: cb.onAnswers, onAppeals: cb.onAppeals, onFixKey: cb.onFixKey),
        gap,
      ],
      if (_showKey && !b.archived) ...[
        KeyStatusCard(
            state: b.keyRelease,
            examOver: b.examOver,
            canSend: b.keyRecipients > 0 || b.keyWaiting > 0,
            waiting: b.keyWaiting,
            busy: keyBusy,
            mailFailed: keyMailFailed,
            onSendAll: cb.onSendKey,
            onWithdraw: cb.onWithdrawKey,
            onPreview: cb.onPreviewKey,
            onCloseNow: cb.onCloseNow,
            onResend: cb.onResendKey),
        gap,
      ],
      ResultToolsCard(lab: _lab, column: columnLabel, onDataLab: cb.onDataLab, onImport: cb.onImport, onAttempts: cb.onAttempts, onStudio: cb.onStudio,
          onUnpublish: !b.archived && b.published && b.publishable && !b.onlyImported && cb.onStudents != null && !busy ? () => cb.onStudents!(false) : null, enabled: !s.empty),
    ];
    final list = ResultStudentsCard(entries: s.entries, anonymous: b.anonymous, wide: wide, onOpen: cb.onOpenAttempt, infoColumns: b.infoColumns);
    if (wide) {
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...results, list])),
        SizedBox(width: teaGap(context)),
        SizedBox(width: _railWidth, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: actions)),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [...results, ...actions, gap, list]);
  }
}

/// The page in plain values (what the screen draws and the visual renders pump): the hero (the exam, its four figures,
/// Export and the grade log), the board riding up over it.
class ResultPage extends StatelessWidget {
  const ResultPage({super.key, required this.title, required this.content, this.board, this.onExport, this.onGradeLog});
  final String title;
  final ResultsBoard? board;

  /// The board, or its waiting / error state.
  final Widget content;
  final VoidCallback? onExport, onGradeLog;

  @override
  Widget build(BuildContext context) {
    final b = board;
    final ready = b != null && !b.stats.empty;
    return T2HeroScroll(
      hero: TeaHero(
        kicker: t('النتائج', 'Results'),
        title: title,
        subtitle: b == null ? null : resultHeroLine(b),
        stats: ready ? resultHeroStats(b.stats) : const [],
        phoneGhosts: true,
        ghosts: [
          if (ready && onExport != null) TeaGlass(key: const ValueKey('result.export.file'), label: t('تصدير', 'Export'), icon: Icons.file_download_outlined, onTap: onExport),
          if (b != null && onGradeLog != null) TeaGlass(key: const ValueKey('result.gradeLog'), label: t('سجل الدرجات', 'Grade log'), icon: Icons.history_rounded, onTap: onGradeLog),
        ],
      ),
      children: [content],
    );
  }
}

/// The actions rail beside the results on a desktop.
const _railWidth = 340.0;

String _policyShort(String p) => switch (p) {
      'after_submit' => t('تظهر بعد التسليم', 'Shown after submitting'),
      'hidden' => t('مخفية', 'Hidden'),
      _ => t('غير منشورة', 'Not published'),
    };
