// The teacher's proctoring report (PROCTOR_PLAN B9): the exam's supervised attempts, riskiest first, and one attempt's
// timeline with Unlock and Allow another attempt (each needs a reason). A row's evidence photo is fetched as bytes through
// the authenticated `GET /attempts/{aid}/evidence/{name}` (ApiClient, never a public URL), once per name per screen,
// and drawn by `ProctorPhotoThumb`. Only the exam's managers reach the engine's routes; the student never sees this.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show authoringError;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/hub/tea_sections.dart' show TeaBanner, TeaPage;
import 'package:flutter_education_app/features/exams/proctor/proctor_api.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_report_parts.dart';
import 'package:flutter_education_app/features/exams/workspace/proctor/ws_proctor_page.dart' show openWsProctorReport;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;

/// Opens the report list of an exam.
/// [currentRound]: the exam's round now (D-2809), so the list starts on it; null = the newest round the rows hold.
Future<void> openProctorReport(BuildContext context, {required int examId, required String examTitle, int? currentRound}) => examWorkspaceOn()
    ? openWsProctorReport(context, examId: examId, examTitle: examTitle)
    : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProctorAttemptsScreen(examId: examId, examTitle: examTitle, currentRound: currentRound)));

class ProctorAttemptsScreen extends StatefulWidget {
  const ProctorAttemptsScreen({super.key, required this.examId, required this.examTitle, this.api, this.currentRound});
  final int examId;
  final String examTitle;
  final ProctorApi? api;
  final int? currentRound;

  @override
  State<ProctorAttemptsScreen> createState() => _ProctorAttemptsScreenState();
}

class _ProctorAttemptsScreenState extends State<ProctorAttemptsScreen> {
  late final ProctorApi _api = widget.api ?? ProctorApi();
  final Map<int, String> _names = {};
  List<ProctorAttemptItem>? _items;
  String? _error;
  ProctorFilter _filter = ProctorFilter.all;

  /// An exam with more than one round starts on the current one; «كل الدفعات» shows every row.
  bool _allRounds = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _api.proctoringAttempts(widget.examId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() => _error = authoringError(r));
      return;
    }
    final items = parseProctorAttempts(r.map);
    setState(() {
      _items = items;
      _error = null;
    });
    await loadExamStudentNames(widget.examId, {for (final i in items) i.studentId}, _names);
    if (mounted) setState(() {});
  }

  Future<void> _open(ProctorAttemptItem i) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => ProctorReportScreen(attemptId: i.attemptId, studentName: proctorStudentName(_names, i.studentId), api: _api)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return T2Scope(
      child: TeaPage(
        pageKey: const ValueKey('exam.proctor.report'),
        bar: t('تقرير المراقبة', 'Proctoring report'),
        kicker: t('تقرير المراقبة', 'Proctoring report'),
        title: widget.examTitle,
        subtitle: t('الصور والأدلة ما يشوفها إلا المعلّم ومدير المنصة', 'Only the teacher and the admin see the evidence'),
        onRefresh: _load,
        children: [
          if (_error != null) TeaBanner(icon: Icons.error_outline_rounded, text: _error!),
          if (items == null && _error == null)
            const AppListSkeleton(items: 4, padding: EdgeInsets.zero)
          else if (items != null) ...[
            if (proctorRoundsOf(items).length > 1) ...[
              AppTabs(
                key: const ValueKey('proctor.rounds'),
                expand: true,
                items: [
                  AppTabItem(t('الدفعة الحالية', 'Current round')),
                  AppTabItem(t('كل الدفعات', 'All rounds')),
                ],
                index: _allRounds ? 1 : 0,
                onChanged: (i) => setState(() => _allRounds = i == 1),
              ),
              AppSpace.gapMd,
            ],
            ProctorAttemptsBody(
                items: _allRounds ? items : filterProctorRound(items, proctorCurrentRound(items, widget.currentRound)),
                names: _names,
                filter: _filter,
                onFilter: (f) => setState(() => _filter = f),
                onOpen: _open,
                showRound: proctorRoundsOf(items).length > 1),
          ],
        ],
      ),
    );
  }
}

class ProctorReportScreen extends StatefulWidget {
  const ProctorReportScreen({super.key, required this.attemptId, required this.studentName, this.api});
  final int attemptId;
  final String studentName;
  final ProctorApi? api;

  @override
  State<ProctorReportScreen> createState() => _ProctorReportScreenState();
}

class _ProctorReportScreenState extends State<ProctorReportScreen> {
  late final ProctorApi _api = widget.api ?? ProctorApi();
  ProctorReport? _report;
  String? _error;
  bool _busy = false;

  /// The photos by evidence name: a future while it loads, then the bytes (null = failed or purged).
  final Map<String, Future<Uint8List?>> _photos = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<Uint8List?> _photo(String name) => _photos[name] ??= _api.evidencePhoto(widget.attemptId, name).then<Uint8List?>((b) => b, onError: (_) => null);

  Widget _photoOf(ProctorTimelineRow row) => FutureBuilder<Uint8List?>(
        future: _photo(row.evidenceName!),
        builder: (_, s) => ProctorPhotoThumb(bytes: s.data, loading: s.connectionState != ConnectionState.done),
      );

  Future<void> _load() async {
    final r = await _api.report(widget.attemptId);
    if (!mounted) return;
    setState(() {
      if (r.ok) {
        _report = ProctorReport.fromJson(r.map);
        _error = null;
      } else {
        _error = authoringError(r);
      }
    });
  }

  Future<void> _act({required bool unlock}) async {
    final reason = await showAppSheet<String>(
        context,
        (_) => ProctorReasonSheet(
              title: unlock ? t('افتح له الاختبار', 'Unlock the exam for them') : t('اسمح بمحاولة ثانية', 'Allow another attempt'),
              hint: unlock ? t('مثال: النت انقطع عند الطالب', 'For example: the student lost their connection') : t('مثال: خلل في جهاز الطالب', "For example: a fault on the student's device"),
              confirmLabel: unlock ? t('افتح', 'Unlock') : t('اسمح', 'Allow'),
            ));
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final r = unlock ? await _api.unlock(widget.attemptId, reason: reason) : await _api.grantRetry(widget.attemptId, reason: reason);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return appToast(authoringError(r), error: true);
    appToast(unlock ? t('انفتح الاختبار من جديد', 'The exam is open again') : t('انسمح بمحاولة ثانية', 'Another attempt is allowed'));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final rep = _report;
    return T2Scope(
      child: TeaPage(
        pageKey: const ValueKey('exam.proctor.report'),
        bar: t('تقرير المراقبة', 'Proctoring report'),
        title: widget.studentName,
        onRefresh: _load,
        children: [
          if (_error != null) TeaBanner(icon: Icons.error_outline_rounded, text: _error!),
          if (rep == null && _error == null)
            const AppListSkeleton(items: 4, padding: EdgeInsets.zero)
          else if (rep != null)
            ProctorReportBody(
              report: rep,
              studentName: widget.studentName,
              busy: _busy,
              onUnlock: () => _act(unlock: true),
              onRetry: () => _act(unlock: false),
              photo: _photoOf,
            ),
        ],
      ),
    );
  }
}
