// Exam Hub, "Deliver" (D-354): one screen from the real paper to the students. The preview draws the actual pages of the
// actual file for a real student with their printed identifiers; Studio changes how it looks; one button prints every
// version or every personal copy in one PDF or one Word file; email sends each student their own copy or the whole exam
// to one address. "What will be printed" (deliver_summary_card.dart) counts every document before Print; an answer
// booklet (D-663) goes after each question paper when the exam's answers go in a table or on paper. A class is built paper by paper with visible progress and Cancel (deliver_build.dart).
//
// Plain-value widgets (the layout harness pumps them): DeliverPreviewPane · DeliverPrintCard · DeliverEmailCard ·
// DeliveryRow · BuildProgressDialog.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/design/engine/design_engine.dart' show DesignPurpose;
import 'package:flutter_education_app/design/export_layout/layout_api.dart' show LayoutApi;
import 'package:flutter_education_app/features/data_lab/data_lab_saver_io.dart' if (dart.library.html) 'package:flutter_education_app/features/data_lab/data_lab_saver_web.dart' as saver;
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen;
import 'package:flutter_education_app/features/exams/exam_paper_design_api.dart';
import 'package:flutter_education_app/features/exams/exam_paper_designer.dart' show PaperConflictChoice, blankPaperDoc, openPaperDesigner, paperDocFrom, paperStartChoices, showPaperConflictDialog;
import 'package:flutter_education_app/features/exams/exam_paper_pdf.dart' show PaperBuildCancelled, PaperBuildControl;
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_versions.dart';
import 'package:flutter_education_app/features/exams/exam_versions_sheet.dart' show openExamVersions;
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart' show kExamOmrFeatureKey;
import 'package:flutter_education_app/features/exams/paper/scan/omr_sheets_sheet.dart' show showOmrSheetsSheet;
import 'package:flutter_education_app/features/exams/hub/create/answer_format.dart' show AnswerFormat;
import 'package:flutter_education_app/features/exams/hub/create/answer_sheet_plan.dart';
import 'package:flutter_education_app/features/exams/hub/create/answer_sheet_widgets.dart' show AnswerSheetPrintCard;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart' show versionsCountText;
import 'package:flutter_education_app/features/exams/exam_cover.dart' show coverSummaryText;
import 'package:flutter_education_app/features/exams/exam_cover_picker.dart' show openExamCoverSheet;
import 'package:flutter_education_app/features/exams/hub/deliver/deliver_build.dart';
import 'package:flutter_education_app/features/exams/hub/deliver/deliver_logic.dart';
import 'package:flutter_education_app/features/exams/hub/deliver/deliver_summary_card.dart';
import 'package:flutter_education_app/features/exams/hub/deliver/identifier_plan_step.dart' show openIdentifierPlanSheet;
import 'package:flutter_education_app/features/exams/hub/deliver/paper_page_replay.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import '../tea_sections.dart';

void _notice(String m, {bool error = false}) => showAppNotice(m, error: error);

const _pdfMime = 'application/pdf';
const _docxMime = 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

/// [course]: the course's name for the paper's header, when the caller knows it.
Future<void> openExamDeliver(BuildContext context, {required int examId, required String title, int? courseId, String course = ''}) =>
    Navigator.of(context).push(MaterialPageRoute(settings: const RouteSettings(name: '/exam-deliver'), builder: (_) => ExamDeliverScreen(examId: examId, title: title, courseId: courseId, course: course)));

class ExamDeliverScreen extends StatelessWidget {
  const ExamDeliverScreen({super.key, required this.examId, required this.title, this.courseId, this.course = ''});
  final int examId;
  final String title, course;
  final int? courseId;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamDeliverPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamDeliverPage extends StatefulWidget {
  const _ExamDeliverPage(this.page);
  final ExamDeliverScreen page;

  @override
  State<_ExamDeliverPage> createState() => _ExamDeliverScreenState();
}

class _ExamDeliverScreenState extends State<_ExamDeliverPage> {
  final _vApi = ExamVersionsApi();
  final _dApi = ExamPaperDesignApi();
  final _api = ExamDeliverApi();

  DeliverLoad? _load;
  DeliverSource? _s;
  List<PrintPlanItem> _roster = const [];
  String? _rosterError;
  SampleCopy? _sample;
  String? _version;
  int _sampleIndex = 0;
  bool _previewBusy = true;

  DeliverScope _scope = DeliverScope.students;
  bool _scopeSettled = false;
  bool _word = false, _emailTab = false;
  int _blank = 30;

  // the NB2 written-answer sheets (D-687)
  final _sheetApi = AnswerSheetApi();
  int _nb2Blank = 30;
  bool _nb2Busy = false;
  String? _nb2Error;
  bool _printing = false;

  /// The booklet switch; null = what the exam's settings say (deliverBookletDefault).
  bool? _booklet;

  IdCoverage? _email;
  List<ExamDelivery> _deliveries = const [];
  EventOrPoll? _watch;

  int get _id => widget.page.examId;

  bool get _bookletOn => (_s?.bookletOffered ?? false) && (_booklet ?? _s?.bookletDefault ?? false);

  @override
  void initState() {
    super.initState();
    _reloadAll();
  }

  @override
  void dispose() {
    _watch?.dispose();
    _sample?.dispose();
    super.dispose();
  }

  Future<void> _reloadAll() async {
    final accent = (AppAreaScope.of(context).ink.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    setState(() => _previewBusy = true);
    final load = await loadDeliverSource(_id, accentFallback: accent, course: widget.page.course);
    if (!mounted) return;
    setState(() {
      _load = load;
      _s = load.source;
    });
    final s = load.source;
    if (s == null) return setState(() => _previewBusy = false);
    // a course's roster, or the uploaded list of an exam with no course planned for one copy per student (D-716)
    if (_named(s)) {
      final roster = await loadPlanRoster(_id, _vApi);
      if (!mounted) return;
      setState(() {
        _roster = roster.items;
        _rosterError = roster.error;
        _settleScope(s, rosterKnown: roster.error == null);
      });
      // only who has an address: asked for when the email card can actually be used
      if (roster.items.isEmpty || !s.hasCourse || AppConfig.disableList.contains(kDeliverEmailFeatureKey)) {
        if (mounted) setState(() => _email = null);
      } else {
        final email = await _api.values(_id, 'email', null);
        if (mounted) setState(() => _email = email.ok ? IdCoverage.fromJson(email.map) : const IdCoverage(unreadable: true));
      }
    } else {
      _settleScope(s, rosterKnown: true);
    }
    await _rebuildPreview();
    await _reloadDeliveries();
  }

  /// Copies can be named: a paper exam of a course, or one with no course whose plan is a copy per student (its list).
  bool _named(DeliverSource s) => s.isPaper && (s.hasCourse || s.plan?.personal == true);

  /// Opens once on what the wizard planned; after that the teacher's choice stands, through every reload.
  void _settleScope(DeliverSource s, {required bool rosterKnown}) {
    if (!_scopeSettled) {
      _scope = deliverOpeningScope(s.plan, paper: _named(s), hasRoster: _roster.isNotEmpty);
      _scopeSettled = rosterKnown;
    } else if (_scope == DeliverScope.students && _roster.isEmpty) {
      _scope = DeliverScope.versions;
    }
  }

  Future<void> _rebuildPreview() async {
    final s = _s;
    if (s == null) return;
    setState(() => _previewBusy = true);
    SampleCopy? fresh;
    try {
      final student = _roster.isEmpty ? null : _roster[_sampleIndex.clamp(0, _roster.length - 1)];
      fresh = await buildSample(s, version: _version, student: student, api: _vApi, examId: _id, booklet: _bookletOn);
    } catch (e) {
      debugPrint('deliver preview failed: $e');
    }
    if (!mounted) {
      fresh?.dispose();
      return;
    }
    final old = _sample;
    setState(() {
      _sample = fresh;
      _previewBusy = false;
    });
    old?.dispose();
  }

  void _pickVersion(String? code) {
    setState(() => _version = code);
    _rebuildPreview();
  }

  void _stepStudent(int by) {
    if (_roster.isEmpty) return;
    setState(() => _sampleIndex = (_sampleIndex + by) % _roster.length);
    _rebuildPreview();
  }

  // ── studio / questions ──

  Future<void> _studio() async {
    final s = _s;
    if (s == null) return;
    var doc = s.design;
    if (doc == null) {
      final r = await LayoutApi.instance.starters(purpose: DesignPurpose.examPaper);
      final choices = r.ok ? paperStartChoices(r.data!, const []) : const [];
      doc = choices.isEmpty ? blankPaperDoc(purpose: DesignPurpose.examPaper) : paperDocFrom(choices.first.document, purpose: DesignPurpose.examPaper);
    }
    if (!mounted) return;
    final student = _roster.isEmpty ? null : _roster[_sampleIndex.clamp(0, _roster.length - 1)];
    final out = await openPaperDesigner(context,
        purpose: DesignPurpose.examPaper, title: widget.page.title, initial: doc, sample: deliverDesignerSample(s, identifiers: student?.identifiers ?? s.blankLabels), orgId: s.orgId);
    if (out == null || !mounted) return;
    var r = await _dApi.save(_id, document: out, cover: s.cover, version: s.designVersion);
    if (!mounted) return;
    if (r.conflict) {
      final pick = await showPaperConflictDialog(context);
      if (!mounted || pick == null) return;
      final cur = await _dApi.load(_id);
      if (!mounted || cur == null) return;
      if (pick == PaperConflictChoice.reload) return _reloadAll();
      r = await _dApi.save(_id, document: out, cover: s.cover, version: cur.version);
      if (!mounted) return;
    }
    if (!r.ok) return _notice(r.error ?? t('تعذّر حفظ التصميم', 'Could not save the design'), error: true);
    await _reloadAll();
  }

  Future<void> _questions() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: _id, courseId: widget.page.courseId, orgId: _s?.orgId)));
    if (mounted) await _reloadAll();
  }

  Future<void> _versions({int? count}) async {
    final s = _s;
    if (s == null) return;
    await openExamVersions(context, examId: _id, current: s.versions, api: _vApi, bubble: s.bubble, initialCount: count);
    if (mounted) await _reloadAll();
  }

  Future<void> _identifiers() async {
    await openIdentifierPlanSheet(context, examId: _id, courseId: _s?.hasCourse == true ? (widget.page.courseId ?? _s!.view.exam.courseId) : null);
    if (mounted) await _reloadAll();
  }

  /// The cover picker (D-730); the preview and every file are built again with the new choice.
  Future<void> _cover() async {
    final s = _s;
    if (s == null) return;
    final changed = await openExamCoverSheet(context,
        examId: _id, answerSide: s.isPaper, title: widget.page.title, sample: deliverDesignerSample(s), orgId: s.orgId);
    if (changed && mounted) await _reloadAll();
  }

  Future<void> _moreOptions() async {
    await openExamPaper(context, examId: _id, course: widget.page.course);
    if (mounted) await _reloadAll();
  }

  // ── printing ──

  Future<T?> _withProgress<T>(String title, Future<T> Function(PaperBuildControl control, ValueNotifier<BuildProgress> progress) job) async {
    final progress = ValueNotifier(BuildProgress(title: title));
    var cancelled = false;
    final control = PaperBuildControl(onStep: (a, b) => progress.value = BuildProgress(title: title, done: a, total: b), cancelled: () => cancelled);
    final closed = Completer<void>();
    unawaited(showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => ValueListenableBuilder<BuildProgress>(
            valueListenable: progress,
            builder: (_, p, __) => BuildProgressDialog(progress: p, onCancel: () {
                  cancelled = true;
                  progress.value = BuildProgress(title: t('جارٍ الإلغاء ...', 'Cancelling ...'), done: p.done, total: p.total);
                }))).whenComplete(closed.complete));
    try {
      return await job(control, progress);
    } on PaperBuildCancelled {
      return null;
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      await closed.future;
    }
  }

  Future<void> _print() async {
    final s = _s;
    if (s == null) return;
    if (s.versions.stale) return _notice(versionsStaleText, error: true);
    setState(() => _printing = true);
    final word = _word;
    final booklet = _bookletOn;
    final title = switch (_scope) {
      DeliverScope.students => t('جارٍ تجهيز نسخ الطلاب ...', 'Building the student copies ...'),
      DeliverScope.versions => t('جارٍ تجهيز النماذج ...', 'Building the versions ...'),
      DeliverScope.blank => t('جارٍ تجهيز النسخ الفارغة ...', 'Building the blank copies ...'),
    };
    try {
      final out = await _withProgress<(Uint8List?, String?, String?)>(title, (control, progress) async {
        if (_scope == DeliverScope.versions) return (await buildAllVersionsFile(s, word: word, control: control, booklet: booklet), null, null);
        final res = await buildClassFile(s, _id,
            word: word, named: _scope == DeliverScope.students, studentIds: [for (final x in _roster) x.studentId!], blank: _blank, api: _vApi, control: control, booklet: booklet);
        return (res.bytes, res.error, res.warning);
      });
      if (out == null || !mounted) return;
      final (bytes, error, warning) = out;
      if (error != null) return _notice(error, error: true);
      final suffix = switch (_scope) {
        DeliverScope.students => t('نسخ الطلاب', 'student copies'),
        DeliverScope.versions => t('كل النماذج', 'all versions'),
        DeliverScope.blank => t('نسخ فارغة', 'blank copies'),
      };
      final path = await saver.dlSaveBytes(bytes!, '${deliverFileStem(widget.page.title, suffix)}.${word ? 'docx' : 'pdf'}', word ? _docxMime : _pdfMime);
      showAppNotice(path == null ? t('جاهز للطباعة', 'Ready to print') : '${t('حُفظ في', 'Saved to')} $path');
      unawaited(_api.printed(_id,
          copies: switch (_scope) { DeliverScope.students => _roster.length, DeliverScope.blank => _blank, DeliverScope.versions => null }));
      if (warning != null) showAppNotice(warning, error: true);
    } catch (e) {
      debugPrint('deliver print failed: $e');
      showAppNotice(t('تعذّر إنشاء الملف', 'Could not create the file'), error: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  // ── email ──

  /// The NB2 sheets as one PDF, saved like the paper itself.
  Future<void> _answerSheets(SheetPlan plan) async {
    setState(() {
      _nb2Busy = true;
      _nb2Error = null;
    });
    final (bytes, fail) = await _sheetApi.sheetsPdf(_id, answerSheetsBody(plan, blank: _nb2Blank));
    if (!mounted) return;
    if (bytes == null) {
      setState(() {
        _nb2Busy = false;
        _nb2Error = fail == null ? null : answerSheetErrorText(fail);
      });
      return;
    }
    try {
      final path = await saver.dlSaveBytes(bytes, '${deliverFileStem(widget.page.title, t('أوراق الإجابة', 'answer sheets'))}.pdf', _pdfMime);
      unawaited(_api.printed(_id));
      _notice(path == null ? t('أوراق الإجابة جاهزة', 'The answer sheets are ready') : '${t('حُفظ في', 'Saved to')} $path');
    } catch (_) {
      _nb2Error = t('تعذّر حفظ الملف', 'The file could not be saved');
    }
    if (mounted) setState(() => _nb2Busy = false);
  }

  Future<void> _reloadDeliveries() async {
    final r = await _api.deliveries(_id);
    if (!mounted || !r.ok) return;
    final items = [for (final x in (r.map['items'] as List?) ?? const []) if (x is Map) ExamDelivery.fromJson(Map<String, dynamic>.from(x))];
    setState(() => _deliveries = items);
    if (anyDeliveryRunning(items)) {
      (_watch ??= EventOrPoll(poll: _reloadDeliveries, every: const Duration(seconds: 6), fallbackEvery: const Duration(seconds: 20), names: const {LiveEvents.jobUpdated})).start();
    } else {
      _watch?.stop();
    }
  }

  Future<void> _emailStudents() async {
    final s = _s;
    if (s == null) return;
    final warn = earlyEmailWarning(s.view.exam.startsAt, DateTime.now().toUtc());
    final compose = await showAppSheet<EmailCompose>(
        context, (_) => EmailComposeSheet(mode: EmailMode.students, earlyWarning: warn, count: _roster.length, noEmailNames: _email?.missingNames ?? const [], coverageKnown: _email != null && !_email!.unreadable && _email!.namesKnown));
    if (compose == null || !mounted) return;
    final out = await _withProgress<StudentsSendResult>(t('جارٍ إنشاء النسخ ...', 'Building the copies ...'), (control, progress) {
      return sendPerStudentCopies(s, _id, _roster, word: compose.word, message: compose.message, api: _vApi, deliver: _api, control: control, booklet: _bookletOn, onStage: (stage) {
        progress.value = BuildProgress(title: stage, done: progress.value.done, total: progress.value.total);
      });
    });
    if (!mounted) return;
    if (out == null) return _notice(t('أُلغي الإرسال.', 'Sending cancelled.'));
    if (out.error != null) {
      showAppNotice(out.error!, error: true);
    } else if (out.cancelled) {
      showAppNotice(t('أُلغي بعد إرسال ${out.sent}.', 'Cancelled after sending ${out.sent}.'));
    } else {
      final who = countText(out.sent, ar1: 'طالب واحد', ar2: 'طالبين', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students');
      showAppNotice(t('بدأ الإرسال إلى $who. ستظهر النتيجة بالأسفل.', 'Sending to $who has started. The result will appear below.'));
    }
    if (out.error == null && out.sent > 0) unawaited(_api.printed(_id, copies: out.sent));
    await _reloadDeliveries();
  }

  Future<void> _emailWhole() async {
    final s = _s;
    if (s == null) return;
    final warn = earlyEmailWarning(s.view.exam.startsAt, DateTime.now().toUtc());
    final compose = await showAppSheet<EmailCompose>(context, (_) => EmailComposeSheet(mode: EmailMode.whole, earlyWarning: warn));
    if (compose == null || !mounted) return;
    final bytes = await _withProgress<Uint8List>(t('جارٍ تجهيز الملف ...', 'Building the file ...'), (control, _) => buildAllVersionsFile(s, word: compose.word, control: control, booklet: _bookletOn));
    if (bytes == null || !mounted) return;
    final name = '${deliverFileStem(widget.page.title, t('الاختبار', 'exam'))}.${compose.word ? 'docx' : 'pdf'}';
    final r = await _api.sendWhole(_id, to: compose.to!, file: bytes, fileName: name, message: compose.message);
    if (!mounted) return;
    if (deliverTooLarge(r)) {
      final download = await appConfirm(context, message: deliverTooLargeText, confirmLabel: t('تنزيل الملف', 'Download the file'));
      if (!download || !mounted) return;
      final path = await saver.dlSaveBytes(bytes, name, compose.word ? _docxMime : _pdfMime);
      showAppNotice(path == null ? t('جاهز', 'Ready') : '${t('حُفظ في', 'Saved to')} $path');
      return;
    }
    if (!r.ok) return _notice(deliverErrorText(r), error: true);
    unawaited(_api.printed(_id));
    showAppNotice(t('بدأ الإرسال. ستظهر النتيجة بالأسفل.', 'Sending has started. The result will appear below.'));
    await _reloadDeliveries();
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    return T2Scope(
      child: BasePage(
        appBar: AppHeader(onRefresh: _reloadAll, title: t('تجهيز الاختبار وتسليمه', 'Print and deliver')),
        child: _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final load = _load;
    if (load == null) return const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 5, withAvatar: false));
    final s = _s;
    if (s == null) {
      return Center(
          child: AppEmpty(
              icon: load.noQuestions ? Icons.quiz_outlined : Icons.description_outlined,
              title: load.message ?? '',
              actionLabel: load.noQuestions ? t('إضافة أسئلة', 'Add questions') : null,
              onAction: load.noQuestions ? _questions : null));
    }
    final preview = DeliverPreviewPane(
      pages: _sample?.pages,
      busy: _previewBusy,
      versions: [for (final v in s.versions.items) v.code],
      version: _sample?.version ?? _version,
      onVersion: _pickVersion,
      studentName: _roster.isEmpty ? null : _roster[_sampleIndex.clamp(0, _roster.length - 1)].studentName,
      studentIndex: _sampleIndex,
      studentCount: _roster.length,
      onPrevStudent: _roster.length > 1 ? () => _stepStudent(-1) : null,
      onNextStudent: _roster.length > 1 ? () => _stepStudent(1) : null,
      online: !s.isPaper,
      bookletFrom: _sample?.bookletFrom,
    );
    final actions = _actions(context, s);
    final canStudio = !AppConfig.disableList.contains('exam.paper_designer');
    return DeliverPageView(
      title: widget.page.title,
      line: deliverHeroLine(
          course: widget.page.course, students: s.isPaper ? _roster.length : 0, versions: [for (final v in s.versions.items) v.code], named: s.isPaper && _roster.isNotEmpty),
      onStudio: canStudio ? _studio : null,
      onVersions: _versions,
      hasVersions: s.versions.items.isNotEmpty,
      preview: preview,
      actions: actions,
    );
  }

  List<Widget> _actions(BuildContext context, DeliverSource s) {
    final c = context.colors;
    final paper = s.isPaper;
    final showStudents = paper && _roster.isNotEmpty;
    final canEmail = !AppConfig.disableList.contains(kDeliverEmailFeatureKey);
    final owed = paper ? deliverVersionsOwed(s.plan, s.versions.items.length) : null;
    final noOneToName = paper && s.hasCourse && s.plan?.personal == true && _scopeSettled && _roster.isEmpty && _rosterError == null;
    return [
      if (noOneToName)
        TeaBanner(
              key: const ValueKey('deliver.plan.noStudents'),
              icon: Icons.groups_outlined,
              text: t('خططت لنسخة لكل طالب، لكن لا يوجد طلاب مسجلون في هذا المقرر بعد. ستظهر النسخ الشخصية هنا عند تسجيلهم، ويمكنك حتى ذلك الحين طباعة نسخة عامة.',
                  'You planned a copy for each student, but no students are enrolled in this course yet. Personal copies appear here once they join; until then you can print a general copy.')),
      if (owed != null)
        TeaBanner(
              key: const ValueKey('deliver.plan.versions'),
              icon: Icons.shuffle_rounded,
              text: teaDigits(t('خططت لهذا الاختبار ${versionsCountText(owed)}، ولم تُنشأ بعد.', 'You planned ${versionsCountText(owed)} for this exam. They are not made yet.')),
              action: AppButton.link(label: t('إنشاؤها', 'Make them'), onPressed: () => _versions(count: owed))),
      if (s.versions.stale)
        TeaBanner(
              icon: Icons.warning_amber_rounded,
              color: c.warning,
              text: versionsStaleText,
              action: AppButton.link(label: t('إعادة الإنشاء', 'Regenerate'), onPressed: _versions)),
      if (_rosterError != null && !s.versions.stale)
        TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _rosterError!),
      if (!paper)
        TeaBanner(icon: Icons.phone_iphone_rounded, text: t('هذا اختبار إلكتروني يؤديه الطلاب في التطبيق. الطباعة هنا للمراجعة أو كنسخة احتياطية.', 'This exam is taken in the app. Printing here is for review or as a backup.')),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (canEmail) ...[
            AppTabs(
                key: const ValueKey('deliver.way'),
                expand: true,
                items: [AppTabItem(t('طباعة', 'Print')), AppTabItem(t('بريد إلكتروني', 'Email'))],
                index: _emailTab ? 1 : 0,
                onChanged: (i) => setState(() => _emailTab = i == 1)),
            AppSpace.gapMd,
          ],
          if (canEmail && _emailTab)
            DeliverEmailCard(
              canStudents: showStudents,
              studentCount: _roster.length,
              noEmailNames: _email?.missingNames ?? const [],
              coverageKnown: _email != null && !_email!.unreadable && _email!.namesKnown,
              earlyWarning: earlyEmailWarning(s.view.exam.startsAt, DateTime.now().toUtc()),
              deliveries: _deliveries,
              onStudents: _emailStudents,
              onWhole: _emailWhole,
            )
          else
            DeliverPrintCard(
              scope: _scope,
              onScope: (v) => setState(() {
                _scope = v;
                _scopeSettled = true;
              }),
              word: _word,
              onWord: (v) => setState(() => _word = v),
              studentCount: _roster.length,
              versionCount: s.versions.items.length,
              showStudents: showStudents,
              blank: _blank,
              onBlank: (v) => setState(() => _blank = v),
              busy: _printing,
              onPrint: _printing || s.versions.stale ? null : _print,
              onMore: _moreOptions,
              summary: DeliverSummaryCard(
                summary: deliverPrintSummary(
                    scope: _scope, format: paper ? s.format : AnswerFormat.online, booklet: _bookletOn, students: _roster.length, versions: s.versions.items.length, blank: _blank),
                pages: _filePages(s),
                bookletOffered: s.bookletOffered,
                booklet: _bookletOn,
                onBooklet: _printing
                    ? null
                    : (v) {
                        setState(() => _booklet = v);
                        _rebuildPreview();
                      },
              ),
            ),
        ]),
      ),
      if (!AppConfig.disableList.contains('exam.paper_designer')) DeliverCoverRow(text: coverSummaryText(s.cover, answerSide: paper), onChange: _printing ? null : _cover),
      // sheets the teacher already has are only read, never printed here (D-687)
      if (paper && s.bubble && s.sheetPlan?.bubble != BubbleSource.have && !AppConfig.disableList.contains(kExamOmrFeatureKey))
        _Part(
          title: t('أوراق التظليل', 'Bubble answer sheets'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('يجيب الطلاب عليها، فاطبعها مع ورقة الأسئلة.', 'Students answer on these, so print them with the question paper.'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w400, height: 1.6)),
            AppSpace.gapSm,
            AppButton.secondary(label: t('طباعة أوراق التظليل', 'Print bubble sheets'), icon: Icons.grid_on_rounded, expand: true, onPressed: () => showOmrSheetsSheet(context, examId: _id)),
          ]),
        ),
      if (paper && s.sheetPlan?.answerSheet == true && !AppConfig.disableList.contains(kExamAnswerSheetFeatureKey))
        _Part(
          title: t('أوراق الإجابة الكتابية', 'Written answer sheets'),
          child: AnswerSheetPrintCard(
            plan: s.sheetPlan!,
            blank: _nb2Blank,
            onBlank: (v) => setState(() => _nb2Blank = v),
            busy: _nb2Busy,
            error: _nb2Error,
            onDownload: () => _answerSheets(s.sheetPlan!),
          ),
        ),
      _Part(
        title: t('محتوى الورقة', 'What is on the paper'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TeaRow(
              icon: Icons.edit_outlined,
              tone: c.kit.primaryTone,
              title: t('تعديل الأسئلة', 'Edit the questions'),
              subtitle: t('الاستوديو يغيّر شكل الورقة فقط.', 'Studio only changes how the paper looks.'),
              last: !(paper && s.hasCourse),
              trailing: Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
              onTap: _questions),
          if (paper && s.hasCourse)
            TeaRow(
                key: const ValueKey('deliver.identifiers'),
                icon: Icons.badge_outlined,
                tone: c.kit.ok,
                title: t('ما يُطبع تحت اسم الطالب', 'Printed under the name'),
                subtitle: s.printed.isEmpty ? t('لم تحدد شيئًا بعد', 'Nothing chosen yet') : s.printed.map((p) => p.label).join(t('، ', ', ')),
                last: true,
                trailing: TeaLink(t('تغيير', 'Change')),
                onTap: _identifiers),
        ]),
      ),
    ];
  }

  /// The file's pages: the sample copy's times the copies; null while the sample is not read.
  int? _filePages(DeliverSource s) {
    final one = _sample?.pages.length ?? 0;
    if (one == 0) return null;
    final copies = switch (_scope) {
      DeliverScope.students => _roster.length,
      DeliverScope.versions => s.versions.items.isEmpty ? 1 : s.versions.items.length,
      DeliverScope.blank => _blank,
    };
    return one * copies;
  }
}

/// "18 students, versions A and B, every paper with the student's name": the hero's line.
String deliverHeroLine({required String course, required int students, required List<String> versions, required bool named}) {
  final parts = [
    if (course.isNotEmpty) course,
    if (students > 0) countText(students, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالبًا', en1: '1 student', en: '{n} students'),
    if (versions.length > 1) '${versionsCountText(versions.length)} (${versions.join(t(' و', ', '))})',
    if (named) t('كل ورقة باسم الطالب ورمزه', 'every paper with the student\'s name and code'),
  ];
  return parts.isEmpty ? '' : '${parts.join(t('، ', ', '))}.';
}

/// The page in plain values (Tea2Exams deliver; the screen and the renders draw it): the hero with Studio and the
/// versions, the real pages, and beside them the ways to hand them out.
class DeliverPageView extends StatelessWidget {
  const DeliverPageView({super.key, required this.title, required this.preview, required this.actions, this.line = '', this.onStudio, this.onVersions, this.hasVersions = false});
  final String title, line;
  final Widget preview;
  final List<Widget> actions;
  final VoidCallback? onStudio, onVersions;
  final bool hasVersions;

  static const double _side = 380;

  @override
  Widget build(BuildContext context) => T2HeroScroll(
        hero: TeaHero(
          kicker: t('تجهيز الاختبار وتسليمه', 'Print and deliver'),
          title: title,
          subtitle: line.isEmpty ? null : line,
          phoneGhosts: true,
          ghosts: [
            if (onStudio != null) TeaGlass(key: const ValueKey('deliver.studio'), label: t('تعديل في الاستوديو', 'Edit in Studio'), icon: Icons.edit_outlined, onTap: onStudio),
            if (onVersions != null)
              TeaGlass(key: const ValueKey('deliver.versions'), label: hasVersions ? t('النماذج', 'Versions') : t('إنشاء نماذج', 'Make versions'), icon: Icons.layers_outlined, onTap: onVersions),
          ],
        ),
        children: [TeaSplit(main: [preview], aside: actions, side: _side)],
      );
}

class _Part extends StatelessWidget {
  const _Part({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: AppType.section(context)),
          AppSpace.gapXs,
          child,
        ]),
      );
}

/// The real pages: a page strip on a phone, a column on a wide screen; tap a page to see it large.
class DeliverPreviewPane extends StatefulWidget {
  const DeliverPreviewPane({
    super.key,
    required this.pages,
    required this.busy,
    this.versions = const [],
    this.version,
    this.onVersion,
    this.studentName,
    this.studentIndex = 0,
    this.studentCount = 0,
    this.onPrevStudent,
    this.onNextStudent,
    this.online = false,
    this.bookletFrom,
  });

  /// Where the answer booklet's pages start in [pages] (null = no booklet): the pane then offers Question paper / Booklet.
  final int? bookletFrom;

  /// Null while the first preview is being made.
  final List<ReplayedPage>? pages;
  final bool busy, online;
  final List<String> versions;
  final String? version;
  final ValueChanged<String?>? onVersion;
  final String? studentName;
  final int studentIndex, studentCount;
  final VoidCallback? onPrevStudent, onNextStudent;

  @override
  State<DeliverPreviewPane> createState() => _DeliverPreviewPaneState();
}

class _DeliverPreviewPaneState extends State<DeliverPreviewPane> {
  bool _showBooklet = false;

  /// The page's width on a wide desk.
  static const double _paper = 440;

  void _zoom(ReplayedPage p) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(AppSpace.md),
          child: InteractiveViewer(maxScale: 5, child: Center(child: ReplayedPageView(page: p))),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final w = widget;
    final split = w.pages != null && w.bookletFrom != null && w.bookletFrom! > 0 && w.bookletFrom! < w.pages!.length ? w.bookletFrom : null;
    final showBooklet = split != null && _showBooklet;
    final pages = split == null ? w.pages : (showBooklet ? w.pages!.sublist(split) : w.pages!.sublist(0, split));
    final count = pages == null
        ? null
        : countText(pages.length, ar1: 'صفحة واحدة', ar2: 'صفحتان', arFew: '{n} صفحات', arMany: '{n} صفحة', en1: '1 page', en: '{n} pages');
    final version = w.version == null || w.versions.length < 2 ? null : t('نموذج ${w.version}', 'version ${w.version}');
    Widget step(Key key, String label, {required bool back, VoidCallback? onTap}) => AppButton.secondary(
        key: key,
        label: label,
        size: AppButtonSize.sm,
        icon: back ? Icons.chevron_left_rounded : null,
        trailingIcon: back ? null : Icons.chevron_right_rounded,
        onPressed: onTap);
    final head = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (w.studentName != null)
        LayoutBuilder(builder: (context, box) {
          final prev = step(const ValueKey('deliver.prev'), teaWide(context) ? t('الطالب السابق', 'Previous student') : t('السابق', 'Previous'), back: true, onTap: w.onPrevStudent);
          final next = step(const ValueKey('deliver.next'), t('التالي', 'Next'), back: false, onTap: w.onNextStudent);
          final who = Column(children: [
            Text(w.studentName!, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.bodyStrong(context)),
            Text(
                [t('${appNumber(w.studentIndex + 1)} من ${appNumber(w.studentCount)}', '${w.studentIndex + 1} of ${w.studentCount}'), ?version].join(t('، ', ', ')),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context)),
          ]);
          // a small phone or large text: the name over the two steps
          if (box.maxWidth < 300 * MediaQuery.textScalerOf(context).scale(1)) {
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              who,
              AppSpace.gapXs,
              Wrap(alignment: WrapAlignment.spaceBetween, spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [prev, next]),
            ]);
          }
          return Row(children: [prev, AppSpace.gapXs, Expanded(child: who), AppSpace.gapXs, next]);
        })
      else ...[
        Text(t('معاينة الورقة الحقيقية', 'The real paper'), textAlign: TextAlign.center, style: AppType.bodyStrong(context)),
        Text(
            [w.online ? t('هكذا ستبدو النسخة المطبوعة', 'How the printed copy will look') : t('نسخة فارغة بلا اسم طالب', 'A blank copy, no student name'), ?count].join(t('، ', ', ')),
            textAlign: TextAlign.center,
            style: AppType.meta(context)),
      ],
      if (split != null) ...[
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppChoiceChip(
              key: const ValueKey('deliver.preview.paper'),
              label: printDocLabel(PrintDoc.questionPaper),
              icon: Icons.description_outlined,
              selected: !showBooklet,
              onTap: () => setState(() => _showBooklet = false)),
          AppChoiceChip(
              key: const ValueKey('deliver.preview.booklet'),
              label: printDocLabel(PrintDoc.booklet),
              icon: Icons.menu_book_outlined,
              selected: showBooklet,
              onTap: () => setState(() => _showBooklet = true)),
        ]),
      ],
      if (w.versions.length > 1) ...[
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final v in w.versions) AppChip(label: '${t('نموذج', 'Version')} $v', selected: w.version == v, onTap: () => w.onVersion?.call(v)),
        ]),
      ],
      const SizedBox(height: AppSpace.sm),
    ]);
    // the paper lies on a grey desk, nothing else on it
    return Container(
        padding: EdgeInsets.all(teaWide(context) ? AppSpace.ml : AppSpace.md),
        decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.card), boxShadow: AppShadow.card(context)),
        child: LayoutBuilder(builder: (context, box) {
      final body = pages == null
          ? Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _paper), child: AspectRatio(aspectRatio: 0.72, child: AppSkeletonBox(radius: AppRadius.chip, height: double.infinity))))
          : pages.isEmpty
              ? AppEmpty(icon: Icons.broken_image_outlined, title: t('تعذّر عرض المعاينة', 'The preview could not be drawn'), message: t('الطباعة ما زالت تعمل.', 'Printing still works.'))
              : box.maxWidth >= 560
                  ? Column(children: [
                      for (final p in pages)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpace.sm),
                          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: _paper), child: GestureDetector(onTap: () => _zoom(p), child: ReplayedPageView(page: p))),
                        ),
                    ])
                  : SizedBox(
                      height: (box.maxWidth * 1.3).clamp(280.0, 520.0),
                      child: PageView.builder(
                        controller: PageController(viewportFraction: .92),
                        itemCount: pages.length,
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                          child: Center(child: GestureDetector(onTap: () => _zoom(pages[i]), child: ReplayedPageView(page: pages[i]))),
                        ),
                      ),
                    );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head,
        AnimatedOpacity(opacity: w.busy ? .45 : 1, duration: AppMotion.of(context).base, child: body),
        if (w.busy && pages != null) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(t('جارٍ تحديث المعاينة ...', 'Updating the preview ...'), textAlign: TextAlign.center, style: AppType.meta(context)),
        ],
      ]);
    }));
  }
}

class DeliverPrintCard extends StatelessWidget {
  const DeliverPrintCard({
    super.key,
    required this.scope,
    required this.onScope,
    required this.word,
    required this.onWord,
    required this.studentCount,
    required this.versionCount,
    required this.showStudents,
    required this.blank,
    required this.onBlank,
    required this.onPrint,
    required this.onMore,
    this.busy = false,
    this.summary,
  });

  final DeliverScope scope;
  final ValueChanged<DeliverScope> onScope;
  final bool word, showStudents, busy;
  final ValueChanged<bool> onWord;
  final int studentCount, versionCount, blank;
  final ValueChanged<int> onBlank;
  final VoidCallback? onPrint;
  final VoidCallback onMore;

  /// "What will be printed", between the file and the button.
  final Widget? summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fileWord = word ? 'Word' : 'PDF';
    final label = switch (scope) {
      DeliverScope.students => countText(studentCount,
          ar1: 'طباعة نسخة واحدة في ملف $fileWord', ar2: 'طباعة نسختين في ملف $fileWord واحد', arFew: 'طباعة {n} نسخ في ملف $fileWord واحد', arMany: 'طباعة {n} نسخة في ملف $fileWord واحد',
          en1: 'Print 1 copy in one $fileWord', en: 'Print {n} copies in one $fileWord'),
      DeliverScope.versions => versionCount > 1 ? t('طباعة كل النماذج في ملف $fileWord واحد', 'Print all versions in one $fileWord') : t('تنزيل ملف $fileWord', 'Download the $fileWord'),
      DeliverScope.blank => countText(blank,
          ar1: 'طباعة نسخة فارغة واحدة', ar2: 'طباعة نسختين فارغتين', arFew: 'طباعة {n} نسخ فارغة', arMany: 'طباعة {n} نسخة فارغة', en1: 'Print 1 blank copy', en: 'Print {n} blank copies'),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TeaOption(
          key: const ValueKey('deliver.pdf'),
          inline: true,
          icon: Icons.description_outlined,
          tone: c.kit.error,
          title: 'PDF',
          hint: t('موصى به، يُطبع بالشكل نفسه', 'Recommended, prints exactly like this'),
          selected: !word,
          onTap: () => onWord(false)),
      AppSpace.gapSm,
      TeaOption(
          key: const ValueKey('deliver.word'),
          inline: true,
          icon: Icons.description_outlined,
          tone: c.kit.primaryTone,
          title: 'Word',
          hint: word
              ? t('يرتّب الصفحات بنفسه، فراجع نسخة قبل طباعة الكل', 'It lays out the pages itself: check one copy first')
              : t('إن أردت التعديل قبل الطباعة', 'To edit it before printing'),
          selected: word,
          onTap: () => onWord(true)),
      AppSpace.gapSm,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        if (showStudents)
          AppChip(
              key: const ValueKey('deliver.scope.students'), label: t('نسخة لكل طالب', 'A copy per student'), selected: scope == DeliverScope.students, onTap: () => onScope(DeliverScope.students)),
        AppChip(
            key: const ValueKey('deliver.scope.versions'),
            label: versionCount > 1 ? t('كل نموذج مرة', 'Each version once') : t('نسخة واحدة', 'One copy'),
            selected: scope == DeliverScope.versions,
            onTap: () => onScope(DeliverScope.versions)),
        AppChip(key: const ValueKey('deliver.scope.blank'), label: t('نسخ فارغة', 'Blank copies'), selected: scope == DeliverScope.blank, onTap: () => onScope(DeliverScope.blank)),
      ]),
      if (scope == DeliverScope.blank)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xs),
          child: Row(children: [
            Expanded(child: Text(t('عدد النسخ', 'Number of copies'), style: AppType.label(context))),
            TeaStepper(value: '$blank', less: t('أقل', 'Less'), more: t('أكثر', 'More'), onMinus: blank > 1 ? () => onBlank(blank - 1) : null, onPlus: blank < 500 ? () => onBlank(blank + 1) : null),
          ]),
        ),
      if (summary != null) ...[AppSpace.gapSm, summary!],
      AppSpace.gapMd,
      Semantics(
        hint: label,
        child: AppButton.primary(
            key: const ValueKey('deliver.print'), label: t('جهّز ملف الطباعة', 'Prepare the print file'), icon: Icons.print_outlined, expand: true, busy: busy, onPressed: onPrint),
      ),
      AppSpace.gapXs,
      Center(child: TeaLink(key: const ValueKey('deliver.more'), t('خيارات أخرى: نموذج الإجابة، Excel', 'More: answer key, Excel'), onTap: onMore)),
    ]);
  }
}

/// "Cover page": what the covers are, and Change (the cover picker, D-730).
class DeliverCoverRow extends StatelessWidget {
  const DeliverCoverRow({super.key, required this.text, this.onChange});
  final String text;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) => AppCard(
        key: const ValueKey('deliver.cover'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(t('الغلاف', 'Cover page'), style: AppType.section(context))),
            TeaLink(key: const ValueKey('deliver.cover.change'), t('تعديل', 'Change'), onTap: onChange),
          ]),
          Text(text, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(fontWeight: FontWeight.w400, height: 1.6)),
        ]),
      );
}

class DeliverEmailCard extends StatelessWidget {
  const DeliverEmailCard({
    super.key,
    required this.canStudents,
    required this.studentCount,
    required this.noEmailNames,
    required this.coverageKnown,
    required this.deliveries,
    required this.onStudents,
    required this.onWhole,
    this.earlyWarning,
  });

  final bool canStudents, coverageKnown;
  final int studentCount;
  final List<String> noEmailNames;
  final String? earlyWarning;
  final List<ExamDelivery> deliveries;
  final VoidCallback onStudents, onWhole;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget row(IconData icon, String title, String body, VoidCallback? tap, Key key) => TeaRow(
          key: key,
          icon: icon,
          tone: key == const ValueKey('deliver.email.students') ? c.kit.ok : c.kit.primaryTone,
          title: title,
          subtitle: body,
          last: key != const ValueKey('deliver.email.students'),
          trailing: Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
          onTap: tap,
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (earlyWarning != null) ...[
        TeaBanner(icon: Icons.schedule_rounded, color: c.warning, text: earlyWarning!),
        const SizedBox(height: AppSpace.xs),
      ],
      if (canStudents)
        row(
            Icons.groups_rounded,
            t('لكل طالب نسخته', 'Each student gets their own copy'),
            !coverageKnown
                ? t('نخبرك بعد الإرسال بمن لا يملك بريدًا.', 'We will tell you after sending who has no email.')
                : noEmailNames.isEmpty
                    ? t('كل الطلاب لديهم بريد.', 'Every student has an email.')
                    : t('بلا بريد: ${namesText(noEmailNames)}', 'No email: ${namesText(noEmailNames)}'),
            onStudents,
            const ValueKey('deliver.email.students')),
      row(Icons.forward_to_inbox_rounded, t('الاختبار كاملًا إلى عنوان واحد', 'The whole exam to one address'), t('للجنة أو لزميل أو للمطبعة.', 'For a committee, a colleague or the print shop.'), onWhole,
          const ValueKey('deliver.email.whole')),
      if (deliveries.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(t('سجل الإرسال', 'Sent so far'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
        for (final d in deliveries.take(10)) DeliveryRow(delivery: d),
      ],
    ]);
  }
}

class DeliveryRow extends StatelessWidget {
  const DeliveryRow({super.key, required this.delivery});
  final ExamDelivery delivery;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = delivery;
    final tone = switch (d.status) { 'sent' => AppTone.success, 'partial' => AppTone.warning, 'failed' => AppTone.danger, _ => AppTone.info };
    final when = d.createdAt == null ? '' : AppTime.dateTime(d.createdAt!);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xs),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(d.summary, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600))),
          const SizedBox(width: AppSpace.xs),
          AppStatusBadge(label: d.statusText, tone: tone, dense: true),
        ]),
        if (when.isNotEmpty || d.createdBy.isNotEmpty) Text([if (when.isNotEmpty) when, if (d.createdBy.isNotEmpty) d.createdBy].join(' · '), style: AppType.meta(context).copyWith(color: c.textLight)),
        if (d.failedText != null) Text(d.failedText!, key: const ValueKey('deliver.row.failed'), style: AppType.meta(context).copyWith(color: appInk(context, c.danger))),
        if (d.noEmail.isNotEmpty) Text(teaDigits(t('بلا بريد: ${namesText([for (final x in d.noEmail) x.name])}', 'No email: ${namesText([for (final x in d.noEmail) x.name])}')), style: AppType.meta(context).copyWith(color: c.warning)),
      ]),
    );
  }
}

/// Plain values of a long build.
class BuildProgress {
  const BuildProgress({required this.title, this.done = 0, this.total = 0});
  final String title;
  final int done, total;
  double get value => total <= 0 ? 0 : done / total;
}

class BuildProgressDialog extends StatelessWidget {
  const BuildProgressDialog({super.key, required this.progress, required this.onCancel});
  final BuildProgress progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    // Back must not close it: the build would carry on with no Cancel, and the `finally` that closes it would pop the page instead
    return PopScope(
      canPop: false,
      child: Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(progress.title, style: AppType.section(context)),
            const SizedBox(height: AppSpace.sm),
            AppProgressBar(value: progress.total <= 0 ? null : progress.value * 100, height: AppSpace.xs),
            const SizedBox(height: AppSpace.xs),
            Text(t('يعمل على هذا الجهاز، لا تغلق هذه الصفحة.', 'This runs on this device. Keep this page open.'), style: AppType.meta(context)),
            const SizedBox(height: AppSpace.xs),
            Align(alignment: AlignmentDirectional.centerEnd, child: AppButton.link(key: const ValueKey('deliver.cancel'), label: t('إلغاء', 'Cancel'), onPressed: onCancel)),
          ]),
        ),
      ),
      ),
    );
  }
}

enum EmailMode { students, whole }

class EmailCompose {
  const EmailCompose({this.to, this.message, this.word = false});
  final String? to, message;
  final bool word;
}

/// What goes out, to whom, and the honest warnings before it does.
class EmailComposeSheet extends StatefulWidget {
  const EmailComposeSheet({super.key, required this.mode, this.earlyWarning, this.count = 0, this.noEmailNames = const [], this.coverageKnown = false});
  final EmailMode mode;
  final String? earlyWarning;
  final int count;
  final List<String> noEmailNames;
  final bool coverageKnown;

  @override
  State<EmailComposeSheet> createState() => _EmailComposeSheetState();
}

class _EmailComposeSheetState extends State<EmailComposeSheet> {
  final _to = TextEditingController();
  final _message = TextEditingController();
  bool _word = false, _ack = false;

  @override
  void dispose() {
    _to.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final whole = widget.mode == EmailMode.whole;
    final address = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(_to.text.trim());
    final ready = (!whole || address) && (widget.earlyWarning == null || _ack);
    return AppSheetContent(icon: Icons.outgoing_mail, title: whole ? t('إرسال الاختبار كاملًا', 'Send the whole exam') : t('إرسال نسخة لكل طالب', 'Send each student their copy'), children: [
      if (!whole)
        Text(teaDigits(t('تُنشأ نسخة كل طالب (${widget.count}) على هذا الجهاز ثم تُرفع وتُرسل. لا يبقى الملف على الخادم بعد الإرسال.',
            'Each student\'s copy (${widget.count}) is built on this device, uploaded and sent. The file is not kept on the server afterwards.')), style: AppType.label(context).copyWith(height: 1.5)),
      if (!whole && widget.coverageKnown && widget.noEmailNames.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        TeaBanner(icon: Icons.mail_outline_rounded, color: c.warning, text: teaDigits(t('لن يصل إلى من لا بريد له: ${namesText(widget.noEmailNames)}', 'Will not reach those without an email: ${namesText(widget.noEmailNames)}'))),
      ],
      if (whole) AppField(key: const ValueKey('deliver.to'), controller: _to, label: t('البريد الإلكتروني', 'Email address'), ltr: true, keyboard: TextInputType.emailAddress, onChanged: (_) => setState(() {})),
      const SizedBox(height: AppSpace.sm),
      AppField(controller: _message, label: t('رسالة قصيرة (اختياري)', 'A short note (optional)'), maxLines: 3),
      const SizedBox(height: AppSpace.sm),
      Wrap(spacing: AppSpace.xs, children: [
        AppChoiceChip(label: 'PDF', icon: Icons.picture_as_pdf_rounded, selected: !_word, onTap: () => setState(() => _word = false)),
        AppChoiceChip(label: 'Word', icon: Icons.description_rounded, selected: _word, onTap: () => setState(() => _word = true)),
      ]),
      if (widget.earlyWarning != null) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(icon: Icons.schedule_rounded, color: c.warning, text: widget.earlyWarning!),
        AppSwitchTile(key: const ValueKey('deliver.ack'), title: t('أفهم ذلك، أرسل قبل الموعد', 'I understand, send before the start'), value: _ack, dense: true, onChanged: (v) => setState(() => _ack = v)),
      ],
      const SizedBox(height: AppSpace.sm),
      AppPrimaryButton(
          key: const ValueKey('deliver.send'),
          label: t('إرسال', 'Send'),
          icon: Icons.send_rounded,
          onPressed: ready ? () => Navigator.of(context).pop(EmailCompose(to: _to.text.trim(), message: _message.text.trim(), word: _word)) : null),
    ]);
  }
}
