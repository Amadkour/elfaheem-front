// Phase 8 screens: the manager's appeals queue and decision sheet, the student's appeal sheet, exam analytics.
// Presentational parts (`AppealCard`, `ExamAnalyticsBody`, `ScoreHistogram`) take plain values and are tested under the
// layout harness (test/org/exam_insights_test.dart); the screens own the API calls.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ExamView, authoringError;
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_insights.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/exam_page_width.dart';
import 'package:flutter_education_app/features/exams/exam_review.dart' show scoreError;
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show kKeyFixFlags, keyFixCandidates, keyFixable;
import 'package:flutter_education_app/features/exams/hub/result/key_fix_sheet.dart' show openKeyFix;
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;

String _of(double? max) => max == null ? '' : ' / ${_n(max)}';

String _n(double? v) => v == null ? '—' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2));

// ── appeals ───────────────────────────────────────────────────────────────────────────────────────────────────

class AppealCard extends StatelessWidget {
  const AppealCard({super.key, required this.appeal, this.onClaim, this.onDecide, this.onWithdraw, this.studentName, this.onPhoto});

  /// Opens the attached photo (drawn only when the appeal has one).
  final VoidCallback? onPhoto;
  final Appeal appeal;

  /// The student's name (D-1135); the pseudonym under anonymous marking, else "Student #n" when it is not known.
  final String? studentName;
  final VoidCallback? onClaim;
  final VoidCallback? onDecide;
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final a = appeal;
    final color = switch (a.state) { 'accepted' => c.success, 'rejected' => c.danger, 'withdrawn' => c.textLight, _ => c.warning };
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          AppBadgePill(appealStateText(a.state), color: color),
          Text(a.questionLabel, style: appText(13.5, w: FontWeight.w700, c: c.textDark)),
          if (onClaim != null || onDecide != null)
            Text(studentName ?? t('الطالب ${a.studentLabel}', 'Student ${a.studentLabel}'), style: appText(12.5, c: c.textMedium)),
        ]),
        const SizedBox(height: 8),
        Text(a.reason, style: appText(13.5, c: c.textDark)),
        if (a.hasPhoto && onPhoto != null)
          TextButton.icon(
              key: ValueKey('appeal.photo.${a.id}'), onPressed: onPhoto, icon: const Icon(Icons.image_outlined), label: Text(t('الصورة المرفقة', 'The attached photo'))),
        const SizedBox(height: 6),
        Text(a.scoreAfter != null && a.scoreAfter != a.scoreBefore
                ? t('الدرجة: ${_n(a.scoreBefore)} ← ${_n(a.scoreAfter)}${_of(a.max)}', 'Score: ${_n(a.scoreBefore)} → ${_n(a.scoreAfter)}${_of(a.max)}')
                : t('الدرجة: ${_n(a.scoreBefore)}${_of(a.max)}', 'Score: ${_n(a.scoreBefore)}${_of(a.max)}'),
            style: appText(12.5, c: c.textMedium)),
        if (a.note != null && a.note!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(t('القرار: ${a.note}', 'Decision: ${a.note}'), style: appText(12.5, c: c.textDark)),
        ],
        if (onClaim != null || onDecide != null || onWithdraw != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(spacing: 8, children: [
              if (onWithdraw != null) TextButton(onPressed: onWithdraw, child: Text(t('سحب التظلم', 'Withdraw'))),
              if (onClaim != null) TextButton(onPressed: onClaim, child: Text(t('بدء المراجعة', 'Start review'))),
              if (onDecide != null) FilledButton.tonal(onPressed: onDecide, child: Text(t('القرار', 'Decide'))),
            ]),
          ),
      ]),
    );
  }
}

class AppealDecisionSheet extends StatefulWidget {
  const AppealDecisionSheet({super.key, required this.appeal, required this.points, required this.onSave});
  final Appeal appeal;
  final double? points;
  final Future<String?> Function({required bool accept, double? score, required String note}) onSave;

  @override
  State<AppealDecisionSheet> createState() => _AppealDecisionSheetState();
}

class _AppealDecisionSheetState extends State<AppealDecisionSheet> {
  bool _accept = true;
  late final _score = TextEditingController(text: _n(widget.appeal.scoreBefore) == '—' ? '' : _n(widget.appeal.scoreBefore));
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _score.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_accept && widget.points != null) {
      _error = scoreError(_score.text, widget.points!);
      if (_error != null) return setState(() {});
    }
    if (_note.text.trim().isEmpty) return setState(() => _error = appealCodeText('note_required', ''));
    setState(() { _busy = true; _error = null; });
    final err = await widget.onSave(accept: _accept, note: _note.text,
        score: _accept ? double.tryParse(_score.text.trim().replaceAll('٫', '.').replaceAll(',', '.')) : null);
    if (!mounted) return;
    setState(() { _busy = false; _error = err; });
    if (err == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSectionTitle(t('قرار التظلم', 'Appeal decision'),
            subtitle: t('${widget.appeal.questionLabel} · الدرجة الحالية ${_n(widget.appeal.scoreBefore)}${_of(widget.points ?? widget.appeal.max)}',
                '${widget.appeal.questionLabel} · current score ${_n(widget.appeal.scoreBefore)}${_of(widget.points ?? widget.appeal.max)}')),
        // the student's own words, as they wrote them: what the decision answers
        AppCard(
          padding: const EdgeInsets.all(AppSpace.md),
          margin: const EdgeInsets.only(bottom: AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('سبب الطالب', "The student's reason"), style: appText(12, w: FontWeight.w700, c: c.textMedium)),
            const SizedBox(height: AppSpace.xxs),
            Text(widget.appeal.reason, style: appText(13.5, c: c.textDark)),
          ]),
        ),
        Wrap(spacing: 8, children: [
          AppChoiceChip(label: t('قبول وتعديل الدرجة', 'Accept, change the score'), selected: _accept, onTap: () => setState(() => _accept = true)),
          AppChoiceChip(label: t('رفض', 'Reject'), selected: !_accept, onTap: () => setState(() => _accept = false)),
        ]),
        const SizedBox(height: 10),
        if (_accept)
          Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: AppNumberField(controller: _score, label: t('الدرجة الجديدة (من ${_n(widget.points)})', 'New score (of ${_n(widget.points)})'), min: 0, max: widget.points, step: 0.5, decimals: 2)),
        const SizedBox(height: 10),
        AppField(controller: _note, label: t('سبب القرار — يراه الطالب', 'Reason — the student sees it'), maxLines: 3),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: appText(12.5, c: c.danger))),
        const SizedBox(height: 14),
        AppPrimaryButton(label: t('حفظ القرار', 'Save the decision'), onPressed: _busy ? null : _save, busy: _busy, icon: Icons.gavel_rounded),
      ]),
    );
  }
}

/// The student's request (Stu2Exams?sheet=appeal): which question, what looks wrong.
class StudentAppealSheet extends StatefulWidget {
  const StudentAppealSheet({super.key, required this.questions, required this.onSubmit});

  /// (question id, "Question 3").
  final List<(int, String)> questions;

  /// The photo is (file name, bytes), null when the student attached none.
  final Future<String?> Function(int questionId, String reason, (String, Uint8List)? photo) onSubmit;

  @override
  State<StudentAppealSheet> createState() => _StudentAppealSheetState();
}

class _StudentAppealSheetState extends State<StudentAppealSheet> {
  final _reason = TextEditingController();
  late int _question = widget.questions.first.$1;
  bool _busy = false;
  (String, Uint8List)? _photo;

  static const int _maxPhoto = 8 * 1024 * 1024;

  Future<void> _pick() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2400, imageQuality: 88);
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() {
      if (bytes.length > _maxPhoto) {
        _error = appealCodeText('file_too_large', '');
      } else {
        _photo = (f.name, bytes);
        _error = null;
      }
    });
  }
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_reason.text.trim().length < 10) return setState(() => _error = appealCodeText('reason_required', ''));
    setState(() { _busy = true; _error = null; });
    final err = await widget.onSubmit(_question, _reason.text, _photo);
    if (!mounted) return;
    setState(() { _busy = false; _error = err; });
    if (err == null) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AppSheetContent(title: t('مراجعة سؤال', 'Review a question'), children: [
      Text(t('أي سؤال؟', 'Which question?'), style: AppType.bodyStrong(context).copyWith(fontWeight: FontWeight.w700)),
      AppSpace.gapXs,
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final (id, text) in widget.questions)
          AppChip(label: appDigits(text), selected: _question == id, onTap: () => setState(() => _question = id)),
      ]),
      AppSpace.gapMd,
      AppField(
          controller: _reason,
          label: t('ما الذي تراه خطأ؟', 'What looks wrong?'),
          hint: t('مثال: كتبت الخطوات كاملة والجواب صحيح، لكن الدرجة ناقصة', 'For example: my steps are complete and the answer is right, but marks are missing'),
          maxLines: 4),
      // `sheet-appeal`: a photo of the paper, one, optional
      if (_photo == null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.ghost(
              key: const ValueKey('appeal.attach'), label: t('أرفق صورة', 'Attach a photo'), icon: Icons.photo_camera_outlined, size: AppButtonSize.sm, onPressed: _busy ? null : _pick),
        )
      else
        Row(children: [
          ClipRRect(
            borderRadius: AppRadius.controlAll,
            child: Image.memory(_photo!.$2, width: AppTouch.primary, height: AppTouch.primary, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined)),
          ),
          AppSpace.gapSm,
          Expanded(child: Text(_photo!.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
          AppIconButton(icon: Icons.close_rounded, tooltip: t('إزالة الصورة', 'Remove the photo'), onPressed: _busy ? null : () => setState(() => _photo = null)),
        ]),
      if (_error != null) ...[AppSpace.gapXs, Text(_error!, style: AppType.label(context).copyWith(color: context.colors.kit.error.ink))],
      AppSpace.gapMd,
      Row(children: [
        Expanded(child: AppButton.primary(label: t('أرسل إلى المعلم', 'Send to the teacher'), expand: true, busy: _busy, onPressed: _busy ? null : _send)),
        const SizedBox(width: AppSpace.sm),
        AppButton.secondary(label: t('إلغاء', 'Cancel'), onPressed: () => Navigator.maybePop(context)),
      ]),
    ]);
  }
}

class ExamAppealsScreen extends StatefulWidget {
  const ExamAppealsScreen({super.key, required this.examId, required this.examTitle, this.pointsOf = const {}});
  final int examId;
  final String examTitle;
  final Map<int, double> pointsOf;

  @override
  State<ExamAppealsScreen> createState() => _ExamAppealsScreenState();
}

class _ExamAppealsScreenState extends State<ExamAppealsScreen> {
  final _api = ExamInsightsApi();
  String _state = 'open';
  List<Appeal>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// student id → name, read once per appeal list (an anonymous exam sends pseudonyms, no ids)
  final Map<int, String> _names = {};

  Future<void> _load() async {
    final r = await _api.examAppeals(widget.examId, state: _state);
    if (!mounted) return;
    final items = r.ok ? asMapListOf(r.map['items']).map(Appeal.fromJson).toList() : const <Appeal>[];
    setState(() {
      _error = r.ok ? null : appealCodeText(r.code, r.message);
      _items = items;
    });
    final want = {for (final a in items) ?a.studentId}..removeAll(_names.keys);
    if (want.isEmpty) return;
    await loadExamStudentNames(widget.examId, want, _names);
    if (mounted) setState(() {});
  }

  Future<void> _photo(Appeal a) async {
    try {
      final bytes = await _api.getAppealPhoto(a.id);
      if (!mounted) return;
      await showAppSheet<void>(
        context,
        (_) => AppSheetContent(title: t('الصورة المرفقة', 'The attached photo'), children: [
          ClipRRect(borderRadius: AppRadius.controlAll, child: InteractiveViewer(child: Image.memory(bytes, fit: BoxFit.contain))),
        ]),
      );
    } catch (e) {
      final x = ApiException.from(e);
      showAppNotice(appealCodeText(x.code, x.message), error: true);
    }
  }

  Future<void> _claim(Appeal a) async {
    final r = await _api.claim(a.id);
    if (!mounted) return;
    if (!r.ok) setState(() => _error = appealCodeText(r.code, r.message));
    _load();
  }

  Future<void> _decide(Appeal a) async {
    final done = await showAppSheet<bool>(context, (_) => AppealDecisionSheet(
          appeal: a,
          points: widget.pointsOf[a.questionId] ?? a.max,
          onSave: ({required bool accept, double? score, required String note}) async {
            final r = await _api.decide(a.id, accept: accept, score: score, note: note);
            return r.ok ? null : appealCodeText(r.code, r.message);
          },
        ));
    if (done == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = _items;
    return BasePage(
      key: const ValueKey('exam.appeals'),
      appBar: AppHeader(title: t('التظلمات', 'Appeals')),
      child: AppRefresh(
        onRefresh: _load,
        child: ExamPageWidth(width: AppWidth.content, builder: (side) => ListView(padding: EdgeInsets.fromLTRB(side, 8, side, 32), children: [
          AppHero(title: widget.examTitle, subtitle: t('طلبات إعادة التصحيح — كل قرار مسجل', 'Regrade requests — every decision is recorded'), icon: Icons.gavel_rounded),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in const ['open', 'in_review', 'accepted', 'rejected', 'all'])
              AppChoiceChip(label: s == 'all' ? t('الكل', 'All') : appealStateText(s), selected: _state == s, onTap: () => setState(() { _state = s; _load(); })),
          ]),
          const SizedBox(height: 10),
          if (_error != null) AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
          if (items == null) const AppListSkeleton(items: 3),
          if (items != null && items.isEmpty) AppEmpty(icon: Icons.inbox_outlined, title: t('لا توجد تظلمات هنا', 'No appeals here')),
          if (items != null)
            for (final a in items)
              AppealCard(appeal: a, onPhoto: () => _photo(a), studentName: a.studentId == null ? null : _names[a.studentId],
                  onClaim: a.state == 'open' ? () => _claim(a) : null, onDecide: a.open ? () => _decide(a) : null),
        ])),
      ),
    );
  }
}

List<Map<String, dynamic>> asMapListOf(dynamic v) => [for (final e in (v as List? ?? const [])) if (e is Map) Map<String, dynamic>.from(e)];

// ── analytics ─────────────────────────────────────────────────────────────────────────────────────────────────

class ScoreHistogram extends StatelessWidget {
  const ScoreHistogram({super.key, required this.bins});
  final List<int> bins;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = bins.fold<int>(0, (m, v) => v > m ? v : m);
    return SizedBox(
      height: 132,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < bins.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(children: [
                FittedBox(child: Text('${bins[i]}', style: appText(10.5, c: c.textMedium), maxLines: 1)),
                const SizedBox(height: 2),
                Expanded(                               // the bar takes what the labels leave (any text scale)
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: top == 0 ? 0.02 : (0.02 + 0.98 * bins[i] / top).clamp(0.02, 1.0),
                      child: Container(decoration: BoxDecoration(color: c.primaryFill.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(4))),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(child: Text('${i * 10}', style: appText(10, c: c.textLight))),
              ]),
            ),
          ),
      ]),
    );
  }
}

class ExamAnalyticsBody extends StatelessWidget {
  const ExamAnalyticsBody({super.key, required this.data, this.onVoid, this.onRestore, this.onFixKey});
  final ExamAnalytics data;

  /// Fix the key of a flagged choice / true-false question (D-664; null = not offered).
  final void Function(ItemStat item)? onFixKey;

  /// Cancel / restore a question (null = not offered, e.g. a view-only caller).
  final void Function(ItemStat item)? onVoid;
  final void Function(ItemStat item)? onRestore;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = data.distribution;
    String pct(dynamic v) => v == null ? '—' : '${(v as num).toStringAsFixed(1)}%';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSectionTitle(t('توزيع الدرجات', 'Score distribution'), subtitle: t('${data.attempts} محاولة مصححة', '${data.attempts} graded attempts')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            AppBadgePill(t('المتوسط ${pct(d['mean'])}', 'Mean ${pct(d['mean'])}'), color: c.primary),
            AppBadgePill(t('الوسيط ${pct(d['median'])}', 'Median ${pct(d['median'])}'), color: c.textMedium),
            AppBadgePill(t('نسبة النجاح ${d['pass_rate'] == null ? '—' : ((d['pass_rate'] as num) * 100).toStringAsFixed(0)}%',
                'Pass rate ${d['pass_rate'] == null ? '—' : ((d['pass_rate'] as num) * 100).toStringAsFixed(0)}%'), color: c.success),
            if (data.reliability != null) AppBadgePill(t('الثبات ${data.reliability!.toStringAsFixed(2)}', 'Reliability ${data.reliability!.toStringAsFixed(2)}'), color: c.textMedium),
          ]),
          const SizedBox(height: 12),
          ScoreHistogram(bins: data.histogram.isEmpty ? List.filled(10, 0) : data.histogram),
        ]),
      ),
      AppSectionTitle(t('تحليل الأسئلة', 'Item analysis'),
          subtitle: t('الصعوبة = متوسط الدرجة ÷ الدرجة الكاملة · التمييز = ارتباط السؤال ببقية الاختبار', 'Difficulty = mean score ÷ points · discrimination = correlation with the rest of the test')),
      for (final it in data.items)
        AppCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(it.questionLabel, style: appText(13.5, w: FontWeight.w700, c: c.textDark)),
              AppBadgePill(t('صعوبة ${_n(it.difficulty)}', 'p ${_n(it.difficulty)}'), color: c.textMedium),
              AppBadgePill(t('تمييز ${_n(it.discrimination)}', 'r ${_n(it.discrimination)}'), color: c.textMedium),
              for (final f in it.flags) AppBadgePill(itemFlagText(f), color: f == 'negative' ? c.danger : c.warning),
            ]),
            if (it.optionStats.isNotEmpty) ...[
              const SizedBox(height: 8),
              OptionBars(options: it.optionStats, unused: it.unusedDistractors),
            ] else if (it.options.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(it.options.entries.map((e) => '${e.key}: ${e.value}').join(' · '), style: appText(12.5, c: c.textMedium)),
            ],
            for (final f in it.flags)
              if (itemFlagExplain(f) != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(itemFlagExplain(f)!, style: appText(12.5, c: c.textMedium))),
            if (it.voided)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  AppBadgePill(t('أُلغي السؤال', 'Cancelled'), color: c.warning, icon: Icons.block_rounded),
                  if (onRestore != null) TextButton.icon(key: ValueKey('item.restore.${it.questionId}'), onPressed: () => onRestore!(it), icon: const Icon(DirIcons.undo, size: 16), label: Text(t('أعد السؤال', 'Restore'))),
                ]),
              )
            else if (onVoid != null || onFixKey != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(spacing: 4, children: [
                  if (onFixKey != null && keyFixable(it.type) && it.flags.any(kKeyFixFlags.contains))
                    TextButton.icon(key: ValueKey('item.fixkey.${it.questionId}'), onPressed: () => onFixKey!(it), icon: const Icon(Icons.key_rounded, size: 16), label: Text(t('تصحيح المفتاح', 'Fix the key'))),
                  if (onVoid != null)
                    TextButton.icon(key: ValueKey('item.void.${it.questionId}'), onPressed: () => onVoid!(it), icon: const Icon(Icons.block_rounded, size: 16), label: Text(t('إلغاء هذا السؤال', 'Cancel this question'))),
                ]),
              ),
          ]),
        ),
      const SizedBox(height: 8),
      AppSectionTitle(t('مؤشرات تستحق المراجعة', 'Signals worth a look'),
          subtitle: t('للمراجعة البشرية فقط — لا تُطبَّق أي عقوبة آلياً', 'For human review only — nothing is penalised automatically')),
      if (data.riskCount == 0) AppEmpty(icon: Icons.verified_user_outlined, title: t('لا توجد مؤشرات', 'No signals')),
      for (final p in data.riskList('similar_answers'))
        _RiskRow(icon: Icons.content_copy_rounded,
            text: t('إجابتان متشابهتان على ${questionText(p['position'] == null ? null : asInt(p['position']))}: ${p['a']} و ${p['b']}',
                'Similar answers to ${questionText(p['position'] == null ? null : asInt(p['position'])).toLowerCase()}: ${p['a']} and ${p['b']}')),
      for (final p in data.riskList('shared_wrong_answers'))
        _RiskRow(icon: Icons.rule_rounded,
            text: t('${p['a']} و ${p['b']} اختارا الإجابة الخاطئة نفسها في ${asInt(p['shared_wrong'])} أسئلة',
                '${p['a']} and ${p['b']} chose the same wrong answer on ${asInt(p['shared_wrong'])} questions')),
      for (final p in data.riskList('fast_high_scores'))
        _RiskRow(icon: Icons.bolt_rounded,
            text: t('${p['student']}: ${p['minutes']} دقيقة (الوسيط ${p['median_minutes']}) بدرجة ${p['percentage']}%',
                '${p['student']}: ${p['minutes']} min (median ${p['median_minutes']}) with ${p['percentage']}%')),
      for (final p in data.riskList('proctoring'))
        _RiskRow(icon: Icons.visibility_outlined, text: t('${p['student']}: مؤشر المراقبة ${p['risk_score']}', '${p['student']}: proctoring risk ${p['risk_score']}')),
    ]);
  }
}

class _RiskRow extends StatelessWidget {
  const _RiskRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 20, color: c.warning),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: appText(13, c: c.textDark))),
      ]),
    );
  }
}

class ExamAnalyticsScreen extends StatefulWidget {
  const ExamAnalyticsScreen({super.key, required this.examId, required this.examTitle});
  final int examId;
  final String examTitle;

  @override
  State<ExamAnalyticsScreen> createState() => _ExamAnalyticsScreenState();
}

class _ExamAnalyticsScreenState extends State<ExamAnalyticsScreen> {
  final _api = ExamInsightsApi();
  ExamAnalytics? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await _api.analytics(widget.examId);
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : r.message;
      _data = r.ok ? ExamAnalytics.fromJson(r.map) : ExamAnalytics(state: 'none');
    });
  }

  /// Cancel (or bring back) a question; the server recomputes every attempt, then the analytics are recomputed.
  Future<void> _void(ItemStat it, {required bool restore}) async {
    final api = ExamGradingApi();
    final done = await showAppSheet<bool>(context, (_) => VoidQuestionSheet(
          questionLabel: it.questionLabel,
          restoring: restore,
          onSubmit: (reason, mode) async {
            final r = restore
                ? await api.restoreQuestion(widget.examId, it.questionId, reason: reason)
                : await api.voidQuestion(widget.examId, it.questionId, reason: reason, mode: mode);
            return r.ok ? null : voidErrorText(r.code, r.message);
          },
        ));
    if (done != true || !mounted) return;
    appToast(restore ? t('عاد السؤال وأُعيد حساب الدرجات', 'The question is back and the scores are recomputed') : t('أُلغي السؤال وأُعيد حساب الدرجات', 'The question is cancelled and the scores are recomputed'));
    await _load();
    if (mounted) _refresh();
  }

  /// Fix the key (D-664): the exam view gives the question's body and key; then the analytics are recomputed.
  Future<void> _fixKey(ItemStat it) async {
    final r = await ExamAuthoringApi().exam(widget.examId);
    if (!mounted) return;
    if (!r.ok) return appToast(authoringError(r), error: true);
    final found = keyFixCandidates(ExamView.fromJson(r.map), _data).where((q) => q.questionId == it.questionId);
    if (found.isEmpty) return;
    if (await openKeyFix(context, examId: widget.examId, question: found.first) && mounted) _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _busy = true);
    final r = await _api.refreshAnalytics(widget.examId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() { _busy = false; _error = r.message; });
      return;
    }
    // the worker computes it: poll a little (at once on `job_updated{kind: exam_analytics}`), then leave refresh to the user
    final watch = JobWatch(kind: 'exam_analytics', id: '${widget.examId}');
    try {
      for (var i = 0; i < 30 && mounted; i++) {
        await watch.next(const Duration(seconds: 2), fallbackEvery: const Duration(seconds: 2));
        await _load();
        if (_data?.state == 'ready' || _data?.state == 'failed') break;
      }
    } finally {
      watch.dispose();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = _data;
    return BasePage(
      key: const ValueKey('exam.analytics'),
      appBar: AppHeader(title: t('تحليلات الاختبار', 'Exam analytics'), actions: [
        IconButton(onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: t('إعادة الحساب', 'Recompute')),
      ]),
      child: AppRefresh(
        onRefresh: _load,
        child: ExamPageWidth(width: AppWidth.content, builder: (side) => ListView(padding: EdgeInsets.fromLTRB(side, 8, side, 32), children: [
          AppHero(title: widget.examTitle, subtitle: d?.computedAt == null ? t('لم تُحسب بعد', 'Not computed yet') : t('آخر حساب: ${AppTime.dateTime(DateTime.parse(d!.computedAt!))}', 'Computed: ${AppTime.dateTime(DateTime.parse(d.computedAt!))}'),
              icon: Icons.insights_rounded),
          if (_error != null) AppBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
          if (d == null) const AppListSkeleton(items: 3),
          if (d != null && (d.state == 'none' || d.state == 'queued') && d.items.isEmpty)
            AppBanner(icon: Icons.hourglass_top_rounded, color: c.primary,
                text: d.state == 'queued' ? t('جارٍ الحساب…', 'Computing…') : t('احسب التحليلات بعد تصحيح المحاولات', 'Compute the analytics once attempts are graded'),
                action: TextButton(onPressed: _busy ? null : _refresh, child: Text(t('احسب الآن', 'Compute now')))),
          if (d != null && d.items.isNotEmpty)
            ExamAnalyticsBody(
                data: d,
                onVoid: (it) => _busy ? null : _void(it, restore: false),
                onRestore: (it) => _busy ? null : _void(it, restore: true),
                onFixKey: (it) => _busy ? null : _fixKey(it)),
        ])),
      ),
    );
  }
}
