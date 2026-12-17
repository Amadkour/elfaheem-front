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
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi;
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
import 'package:flutter_education_app/features/exams/exam_links.dart' show loadExamLinks;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show ResultCourseFilter;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show openProctorReport;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import '../tea_sections.dart';

Future<void> openExamGetResult(BuildContext context, {required int examId, required String title, int? courseId}) async {
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamGetResultScreen(examId: examId, title: title, courseId: courseId)));
}

class ExamGetResultScreen extends StatelessWidget {
  const ExamGetResultScreen({super.key, required this.examId, required this.title, this.courseId, this.api});
  final int examId;
  final String title;
  final int? courseId;
  final ResultsHubApi? api;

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
    final results = await Future.wait<EngineResult>([_api.exam(id), _api.attempts(id, courseId: _courseFilter), _api.omrResults(id), _api.degrees(id), _api.analytics(id)]);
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
    final board = ResultsBoard.fromSources(
      exam: ex.map,
      attempts: attempts.ok ? attempts.map : null,
      omr: omr.ok ? omr.map : null,
      degrees: degrees.ok ? degrees.map : null,
      analytics: analytics.ok ? analytics.map : null,
      names: _names,
      hubServer: !degrees.unavailable,
    );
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
    final b = _board;
    if (b == null) return;
    final wrote = await showResultDataLabSheet(context, board: b, columns: _columns, api: _api);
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
    showAppSheet<void>(context, mode: AppSheetMode.side, (_) => AttemptAnswersSheet(attemptId: e.attemptId!, title: e.name, api: _authoring, examId: widget.page.examId, examTitle: widget.page.title, keySent: _board?.keyRelease.all == true || e.keySent, keyWaiting: e.keyWaiting, canSendKey: e.graded && !AppConfig.disableList.contains('exam.answer_key_send'))).then((_) {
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

  void _export() {
    final b = _board;
    if (b != null) showAppExportSheet(context, bilingualExport(() => examHubResultsExport(b)));
  }

  /// Export's Design step, before any file is written: the shared export page, or the older flow when `export.layout_v3` is off.
  Future<void> _openStudio() async {
    final b = _board;
    if (b == null) return;
    final export = bilingualExport(() => examHubResultsExport(b));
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

  @override
  Widget build(BuildContext context) {
    final b = _board;
    return T2Scope(
      child: BasePage(
      key: const ValueKey('exam.hub.result'),
      appBar: AppHeader(
        title: t('النتائج', 'Results'),
        actions: [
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
                onPressed: () => openProctorReport(context, examId: widget.page.examId, examTitle: widget.page.title),
                icon: const Icon(Icons.shield_outlined),
                label: Text(t('تقرير المراقبة', 'Proctoring report'), maxLines: 1, overflow: TextOverflow.ellipsis)),
          AppRefreshAction(onRefresh: () => _load()),
        ],
      ),
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= Breakpoints.desktop;
        final cb = b == null ? null : _callbacks(b);
        return AppRefresh(
          onRefresh: () => _load(),
          child: ResultPage(
            title: widget.page.title,
            board: b,
            onExport: cb?.onExport,
            onGradeLog: cb?.onGradeLog,
            content: AnimatedSwitcher(
              duration: AppMotion.of(context).base,
              child: b == null
                  ? _waiting()
                  : ResultBoardView(key: const ValueKey('result.board'), board: b, wide: wide, callbacks: cb!, students: _students, parents: _parents, busy: _busy, columnLabel: _columnLabel(b), error: _error, appeals: _appeals, courses: _courses, courseFilter: _courseFilter, onCourseFilter: _filterCourse, keyBusy: _keyBusy, keyMailFailed: _keyMailFailed),
            ),
          ),
        );
      }),
      ),
    );
  }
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
    final sent = b.published || b.parentsTold || columnLabel != null;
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
      ResultPublishPanel(board: b, students: b.published || students, parents: parents, onParents: cb.onParents, onPublish: cb.onPublish, busy: busy),
      if (open) ...[
        gap,
        ResultStillOpenCard(students: s.openStudents, scanItems: s.openScanItems, appeals: appeals, keyChecks: b.keyChecks, onScans: cb.onScans, onAnswers: cb.onAnswers, onAppeals: cb.onAppeals, onFixKey: cb.onFixKey),
      ],
      if (_showKey) ...[
        gap,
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
      ],
      gap,
      ResultToolsCard(lab: _lab, column: columnLabel, onDataLab: cb.onDataLab, onImport: cb.onImport, onAttempts: cb.onAttempts, onStudio: cb.onStudio,
          onUnpublish: b.published && b.publishable && !b.onlyImported && cb.onStudents != null && !busy ? () => cb.onStudents!(false) : null, enabled: !s.empty),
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
