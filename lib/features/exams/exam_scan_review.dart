// Scanned answer sheets (Phase 6, brief §7.5): the original page side by side with what the OCR read, low-confidence
// words marked, the transcription corrected by the teacher (graded again), and the unmatched queue for pages whose
// QR code could not be read. A bubble-sheet page (the engine answers 409 `omr_page_use_review` on its legacy image)
// opens the OMR page view instead: its signed, access-logged image, its state, and its decisions in the review queue
// (the student is set by the identifier item's `assign`, searched in the exam's audience).
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMapList, t;
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_features.dart' show examAutoCorrectAllowed, kExamAutoCorrectKey;
import 'package:flutter_education_app/features/exams/exam_paper_flow.dart';
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart' show ExamSetup, ExamSetupApi, kExamOmrFeatureKey;
import 'package:flutter_education_app/features/exams/paper/review/omr_review_page.dart';
import 'package:flutter_education_app/features/exams/paper/scan/omr_audience_picker.dart';
import 'package:flutter_education_app/features/exams/paper/scan/omr_paper_result.dart' show OmrFileName;
import 'package:flutter_education_app/features/exams/paper/scan/omr_scan.dart' show omrDetailOf;
import 'package:flutter_education_app/features/exams/paper/scan/omr_scan_section.dart';
import 'package:flutter_education_app/features/exams/paper/scan/scan_sources.dart';
import 'package:flutter_education_app/features/exams/paper/scan/scan_upload_view.dart';
import 'hub/tea_sections.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

/// The legacy page image, or — for a bubble-sheet page — the engine's answer that it must be opened in the OMR page
/// view (409 `omr_page_use_review`; the JSON body of a bytes request arrives as bytes).
Future<({Uint8List? image, bool omr})> probeScanPage(int pageId, {ApiClient? api}) async {
  try {
    final b = await (api ?? ApiClient()).getBytes('/api/v1/exam/scans/$pageId/image');
    return (image: b, omr: false);
  } on ApiException catch (e) {
    Object? body = e.body;
    if (body is List<int>) {
      try {
        body = jsonDecode(utf8.decode(body));
      } catch (_) {}
    }
    final code = omrDetailOf(body)['code']?.toString() ?? e.code;
    return (image: null, omr: code == 'omr_page_use_review');
  } catch (_) {
    return (image: null, omr: false);
  }
}

/// A page status in words: the bubble-sheet states on top of the written-answer ones.
String scanPageStatusText(String s) => switch (s) {
      'review' => t('تنتظر المراجعة', 'Waits for review'),
      'rejected' => t('مرفوضة — تحتاج صورة أوضح', 'Rejected — needs a clearer image'),
      'replaced' => t('استُبدلت بصورة أوضح', 'Replaced with a clearer image'),
      'dismissed' => t('نُحّيت', 'Set aside'),
      'purged' => t('حُذفت الصورة (مدة الاحتفاظ)', 'Image removed (retention)'),
      _ => scanStatusText(s),
    };

/// OCR words of one region; low-confidence ones are marked for the teacher (plain values, under the harness).
class OcrWordsView extends StatelessWidget {
  const OcrWordsView({super.key, required this.region});
  final OcrRegion region;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (region.words.isEmpty) {
      if (region.text.isEmpty) return Text(t('— لم يُقرأ نص —', '— no text read —'), style: appText(13.5, c: c.textMedium));
      return AutoDirText(region.text, style: appText(13.5, c: c.textMedium));
    }
    // the words run in the reading's own direction: English handwriting in the Arabic page is not laid out backwards
    final dir = contentDirection(region.words.map((w) => w.text).join(' ')) ?? Directionality.of(context);
    return Wrap(spacing: 4, runSpacing: 4, textDirection: dir, children: [
      for (final w in region.words)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: w.low ? BoxDecoration(color: c.danger.withValues(alpha: .12), borderRadius: BorderRadius.circular(4)) : null,
          child: Text(w.text, style: appText(13.5, c: w.low ? c.danger : c.textDark, w: w.low ? FontWeight.w700 : FontWeight.w500)),
        ),
    ]);
  }
}

/// The page image with the answer boxes outlined (normalised coordinates).
class ScanImageView extends StatelessWidget {
  const ScanImageView({super.key, required this.bytes, required this.regions});
  final Uint8List? bytes;
  final List<OcrRegion> regions;

  @override
  Widget build(BuildContext context) {
    if (bytes == null || bytes!.isEmpty) return const AppSkeletonBox(height: 280);
    return LayoutBuilder(builder: (_, box) {
      return InteractiveViewer(
        maxScale: 5,
        child: Stack(children: [
          Image.memory(bytes!, width: box.maxWidth, fit: BoxFit.fitWidth, gaplessPlayback: true),
          Positioned.fill(child: LayoutBuilder(builder: (_, b) => Stack(children: [
                for (final r in regions)
                  if (r.box.length == 4)
                    Positioned(left: r.box[0] * b.maxWidth, top: r.box[1] * b.maxHeight, width: r.box[2] * b.maxWidth, height: r.box[3] * b.maxHeight,
                        child: IgnorePointer(child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: AppAreaScope.of(context).ink, width: 2))))),
              ]))),
        ]),
      );
    });
  }
}

class ScanPageScreen extends StatelessWidget {
  const ScanPageScreen({super.key, required this.pageId, this.roster = const [], this.initialImage});
  final int pageId;

  /// The page image when the caller already fetched it.
  final Uint8List? initialImage;

  /// Students the exam knows (empty: the picker falls back to a typed id).
  final List<int> roster;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ScanView(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ScanView extends StatefulWidget {
  const _ScanView(this.page);
  final ScanPageScreen page;

  @override
  State<_ScanView> createState() => _ScanPageScreenState();
}

class _ScanPageScreenState extends State<_ScanView> {
  final _api = ExamReviewApi();
  ScanPageInfo? _page;
  Uint8List? _image;
  final Map<int, TextEditingController> _text = {};
  final _student = TextEditingController();
  final _question = TextEditingController();
  int? _picked;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _image = widget.page.initialImage;
    _load();
  }

  @override
  void dispose() {
    for (final c in _text.values) {
      c.dispose();
    }
    _student.dispose();
    _question.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final r = await _api.scan(widget.page.pageId);
    final img = _image ?? await _api.scanImage(widget.page.pageId);
    if (!mounted) return;
    setState(() {
      _image = img;
      if (!r.ok) return;
      _page = ScanPageInfo.fromJson(r.map);
      for (final reg in _page!.regions) {
        final q = reg.questionId;
        if (q == null) continue;
        _text.putIfAbsent(q, () => TextEditingController()).text = _page!.corrected['$q'] ?? reg.text;
      }
    });
  }

  Future<void> _save(int questionId) async {
    setState(() => _busy = true);
    final r = await _api.correct(widget.page.pageId, questionId: questionId, text: _text[questionId]!.text);
    if (!mounted) return;
    setState(() => _busy = false);
    appToast(r.ok ? t('حُفظ النص وسيُعاد تصحيحه', 'Saved — it will be graded again') : paperFailText(r.code, r.message), error: !r.ok);
    if (r.ok) _load();
  }

  Future<void> _assign() async {
    final id = _picked ?? parseStudentIds(_student.text).firstOrNull;
    if (id == null) return appToast(t('اختر الطالب أو أدخل رقمه', 'Choose a student or enter the id'), error: true);
    final q = _question.text.trim().isEmpty ? null : int.tryParse(_question.text.trim());
    if (_question.text.trim().isNotEmpty && q == null) return appToast(t('رقم السؤال غير صالح', 'Invalid question id'), error: true);
    setState(() => _busy = true);
    final r = await _api.assign(widget.page.pageId, studentId: id, questionId: q);
    if (!mounted) return;
    setState(() => _busy = false);
    appToast(r.ok ? t('أُسندت الصفحة وستُقرأ', 'Assigned — the page will be read') : paperFailText(r.code, r.message), error: !r.ok);
    if (r.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = _page;
    final c = context.colors;
    final image = ScanImageView(bytes: _image, regions: p?.regions ?? const []);
    final side = AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (p == null) const AppListSkeleton(items: 2, padding: EdgeInsets.zero),
        if (p != null) ...[
          TeaHead(p.unmatched ? t('لمن هذه الورقة؟', 'Whose page is this?') : t('ما قرأناه', 'What was read')),
          AppSpace.gapXs,
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            TeaBadge(scanStatusText(p.status), color: p.unmatched ? c.warning : null),
            for (final w in p.warnings) TeaBadge(qualityWarningText(w), color: c.danger, icon: Icons.warning_amber_rounded),
          ]),
          AppSpace.gapSm,
          if (p.unmatched) ...[
            TeaBanner(icon: Icons.qr_code_2_rounded, text: t('لم يُقرأ رمز الورقة — حدد الطالب', 'The sheet code could not be read — choose the student')),
            AppSpace.gapXs,
            StudentPickView(roster: widget.page.roster, selected: _picked, idController: _student, onSelect: (id) => setState(() => _picked = id)),
            AppSpace.gapXs,
            AppField(controller: _question, label: t('رقم السؤال (اختياري)', 'Question id (optional)'), keyboard: TextInputType.number, ltr: true),
            AppSpace.gapXs,
            AppButton.primary(label: t('إسناد', 'Assign'), expand: true, onPressed: _busy ? null : _assign, busy: _busy, icon: Icons.person_add_alt_1_rounded),
          ],
          for (final reg in p.regions)
            TeaBox(
              margin: const EdgeInsets.only(top: AppSpace.xs),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(teaDigits(reg.questionId == null ? t('الصفحة', 'Page') : t('السؤال #${reg.questionId}', 'Question #${reg.questionId}')), style: AppType.bodyStrong(context)),
                AppSpace.gapXs,
                OcrWordsView(region: reg),
                if (reg.questionId != null && !p.unmatched) ...[
                  AppSpace.gapXs,
                  AppField(controller: _text[reg.questionId]!, label: t('النص بعد التصحيح', 'Corrected text'), maxLines: 4),
                  AppSpace.gapXs,
                  Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: AppButton.primary(label: t('حفظ النص', 'Save text'), size: AppButtonSize.sm, onPressed: _busy ? null : () => _save(reg.questionId!))),
                ],
              ]),
            ),
        ],
      ]),
    );
    return TeaPage(
      pageKey: const ValueKey('exam.scan'),
      bar: t('الورقة الممسوحة', 'Scanned page'),
      kicker: t('الأوراق الممسوحة', 'Scanned pages'),
      title: p?.fileName ?? t('الورقة الممسوحة', 'Scanned page'),
      children: [
        T2Columns(start: [AppCard(child: image)], end: [side], startFlex: 1, endFlex: 1),
      ],
    );
  }
}

/// The exam's scanned pages, unmatched first.
class ExamScansScreen extends StatelessWidget {
  const ExamScansScreen({super.key, required this.examId, required this.examTitle, this.openPageId});
  final int examId;
  final String examTitle;
  final int? openPageId;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamScansPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamScansPage extends StatefulWidget {
  const _ExamScansPage(this.page);
  final ExamScansScreen page;

  @override
  State<_ExamScansPage> createState() => _ExamScansScreenState();
}

class _ExamScansScreenState extends State<_ExamScansPage> {
  final _api = ExamReviewApi();
  List<ScanPageInfo>? _pages;
  List<int> _roster = const [];
  List<int> _batches = const [];
  String? _busy; // sheets | upload | mapping | marks
  String? _summary;
  List<PaperProblem> _problems = const [];
  int? _lastBatch;
  bool _toolsOpen = false;

  /// The exam's paper format (D-151): bubble / both get the bubble-sheet tools (D-154 … D-159) first.
  ExamSetup? _setup;

  bool get _omrOn => !AppConfig.disableList.contains(kExamOmrFeatureKey);
  bool get _omr => (_setup?.isBubble ?? false) && _omrOn;

  /// "Exam paper only" (D-160): the written answers are reviewed on the OMR review page, each next to its crop.
  bool get _written => _setup?.delivery == 'paper' && _setup?.paperFormat == 'paper' && _omrOn;

  @override
  void initState() {
    super.initState();
    _load();
    _loadRoster();
    _loadSetup();
    if (widget.page.openPageId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _open(widget.page.openPageId!));
    }
  }

  Future<void> _load() async {
    final r = await _api.scans(widget.page.examId);
    if (!mounted || !r.ok) return;
    final pages = [for (final p in asMapList(r.map['items'])) ScanPageInfo.fromJson(p)]..sort((a, b) => (b.unmatched ? 1 : 0) - (a.unmatched ? 1 : 0));
    setState(() {
      _pages = pages;
      _batches = batchIdsOf(r.map);
    });
  }

  Future<void> _loadSetup() async {
    final r = await ExamSetupApi().setup(widget.page.examId);
    if (mounted && r.ok) setState(() => _setup = ExamSetup.fromJson(r.map));
  }

  Future<void> _loadRoster() async {
    final r = await _api.attempts(widget.page.examId);
    if (mounted && r.ok) setState(() => _roster = rosterFromAttempts(r.map));
  }

  void _result(String summary, List<PaperProblem> problems) => setState(() {
        _summary = summary;
        _problems = problems;
      });

  void _fail(EngineResult r) {
    final problems = parseProblems(r.detail['problems']);
    final text = paperFailText(r.code, r.message);
    if (problems.isNotEmpty) {
      _result(text, problems);
    } else {
      setState(() => _summary = null);
    }
    appToast(text, error: true);
  }

  Future<Uint8List?> _readFile(PlatformFile f) async {
    try {
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  Future<List<(String, Uint8List)>> _pick(List<String> ext, {bool many = false}) async {
    final picked = many
        ? await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ext)
        : [if (await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ext) case final f?) f];
    return [
      for (final f in picked)
        if (await _readFile(f) case final b?) (f.name, b)
    ];
  }

  /// "Upload scans": the source sheet (gallery on a phone, files, a scanner's folder), then the upload page — the
  /// pick's summary, the parts (one batch), the failures with Retry.
  Future<void> _upload() async {
    if (!examAutoCorrectAllowed()) return;               // D-301: the Super Admin's switch
    final pick = await showScanSourceSheet(context);
    if (pick == null || !mounted) return;
    setState(() => _busy = 'upload');
    final out = await Navigator.of(context).push<ScanUploadOutcome>(MaterialPageRoute(
        builder: (_) => ScanUploadPage(
              pick: pick,
              send: (files, batchId) => _api.uploadScans(widget.page.examId, files, batchId: batchId),
              onChooseAgain: (ctx) => showScanSourceSheet(ctx),
            )));
    if (!mounted) return;
    setState(() => _busy = null);
    if (out == null) return;
    if (out.batchId != null) {
      _lastBatch = out.batchId;
      _result(ScanUploadResult(batchId: out.batchId!, pages: out.pages, duplicates: out.duplicates).summary, const []);
    }
    _load();
  }

  Future<void> _mapping() async {
    final batch = await showAppSheet<int>(context, (_) => _BatchSheet(batches: _batches, initial: _lastBatch));
    if (batch == null || !mounted) return;
    final files = await _pick(const ['csv', 'xlsx']);
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = 'mapping');
    final r = await _api.scanMapping(widget.page.examId, files.first.$1, files.first.$2, batchId: batch);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!r.ok) return _fail(r);
    final m = MappingResult.fromJson(r.map);
    _result(m.summary, m.problems);
    _load();
  }

  Future<void> _marks() async {
    final files = await _pick(const ['csv', 'xlsx']);
    if (files.isEmpty || !mounted) return;
    setState(() => _busy = 'marks');
    final r = await _api.importMarks(widget.page.examId, files.first.$1, files.first.$2);
    if (!mounted) return;
    setState(() => _busy = null);
    if (!r.ok) return _fail(r);
    final m = MarksImportResult.fromJson(r.map);
    _result(m.summary, m.problems);
  }

  Future<void> _sheets() async {
    await showAppSheet<void>(context, (_) => _SheetsSheet(examId: widget.page.examId, api: _api));
  }

  Future<void> _open(int id) async {
    final nav = Navigator.of(context);
    if (_setup?.isBubble ?? false) {
      // a bubble-sheet page: the engine says so on the legacy image (409 omr_page_use_review)
      final probe = await probeScanPage(id);
      if (!mounted) return;
      if (probe.omr) {
        final itemId = await nav.push<int>(MaterialPageRoute(builder: (_) => OmrPaperPage(examId: widget.page.examId, pageId: id)));
        if (itemId != null && mounted) {
          await nav.push(MaterialPageRoute<void>(builder: (_) => OmrReviewPage(examId: widget.page.examId, initialItemId: itemId)));
        }
        if (mounted) _load();
        return;
      }
      await nav.push(MaterialPageRoute(builder: (_) => ScanPageScreen(pageId: id, roster: _roster, initialImage: probe.image)));
      if (mounted) _load();
      return;
    }
    await nav.push(MaterialPageRoute(builder: (_) => ScanPageScreen(pageId: id, roster: _roster)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pages = _pages;
    final tools = PaperToolsPanel(busy: _busy, onSheets: _sheets, onUpload: _upload, onMapping: _mapping, onMarks: _marks);
    return TeaPage(
      pageKey: const ValueKey('exam.scans'),
      bar: t('الأوراق الممسوحة', 'Scanned pages'),
      kicker: t('الأوراق الممسوحة', 'Scanned pages'),
      title: widget.page.examTitle,
      subtitle: t('ارفع أوراق الطلاب، وتابع ما قُرئ منها وما يحتاجك.', 'Upload the students\' papers; see what was read and what needs you.'),
      width: AppWidth.content,
      onRefresh: _load,
      children: [
        if (_omr) ...[
          ParentComponent(featureKey: kExamAutoCorrectKey, child: OmrScanSection(examId: widget.page.examId, examTitle: widget.page.examTitle, ownSheet: _setup?.template?.ownSheet ?? false, onChanged: _load)),
          // the written-answer tools stay reachable (QR answer sheets, mapping, marks import), folded away
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              TeaRow(
                key: const ValueKey('omr.other_tools'),
                icon: Icons.construction_rounded,
                title: t('أدوات ورقية أخرى', 'Other paper tools'),
                subtitle: t('أوراق الإجابة بالرمز، ملف الإسناد، استيراد الدرجات', 'QR answer sheets, mapping file, marks import'),
                trailing: Icon(_toolsOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textMedium),
                last: true,
                onTap: () => setState(() => _toolsOpen = !_toolsOpen),
              ),
              if (_toolsOpen) tools,
            ]),
          ),
        ] else ...[
          AppCard(child: tools),
          if (_written)
            ParentComponent(
                featureKey: kExamAutoCorrectKey,
                child: OmrScanSection(key: const ValueKey('omr.written'), examId: widget.page.examId, examTitle: widget.page.examTitle, bubble: false, onChanged: _load)),
        ],
        if (_summary != null) PaperResultView(summary: _summary!, problems: _problems),
        if (pages != null && pages.any((p) => p.retakeWarnings.isNotEmpty))
          ScanFileList(
            key: const ValueKey('scan.pages.retake'),
            title: t('أعد تصوير هذه الصفحات', 'Retake these pages'),
            rows: [
              for (final p in pages)
                if (p.retakeWarnings.isNotEmpty) (p.fileName ?? '#${p.id}', p.retakeWarnings.map(qualityWarningText).join(t('، ', '; '))),
            ],
            color: appInkOn(context, c.warning, c.cardBg),
          ),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            TeaHead(t('الصفحات الممسوحة', 'Scanned pages')),
            if (pages == null) const AppListSkeleton(items: 4, padding: EdgeInsets.only(top: AppSpace.sm)),
            if (pages != null && pages.isEmpty) AppEmpty(icon: Icons.document_scanner_outlined, title: t('لا توجد أوراق ممسوحة بعد', 'No scanned pages yet')),
            for (final p in pages ?? const <ScanPageInfo>[])
              InkWell(
                onTap: () => _open(p.id),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
                  decoration: p == pages!.last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
                  child: Row(children: [
                    AppIconBox(icon: p.unmatched ? Icons.help_outline_rounded : Icons.description_outlined, tone: p.unmatched ? c.kit.warn : null, size: TeaRow.glyph),
                    AppSpace.gapSm,
                    // two "scaled_1000237….jpg" told apart: the middle of a long name gives way, not its end
                    Expanded(
                        child: Align(
                            alignment: AlignmentDirectional.centerStart, child: OmrFileName(p.fileName ?? '#${p.id}', style: AppType.bodyStrong(context)))),
                    AppSpace.gapXs,
                    TeaBadge(scanPageStatusText(p.status),
                        color: p.unmatched || p.status == 'review' ? c.warning : (p.status == 'rejected' ? c.danger : c.textMedium)),
                  ]),
                ),
              ),
          ]),
        ),
      ],
    );
  }
}

/// Pick the batch a mapping file applies to (a batch id the uploads returned, or typed).
class _BatchSheet extends StatefulWidget {
  const _BatchSheet({required this.batches, this.initial});
  final List<int> batches;
  final int? initial;

  @override
  State<_BatchSheet> createState() => _BatchSheetState();
}

class _BatchSheetState extends State<_BatchSheet> {
  late final _ctl = TextEditingController(text: '${widget.initial ?? (widget.batches.isEmpty ? '' : widget.batches.first)}');

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(
      icon: Icons.assignment_ind_outlined,
      title: t('ملف الإسناد', 'Mapping file'),
      footer: AppButton.primary(
        expand: true,
        label: t('اختيار الملف', 'Choose the file'),
        icon: Icons.attach_file_rounded,
        onPressed: () {
          final id = int.tryParse(_ctl.text.trim());
          if (id == null) return appToast(t('أدخل رقم الدفعة', 'Enter the batch id'), error: true);
          Navigator.pop(context, id);
        },
      ),
      children: [
      TeaBanner(icon: Icons.info_outline_rounded, text: t('الأعمدة: student_id, file_name وسؤال اختياري question_id', 'Columns: student_id, file_name and an optional question_id')),
      const SizedBox(height: 10),
      if (widget.batches.isNotEmpty)
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final b in widget.batches.take(12))
            AppChoiceChip(label: '#$b', selected: _ctl.text.trim() == '$b', onTap: () => setState(() => _ctl.text = '$b')),
        ]),
      const SizedBox(height: 10),
      AppField(controller: _ctl, label: t('رقم الدفعة', 'Batch id'), keyboard: TextInputType.number, ltr: true),
    ]);
  }
}

/// Answer sheets: the exam's students chosen by name (`OmrAudiencePicker`) + a blank count, then save or share the PDF.
class _SheetsSheet extends StatefulWidget {
  const _SheetsSheet({required this.examId, required this.api});
  final int examId;
  final ExamReviewApi api;

  @override
  State<_SheetsSheet> createState() => _SheetsSheetState();
}

class _SheetsSheetState extends State<_SheetsSheet> {
  final _ids = TextEditingController();
  final _blank = TextEditingController(text: '0');
  Set<int> _selected = {};
  bool _busy = false;

  @override
  void dispose() {
    _ids.dispose();
    _blank.dispose();
    super.dispose();
  }

  Future<Uint8List?> _make() async {
    final ids = {..._selected, ...parseStudentIds(_ids.text)}.toList()..sort();
    final blank = int.tryParse(_blank.text.trim()) ?? 0;
    if (ids.isEmpty && blank <= 0) {
      appToast(paperCodeText('students_required'), error: true);
      return null;
    }
    setState(() => _busy = true);
    final bytes = await widget.api.sheetsPdf(widget.examId, studentIds: ids, blank: blank.clamp(0, 500));
    if (!mounted) return null;
    setState(() => _busy = false);
    if (bytes == null || bytes.isEmpty) {
      appToast(t('تعذر إنشاء الأوراق — تأكد من الطلاب والعدد', 'Could not create the sheets — check the students and the count'), error: true);
      return null;
    }
    return bytes;
  }

  String get _name => 'answer-sheets-${widget.examId}';

  Future<void> _download() async {
    final bytes = await _make();
    if (bytes == null) return;
    try {
      await FileSaver.instance.saveFile(name: _name, bytes: bytes, fileExtension: 'pdf', mimeType: MimeType.pdf);
      appToast(t('حُفظ الملف', 'File saved'));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      appToast(t('تعذر حفظ الملف', 'Could not save the file'), error: true);
    }
  }

  Future<void> _share() async {
    final bytes = await _make();
    if (bytes == null) return;
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: '$_name.pdf')], fileNameOverrides: ['$_name.pdf']));
    } catch (_) {
      appToast(t('تعذرت المشاركة', 'Could not share'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(icon: Icons.qr_code_2_rounded, title: t('أوراق الإجابة', 'Answer sheets'), children: [
      SheetsOptionsView(
        roster: const [], selected: _selected, idsController: _ids, blankController: _blank, busy: _busy,
        onToggle: (_) {},
        students: OmrAudiencePicker(examId: widget.examId, selected: _selected, onChanged: (s) => setState(() => _selected = s)),
        onSubmit: _download, onShare: _share,
      ),
    ]);
  }
}
