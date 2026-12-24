// The workspace's Results tab (exams redesign P6, DESIGN T07 + T10): reads the board and the rounds, and runs every
// action of results_view.dart / archive_view.dart. The body does not scroll: the frame (P3) does.
// The now card of this stage is `ResultsNowCard` (sheets/results_actions.dart), drawn by the frame above the tabs.
// Tests: test/ui/exam_ws_results_layout_test.dart.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMapList;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi;
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart' show examPreviewOpener;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_grade_log_screen.dart' show ExamGradeLogScreen;
import 'package:flutter_education_app/features/exams/exam_insights.dart' show ExamInsightsApi;
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show ExamAnalyticsScreen, ExamAppealsScreen;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart' show ExamResultsScreen;
import 'package:flutter_education_app/features/exams/exam_rounds.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart' show ExamGetResultScreen;
import 'package:flutter_education_app/features/exams/hub/result/exam_result_data.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_result_sheets.dart' show showResultDataLabSheet;
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show KeyFixCandidate;
import 'package:flutter_education_app/features/exams/hub/result/key_fix_sheet.dart' show openKeyFix;
import 'package:flutter_education_app/features/exams/hub/result/result_archive.dart' show ArchiveBoardHead, RoundAction, showRenameRoundSheet;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show ResultCourseFilter;
import 'package:flutter_education_app/features/exams/workspace/sheets/key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/workspace/sheets/results_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/archive_view.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_data.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/results/results_view.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_api.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

class ResultsTab extends WsTabBody {
  const ResultsTab({this.api, this.wsApi});
  final ResultsHubApi? api;
  final ExamWsApi? wsApi;

  @override
  WsTab get tab => WsTab.results;

  @override
  Widget build(BuildContext context, ExamWsContext ws) => ResultsTabBody(key: ValueKey('xw.results.${ws.examId}'), ws: ws, api: api, wsApi: wsApi);

  @override
  Widget? nowCard(BuildContext context, ExamWsContext ws) => ResultsNowCard(key: ValueKey('xw.results.now.${ws.examId}'), ws: ws);
}

class ResultsTabBody extends StatefulWidget {
  const ResultsTabBody({super.key, required this.ws, this.api, this.wsApi});
  final ExamWsContext ws;
  final ResultsHubApi? api;
  final ExamWsApi? wsApi;

  @override
  State<ResultsTabBody> createState() => _ResultsTabBodyState();
}

class _ResultsTabBodyState extends State<ResultsTabBody> {
  late final ResultsLoader _loader = ResultsLoader(widget.ws.examId, api: widget.api, ws: widget.wsApi);
  final _search = TextEditingController();

  ResultsSources? _src;
  ResultsBoard? _board;
  ResultsFailure? _error;

  /// The course [_board] was read for: under another filter it is not the answer and is not drawn.
  int? _boardCourse;

  /// Only the newest read may draw (a slower earlier reply is dropped).
  int _seq = 0, _selSeq = 0, _roundsSeq = 0;
  Future<void>? _reading, _selReading;
  List<String>? _absent;
  List<LabColumnChoice> _columns = const [];
  int _appeals = 0;
  int? _course;
  String? _period;
  bool _archive = false;

  RoundsInfo? _rounds;
  String? _roundsError;
  PeriodSelection _sel = const PeriodSelection();
  ResultsSources? _selSrc;
  ResultsBoard? _selBoard;
  ResultPick _pick = ResultPick.last;
  bool _viewing = false, _exporting = false;
  int? _roundBusy;
  AppExportFormat _format = AppExportFormat.xlsx;
  ArchiveColumns _cols = const ArchiveColumns();

  ExamWsContext get ws => widget.ws;
  ResultsHubApi get _api => _loader.api;
  String get _title => ws.facts.title;
  bool _off(String key) => AppConfig.disableList.contains(key);

  @override
  void initState() {
    super.initState();
    ResultsOnScreen.add(ws.examId, _shown);
    final r = ws.round;
    _archive = r != null && r < ws.facts.round;
    _load(exam: _read);
    if (_archive) _loadRounds();
  }

  @override
  void didUpdateWidget(covariant ResultsTabBody old) {
    super.didUpdateWidget(old);
    final a = old.ws.facts, b = ws.facts;
    // the frame re-read the exam and what this tab shows moved
    if (a.resultsVisible != b.resultsVisible || a.key.any != b.key.any || a.key.sentCount != b.key.sentCount || a.round != b.round || a.openAnswers != b.openAnswers) {
      _load(exam: _read);
      if (_rounds != null) _loadRounds();
    }
  }

  @override
  void dispose() {
    ResultsOnScreen.remove(_shown);
    _search.dispose();
    super.dispose();
  }

  /// The exam the frame has read; null while it only holds the list's row.
  Map<String, dynamic>? get _read => ws.facts.exam.raw['sections'] is List ? ws.facts.exam.raw : null;

  /// The table on screen, for the header's export (see [ResultsOnScreen]).
  Future<ResultsBoard?> _shown() async {
    Future<void>? now() => _archive ? (_viewing ? _selReading : null) : _reading;
    for (Future<void>? p; p != now();) {
      p = now();
      await p;
    }
    if (_archive) return _viewing ? _selBoard : null;
    final b = _boardCourse == _course ? _board : null;
    if (b == null && _error != null) throw _error!;
    return b;
  }

  Future<void> _load({Map<String, dynamic>? exam}) => _reading = _readBoard(exam);

  Future<void> _readBoard(Map<String, dynamic>? exam) async {
    final seq = ++_seq, course = _course;
    try {
      final s = await _loader.load(courseId: course, exam: exam);
      if (!mounted || seq != _seq) return;
      setState(() {
        _src = s;
        _board = s.board(period: _period);
        _boardCourse = course;
        _error = null;
      });
      _extras(_board!, seq);
    } on ResultsFailure catch (e) {
      if (mounted && seq == _seq) setState(() => _error = e);
    }
  }

  /// What fills in after the table: who was absent, the Data Lab's columns, the open appeals.
  Future<void> _extras(ResultsBoard b, int seq) async {
    final absent = await _loader.absent();
    if (!mounted || seq != _seq) return;
    if (absent != null) setState(() => _absent = absent);
    if (b.courseId != null && _columns.isEmpty && _lab(b) == LabAccess.ready) {
      final c = await _loader.labColumns(b.courseId!);
      if (mounted) setState(() => _columns = c);
    }
    final r = await ExamInsightsApi().examAppeals(ws.examId);
    if (mounted && r.ok) setState(() => _appeals = asMapList(r.map['items']).length);
  }

  LabAccess _lab(ResultsBoard b) => labAccessOf(hubServer: b.hubServer, disabled: AppConfig.disableList, courseId: b.courseId, anonymous: b.anonymous);

  /// After a change: this tab, and the frame's facts (the now card, the stepper).
  Future<void> _changed() async {
    await _load();
    if (_rounds != null) await _loadRounds();
    await ws.refresh();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _load();
  }

  // ── the current round ──

  void _open(ResultEntry e, List<ResultEntry> order, {ResultsSources? from}) {
    PaperOrder.remember(ws.examId, PaperOrder.fromBoard(order, (from ?? _src)?.siblings ?? const {}));
    ws.openStudent(e.attemptId!);
  }

  Future<void> _sendKey() async {
    await openResultsSheet(context, ws, WsSheet.sendKey, board: _period == null && _course == null ? _board : null, hub: widget.api);
    if (mounted) await _load();
  }

  Future<void> _tellParents() async {
    if (!await appConfirm(context, message: xw('xw_fix_parents_ask'), confirmLabel: xw('xw_p6_tool_parents_go')) || !mounted) return;
    if (await publishResults(context, examId: ws.examId, notifyParents: true, gradedOnly: ws.facts.openAnswers > 0, done: xw('xw_p6_parents_done'), api: _api)) {
      await _changed();
    }
  }

  Future<void> _publishGraded() async {
    await openResultsSheet(context, ws, WsSheet.publishResults, gradedOnly: ws.facts.openAnswers > 0, hub: widget.api);
    if (mounted) await _load();
  }

  /// Marks are ready and nobody sees them, while the now card is busy with another step (grading, a running exam).
  bool _canPublishGraded(ResultsBoard b) =>
      ws.facts.exam.canManage && b.publishable && ws.guards.canPublish(gradedOnly: true).allowed && (ws.stage != ExamStage.results || ws.facts.openAnswers > 0);

  Future<void> _dataLab() async {
    final b = _archive ? _selBoard : _board;
    if (b == null) return;
    if (await showResultDataLabSheet(context, board: b, columns: _columns, api: _api, courses: _loader.courses) && mounted) {
      _columns = const [];
      await _load();
    }
  }

  Future<void> _fixKey(KeyFixCandidate q) async {
    if (await openKeyFix(context, examId: ws.examId, question: q) && mounted) await _changed();
  }

  void _analysis() => _push(ExamAnalyticsScreen(examId: ws.examId, examTitle: _title));

  List<ResultTool> _tools(ResultsBoard b) {
    final key = b.keyRelease.any;
    final sent = b.stats.entries.where((e) => e.keySent).length;
    final lab = _lab(b);
    final label = b.dataLabColumn == null ? null : (_columns.where((c) => c.key == b.dataLabColumn).firstOrNull?.label ?? b.dataLabColumn!);
    return [
      if (_canPublishGraded(b))
        ResultTool(
            id: 'publishGraded',
            icon: Icons.campaign_outlined,
            label: xw('xw_fix_tool_unpublished'),
            action: xw(ws.facts.openAnswers > 0 ? 'xw_fix_publish_graded' : 'xw_act_publish_results'),
            accent: AppAccent.sun,
            onTap: _publishGraded),
      if (ws.facts.keyApplies && b.hasAttempts) ...[
        ResultTool(
            id: 'key',
            icon: Icons.key_rounded,
            label: key ? xwCount(b.keyRelease.all && sent == 0 ? b.visibleOnPublish : sent, 'xw_p6_tool_key_sent') : xw('xw_p6_tool_key'),
            action: xw(key ? 'xw_p6_tool_key_again' : 'xw_p6_tool_key_send'),
            accent: AppAccent.sun,
            onTap: ws.guards.canSendKey().allowed ? _sendKey : () => showAppNotice(ws.guards.canSendKey().reason, error: true)),
        if (key)
          ResultTool(
              id: 'withdraw',
              icon: Icons.key_off_rounded,
              label: xw('xw_p6_tool_withdraw'),
              action: xw('xw_p6_tool_withdraw_go'),
              accent: AppAccent.pink,
              danger: true,
              onTap: () => ws.openSheet(WsSheet.withdrawKey).then((_) => _load())),
      ],
      if (!_off('exam.proctor.report') && !b.isPaper)
        ResultTool(id: 'proctor', icon: Icons.shield_outlined, label: xw('xw_p6_tool_proctor'), action: xw('xw_p6_open'), onTap: () => ws.openSheet(WsSheet.proctorReport)),
      if (lab != LabAccess.hidden && !b.onlyImported)
        ResultTool(
            id: 'lab',
            icon: Icons.table_chart_outlined,
            label: xw('xw_p6_tool_lab'),
            action: switch (lab) {
              LabAccess.ready => label ?? xw('xw_p6_tool_lab_pick'),
              LabAccess.anonymous => xw('xw_p6_tool_lab_anonymous'),
              _ => xw('xw_p6_tool_lab_course'),
            },
            accent: AppAccent.mint,
            onTap: lab == LabAccess.ready ? _dataLab : null),
      if (b.hasAttempts)
        ResultTool(id: 'analysis', icon: Icons.insights_rounded, label: xw('xw_p6_tool_analysis'), action: xw('xw_p6_open'), onTap: _analysis),
      if (_appeals > 0)
        ResultTool(
            id: 'appeals',
            icon: Icons.forum_outlined,
            label: xw('xw_p6_tool_appeals'),
            action: appNumber(_appeals),
            accent: AppAccent.pink,
            onTap: () => _push(ExamAppealsScreen(examId: ws.examId, examTitle: _title))),
      if (examCanReopen(ws.facts, now: ws.now))
        ResultTool(id: 'reopen', icon: Icons.replay_rounded, label: xw('xw_act_reopen'), action: xw('xw_p6_tool_reopen'), accent: AppAccent.sun, onTap: () => ws.openSheet(WsSheet.reopen)),
    ];
  }

  List<ResultTool> _moreTools(ResultsBoard b) => [
        if (b.published && b.publishable && !b.parentsTold && b.hubServer)
          ResultTool(id: 'parents', icon: Icons.family_restroom_rounded, label: xw('xw_p6_tool_parents'), action: xw('xw_p6_tool_parents_go'), accent: AppAccent.mint, onTap: _tellParents),
        if (examPreviewOpener != null && !_off('exam.preview'))
          ResultTool(
              id: 'preview',
              icon: Icons.visibility_outlined,
              label: xw('xw_p6_tool_preview'),
              action: xw('xw_p6_open'),
              onTap: () => examPreviewOpener!(context, examId: ws.examId, title: _title, initialKey: true)),
        ResultTool(
            id: 'attempts',
            icon: Icons.list_alt_rounded,
            label: xw('xw_p6_tool_attempts'),
            action: xw('xw_p6_open'),
            onTap: () => _push(ExamResultsScreen(examId: ws.examId, examTitle: _title, courseId: b.courseId))),
        ResultTool(
            id: 'log',
            icon: Icons.history_rounded,
            label: xw('xw_p6_tool_log'),
            action: xw('xw_p6_open'),
            onTap: () => _push(ExamGradeLogScreen(examId: ws.examId, examTitle: _title))),
        if (b.published && ws.guards.canUnpublish().allowed)
          ResultTool(
              id: 'unpublish',
              icon: Icons.visibility_off_outlined,
              label: xw('xw_p6_tool_published'),
              action: xw('xw_p6_unpublish'),
              accent: AppAccent.pink,
              danger: true,
              onTap: () async {
                if (await unpublishResults(context, examId: ws.examId, api: _api)) await _changed();
              }),
      ];

  // ── the archive ──

  Future<void> _loadRounds() async {
    final seq = ++_roundsSeq;
    final r = await _api.rounds(ws.examId);
    if (!mounted || seq != _roundsSeq) return;
    setState(() {
      if (!r.ok) {
        _roundsError = resultErrorText(r);
        return;
      }
      final first = _rounds == null;
      _rounds = RoundsInfo.fromJson(r.map);
      _roundsError = null;
      final ids = [for (final x in _rounds!.rounds) for (final p in x.periods) p.id];
      _sel = _sel.prune(ids);
      final asked = _rounds!.round(ws.round ?? 0);
      if (first && _sel.isEmpty && asked != null) _sel = _sel.withRound(asked.periods, true);
    });
  }

  void _setArchive(bool on) {
    if (_archive == on) return;
    setState(() {
      _archive = on;
      _viewing = false;
    });
    if (on && _rounds == null) _loadRounds();
  }

  Future<ResultsBoard?> _loadSelected() {
    final read = _readSelected();
    _selReading = read;
    return read;
  }

  Future<ResultsBoard?> _readSelected() async {
    final seq = ++_selSeq;
    try {
      final s = await _loader.loadSelection(_sel, exam: _src?.exam ?? ws.facts.exam.raw, rounds: _rounds, pick: _pick);
      if (!mounted || seq != _selSeq) return null;
      setState(() {
        _selSrc = s;
        _selBoard = s.board();
      });
      return _selBoard;
    } on ResultsFailure catch (e) {
      if (seq == _selSeq) showAppNotice(e.message, error: true);
      return null;
    }
  }

  Future<void> _show() async {
    setState(() {
      _viewing = true;
      _selBoard = null;
    });
    final read = _loadSelected();
    final seq = _selSeq;
    if (await read == null && mounted && seq == _selSeq) setState(() => _viewing = false);
  }

  Future<void> _exportFile({bool studio = false}) async {
    setState(() => _exporting = true);
    final b = await _loadSelected();
    final students = b == null ? null : await loadResultStudentData(b, api: _api, courses: _loader.courses);
    if (b != null && mounted) {
      final x = bilingualExport(() => archiveExport(b, _cols, students: students));
      studio ? await openResultsStudio(context, x) : await exportAppTable(x, _format);
    }
    if (mounted) setState(() => _exporting = false);
  }

  Future<void> _roundAction(ExamRound r, RoundAction a) async {
    if (_roundBusy != null) return;
    final id = ws.examId;
    // the current round's own calls name no round, so the server keeps today's meaning of them
    final no = r.current ? null : r.no;
    Future<void> call(Future<EngineResult> Function() run, String done) async {
      setState(() => _roundBusy = r.no);
      final res = await run();
      if (!mounted) return;
      setState(() => _roundBusy = null);
      showAppNotice(res.ok ? done : resultErrorText(res), error: !res.ok);
      if (res.ok) await _changed();
    }

    switch (a) {
      case RoundAction.rename:
        final name = await showRenameRoundSheet(context, r);
        if (name != null && mounted) await call(() => _api.renameRound(id, r.no, name), xw('xw_p6_arc_renamed'));
      case RoundAction.publish:
        // the students see their marks at once; the parents are not told from here
        final go = await appConfirm(context,
            message: xwFill('xw_fix_publish_round_ask', {'round': r.name, 'n': xwCount(r.students, 'xw_p6_n_students')}), confirmLabel: xw('xw_act_publish_results'));
        if (!go || !mounted) return;
        if (await publishResults(context, examId: id, round: no, done: xwFill('xw_p6_arc_published_done', {'round': r.name}), api: _api, onReview: () => ws.openTab?.call(WsTab.grading))) {
          await _changed();
        }
      case RoundAction.unpublish:
        if (await unpublishResults(context, examId: id, round: no, name: r.name, api: _api)) await _changed();
      case RoundAction.sendKey:
        final g = ws.guards.canSendRoundKey(round: r.no);
        if (!g.allowed && !g.needsConfirm) {
          showAppNotice(g.reason, error: true);
          return;
        }
        final end = await openKeySend(context,
            examId: id, title: _title, round: no, roundLabel: r.name, published: r.published, examClosed: ws.facts.closed || ws.facts.ended(now: ws.now), hub: widget.api);
        if (end == KeySendEnd.sent) await _changed();
        if (end == KeySendEnd.review) ws.openTab?.call(WsTab.grading);
      case RoundAction.withdrawKey:
        final ok = await appConfirm(context, danger: true, message: xwFill('xw_p6_arc_withdraw_ask', {'round': r.name}), confirmLabel: xw('xw_p6_tool_withdraw_go'));
        if (!ok || !mounted) return;
        await call(() => no == null ? _withdrawCurrent(id) : _api.withdrawRoundKey(id, no), xw('xw_p6_arc_withdrawn'));
    }
  }

  Future<EngineResult> _withdrawCurrent(int id) => ExamAnswerKeyApi().withdraw(id, all: true);

  // ── build ──

  @override
  Widget build(BuildContext context) {
    final b = _board;
    final rounds = b?.multiRound == true && !_off(kExamRoundsFeatureKey);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (b != null && (rounds || !b.stats.empty)) ...[_bar(context, rounds), AppSpace.gapMd],
        if (!_archive && _loader.courses.length > 1) ...[
          ResultCourseFilter(
              courses: _loader.courses,
              selectedId: _course,
              onSelect: (id) {
                setState(() {
                  _course = id;
                  _error = null;
                });
                _load();
              }),
          AppSpace.gapSm,
        ],
        if (_archive) _archiveBody() else _current(),
      ]);
  }

  Widget _bar(BuildContext context, bool rounds) => LayoutBuilder(builder: (context, box) {
        final search = _archive && !_viewing
            ? null
            : AppSearchField(
                key: const ValueKey('xw.res.search'), hint: xw('xw_p6_search'), controller: _search, debounce: Duration.zero, onChanged: (_) => setState(() {}));
        final tabs = rounds
            ? AppTabs(
                key: const ValueKey('xw.res.rounds'),
                items: [AppTabItem(xw('xw_p6_round_now')), AppTabItem(xw('xw_p6_archive'), icon: Icons.inventory_2_outlined, count: _rounds?.rounds.length ?? ws.facts.round)],
                index: _archive ? 1 : 0,
                onChanged: (i) => _setArchive(i == 1),
                hug: true,
              )
            : null;
        if (box.maxWidth < AppWidth.phoneMax) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (tabs != null) Align(alignment: AlignmentDirectional.centerStart, child: tabs),
            if (tabs != null && search != null) AppSpace.gapXs,
            ?search,
          ]);
        }
        return Row(children: [
          ?tabs,
          const Spacer(),
          if (search != null) SizedBox(width: AppWidth.control, child: search),
        ]);
      });

  Widget _current() {
    final b = _boardCourse == _course ? _board : null, e = _error;
    if (b == null) {
      if (e == null) return const AppListSkeleton(key: ValueKey('xw.res.loading'), items: 5);
      if (e.unavailable) {
        // an older engine: the page it knows
        return AppEmpty(
            icon: Icons.insights_rounded,
            title: xw('xw_tab_results'),
            message: e.message,
            actionLabel: xw('xw_p6_open'),
            onAction: () => _push(ExamGetResultScreen(examId: ws.examId, title: _title)));
      }
      return AppErrorState(key: const ValueKey('xw.res.error'), message: e.message, onRetry: _load);
    }
    if (e != null) {
      // the newest read failed: what is drawn may be old
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppErrorState(key: const ValueKey('xw.res.stale'), message: e.message, onRetry: _load, compact: true),
        AppSpace.gapSm,
        _table(b),
      ]);
    }
    return _table(b);
  }

  Widget _table(ResultsBoard b) {
    if (b.stats.empty) {
      return AppEmpty(
          key: const ValueKey('xw.res.empty'),
          icon: Icons.insights_rounded,
          title: xw('xw_p6_none'),
          message: xw(b.isPaper ? 'xw_p6_none_paper' : 'xw_p6_none_online'),
          actionLabel: ws.openTab == null ? null : xw('xw_tab_grading'),
          onAction: ws.openTab == null ? null : () => ws.openTab!(WsTab.grading));
    }
    return ResultsView(
      board: b,
      absent: _course == null ? _absent : null,
      query: _search.text,
      tools: _tools(b),
      moreTools: _moreTools(b),
      period: _period,
      onPeriod: (p) => setState(() {
        _period = p;
        _board = _src!.board(period: p);
      }),
      onOpen: _open,
      onFixKey: _fixKey,
      onQuestions: _analysis,
    );
  }

  Widget _archiveBody() {
    if (_viewing) {
      final b = _selBoard;
      if (b == null) return const AppListSkeleton(items: 5);
      final names = [for (final r in b.roundsShown.toList()..sort()) b.roundNameOf(r)].join(xw('xw_p6_list_sep'));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        ArchiveBoardHead(
          line: [xwCount(_sel.ids.length, 'xw_p6_n_periods'), xwCount(b.stats.students, 'xw_p6_n_students'), if (names.isNotEmpty) names].join(' · '),
          repeated: b.repeatedStudents,
          pick: _pick,
          onPick: (p) => setState(() {
            _pick = p;
            _selBoard = _selSrc?.board(pick: p);
          }),
          onBack: () => setState(() => _viewing = false),
          questionsNote: _sel.rounds.length > 1,
        ),
        AppSpace.gapMd,
        if (b.stats.empty)
          AppEmpty(icon: Icons.inbox_outlined, title: xw('xw_p6_no_match'))
        else
          ResultsView(
            board: b,
            query: _search.text,
            onOpen: (e, order) => _open(e, order, from: _selSrc),
            tools: [
              ResultTool(id: 'export', icon: Icons.download_rounded, label: xw('xw_p6_arc_go'), action: xw('xw_act_export'), onTap: () => exportResults(context, b, api: _api, courses: _loader.courses)),
              if (_lab(b) == LabAccess.ready)
                ResultTool(
                    id: 'lab', icon: Icons.table_chart_outlined, label: xw('xw_p6_tool_lab'), action: xw('xw_p6_tool_lab_pick'), accent: AppAccent.mint, onTap: _dataLab),
            ],
          ),
      ]);
    }
    final info = _rounds;
    if (info == null) {
      return _roundsError == null ? const AppListSkeleton(items: 4, withAvatar: false) : AppErrorState(message: _roundsError!, onRetry: _loadRounds);
    }
    return ArchiveView(
      info: info,
      selection: _sel,
      onSelection: (s) => setState(() => _sel = s),
      onAction: ws.facts.exam.canManage ? _roundAction : null,
      onShow: _show,
      busyRound: _roundBusy,
      keyOn: !_off(kExamKeySendFeatureKey),
      export: ArchiveExport(
        format: _format,
        columns: _cols,
        hasQuestions: _board?.stats.entries.any((e) => e.questions.isNotEmpty) ?? true,
        hasInfo: _board?.infoColumns.isNotEmpty ?? true,
        busy: _exporting,
        onFormat: (f) => setState(() => _format = f),
        onColumns: (c) => setState(() => _cols = c),
        onExport: _exportFile,
        onStudio: _off(kResultsStudioKey) ? null : () => _exportFile(studio: true),
      ),
    );
  }
}
