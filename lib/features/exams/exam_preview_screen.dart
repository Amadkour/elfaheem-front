// «معاينة الاختبار» (D-2780; plan D:/platform/EXAMKEY_PLAN.md §1): the teacher sees the exam exactly as a student gets it
// (the sitting's own ExamQuestionCard over the server's byte-identical body), answers locally to try it, and flips to
// «نموذج الإجابة»: the same cards read-only with the right answer, the marks and, for open types, the model text and
// rubric. Nothing is saved, no attempt exists, nothing is graded here: the app shows what the server sent.
//
// ExamPreviewScreen loads (1 GET per view / version / reshuffle; the mode switch is local); ExamPreviewBody is the
// plain-values page the layout harness pumps.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_answer_key.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart';
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_taking.dart';
import 'package:flutter_education_app/features/exams/exam_taking_screen.dart' show ExamQuestionCard;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/utils/widget/base_page.dart';

Future<void> openExamPreview(BuildContext context, {required int examId, required String title, bool initialKey = false}) =>
    Navigator.of(context).push(MaterialPageRoute(
        settings: const RouteSettings(name: '/exam-preview'), builder: (_) => ExamPreviewScreen(examId: examId, title: title, initialKey: initialKey)));

/// The correct answer as readable text for a question the server gave no `key_display` for (matching, ordering, blanks,
/// a number): resolved against the body's own lists. Null when there is nothing to say (an option type, an open one).
String? previewDisplayOf(PreviewQuestion q) {
  if (q.keyDisplay != null) return q.keyDisplay;
  final k = q.key;
  String list(Object? v) => v is List ? [for (final e in v) if (e is List) e.join(' / ') else '$e'].where((s) => s.isNotEmpty).join('، ') : '${v ?? ''}';
  switch (q.type) {
    case 'fill_blank':
      final b = k['blanks'];
      if (b is! List || b.isEmpty) return null;
      return [for (var i = 0; i < b.length; i++) '${i + 1}) ${b[i] is List ? (b[i] as List).join(' / ') : b[i]}'].join('   ');
    case 'numeric':
      final v = k['value'];
      if (v == null) return null;
      final tol = k['tolerance'];
      final unit = '${k['unit'] ?? ''}'.trim();
      return [appDigits('$v'), if (tol != null && '$tol' != '0') '± ${appDigits('$tol')}', if (unit.isNotEmpty) unit].join(' ');
    case 'ordering':
      final items = [for (final e in (q.body['items'] as List? ?? const [])) '$e'];
      final o = k['order'];
      if (o is! List || o.isEmpty) return null;
      return [for (var i = 0; i < o.length; i++) '${i + 1}) ${o[i] is int && (o[i] as int) >= 0 && (o[i] as int) < items.length ? items[o[i] as int] : o[i]}'].join('   ');
    case 'matching':
      final left = [for (final e in (q.body['left'] as List? ?? const [])) '$e'];
      final right = [for (final e in (q.body['right'] as List? ?? const [])) '$e'];
      final p = k['pairs'];
      if (p is! List || p.isEmpty) return null;
      String side(Object? x, List<String> from) => x is int && x >= 0 && x < from.length ? from[x] : '$x';
      final rows = <String>[];
      for (final e in p) {
        if (e is List && e.length >= 2) {
          rows.add('${side(e[0], left)} ← ${side(e[1], right)}');
        } else if (e is Map) {
          final l = e['left'] ?? e['l'], r = e['right'] ?? e['r'];
          if (l != null && r != null) rows.add('${side(l, left)} ← ${side(r, right)}');
        }
      }
      return rows.isEmpty ? list(p) : rows.join('\n');
  }
  return null;
}

/// The reveal one previewed question draws in key mode: the server's key ids, text and rubric, plus a readable answer
/// for the types that have no option to tick.
QuestionReveal previewReveal(PreviewQuestion q) {
  final r = QuestionReveal.fromPreview(q);
  if (r.display != null && r.display!.isNotEmpty) return r;
  return QuestionReveal(correctIds: r.correctIds, modelText: r.modelText, rubric: r.rubric, display: previewDisplayOf(q), verdict: r.verdict);
}

String _plain(double p) => appDigits(p == p.roundToDouble() ? p.round().toString() : p.toStringAsFixed(1));

String previewPointsText(double p) => t('${_plain(p)} درجة', '${_plain(p)} ${p == 1 ? 'mark' : 'marks'}');

String previewFormLabel(String f) => t('النموذج $f', 'Version $f');

/// The plain page: the mode switch, a one-line notice, the tools (folded), then ONE question at a time in the sitting's
/// own card with previous / next, like the student's page. It fills the height it is given (the card scrolls inside).
/// [onAnswer] receives the local answer.
class ExamPreviewBody extends StatefulWidget {
  const ExamPreviewBody({
    super.key,
    required this.paper,
    required this.keyMode,
    required this.onKeyMode,
    this.form,
    this.onForm,
    this.onReshuffle,
    this.onPrintKey,
    this.onPaperPreview,
    this.loadImage,
    this.onAnswer,
    this.busy = false,
    this.initialIndex = 0,
  });
  final PreviewPaper paper;
  final bool keyMode;
  final ValueChanged<bool> onKeyMode;
  final String? form;
  final ValueChanged<String>? onForm;

  /// «ترتيب آخر»: another seed. Null = the exam never reorders, so no button.
  final VoidCallback? onReshuffle;
  final VoidCallback? onPrintKey, onPaperPreview;

  /// A question's image through the exam-scoped media route.
  final Future<Uint8List> Function(int questionId, String mediaId)? loadImage;
  final void Function(PaperQuestion q, Map<String, dynamic> answer)? onAnswer;
  final bool busy;
  final int initialIndex;

  @override
  State<ExamPreviewBody> createState() => _ExamPreviewBodyState();
}

class _ExamPreviewBodyState extends State<ExamPreviewBody> {
  late int _i = widget.initialIndex;
  bool _tools = false;

  @override
  void didUpdateWidget(ExamPreviewBody old) {
    super.didUpdateWidget(old);
    if (!identical(old.paper, widget.paper)) _i = 0;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.paper;
    final exam = p.exam;
    final all = p.paper.all;
    final keyMode = widget.keyMode;
    final total = exam.totalPoints > 0 ? exam.totalPoints : p.pointsTotal;
    final open = p.openCount;
    final i = all.isEmpty ? 0 : _i.clamp(0, all.length - 1);
    final q = all.isEmpty ? null : all[i];
    final section = q == null ? null : p.paper.sections[q.sectionIndex];
    final pq = q == null ? null : p.questionOf(q.questionId);
    final note = !keyMode || pq == null
        ? ''
        : [
            if (pq.explanation != null) t('الشرح: ${pq.explanation}', 'Explanation: ${pq.explanation}'),
            if (pq.teacherNotes != null) t('ملاحظات للمعلم: ${pq.teacherNotes}', 'Teacher notes: ${pq.teacherNotes}'),
          ].join('\n');
    final load = widget.loadImage;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
        child: AppTabs(
            key: const ValueKey('exam.preview.mode'),
            expand: true,
            index: keyMode ? 1 : 0,
            onChanged: (v) => widget.onKeyMode(v == 1),
            items: [AppTabItem(t('كما يراه الطالب', 'As the student sees it')), AppTabItem(t('نموذج الإجابة', 'Model answer'))]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
        child: Row(children: [
          const Icon(Icons.visibility_outlined, size: AppIconSize.sm),
          AppSpace.gapXs,
          Expanded(
              child: Text(
                  t('هذي معاينة: إجاباتك ما تنحفظ وما تنسجل محاولة، والمؤقت والمراقبة واقفين.',
                      'This is a preview: your answers are not saved, no attempt is recorded, and the timer and proctoring are off.'),
                  key: const ValueKey('exam.preview.banner'),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.meta(context))),
          IconButton(
              key: const ValueKey('exam.preview.tools'),
              tooltip: t('تفاصيل وأدوات', 'Details and tools'),
              icon: Icon(_tools ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              onPressed: () => setState(() => _tools = !_tools)),
        ]),
      ),
      if (_tools)
        Flexible(
          flex: 0,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.35),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  if ((exam.durationMinutes ?? 0) > 0)
                    AppChip(
                        key: const ValueKey('exam.preview.duration'),
                        icon: Icons.timer_outlined,
                        label: t('المدة: ${appNumber(exam.durationMinutes!)} دقيقة', 'Duration: ${appNumber(exam.durationMinutes!)} min')),
                  for (final f in p.forms)
                    AppChip(
                        key: ValueKey('exam.preview.form.$f'),
                        label: previewFormLabel(f),
                        selected: f == (widget.form ?? p.form ?? p.forms.first),
                        onTap: widget.onForm == null ? null : () async => widget.onForm!(f)),
                ]),
                AppSpace.gapXs,
                Text(
                    [
                      countText(all.length, ar1: 'سؤال واحد', ar2: 'سؤالان', arFew: '{n} أسئلة', arMany: '{n} سؤالًا', en1: '1 question', en: '{n} questions'),
                      t('مجموع الدرجات ${_plain(total)}', 'Total marks ${_plain(total)}'),
                      if (keyMode && open > 0)
                        countText(open,
                            ar1: 'سؤال يُصحَّح يدويًا',
                            ar2: 'سؤالان يُصحَّحان يدويًا',
                            arFew: '{n} أسئلة تُصحَّح يدويًا',
                            arMany: '{n} سؤالًا يُصحَّح يدويًا',
                            en1: '1 question graded by hand',
                            en: '{n} questions graded by hand'),
                    ].join(' · '),
                    key: const ValueKey('exam.preview.summary'),
                    style: AppType.meta(context)),
                AppSpace.gapXs,
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
                  if (widget.onReshuffle != null)
                    AppButton.ghost(key: const ValueKey('exam.preview.reshuffle'), label: t('ترتيب آخر', 'Another order'), icon: Icons.shuffle_rounded, size: AppButtonSize.sm, onPressed: widget.busy ? null : widget.onReshuffle),
                  if (keyMode && widget.onPrintKey != null)
                    AppButton.ghost(key: const ValueKey('exam.preview.print'), label: t('طباعة نموذج الإجابة', 'Print the model answer'), icon: Icons.print_rounded, size: AppButtonSize.sm, onPressed: widget.onPrintKey),
                  if (widget.onPaperPreview != null)
                    AppButton.ghost(key: const ValueKey('exam.preview.paper'), label: t('معاينة الورقة المطبوعة', 'Preview the printed paper'), icon: Icons.description_outlined, size: AppButtonSize.sm, onPressed: widget.onPaperPreview),
                ]),
              ]),
            ),
          ),
        ),
      if (section != null && (section.oneWay || section.paper))
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
          child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
            if (section.oneWay) AppChip(icon: Icons.lock_outline_rounded, label: t('ما تقدر ترجع في هذا القسم', 'No going back in this section')),
            if (section.paper) AppChip(icon: Icons.edit_note_rounded, label: t('ينجاوب عليه في الورق', 'Answered on paper')),
          ]),
        ),
      Expanded(
        child: q == null || section == null
            ? AppEmpty(icon: Icons.quiz_outlined, title: t('ما فيه أسئلة في هذي المعاينة', 'No questions in this preview'))
            : ExamQuestionCard(
                key: ValueKey('exam.preview.q.${q.questionId}.${keyMode ? 'k' : 's'}'),
                question: q,
                section: section,
                number: i + 1,
                enabled: !keyMode && !section.paper,
                reveal: keyMode && pq != null ? previewReveal(pq) : null,
                pointsBadge: keyMode ? previewPointsText(q.points) : null,
                imageLoader: load == null ? null : (id) => load(q.questionId, id),
                onAnswer: (a) => widget.onAnswer?.call(q, a),
              ),
      ),
      if (note.isNotEmpty)
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.2),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.xs, AppSpace.md, 0),
            child: AppBanner(key: const ValueKey('exam.preview.note'), icon: Icons.lightbulb_outline_rounded, text: note),
          ),
        ),
      if (all.length > 1)
        Padding(
          padding: const EdgeInsets.all(AppSpace.sm),
          child: Row(children: [
            IconButton(
                key: const ValueKey('exam.preview.prev'),
                tooltip: t('السابق', 'Previous'),
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: i == 0 ? null : () => setState(() => _i = i - 1)),
            Expanded(
                child: Text(t('${appNumber(i + 1)} من ${appNumber(all.length)}', '${appNumber(i + 1)} of ${appNumber(all.length)}'),
                    key: const ValueKey('exam.preview.position'), textAlign: TextAlign.center, style: AppType.meta(context))),
            IconButton(
                key: const ValueKey('exam.preview.next'),
                tooltip: t('التالي', 'Next'),
                icon: const Icon(Icons.arrow_forward_rounded),
                onPressed: i == all.length - 1 ? null : () => setState(() => _i = i + 1)),
          ]),
        ),
    ]);
  }
}

class ExamPreviewScreen extends StatefulWidget {
  const ExamPreviewScreen({super.key, required this.examId, required this.title, this.initialKey = false, this.api});
  final int examId;
  final String title;
  final bool initialKey;
  final ExamAnswerKeyApi? api;

  @override
  State<ExamPreviewScreen> createState() => _ExamPreviewScreenState();
}

class _ExamPreviewScreenState extends State<ExamPreviewScreen> {
  late final ExamAnswerKeyApi _api = widget.api ?? ExamAnswerKeyApi();
  late bool _key = widget.initialKey;
  PreviewPaper? _paper;
  String? _form;
  int? _seed;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await _api.preview(widget.examId, form: _form, seed: _seed);
    if (!mounted) return;
    if (!r.ok) {
      setState(() {
        _busy = false;
        _error = keyCodeText(r);
      });
      return;
    }
    final p = PreviewPaper.fromJson(r.map);
    setState(() {
      _busy = false;
      _paper = p;
      _form = p.form ?? (p.forms.isEmpty ? null : p.forms.first);
      _seed = p.seed;
    });
  }

  Future<Uint8List> _image(int questionId, String mediaId) =>
      ApiClient().getBytes('${ExamEngineApi.base}/questions/$questionId/media/$mediaId', queryParams: {'exam_id': widget.examId});

  @override
  Widget build(BuildContext context) {
    final p = _paper;
    final paperExam = p != null && (p.exam.hasPaperFile || p.exam.delivery == 'paper');
    return BasePage(
      key: ValueKey('exam.preview.${widget.examId}'),
      enableFooterWidget: false,
      appBar: AppHeader(title: t('معاينة الاختبار', 'Exam preview'), subtitle: widget.title),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.reading.max),
          child: _error != null
              ? AppEmpty(icon: Icons.cloud_off_rounded, title: _error!, actionLabel: t('أعد المحاولة', 'Try again'), onAction: _load)
              : p == null
                  ? const Padding(padding: EdgeInsets.all(AppSpace.md), child: AppListSkeleton(items: 4))
                  : ExamPreviewBody(
              paper: p,
              keyMode: _key,
              onKeyMode: (v) => setState(() => _key = v),
              form: _form,
              onForm: (f) {
                _form = f;
                _load();
              },
              busy: _busy,
              onReshuffle: p.exam.canReshuffle
                  ? () {
                      _seed = math.Random().nextInt(1 << 30) + 1;
                      _load();
                    }
                  : null,
              onPrintKey: () => openExamPaper(context, examId: widget.examId),
              onPaperPreview: paperExam ? () => openExamDeliver(context, examId: widget.examId, title: widget.title) : null,
              loadImage: _image,
              onAnswer: (q, a) => setState(() => q.answer = a),
            ),
        ),
      ),
    );
  }
}
