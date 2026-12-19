// The التصحيح tab (exams redesign P5, DESIGN.md T06 / T13): the queue by question, the open answer beside the model
// answer, appeals in the same queue, the other ways to enter grades, the grading policy. A paper exam (`ws.paperMode`)
// puts its scans first. It replaces the layout of `exam_review_screen.dart` and keeps its logic: the same calls, the
// mark editor, the answer memory, the appeal decision, the OMR review.
//
//   GradingTab()                        the tab body; `nowCard` is the now card P3's frame draws above the tabs. Both
//                                       read ONE `GradingStore` (held while either is on screen), so nothing loads twice
//   showGradeWaysSheet(context, ws)     WsSheet.gradeOtherWays («طرق أخرى لإدخال الدرجات» from anywhere else)
//   openGradingScan(context, ws)        WsSheet.scan («صوّر الأوراق»): the exam's correction flow (camera or a PDF)
//
// The body does not scroll by itself: the page scrolls header, now card and tab together (the mockup), and «راجِع»
// brings the answer into view in whatever scroll view is above it.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_tokens.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_autograde_widgets.dart' show AnswerMemorySheet, ScanCropView;
import 'package:flutter_education_app/features/exams/exam_grade_log_screen.dart' show ExamGradeLogScreen;
import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal, appealCodeText;
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show AppealDecisionSheet, ExamAppealsScreen;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show ExamReviewScreen, GradingPolicySheet, MarkEditor, approvedProposalsText;
import 'package:flutter_education_app/features/exams/exam_scan_review.dart' show ExamScansScreen;
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry.dart';
import 'package:flutter_education_app/features/exams/hub/correct/exam_correct_flow.dart' show openExamCorrection;
import 'package:flutter_education_app/features/exams/hub/grade/essay_run_entry.dart' show openEssayRun;
import 'package:flutter_education_app/features/exams/hub/grade/essay_run_screen.dart' show openEssayRunScreen;
import 'package:flutter_education_app/features/exams/hub/hub_degrees_import_sheet.dart' show openHubDegreesImport;
import 'package:flutter_education_app/features/exams/hub/revision/exam_revision_flow.dart' show openExamRevision;
import 'package:flutter_education_app/features/exams/offline/offline_exam_teacher.dart' show OfflineExamPanel;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrReviewItem;
import 'package:flutter_education_app/features/exams/paper/scan/omr_routes.dart' show openOmrReview;
import 'package:flutter_education_app/features/exams/paper/scan/omr_upload_screen.dart' show OmrScanProgressScreen;
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/grading/grading_store.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_kit.dart' show ExamNowCard;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';

/// From this width the side cards sit beside the queue.
const double _kAsideFrom = 900;
const double _kAside = 330;

class GradingTab extends WsTabBody {
  const GradingTab();

  @override
  WsTab get tab => WsTab.grading;

  @override
  int? badge(ExamWsContext ws) => ws.facts.openAnswers > 0 ? ws.facts.openAnswers : null;

  @override
  Widget build(BuildContext context, ExamWsContext ws) => GradingTabView(ws: ws);

  @override
  Widget? nowCard(BuildContext context, ExamWsContext ws) => GradingNowCard(ws: ws);
}

GradingStore _hold(ExamWsContext ws) => GradingStore.hold(ws.examId, paper: ws.paperMode, sections: ws.facts.exam.raw['sections'])..ensure();

// ─────────────────────────────── the now card ───────────────────────────────

/// The now card of the grading stage. Until the queue is read it says what the exam's own row knows.
class GradingNowCard extends StatefulWidget {
  const GradingNowCard({super.key, required this.ws});
  final ExamWsContext ws;

  @override
  State<GradingNowCard> createState() => _GradingNowCardState();
}

class _GradingNowCardState extends State<GradingNowCard> {
  late final GradingStore _store = _hold(widget.ws);

  @override
  void dispose() {
    _store.release();
    super.dispose();
  }

  void _step(GradingStep s) {
    final ws = widget.ws;
    switch (s) {
      case GradingStep.reviewAnswers || GradingStep.appeals:
        ws.openTab?.call(WsTab.grading);
        _store.openFirst();
      case GradingStep.reviewScans:
        ws.openTab?.call(WsTab.grading);
        unawaited(openGradingReadings(context, ws, _store));
      case GradingStep.scanPapers:
        unawaited(ws.openSheet(WsSheet.scan));
      case GradingStep.results:
        ws.openTab?.call(WsTab.results);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _store,
        builder: (context, _) => _store.ready
            ? GradingNowCardView(now: _store.now, onStep: _step)
            : ExamNowCard(title: examNowText(widget.ws.facts, now: widget.ws.now), icon: Icons.edit_outlined),
      );
}

// ─────────────────────────────── the flows other places open ───────────────────────────────

/// «صوّر الأوراق» (WsSheet.scan): the exam's correction flow, or its written run.
Future<void> openGradingScan(BuildContext context, ExamWsContext ws) {
  final e = ws.facts.exam;
  if (e.grading?.run == 'essay') return openEssayRunScreen(context, examId: e.id);
  return openExamCorrection(context, examId: e.id, title: e.displayTitle, courseId: e.courseId);
}

/// One of «طرق أخرى لإدخال الدرجات».
Future<void> openGradeWay(BuildContext context, ExamWsContext ws, GradeWay way) async {
  final e = ws.facts.exam;
  switch (way) {
    case GradeWay.camera:
      await openGradeCam(context, GcEntryMode.entry);
    case GradeWay.sheets:
      // an online exam has no bubble sheet of its own: its scanned pages are matched to the students there
      if (ws.paperMode) {
        await openExamCorrection(context, examId: e.id, title: e.displayTitle, courseId: e.courseId);
      } else {
        await _push(context, ExamScansScreen(examId: e.id, examTitle: e.displayTitle));
      }
    case GradeWay.written:
      if (e.grading?.run == 'essay') {
        await openEssayRunScreen(context, examId: e.id);
      } else if (e.courseId != null) {
        await openEssayRun(context, courseId: e.courseId!, courseTitle: e.displayTitle, orgId: e.orgId);
      }
    case GradeWay.excel:
      if (!await openHubDegreesImport(context, examId: e.id, title: e.displayTitle)) return;
    case GradeWay.recheck:
      await openExamRevision(context, examId: e.id, courseId: e.courseId, orgId: e.orgId, title: e.displayTitle);
  }
  await ws.refresh();
}

/// WsSheet.gradeOtherWays.
Future<void> showGradeWaysSheet(BuildContext context, ExamWsContext ws) async {
  final way = await showAppSheet<GradeWay>(
      context,
      (ctx) => AppSheetContent(icon: Icons.input_rounded, title: xw('xw_p5_ways_title'), children: [
            GradingWaysCard(card: false, ways: gradeWays(ws.facts), onWay: (w) => Navigator.pop(ctx, w)),
          ]));
  if (way != null && context.mounted) await openGradeWay(context, ws, way);
}

/// The paper readings, sheet by sheet: the OMR review page (on [item] when it is one student's answer).
Future<void> openGradingReadings(BuildContext context, ExamWsContext ws, GradingStore store, {OmrReviewItem? item}) async {
  // nothing but refused photos: there is no reading to open, the batch is where they are taken again
  if (item == null && store.scans.items.isEmpty) return _openRetakes(context, ws, store);
  final a = item?.attemptId, q = item?.questionId;
  await openOmrReview(context, ws.examId, focus: a == null || q == null ? null : (attemptId: a, questionId: q, code: item!.studentCode));
  await store.load();
  await ws.refresh();
}

Future<void> _openRetakes(BuildContext context, ExamWsContext ws, GradingStore store) async {
  final b = store.scans.retakeBatch;
  if (b != null) {
    await _push(context, OmrScanProgressScreen(examId: ws.examId, examTitle: ws.facts.title, batchId: b.batchId, camera: b.kind == 'camera'));
  } else if (store.scans.items.isNotEmpty) {
    await openOmrReview(context, ws.examId);
  } else {
    await _push(context, ExamScansScreen(examId: ws.examId, examTitle: ws.facts.title));
  }
  await store.load();
  await ws.refresh();
}

Future<void> _push(BuildContext context, Widget page) => Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => page));

// ─────────────────────────────── the body ───────────────────────────────

class GradingTabView extends StatefulWidget {
  const GradingTabView({super.key, required this.ws});
  final ExamWsContext ws;

  @override
  State<GradingTabView> createState() => _GradingTabViewState();
}

class _GradingTabViewState extends State<GradingTabView> {
  late final GradingStore _store = _hold(widget.ws);
  final _pane = GlobalKey();
  late int _shown = _store.showPane;
  int? _marking, _approving;
  EventOrPoll? _watch;

  ExamWsContext get _ws => widget.ws;

  @override
  void initState() {
    super.initState();
    _store.addListener(_changed);
  }

  @override
  void didUpdateWidget(GradingTabView old) {
    super.didUpdateWidget(old);
    // the page read the exam again and something came in meanwhile (a late submission, another teacher's marks)
    final now = _ws.facts;
    if (_store.ready && (now.openAnswers != old.ws.facts.openAnswers || now.submitted != old.ws.facts.submitted) && now.openAnswers != _store.totals.waiting + _store.scans.waiting) {
      _store.load();
    }
  }

  @override
  void dispose() {
    _watch?.dispose();
    _store.removeListener(_changed);
    _store.release();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    if (_store.moving) {
      _watch ??= EventOrPoll(
        poll: _store.load,
        every: const Duration(seconds: 15),
        fallbackEvery: const Duration(seconds: 45),
        match: (e) => const {'omr_review', 'omr_batch', 'grading'}.contains(e.kind) && '${e.data['exam_id'] ?? _ws.examId}' == '${_ws.examId}',
      )..start();
    } else {
      _watch?.dispose();
      _watch = null;
    }
    if (_store.showPane != _shown) {
      _shown = _store.showPane;
      WidgetsBinding.instance.addPostFrameCallback((_) => _reveal());
    }
  }

  void _reveal() {
    final at = _pane.currentContext;
    if (!mounted || at == null || Scrollable.maybeOf(at) == null) return;
    Scrollable.ensureVisible(at, duration: AppMotion.of(context).slow, curve: AppMotion.emphasized, alignment: .08);
  }

  // ── marking ──

  String _who(ReviewItem it) => _store.who(it.studentId, it.studentLabel);
  String _whoAppeals(Appeal a) => _store.who(a.studentId, a.studentCode);

  Future<String?> _mark(ReviewItem it, {double? score, Map<String, double>? criteria, String? comment, bool accept = false}) async {
    setState(() => _marking = it.answerId);
    final why = await _store.mark(it, score: score, criteria: criteria, comment: comment, accept: accept);
    if (!mounted) return why;
    setState(() => _marking = null);
    if (why != null) {
      showAppNotice(why, error: true);
      return why;
    }
    showAppNotice(xw('xw_p5_saved'));
    // the header follows once a question is finished, not after every single mark
    final left = _store.groups.where((g) => g.questionId == it.questionId).firstOrNull;
    if (left == null || left.open.isEmpty) unawaited(_ws.refresh());
    return null;
  }

  Future<void> _edit(ReviewItem it, String note) => showAppSheet<bool>(
      context,
      mode: AppSheetMode.side,
      (_) => MarkEditor(
          item: it,
          onSave: ({score, criteria, comment}) async =>
              await _mark(it, score: score, criteria: criteria, comment: (comment ?? '').trim().isEmpty ? note : comment) == null));

  Future<void> _approve(AnswerGroup g) async {
    final ids = g.confident(_store.threshold);
    final ok = await appConfirm(context,
        message: xwCount(ids.length, 'xw_p5_bulk_ask').replaceAll('{pct}', appNumber((_store.threshold * 100).round())), confirmLabel: xw('xw_p5_bulk_do'));
    if (!ok || !mounted) return;
    setState(() => _approving = g.questionId);
    final (n, why) = await _store.approve(ids);
    if (!mounted) return;
    setState(() => _approving = null);
    if (why != null) return showAppNotice(why, error: true);
    showAppNotice(approvedProposalsText(n));
    await _ws.refresh();
  }

  // ── appeals ──

  Future<void> _claim(Appeal a) async {
    final r = await _store.insightsApi.claim(a.id);
    if (!r.ok) showAppNotice(appealCodeText(r.code, r.message), error: true);
    await _store.load();
  }

  Future<void> _decide(Appeal a) async {
    final done = await showAppSheet<bool>(
        context,
        (_) => AppealDecisionSheet(
              appeal: a,
              points: a.max ?? _store.queue?.items.where((i) => i.questionId == a.questionId).firstOrNull?.points,
              onSave: ({required bool accept, double? score, required String note}) async {
                final r = await _store.insightsApi.decide(a.id, accept: accept, score: score, note: note);
                return r.ok ? null : appealCodeText(r.code, r.message);
              },
            ));
    if (done != true) return;
    await _store.load();
    await _ws.refresh();
  }

  Future<void> _photo(Appeal a) async {
    try {
      final bytes = await _store.insightsApi.getAppealPhoto(a.id);
      if (!mounted) return;
      await showAppSheet<void>(
          context,
          (_) => AppSheetContent(title: t('الصورة المرفقة', 'The attached photo'), children: [
                ClipRRect(borderRadius: AppRadius.controlAll, child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain))),
              ]));
    } catch (e) {
      final x = ApiException.from(e);
      showAppNotice(appealCodeText(x.code, x.message), error: true);
    }
  }

  // ── what opens elsewhere ──

  Future<void> _open(Widget page) async {
    await _push(context, page);
    await _store.load();
    await _ws.refresh();
  }

  Future<void> _memory([ReviewItem? it]) async {
    final qs = it == null ? await _store.allWrittenQuestions() : {it.questionId: it.prompt, ..._store.writtenQuestions};
    if (!mounted) return;
    if (qs.isEmpty) return showAppNotice(xw('xw_p5_no_open_questions'));
    await showAppSheet<void>(context, (_) => AnswerMemorySheet(questions: qs, initial: it?.questionId));
  }

  Future<void> _policyMore() async {
    final changed = await showAppSheet<bool>(context, (_) => GradingPolicySheet(examId: _ws.examId, policy: _store.policy, api: _store.reviewApi));
    if (changed == true) await _store.load();
  }

  Future<void> _switch(String key, bool value) async {
    final why = await _store.setPolicy(key, value);
    if (why != null) return showAppNotice(why, error: true);
    // what may be approved at once depends on it
    await _store.load();
  }

  /// Scanned pages already fetched: one read per page however many answers it holds.
  final Map<int, Future<(Uint8List?, ScanPageInfo?)>> _pages = {};

  Widget? _crop(ReviewItem it) {
    final pid = it.scanPageId;
    if (pid == null || !(it.fromScan || it.fromPaperReader)) return null;
    final page = _pages.putIfAbsent(pid, () async {
      final image = _store.reviewApi.scanImage(pid);
      final info = await _store.reviewApi.scan(pid);
      return (await image, info.ok ? ScanPageInfo.fromJson(info.map) : null);
    });
    return FutureBuilder<(Uint8List?, ScanPageInfo?)>(
      key: ValueKey('xw.grading.crop.$pid.${it.questionId}'),
      future: page,
      builder: (_, s) => ScanCropView(
        bytes: s.data?.$1,
        box: (s.data?.$2?.regions ?? const <OcrRegion>[]).where((r) => r.questionId == it.questionId).map((r) => r.box).firstOrNull,
        loading: s.connectionState != ConnectionState.done,
        onTap: () => _open(ExamScansScreen(examId: _ws.examId, examTitle: _ws.facts.title, openPageId: pid)),
      ),
    );
  }

  Widget? _paneOf() {
    final s = _store;
    final appeals = s.pickedAppeals;
    if (appeals != null) {
      return GradingAppealsPane(
          group: appeals, who: _whoAppeals, onClaim: _claim, onDecide: _decide, onPhoto: _photo, onStudent: (a) => _ws.openStudent(a.attemptId));
    }
    final g = s.pickedGroup, p = s.pick;
    if (g == null || p is! PickAnswer) return null;
    final i = g.items.indexWhere((x) => x.answerId == p.answerId);
    if (i < 0) return null;
    final it = g.items[i];
    return GradingAnswerPane(
      item: it,
      name: _who(it),
      threshold: s.threshold,
      place: g.place,
      index: i + 1,
      count: g.items.length,
      info: s.info[it.attemptId] ?? '',
      crop: _crop(it),
      busy: _marking != null,
      onAccept: (note) => _mark(it, accept: true, comment: note),
      onEdit: (note) => _edit(it, note),
      onPrevious: s.hasPrevious ? () => s.step(-1) : null,
      onNext: s.hasNext ? () => s.step(1) : null,
      onPage: it.fromScan && it.scanPageId != null
          ? () => _open(ExamScansScreen(examId: _ws.examId, examTitle: _ws.facts.title, openPageId: it.scanPageId))
          : null,
      onPaperReview: it.fromPaperReader
          ? () async {
              await openOmrReview(context, _ws.examId,
                  focus: (attemptId: it.attemptId, questionId: it.questionId, code: it.studentId == null ? it.studentLabel : null));
              await s.load();
              await _ws.refresh();
            }
          : null,
      onMemory: it.auto == null ? null : () => _memory(it),
      onStudent: () => _ws.openStudent(it.attemptId),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: _store, builder: _body);

  Widget _body(BuildContext context, Widget? _) {
    final s = _store;
    final ws = _ws;
    final wide = MediaQuery.sizeOf(context).width >= kWsPhoneGap;
    final gap = SizedBox(height: wide ? AppSpace.md : AppSpace.sm);
    final ways = gradeWays(ws.facts);
    final waysCard = ways.isEmpty ? null : GradingWaysCard(ways: ways, onWay: (w) async {
      await openGradeWay(context, ws, w);
      if (mounted) unawaited(s.load());
    });
    if (!s.ready) {
      if (s.unavailable) {
        // the engine is not routed here: today's page stays the way in
        return _split([
          AppCard(
            child: AppEmpty(
              icon: Icons.rate_review_outlined,
              title: xw('xw_tab_grading'),
              actionLabel: xw('xw_p5_open'),
              onAction: () => _open(ExamReviewScreen(examId: ws.examId, examTitle: ws.facts.title)),
            ),
          ),
        ], [?waysCard], gap);
      }
      if (s.error != null) return AppCard(child: AppErrorState(message: s.error, onRetry: s.load));
      return const AppListSkeleton(items: 4, padding: EdgeInsets.zero);
    }
    final totals = s.totals;
    final hint = examTabHint(WsTab.grading, ws.stage);
    final pane = _paneOf();
    final queue = GradingQueueCard(
      groups: s.groups,
      appeals: s.appealGroups,
      threshold: s.threshold,
      doubleMarking: s.doubleMarking,
      showAll: s.state == 'all',
      autoGraded: totals.auto,
      byTeacher: totals.byTeacher,
      pickedQuestion: s.pick?.questionId,
      pickedAppeals: s.pick is PickAppeals,
      who: _whoAppeals,
      onReview: s.openGroup,
      onApprove: _approve,
      busyQuestion: _approving,
      onAppeals: s.openAppealsOf,
      onShowAll: (all) => s.show(all ? 'all' : 'open'),
      onAllAppeals: (s.appeals ?? const []).isEmpty ? null : () => _open(ExamAppealsScreen(examId: ws.examId, examTitle: ws.facts.title)),
    );
    return _split([
      if (s.error != null) AppErrorState(compact: true, message: s.error, onRetry: s.load),
      if (hint != null && totals.all == 0 && !ws.paperMode)
        Text(hint, style: AppType.body(context).copyWith(color: context.colors.textMedium)),
      GradingKpis(auto: totals.auto, waiting: totals.waiting + (ws.paperMode ? s.scans.waiting : 0), appeals: s.appeals == null ? null : s.openAppeals),
      if (ws.paperMode)
        GradingScansCard(
          scans: s.scans,
          onReadings: () => openGradingReadings(context, ws, s),
          onItem: (i) => openGradingReadings(context, ws, s, item: i),
          onUnmatched: () => s.scans.identifiers.isNotEmpty
              ? openGradingReadings(context, ws, s, item: s.scans.identifiers.first)
              : _open(ExamScansScreen(examId: ws.examId, examTitle: ws.facts.title)),
          onRetakes: () => _openRetakes(context, ws, s),
          onScan: () => ws.openSheet(WsSheet.scan),
        ),
      // a paper exam nobody scanned has nothing to say about answers yet
      if (!ws.paperMode || s.scans.any || totals.all > 0) queue,
      if (pane != null) KeyedSubtree(key: _pane, child: pane),
    ], [
      ?waysCard,
      GradingPolicyCard(
        policy: s.policy,
        highStakes: ws.facts.exam.raw['high_stakes'] == true,
        onSwitch: ws.facts.exam.canManage ? _switch : null,
        onMore: ws.facts.exam.canManage ? _policyMore : null,
        onMemory: _memory,
        onLog: () => _push(context, ExamGradeLogScreen(examId: ws.examId, examTitle: ws.facts.title, attemptNames: {for (final r in s.sitters) r.attemptId: s.who(r.studentId, null)})),
        onOffline: ws.paperMode ? null : () => _open(OfflineExamPanel(examId: ws.examId, title: ws.facts.title)),
      ),
    ], gap);
  }

  static const double kWsPhoneGap = 600;

  Widget _split(List<Widget> main, List<Widget> aside, Widget gap) {
    Widget column(List<Widget> w) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          for (final (i, x) in w.indexed) ...[if (i > 0) gap, x],
        ]);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < _kAsideFrom || aside.isEmpty) return column([...main, ...aside]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: column(main)),
        const SizedBox(width: AppSpace.lg),
        SizedBox(width: _kAside, child: column(aside)),
      ]);
    });
  }
}
