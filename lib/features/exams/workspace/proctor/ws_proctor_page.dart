// The proctor report (exams redesign P4, T12): who needs a decision → alerts → everyone, each card with its evidence and
// the four decisions, a round switch and the export. Alerts never lower a mark by themselves.
//
//   openWsProctorReport(context, examId: 7, ws: ws)          from the workspace (its facts, guards and sheets)
//   openWsProctorReport(context, examId: 7, examTitle: '…')  from a notice / the lock e-mail: the page reads the exam itself
//   showProctorAttempt(context, attemptId:, name:)           one attempt's whole record (ProctorReportBody)
//
// The models, the photos and the attempt's record are proctor_report.dart / proctor_api.dart / proctor_report_parts.dart.
// The page's body from plain values is `WsProctorView` (ws_proctor_view.dart).
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report_parts.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/attempt_actions.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_view.dart';
import 'package:flutter_education_app/features/exams/workspace/tabs/students/live_board.dart' show kExamBoardEventKind;
import 'package:flutter_education_app/features/exams/workspace/ws_guards.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_tab.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

Future<void> openWsProctorReport(BuildContext context, {required int examId, ExamWsContext? ws, String examTitle = ''}) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WsProctorPage(examId: examId, ws: ws, examTitle: examTitle)));

class WsProctorPage extends StatefulWidget {
  const WsProctorPage({super.key, required this.examId, this.ws, this.examTitle = '', this.api, this.loadNames});
  final int examId;

  /// The workspace it was opened from; null = opened on its own (no settings / withdraw links).
  final ExamWsContext? ws;
  final String examTitle;
  final ProctorApi? api;

  /// Tests: fills the names (default `loadExamStudentNames`).
  final Future<void> Function(int examId, Set<int> ids, Map<int, String> names)? loadNames;

  @override
  State<WsProctorPage> createState() => _WsProctorPageState();
}

class _WsProctorPageState extends State<WsProctorPage> {
  late final ProctorApi _api = widget.api ?? ProctorApi();
  late ExamWsFacts? _facts = widget.ws?.facts;
  EventOrPoll? _watch;
  final Map<int, String> _names = {};
  final Map<int, ProctorReport> _reports = {};
  final Set<int> _asked = {};
  List<ProctorAttemptItem>? _items;
  String? _error;
  ProctorGroup? _group;

  /// Null = the current round; 0 = every round.
  int? _round;

  @override
  void initState() {
    super.initState();
    _load();
    // read the exam itself: its state and settings may have changed since the workspace read its list row
    _loadExam();
  }

  @override
  void dispose() {
    _watch?.dispose();
    super.dispose();
  }

  Future<void> _loadExam() async {
    final r = await ExamAuthoringApi().exam(widget.examId);
    if (mounted && r.ok) setState(() => _facts = ExamWsFacts.fromJson({...?widget.ws?.facts.exam.raw, ...r.map}));
  }

  Future<void> _load() async {
    final r = await _api.proctoringAttempts(widget.examId);
    if (!mounted) return;
    if (!r.ok) {
      if (_items == null) setState(() => _error = wsErrorText(r));
      return;
    }
    final items = parseProctorAttempts(r.map);
    setState(() {
      _items = items;
      _error = null;
    });
    // only a page whose students may still be in the exam follows the events
    if (_watch == null && items.any(proctorOpenAttempt)) {
      _watch = EventOrPoll(
        poll: _load,
        every: const Duration(seconds: 30),
        fallbackEvery: const Duration(seconds: 90),
        match: (e) => e.kind == kExamBoardEventKind && (e.examId ?? int.tryParse(e.id ?? '')) == widget.examId,
      )..start();
    }
    await (widget.loadNames ?? loadExamStudentNames)(widget.examId, {for (final i in items) i.studentId}, _names);
    if (mounted) setState(() {});
  }

  /// The timeline behind a card's chips, once per attempt; until it is here the card shows its counts.
  void _need(ProctorAttemptItem i) {
    if (i.eventCount == 0 || !_asked.add(i.attemptId)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final r = await _api.report(i.attemptId);
      if (mounted && r.ok) setState(() => _reports[i.attemptId] = ProctorReport.fromJson(r.map));
    });
  }

  Guard get _guard => _facts == null ? const Guard.ok() : ExamWsGuards(_facts!).canUnlockRetry();
  bool get _readOnly => !(_facts?.exam.canManage ?? true);
  String _name(int id) => proctorStudentName(_names, id);

  Future<void> _changed(int attemptId) async {
    _asked.remove(attemptId);
    await _load();
  }

  Future<void> _act(ProctorAttemptItem i, AttemptAction a) async {
    if (await runAttemptAction(context, a, attemptId: i.attemptId, name: _name(i.studentId), api: _api) && mounted) {
      await _changed(i.attemptId);
    }
  }

  Future<void> _open(ProctorAttemptItem i) async {
    await showProctorAttempt(context, attemptId: i.attemptId, name: _name(i.studentId), guard: _guard, readOnly: _readOnly, api: _api);
    if (mounted) await _changed(i.attemptId);
  }

  Future<void> _sheet(WsSheet s) async {
    await widget.ws!.openSheet(s);
    if (mounted) await _loadExam();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items ?? const <ProctorAttemptItem>[];
    final rounds = proctorRoundsOf(items);
    final f = _facts;
    final current = proctorCurrentRound(items, f?.round);
    final shown = _round == 0 ? items : filterProctorRound(items, _round ?? current);
    final title = f?.title ?? widget.examTitle;
    final proctoring = asMap(asMap(f?.exam.raw['settings'])['proctoring']);
    final options = f == null ? null : ProctorOptions.fromJson(proctoring);
    final linked = widget.ws != null && !_readOnly;
    return BasePage(
      child: SafeArea(
        child: AppRefresh(
          onRefresh: _load,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
            child: AppWidthBox(
              width: AppWidth.content,
              child: WsProctorView(
                examTitle: title,
                stage: f == null ? null : examStageOf(f),
                options: options,
                phoneAllowed: options != null && proctorPhoneAllowed(proctoring, options),
                items: _items == null ? null : shown,
                error: _error,
                names: _names,
                reports: _reports,
                needReport: _need,
                group: _group ?? proctorFirstGroup(shown),
                onGroup: (g) => setState(() => _group = g),
                // the exam's own round is offered even before anyone sat it
                rounds: {...rounds, current}.toList()..sort(),
                currentRound: current,
                round: _round,
                onRound: (r) => setState(() {
                  _round = r;
                  _group = null;
                }),
                guard: _guard,
                readOnly: _readOnly,
                onAction: _act,
                onOpen: _open,
                onRetryLoad: _load,
                onBack: () => Navigator.of(context).maybePop(),
                onExport: shown.isEmpty
                    ? null
                    : () => showAppExportSheet(context, proctorExport(shown, _name, examTitle: title, rounds: rounds.length > 1)),
                onSettings: linked ? () => _sheet(WsSheet.settings) : null,
                onWithdraw: linked ? () => _sheet(WsSheet.withdrawKey) : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────── one attempt's record ───────────────────────────────

/// The whole record of one attempt (timeline, photos, the settings it started under) in a side panel / bottom sheet.
Future<void> showProctorAttempt(BuildContext context,
        {required int attemptId, required String name, Guard guard = const Guard.ok(), bool readOnly = false, ProctorApi? api}) =>
    showAppSheet<void>(context, mode: AppSheetMode.side,
        (_) => _AttemptRecord(attemptId: attemptId, name: name, guard: guard, readOnly: readOnly, api: api ?? ProctorApi()));

class _AttemptRecord extends StatefulWidget {
  const _AttemptRecord({required this.attemptId, required this.name, required this.guard, required this.readOnly, required this.api});
  final int attemptId;
  final String name;
  final Guard guard;
  final bool readOnly;
  final ProctorApi api;

  @override
  State<_AttemptRecord> createState() => _AttemptRecordState();
}

class _AttemptRecordState extends State<_AttemptRecord> {
  ProctorReport? _report;
  String? _error;

  /// The photos by evidence name: a future while it loads, then the bytes (null = failed or purged).
  final Map<String, Future<Uint8List?>> _photos = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.api.report(widget.attemptId);
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : wsErrorText(r);
      if (r.ok) _report = ProctorReport.fromJson(r.map);
    });
  }

  Future<void> _act(AttemptAction a) async {
    if (await runAttemptAction(context, a, attemptId: widget.attemptId, name: widget.name, api: widget.api) && mounted) await _load();
  }

  Widget _photoOf(ProctorTimelineRow row) => FutureBuilder<Uint8List?>(
        future: _photos[row.evidenceName!] ??=
            widget.api.evidencePhoto(widget.attemptId, row.evidenceName!).then<Uint8List?>((b) => b, onError: (_) => null),
        builder: (_, s) => ProctorPhotoThumb(bytes: s.data, loading: s.connectionState != ConnectionState.done),
      );

  @override
  Widget build(BuildContext context) {
    final r = _report;
    final can = widget.guard.allowed && !widget.readOnly;
    return AppSheetContent(title: xw('xw_p4_proctor_of'), subtitle: widget.name, icon: Icons.verified_user_outlined, children: [
      if (r != null)
        ProctorReportBody(
          report: r,
          studentName: widget.name,
          onUnlock: can ? () => _act(AttemptAction.unlock) : null,
          onRetry: can ? () => _act(AttemptAction.retry) : null,
          photo: _photoOf,
        )
      else if (_error != null)
        AppErrorState(message: _error, onRetry: _load)
      else
        const AppListSkeleton(items: 4, padding: EdgeInsets.zero),
    ]);
  }
}
