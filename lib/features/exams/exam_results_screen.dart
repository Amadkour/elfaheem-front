// An exam's results for the teacher: every student's attempt (name from the course roster), what waits for marking,
// each answer with its grade and a "change" that overrides it (POST /answers/{id}/mark — objective answers too),
// offline marks typed per student, and "publish results" when students see them only once published. A paper exam
// (delivery paper, any paper_format) always shows its "Paper exam" card on top (`PaperExamEntry`): print, scan /
// upload, review and results stay reachable before the first scan and after the last paper is graded.
// Students see only their own result (exam_result_screen.dart, from the student exam list).
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_live_settings_screen.dart' show ExamSettingsButton, openExamLiveSettings;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/student_open.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asDouble, asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/admin/admin_money_p8.dart' show p8SaveBytes;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' show ExamAnswerKeyApi, keyViewAnswers;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart' as exam_key show keyCodeText;
import 'package:flutter_education_app/features/exams/exam_answer_key_send_sheet.dart';
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_grade_log_screen.dart' show ExamGradeLogScreen;
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/features/exams/exam_review.dart' show ExamReviewApi;
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show ExamReviewScreen, loadExamStudentNames;
import 'package:flutter_education_app/features/exams/exam_rounds.dart' show roundName;
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText;
import 'package:flutter_education_app/features/exams/paper/paper_exam_entry.dart' show PaperExamEntry;
import 'package:flutter_education_app/core/api_error_text.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'hub/tea_sections.dart';
import 'package:flutter_education_app/core/app_digits.dart';

/// A student's answer as one line of text (choice ids, text, file name …).
String answerSummary(Map<String, dynamic> answer) {
  if (answer['file'] is Map) return '📎 ${asMap(answer['file'])['name'] ?? ''}';
  if (answer['source'] == 'manual') return t('درجة مُدخلة يدوياً', 'Mark entered by hand');
  final text = answer['text'];
  if (text is String) return text.trim().isEmpty ? '—' : text.trim();
  if (answer['option'] != null) return '${answer['option']}';
  if (answer['options'] is List) return (answer['options'] as List).join(', ');
  if (answer['value'] != null) return '${answer['value']}${answer['unit'] != null ? ' ${answer['unit']}' : ''}';
  if (answer['blanks'] is List) return (answer['blanks'] as List).join(' · ');
  if (answer['order'] is List) return (answer['order'] as List).join(' → ');
  if (answer['pairs'] is Map) return asMap(answer['pairs']).entries.map((e) => '${e.key} ↔ ${e.value}').join(' · ');
  return answer.isEmpty ? '—' : '$answer';
}

/// Average percentage of the finished attempts, or null.
double? averagePercent(List<ResultRow> rows) {
  final v = [for (final r in rows) if (r.finished && r.percentage != null) r.percentage!];
  return v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;
}

/// The results table for Excel / Word / PDF (`showAppExportSheet`). Build it inside `bilingualExport(() => …)` so an
/// English or "Both" file gets English headers in the Arabic app. Pure (unit-tested).
AppTableExport examResultsExport({required String title, required List<ResultRow> rows, List<InfoColumn> infoColumns = const []}) {
  String status(ResultRow r) => r.needsReview ? 'waiting' : (r.finished ? (r.passed == true ? 'passed' : (r.passed == false ? 'failed' : 'submitted')) : 'not_submitted');
  return AppTableExport(
    id: 'exam.results',
    title: title,
    fileName: title,
    columns: [
      AppExportColumn('name', t('الطالب', 'Student'), locked: true),
      for (final c in infoColumns) AppExportColumn('info.${c.key}', c.label),
      AppExportColumn('score', t('الدرجة', 'Score'), type: AppColType.number, decimals: 2),
      AppExportColumn('max', t('من', 'Out of'), type: AppColType.number, decimals: 2),
      AppExportColumn('percentage', t('النسبة', 'Percentage'), type: AppColType.percent, decimals: 1),
      AppExportColumn('status', t('الحالة', 'Status'), type: AppColType.status, statusLabels: {
        'passed': t('ناجح', 'Passed'),
        'failed': t('راسب', 'Failed'),
        'submitted': t('سلّم', 'Submitted'),
        'waiting': t('ينتظر التصحيح', 'Waiting for marking'),
        'not_submitted': t('لم يسلّم', 'Not submitted'),
      }),
    ],
    rows: [
      for (final r in rows) {'name': r.name, for (final c in infoColumns) 'info.${c.key}': r.info[c.key] ?? '', 'score': r.score, 'max': r.maxScore, 'percentage': r.percentage, 'status': status(r)},
    ],
  );
}

class ExamResultsScreen extends StatelessWidget {
  const ExamResultsScreen({super.key, required this.examId, required this.examTitle, this.courseId});
  final int examId;
  final String examTitle;
  final int? courseId;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamResultsPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamResultsPage extends StatefulWidget {
  const _ExamResultsPage(this.page);
  final ExamResultsScreen page;

  @override
  State<_ExamResultsPage> createState() => _ExamResultsScreenState();
}

class _ExamResultsScreenState extends State<_ExamResultsPage> {
  final _api = ExamAuthoringApi();
  ExamView? _exam;
  List<ResultRow>? _rows;
  List<ExamInfoField> _infoFields = const [];
  List<InfoColumn> get _infoColumns => infoColumnsOf(_infoFields, [for (final r in _rows ?? const <ResultRow>[]) r.info]);
  Map<int, String> _names = {};
  String? _error;
  bool _busy = false;

  /// Rounds «الدفعات» (D-2809): the exam's current round, each attempt's round, and the chip «كل الدفعات».
  int _currentRound = 1;
  Map<int, int> _roundOf = const {};
  bool _allRounds = false;

  /// The current round's rows (every row while the exam has one round): what the page shows by default and what Export
  /// writes — earlier rounds leave only from the archive of «النتائج».
  List<ResultRow>? get _currentRows {
    final rows = _rows;
    if (rows == null || _currentRound <= 1) return rows;
    return [for (final r in rows) if ((_roundOf[r.attemptId] ?? 1) == _currentRound) r];
  }

  List<ResultRow>? get _shownRows => _allRounds ? _rows : _currentRows;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ex = await _api.exam(widget.page.examId);
    final at = await _api.attempts(widget.page.examId);
    if (_names.isEmpty && widget.page.courseId != null) {
      final r = await _api.courseStudents(widget.page.courseId!);
      final list = r.map['value'] is List ? asMapList(r.map['value']) : asMapList(r.map['items']);
      _names = {for (final s in list) asInt(s['id']): '${s['name'] ?? ''}'};
    }
    if (at.ok) {
      final names = {..._names};
      await loadExamStudentNames(widget.page.examId, {for (final a in asMapList(at.map['items'])) if (a['student_id'] != null) asInt(a['student_id'])}, names,
          audience: false, roster: false);
      _names = names;
    }
    if (!mounted) return;
    setState(() {
      _error = !ex.ok ? authoringError(ex) : (!at.ok ? authoringError(at) : null);
      if (ex.ok) _exam = ExamView.fromJson(ex.map);
      if (ex.ok) _infoFields = examInfoFieldsOf(asMap(ex.map['settings'])['info_fields']);
      if (at.ok) _rows = ResultRow.fromAttempts(at.map, _names);
      if (ex.ok) _currentRound = asInt(ex.map['current_round'], 1);
      if (at.ok) _roundOf = {for (final a in asMapList(at.map['items'])) asInt(a['id']): asInt(a['round_no'], 1)};
    });
  }

  bool get _offline => _exam?.sections.any((s) => s.section.mode == 'paper') == true;

  PublishOutcome? _outcome;

  /// Publish. A plain publish that the server refuses with `review_pending` opens the sheet: go and review, or publish
  /// the reviewed attempts only (`graded_only`: the rest stay hidden from their students until a person resolves them).
  Future<void> _publishResults({bool gradedOnly = false}) async {
    if (!gradedOnly &&
        !await appConfirm(context, message: t('يرى كل طالب نتيجته الآن. متابعة؟', 'Every student will now see their result. Continue?'))) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final r = await ExamGradingApi().publishResults(widget.page.examId, gradedOnly: gradedOnly);
    if (!mounted) return;
    setState(() => _busy = false);
    final pending = ReviewPending.from(r);
    if (pending != null) {
      final pick = await showAppSheet<PublishChoice>(context, (_) => PublishBlockedSheet(pending: pending));
      if (!mounted || pick == null) return;
      if (pick == PublishChoice.publishReviewed) return _publishResults(gradedOnly: true);
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => ExamReviewScreen(examId: widget.page.examId, examTitle: widget.page.examTitle)));
      if (mounted) _load();
      return;
    }
    if (!r.ok) return appToast(authoringError(r), error: true);
    final out = PublishOutcome.fromJson(r.map);
    setState(() => _outcome = out);
    appToast(out.text);
    _load();
  }

  Future<void> _unpublishResults() async {
    if (!await appConfirm(context,
        danger: true,
        message: t('يختفي الاختبار من نتائج الطلاب وأولياء الأمور فوراً إلى أن تنشره مرة أخرى. متابعة؟',
            'Students and parents stop seeing these results at once, until you publish them again. Continue?'))) {
      return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    final r = await ExamGradingApi().unpublishResults(widget.page.examId);
    if (!mounted) return;
    setState(() { _busy = false; if (r.ok) _outcome = null; });
    if (!r.ok) return appToast(authoringError(r), error: true);
    appToast(t('أُلغي نشر النتائج', 'Results unpublished'));
    _load();
  }

  void _exportResults() {
    final rows = _currentRows;
    if (rows == null || rows.isEmpty) return;
    final title = _currentRound > 1 ? '${widget.page.examTitle} — ${roundName(_currentRound)}' : widget.page.examTitle;
    showAppExportSheet(context, bilingualExport(() => examResultsExport(title: title, rows: rows, infoColumns: _infoColumns)));
  }

  void _openGradeLog() => Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ExamGradeLogScreen(examId: widget.page.examId, examTitle: widget.page.examTitle, attemptNames: {for (final r in _rows ?? const <ResultRow>[]) r.attemptId: r.name})));

  Future<void> _downloadPaper(Map<String, dynamic> f) async {
    try {
      final bytes = await _api.paperFile(widget.page.examId);
      await p8SaveBytes(bytes, '${f['name'] ?? 'exam'}', mime: '${f['content_type'] ?? 'application/octet-stream'}');
    } catch (e) {
      appToast(apiErrorText(ApiException.from(e)), error: true);
    }
  }

  Future<void> _open(ResultRow r) async {
    await showAppSheet<void>(context, mode: AppSheetMode.side, (_) => AttemptAnswersSheet(attemptId: r.attemptId, title: r.name, api: _api, examId: widget.page.examId, examTitle: widget.page.examTitle));
    _load();
  }

  Future<void> _enterMarks() async {
    final v = _exam;
    if (v == null) return;
    final qs = [for (final s in v.sections) ...s.questions];
    final saved = await showAppSheet<bool>(context, mode: AppSheetMode.side, (_) => OfflineMarksSheet(examId: widget.page.examId, questions: qs, students: _names, api: _api));
    if (saved == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = _shownRows;
    final v = _exam;
    final waiting = rows?.where((r) => r.needsReview).length ?? 0;
    final done = rows?.where((r) => r.finished).length ?? 0;
    final avg = rows == null ? null : averagePercent(rows);
    final paper = v == null ? null : paperFileOf(v.exam.toJsonForCopy());
    final canPublishResults = v != null && v.exam.resultsPolicy == 'when_published' && v.exam.resultsPublishedAt == null && v.exam.status != 'draft';
    final isPublished = v != null && v.exam.resultsPolicy == 'when_published' && v.exam.resultsPublishedAt != null;
    final avgHero = avg == null ? '—' : teaDigits('${avg.toStringAsFixed(0)}%');
    return T2Scope(
      child: BasePage(
      key: const ValueKey('exam.results'),
      appBar: AppHeader(onRefresh: _load, title: t('النتائج', 'Results'), actions: [
        ExamSettingsButton(onPressed: () async {
          if (await openExamLiveSettings(context, examId: widget.page.examId, title: widget.page.examTitle)) _load();
        }),
      ]),
      child: AppRefresh(
        onRefresh: _load,
        // the redesign (Tea2Exams results): the exam on the teacher's hero with its three figures, the rest riding up
        child: T2HeroScroll(
            hero: AppHero(
              kicker: t('النتائج', 'Results'),
              title: widget.page.examTitle,
              stats: rows == null
                  ? const []
                  : [
                      AppHeroStat(value: appNumber(done), label: t('سلّموا', 'Submitted')),
                      AppHeroStat(value: avgHero, label: t('المتوسط', 'Average')),
                      AppHeroStat(value: appNumber(waiting), label: t('ينتظر التصحيح', 'Waiting for you')),
                    ],
            ),
            children: [
          if (_error != null) TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!),
          if (rows == null && _error == null) const AppCard(child: AppListSkeleton(items: 5)),
          if (rows != null)
            AppCard(
              title: t('أدوات الاختبار', 'Exam tools'),
              child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                if (waiting > 0)
                  AppButton.primary(
                      icon: Icons.rate_review_rounded,
                      size: AppButtonSize.sm,
                      label: t('صحّح الإجابات المنتظرة', 'Mark what is waiting'),
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => ExamReviewScreen(examId: widget.page.examId, examTitle: widget.page.examTitle)))
                          .then((_) => _load())),
                if (_offline && _names.isNotEmpty) TeaPill(icon: Icons.edit_note_rounded, label: t('إدخال الدرجات', 'Enter marks'), onTap: _enterMarks),
                if (canPublishResults) TeaPill(icon: Icons.campaign_rounded, label: t('انشر النتائج للطلاب', 'Publish results to students'), onTap: _busy ? null : _publishResults),
                TeaPill(icon: Icons.history_rounded, label: t('سجل الدرجات', 'Grade log'), onTap: _openGradeLog),
                if (_currentRows?.isNotEmpty == true)
                  TeaPill(
                      icon: Icons.file_download_outlined,
                      label: _currentRound > 1 ? t('تصدير نتائج الدفعة الحالية', 'Export the current round') : t('تصدير النتائج', 'Export results'),
                      onTap: _exportResults),
                if (paper != null) TeaPill(icon: Icons.download_rounded, label: t('ملف الامتحان', 'Exam file'), onTap: () => _downloadPaper(paper)),
                if (paper == null && v != null && v.questionCount > 0)
                  TeaPill(icon: Icons.print_rounded, label: t('ورقة الامتحان للطباعة', 'Printable exam paper'), onTap: () => openExamPaper(context, examId: widget.page.examId)),
              ]),
            ),
          if (isPublished) PublishedBanner(outcome: _outcome, publishedAt: v.exam.resultsPublishedAt, busy: _busy, onUnpublish: _unpublishResults),
          PaperExamEntry(examId: widget.page.examId, examTitle: widget.page.examTitle, onChanged: _load),
          if (rows != null && _currentRound > 1)
            Wrap(key: const ValueKey('exam.results.rounds'), spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
              AppChip(label: t('${roundName(_currentRound)} (الحالية)', '${roundName(_currentRound)} (current)'), selected: !_allRounds, onTap: () => setState(() => _allRounds = false)),
              AppChip(key: const ValueKey('exam.results.allRounds'), label: t('كل الدفعات', 'All rounds'), selected: _allRounds, onTap: () => setState(() => _allRounds = true)),
            ]),
          if (rows != null)
            AppCard(
              title: t('درجات الطلاب', 'Students\' marks'),
              child: rows.isEmpty
                  ? AppEmpty(
                      icon: Icons.hourglass_empty_rounded,
                      title: t('لا توجد نتائج بعد', 'No results yet'),
                      message: _offline ? t('أدخل درجات الطلاب بعد الامتحان', 'Enter the students\' marks after the exam') : t('تظهر هنا عندما يسلّم الطلاب', 'They show up here as students submit'))
                  // two or three columns on a wide window: a result is a short card, it should not stretch across the page
                  : LayoutBuilder(builder: (context, box) {
                      final cols = (box.maxWidth / 360).floor().clamp(1, 3);
                      final w = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
                      return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                        for (final r in rows) SizedBox(width: w, child: ResultRowCard(row: r, info: infoSummary(_infoColumns, r.info), onTap: () => _open(r))),
                      ]);
                    }),
            ),
        ]),
      ),
      ),
    );
  }
}

/// One student's result (plain values; under the layout harness).
class ResultRowCard extends StatelessWidget {
  const ResultRowCard({super.key, required this.row, this.onTap, this.info = ''});
  final ResultRow row;

  /// The information fields in one line ("البريد الأكاديمي: … · الشعبة: …"), empty for none.
  final String info;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = row.percentage;
    return TeaBox(
      onTap: onTap,
      child: Row(children: [
        StudentTap(id: row.studentId, name: row.name, child: AppAvatar(name: row.name, size: 38)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(row.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w700, c: c.textDark)),
            if (info.isNotEmpty) Text(info, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (row.needsReview) TeaBadge(t('ينتظر التصحيح', 'Waiting for marking'), color: c.warning)
              else if (!row.finished) TeaBadge(t('لم يسلّم', 'Not submitted'), color: c.textLight),
              if (row.score != null && row.maxScore != null)
                // one left-to-right run: in Arabic a bare "2 / 3" is drawn "3 / 2"
                Text(teaFraction(fmtPoints(row.score!), fmtPoints(row.maxScore!)), style: appText(12.5, c: c.textMedium)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Text(p == null ? '—' : teaDigits('${p.toStringAsFixed(0)}%'), style: appText(16, w: FontWeight.w800, c: p == null ? c.textLight : appScoreColor(context, p))),
      ]),
    );
  }
}

/// One attempt's answers, each with its grade and a way to change it.
class AttemptAnswersSheet extends StatefulWidget {
  const AttemptAnswersSheet({super.key, required this.attemptId, required this.title, required this.api, this.examId, this.examTitle = '', this.keySent, this.keyWaiting = false, this.canSendKey = false});
  final int? examId;

  /// The model answer (D-2782): null = this caller does not offer it; else whether it was sent to this student, whether it waits for
  /// their marking, and whether the teacher may send it now (graded, not switched off).
  final bool? keySent;
  final bool keyWaiting, canSendKey;
  final String examTitle;
  final int attemptId;
  final String title;
  final ExamAuthoringApi api;

  @override
  State<AttemptAnswersSheet> createState() => _AttemptAnswersSheetState();
}

class _AttemptAnswersSheetState extends State<AttemptAnswersSheet> {
  final _review = ExamReviewApi();
  final _keyApi = ExamAnswerKeyApi();
  List<Map<String, dynamic>>? _items;
  String? _error;
  late bool _keySent = widget.keySent ?? false;
  bool _keyBusy = false;

  bool get _keyOffered => widget.examId != null && widget.keySent != null && widget.canSendKey;

  Future<void> _sendKey() async {
    final pick = await showAppSheet<KeySendChoice>(context, (_) => KeySendSheet(title: widget.title, count: 1, single: true, onPreview: _previewKey));
    if (pick == null || !mounted) return;
    setState(() => _keyBusy = true);
    final r = await runKeySend(context, examId: widget.examId!, api: _keyApi, authoring: widget.api, attemptIds: [widget.attemptId], explain: pick.explain);
    if (!mounted) return;
    setState(() {
      _keyBusy = false;
      if (r.sent && (r.outcome?.sent ?? 0) + (r.outcome?.already ?? 0) > 0) _keySent = true;
    });
  }

  Future<void> _withdrawKey() async {
    setState(() => _keyBusy = true);
    final done = await runKeyWithdraw(context, examId: widget.examId!, api: _keyApi, attemptIds: [widget.attemptId]);
    if (!mounted) return;
    setState(() {
      _keyBusy = false;
      if (done) _keySent = false;
    });
  }

  /// «معاينة ما سيصل للطالب»: the real payload (`key-view`), not a guess drawn here.
  Future<void> _previewKey() async {
    final r = await _keyApi.keyView(widget.attemptId);
    if (!mounted) return;
    if (!r.ok) {
      showAppNotice(exam_key.keyCodeText(r), error: true);
      return;
    }
    await showAppSheet<void>(context, (_) => KeyViewSheet(title: widget.title, answers: keyViewAnswers(r.map)));
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.api.attemptReview(widget.attemptId);
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : authoringError(r);
      if (r.ok) _items = asMapList(r.map['answers'] ?? r.map['items']);
    });
  }

  Future<void> _change(Map<String, dynamic> it) async {
    final pts = asDouble(it['points']);
    final text = await teaPrompt(context,
        title: teaDigits(t('الدرجة من ${fmtPoints(pts)}', 'Mark out of ${fmtPoints(pts)}')),
        initial: it['final_score'] == null ? '' : fmtPoints(asDouble(it['final_score'])),
        number: true,
        confirmLabel: t('حفظ', 'Save'),
        cancelLabel: t('إلغاء', 'Cancel'));
    if (text == null || !mounted) return;
    final score = parseNum(text);
    if (score == null || score < 0 || score > pts) return appToast(t('الدرجة بين 0 و ${fmtPoints(pts)}', 'The mark is between 0 and ${fmtPoints(pts)}'), error: true);
    final r = await _review.mark(asInt(it['answer_id']), score: score, comment: t('تعديل المعلم', 'Changed by the teacher'));
    if (!mounted) return;
    if (!r.ok) return appToast(examCodeText(r.code ?? r.message), error: true);
    appToast(t('عُدّلت الدرجة', 'The mark is changed'));
    _load();
  }

  Future<void> _download(Map<String, dynamic> it) async {
    final f = asMap(asMap(it['answer'])['file']);
    try {
      final bytes = await widget.api.answerFile(widget.attemptId, asInt(it['question_id']));
      await p8SaveBytes(bytes, '${f['name'] ?? 'answer'}', mime: '${f['content_type'] ?? 'application/octet-stream'}');
    } catch (e) {
      appToast(apiErrorText(ApiException.from(e)), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = _items;
    return AppSheetContent(icon: Icons.person_outline_rounded, title: widget.title, children: [
      if (_error != null) TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _error!),
      if (items == null && _error == null) const AppListSkeleton(items: 3, withAvatar: false, padding: EdgeInsets.zero),
      if (items != null && items.isEmpty) AppEmpty(icon: Icons.inbox_outlined, title: t('لا توجد إجابات', 'No answers')),
      if (_keyOffered)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!_keySent && widget.keyWaiting)
              Padding(padding: const EdgeInsets.only(bottom: AppSpace.xs), child: Align(alignment: AlignmentDirectional.centerStart, child: TeaBadge(t('ينتظر التصحيح', 'Waiting for marking'), color: c.warning, icon: Icons.hourglass_empty_rounded))),
            if (_keySent)
              AppButton.secondary(key: const ValueKey('attempt.key.withdraw'), label: t('سحب نموذج الإجابة', 'Withdraw the model answer'), icon: Icons.undo_rounded, expand: true, busy: _keyBusy, onPressed: _keyBusy ? null : _withdrawKey)
            else
              AppButton.primary(key: const ValueKey('attempt.key.send'), label: t('إرسال نموذج الإجابة لهذا الطالب', 'Send the model answer to this student'), icon: Icons.key_rounded, expand: true, busy: _keyBusy, onPressed: _keyBusy ? null : _sendKey),
            AppButton.link(key: const ValueKey('attempt.key.preview'), label: t('معاينة ما سيصل للطالب', 'Preview what the student will get'), icon: Icons.visibility_outlined, onPressed: _previewKey),
          ]),
        ),
      if (widget.examId != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.link(key: const ValueKey('attempt.gradeLog'), label: t('سجل تغييرات الدرجات', 'Grade changes'), icon: Icons.history_rounded, onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ExamGradeLogScreen(examId: widget.examId!, examTitle: widget.examTitle, attemptId: widget.attemptId, attemptNames: {widget.attemptId: widget.title})))),
        ),
      for (final it in items ?? const <Map<String, dynamic>>[])
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AnswerGradeCard(
            item: it,
            onChange: it['answer_id'] == null ? null : () => _change(it),
            onDownload: asMap(it['answer'])['file'] is Map ? () => _download(it) : null,
          ),
        ),
    ]);
  }
}

/// One answer with its grade (plain values; under the layout harness).
class AnswerGradeCard extends StatelessWidget {
  const AnswerGradeCard({super.key, required this.item, this.onChange, this.onDownload});
  final Map<String, dynamic> item;
  final VoidCallback? onChange;
  final VoidCallback? onDownload;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pts = asDouble(item['points']);
    final finalScore = item['final_score'] == null ? null : asDouble(item['final_score']);
    final proposal = item['auto_score'] == null ? null : asDouble(item['auto_score']);
    final waiting = const {'needs_review', 'queued', 'proposed', 'second_pending', 'moderation'}.contains('${item['review_state']}');
    return TeaBox(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.sm, AppSpace.xs, AppSpace.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${item['prompt'] ?? ''}', maxLines: 3, overflow: TextOverflow.ellipsis, style: appText(13.5, w: FontWeight.w700, c: c.textDark)),
        const SizedBox(height: 6),
        Text(answerSummary(asMap(item['answer'])), maxLines: 6, overflow: TextOverflow.ellipsis, style: appText(13, c: c.textMedium)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Wrap(spacing: 6, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(
                teaDigits(finalScore != null
                    ? teaFraction(fmtPoints(finalScore), fmtPoints(pts))
                    : (proposal != null
                        ? t('مقترح ${teaFraction(fmtPoints(proposal), fmtPoints(pts))}', 'Suggested ${fmtPoints(proposal)} / ${fmtPoints(pts)}')
                        : teaFraction('—', fmtPoints(pts)))),
                style: appText(13.5, w: FontWeight.w800, c: finalScore != null ? appInk(context, AppAreaScope.of(context).ink) : c.textMedium),
              ),
              if (waiting) TeaBadge(t('ينتظر', 'Waiting'), color: c.warning),
            ]),
          ),
          if (onDownload != null) IconButton(onPressed: onDownload, icon: Icon(Icons.download_rounded, color: AppAreaScope.of(context).ink), tooltip: t('تنزيل الملف', 'Download the file')),
          if (onChange != null) AppButton.link(label: t('تغيير الدرجة', 'Change mark'), onPressed: onChange),
        ]),
      ]),
    );
  }
}

/// Offline exam: one row per student of the course, one field per question; empty fields are skipped.
class OfflineMarksSheet extends StatefulWidget {
  const OfflineMarksSheet({super.key, required this.examId, required this.questions, required this.students, required this.api});
  final int examId;
  final List<PlacedQuestion> questions;
  final Map<int, String> students;
  final ExamAuthoringApi api;

  @override
  State<OfflineMarksSheet> createState() => _OfflineMarksSheetState();
}

class _OfflineMarksSheetState extends State<OfflineMarksSheet> {
  final Map<(int, int), TextEditingController> _ctl = {};
  bool _busy = false;

  TextEditingController _c(int sid, int qid) => _ctl.putIfAbsent((sid, qid), TextEditingController.new);

  @override
  void dispose() {
    for (final x in _ctl.values) {
      x.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final rows = <Map<String, dynamic>>[];
    for (final e in _ctl.entries) {
      if (e.value.text.trim().isEmpty) continue;
      final v = parseNum(e.value.text);
      if (v == null) return appToast(t('درجة غير صحيحة: ${e.value.text}', 'Not a number: ${e.value.text}'), error: true);
      rows.add({'student_id': e.key.$1, 'question_id': e.key.$2, 'score': v});
    }
    if (rows.isEmpty) return appToast(t('لم تُدخل أي درجة', 'No mark entered'), error: true);
    setState(() => _busy = true);
    final r = await widget.api.enterMarks(widget.examId, rows);
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return appToast(authoringError(r), error: true);
    final errors = asMapList(r.map['errors']);
    if (errors.isNotEmpty) appToast(t('${errors.length} درجة لم تُحفظ (خارج المدى أو ليس طالباً)', '${errors.length} mark(s) not saved (out of range or not a student)'), error: true);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final students = widget.students.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return AppSheetContent(
        icon: Icons.edit_note_rounded,
        title: t('إدخال الدرجات', 'Enter marks'),
        footer: AppPrimaryButton(label: t('حفظ الدرجات', 'Save marks'), icon: Icons.save_rounded, busy: _busy, onPressed: _busy ? null : _save),
        children: [
      for (final s in students)
        TeaBox(
          margin: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.value, maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(13.5, w: FontWeight.w700, c: c.textDark)),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var i = 0; i < widget.questions.length; i++)
                SizedBox(
                  width: 96,
                  child: TextField(
                    inputFormatters: const [AppLatinDigits()], controller: AppDigitsController(_c(s.key, widget.questions[i].questionId)),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                        isDense: true,
                        labelText: widget.questions.length == 1 ? t('الدرجة', 'Mark') : teaDigits(t('س${i + 1}', 'Q${i + 1}')),
                        suffixText: teaDigits('/${fmtPoints(widget.questions[i].points)}')),
                  ),
                ),
            ]),
          ]),
        ),
    ]);
  }
}
