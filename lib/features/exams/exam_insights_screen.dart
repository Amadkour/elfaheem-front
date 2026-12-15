// Phase 8 screens: the manager's appeals queue and decision sheet, the student's appeal sheet, exam analytics.
// Presentational parts (`AppealCard`, `ExamAnalyticsBody`, `ScoreHistogram`) take plain values and are tested under the
// layout harness (test/org/exam_insights_test.dart); the screens own the API calls.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, t;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ExamView, authoringError;
import 'package:flutter_education_app/features/exams/exam_grading.dart';
import 'package:flutter_education_app/features/exams/exam_grading_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_insights.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show loadExamStudentNames;
import 'package:flutter_education_app/features/exams/exam_review.dart' show scoreError;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show ProctorReportScreen;
import 'package:flutter_education_app/features/exams/hub/result/key_fix.dart' show kKeyFixFlags, keyFixCandidates, keyFixable;
import 'package:flutter_education_app/features/exams/hub/result/key_fix_sheet.dart' show openKeyFix;
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'hub/tea_sections.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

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
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          TeaBadge(appealStateText(a.state), color: color),
          Text(a.questionLabel, style: appText(13.5, w: FontWeight.w700, c: c.textDark)),
          if (onClaim != null || onDecide != null)
            Text(studentName ?? t('الطالب ${a.studentLabel}', 'Student ${a.studentLabel}'), style: appText(12.5, c: c.textMedium)),
        ]),
        const SizedBox(height: 8),
        Text(a.reason, style: appText(13.5, c: c.textDark)),
        if (a.hasPhoto && onPhoto != null)
          AppButton.link(key: ValueKey('appeal.photo.${a.id}'), label: t('الصورة المرفقة', 'The attached photo'), icon: Icons.image_outlined, onPressed: onPhoto),
        const SizedBox(height: 6),
        Text(a.scoreAfter != null && a.scoreAfter != a.scoreBefore
                ? t('الدرجة: ${_n(a.scoreBefore)} ← ${_n(a.scoreAfter)}${_of(a.max)}', 'Score: ${_n(a.scoreBefore)} → ${_n(a.scoreAfter)}${_of(a.max)}')
                : t('الدرجة: ${_n(a.scoreBefore)}${_of(a.max)}', 'Score: ${_n(a.scoreBefore)}${_of(a.max)}'),
            style: appText(12.5, c: c.textMedium)),
        if (a.note != null && a.note!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(teaDigits(t('القرار: ${a.note}', 'Decision: ${a.note}')), style: appText(12.5, c: c.textDark)),
        ],
        if (onClaim != null || onDecide != null || onWithdraw != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Wrap(spacing: 8, children: [
              if (onWithdraw != null) AppButton.link(label: t('سحب التظلم', 'Withdraw'), onPressed: onWithdraw),
              if (onClaim != null) AppButton.link(label: t('بدء المراجعة', 'Start review'), onPressed: onClaim),
              if (onDecide != null) AppButton.tonal(label: t('القرار', 'Decide'), onPressed: onDecide),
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
    return AppSheetContent(
        icon: Icons.gavel_rounded,
        title: t('قرار التظلم', 'Appeal decision'),
        subtitle: teaDigits(t('${widget.appeal.questionLabel} · الدرجة الحالية ${_n(widget.appeal.scoreBefore)}${_of(widget.points ?? widget.appeal.max)}',
                '${widget.appeal.questionLabel} · current score ${_n(widget.appeal.scoreBefore)}${_of(widget.points ?? widget.appeal.max)}')),
        footer: AppButton.primary(label: t('حفظ القرار', 'Save the decision'), onPressed: _busy ? null : _save, busy: _busy, expand: true, icon: Icons.gavel_rounded),
        children: [
        // the student's own words, as they wrote them: what the decision answers
        TeaBox(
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
      ]);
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

class ExamAppealsScreen extends StatelessWidget {
  const ExamAppealsScreen({super.key, required this.examId, required this.examTitle, this.pointsOf = const {}});
  final int examId;
  final String examTitle;
  final Map<int, double> pointsOf;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamAppealsPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamAppealsPage extends StatefulWidget {
  const _ExamAppealsPage(this.page);
  final ExamAppealsScreen page;

  @override
  State<_ExamAppealsPage> createState() => _ExamAppealsScreenState();
}

class _ExamAppealsScreenState extends State<_ExamAppealsPage> {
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
    final r = await _api.examAppeals(widget.page.examId, state: _state);
    if (!mounted) return;
    final items = r.ok ? asMapListOf(r.map['items']).map(Appeal.fromJson).toList() : const <Appeal>[];
    setState(() {
      _error = r.ok ? null : appealCodeText(r.code, r.message);
      _items = items;
    });
    final want = {for (final a in items) ?a.studentId}..removeAll(_names.keys);
    if (want.isEmpty) return;
    await loadExamStudentNames(widget.page.examId, want, _names);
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
          points: widget.page.pointsOf[a.questionId] ?? a.max,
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
    const states = ['open', 'in_review', 'accepted', 'rejected', 'all'];
    return TeaPage(
      pageKey: const ValueKey('exam.appeals'),
      bar: t('التظلمات', 'Appeals'),
      kicker: t('التظلمات', 'Appeals'),
      title: widget.page.examTitle,
      subtitle: t('طلبات إعادة التصحيح — كل قرار مسجل', 'Regrade requests — every decision is recorded'),
      tabs: AppTabs(
        onHero: true,
        narrow: true,
        index: states.indexOf(_state),
        onChanged: (i) => setState(() { _state = states[i]; _load(); }),
        items: [for (final s in states) AppTabItem(s == 'all' ? t('الكل', 'All') : appealStateText(s))],
      ),
      width: AppWidth.content,
      onRefresh: _load,
      children: [
        if (_error != null) TeaBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
        if (items == null) const AppCard(child: AppListSkeleton(items: 3, padding: EdgeInsets.zero)),
        if (items != null && items.isEmpty) AppCard(child: AppEmpty(icon: Icons.inbox_outlined, title: t('لا توجد تظلمات هنا', 'No appeals here'))),
        if (items != null)
          for (final a in items)
            AppealCard(appeal: a, onPhoto: () => _photo(a), studentName: a.studentId == null ? null : _names[a.studentId],
                onClaim: a.state == 'open' ? () => _claim(a) : null, onDecide: a.open ? () => _decide(a) : null),
      ],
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
                FittedBox(child: Text(teaDigits('${bins[i]}'), style: appText(10.5, c: c.textMedium), maxLines: 1)),
                const SizedBox(height: 2),
                Expanded(                               // the bar takes what the labels leave (any text scale)
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      heightFactor: top == 0 ? 0.02 : (0.02 + 0.98 * bins[i] / top).clamp(0.02, 1.0),
                      child: Container(decoration: BoxDecoration(color: AppAreaScope.of(context).a.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(4))),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(child: Text(teaDigits('${i * 10}'), style: appText(10, c: c.textLight))),
              ]),
            ),
          ),
      ]),
    );
  }
}

class ExamAnalyticsBody extends StatelessWidget {
  const ExamAnalyticsBody({super.key, required this.data, this.onVoid, this.onRestore, this.onFixKey, this.onOpenProctor});
  final ExamAnalytics data;

  /// Open one student's proctoring report (B9; null = not offered, or the exam is graded anonymously).
  final void Function(int attemptId, String student)? onOpenProctor;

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
    return TeaSections(children: [
          AppSectionTitle(t('توزيع الدرجات', 'Score distribution'), subtitle: teaDigits(t('${data.attempts} محاولة مصححة', '${data.attempts} graded attempts'))),
          Wrap(spacing: 8, runSpacing: 8, children: [
            TeaBadge(t('المتوسط ${pct(d['mean'])}', 'Mean ${pct(d['mean'])}'), color: AppAreaScope.of(context).ink),
            TeaBadge(t('الوسيط ${pct(d['median'])}', 'Median ${pct(d['median'])}'), color: c.textMedium),
            TeaBadge(t('نسبة النجاح ${d['pass_rate'] == null ? '—' : ((d['pass_rate'] as num) * 100).toStringAsFixed(0)}%',
                'Pass rate ${d['pass_rate'] == null ? '—' : ((d['pass_rate'] as num) * 100).toStringAsFixed(0)}%'), color: c.success),
            if (data.reliability != null) TeaBadge(t('الثبات ${data.reliability!.toStringAsFixed(2)}', 'Reliability ${data.reliability!.toStringAsFixed(2)}'), color: c.textMedium),
          ]),
          const SizedBox(height: 12),
          ScoreHistogram(bins: data.histogram.isEmpty ? List.filled(10, 0) : data.histogram),
      AppSectionTitle(t('تحليل الأسئلة', 'Item analysis'),
          subtitle: t('الصعوبة = متوسط الدرجة ÷ الدرجة الكاملة · التمييز = ارتباط السؤال ببقية الاختبار', 'Difficulty = mean score ÷ points · discrimination = correlation with the rest of the test')),
      for (final it in data.items)
        TeaBox(
          margin: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text(it.questionLabel, style: appText(13.5, w: FontWeight.w700, c: c.textDark)),
              TeaBadge(t('صعوبة ${_n(it.difficulty)}', 'p ${_n(it.difficulty)}'), color: c.textMedium),
              TeaBadge(t('تمييز ${_n(it.discrimination)}', 'r ${_n(it.discrimination)}'), color: c.textMedium),
              for (final f in it.flags) TeaBadge(itemFlagText(f), color: f == 'negative' ? c.danger : c.warning),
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
                  TeaBadge(t('أُلغي السؤال', 'Cancelled'), color: c.warning, icon: Icons.block_rounded),
                  if (onRestore != null) AppButton.link(key: ValueKey('item.restore.${it.questionId}'), label: t('أعد السؤال', 'Restore'), icon: DirIcons.undo, onPressed: () => onRestore!(it)),
                ]),
              )
            else if (onVoid != null || onFixKey != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(spacing: 4, children: [
                  if (onFixKey != null && keyFixable(it.type) && it.flags.any(kKeyFixFlags.contains))
                    AppButton.link(key: ValueKey('item.fixkey.${it.questionId}'), label: t('تصحيح المفتاح', 'Fix the key'), icon: Icons.key_rounded, onPressed: () => onFixKey!(it)),
                  if (onVoid != null)
                    AppButton.link(key: ValueKey('item.void.${it.questionId}'), label: t('إلغاء هذا السؤال', 'Cancel this question'), icon: Icons.block_rounded, onPressed: () => onVoid!(it)),
                ]),
              ),
          ]),
        ),
      AppSectionTitle(t('مؤشرات تستحق المراجعة', 'Signals worth a look'),
          subtitle: t('للمراجعة البشرية فقط — لا تُطبَّق أي عقوبة آلياً', 'For human review only — nothing is penalised automatically')),
      if (data.riskCount == 0) AppEmpty(icon: Icons.verified_user_outlined, title: t('لا توجد مؤشرات', 'No signals')),
      for (final p in data.riskList('similar_answers'))
        _RiskRow(icon: Icons.content_copy_rounded,
            text: teaDigits(t('إجابتان متشابهتان على ${questionText(p['position'] == null ? null : asInt(p['position']))}: ${p['a']} و ${p['b']}',
                'Similar answers to ${questionText(p['position'] == null ? null : asInt(p['position'])).toLowerCase()}: ${p['a']} and ${p['b']}'))),
      for (final p in data.riskList('shared_wrong_answers'))
        _RiskRow(icon: Icons.rule_rounded,
            text: teaDigits(t('${p['a']} و ${p['b']} اختارا الإجابة الخاطئة نفسها في ${asInt(p['shared_wrong'])} أسئلة',
                '${p['a']} and ${p['b']} chose the same wrong answer on ${asInt(p['shared_wrong'])} questions'))),
      for (final p in data.riskList('fast_high_scores'))
        _RiskRow(icon: Icons.bolt_rounded,
            text: teaDigits(t('${p['student']}: ${p['minutes']} دقيقة (الوسيط ${p['median_minutes']}) بدرجة ${p['percentage']}%',
                '${p['student']}: ${p['minutes']} min (median ${p['median_minutes']}) with ${p['percentage']}%'))),
      for (final p in data.riskList('proctoring'))
        _RiskRow(
            icon: Icons.visibility_outlined,
            onTap: onOpenProctor == null || p['attempt'] == null ? null : () => onOpenProctor!(asInt(p['attempt']), '${p['student']}'),
            text: teaDigits(t('${p['student']}: مؤشر المراقبة ${p['risk_score']}', '${p['student']}: proctoring risk ${p['risk_score']}'))),
    ]);
  }
}

class _RiskRow extends StatelessWidget {
  const _RiskRow({required this.icon, required this.text, this.onTap});
  final IconData icon;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: Row(children: [
        AppIconBox(icon: icon, tone: c.kit.warn, size: TeaRow.glyph),
        AppSpace.gapSm,
        Expanded(child: Text(text, style: AppType.body(context))),
        if (onTap != null) const Icon(Icons.chevron_right_rounded),
      ]),
    );
    return onTap == null ? row : InkWell(onTap: onTap, child: row);
  }
}

class ExamAnalyticsScreen extends StatelessWidget {
  const ExamAnalyticsScreen({super.key, required this.examId, required this.examTitle});
  final int examId;
  final String examTitle;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamAnalyticsPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamAnalyticsPage extends StatefulWidget {
  const _ExamAnalyticsPage(this.page);
  final ExamAnalyticsScreen page;

  @override
  State<_ExamAnalyticsPage> createState() => _ExamAnalyticsScreenState();
}

class _ExamAnalyticsScreenState extends State<_ExamAnalyticsPage> {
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
    final r = await _api.analytics(widget.page.examId);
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
                ? await api.restoreQuestion(widget.page.examId, it.questionId, reason: reason)
                : await api.voidQuestion(widget.page.examId, it.questionId, reason: reason, mode: mode);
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
    final r = await ExamAuthoringApi().exam(widget.page.examId);
    if (!mounted) return;
    if (!r.ok) return appToast(authoringError(r), error: true);
    final found = keyFixCandidates(ExamView.fromJson(r.map), _data).where((q) => q.questionId == it.questionId);
    if (found.isEmpty) return;
    if (await openKeyFix(context, examId: widget.page.examId, question: found.first) && mounted) _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _busy = true);
    final r = await _api.refreshAnalytics(widget.page.examId);
    if (!mounted) return;
    if (!r.ok) {
      setState(() { _busy = false; _error = r.message; });
      return;
    }
    // the worker computes it: poll a little (at once on `job_updated{kind: exam_analytics}`), then leave refresh to the user
    final watch = JobWatch(kind: 'exam_analytics', id: '${widget.page.examId}');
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
    return TeaPage(
      pageKey: const ValueKey('exam.analytics'),
      bar: t('تحليلات الاختبار', 'Exam analytics'),
      barActions: [
        IconButton(onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: t('إعادة الحساب', 'Recompute')),
      ],
      kicker: t('تحليلات الاختبار', 'Exam analytics'),
      title: widget.page.examTitle,
      subtitle: teaDigits(d?.computedAt == null ? t('لم تُحسب بعد', 'Not computed yet') : t('آخر حساب: ${AppTime.dateTime(DateTime.parse(d!.computedAt!))}', 'Computed: ${AppTime.dateTime(DateTime.parse(d.computedAt!))}')),
      width: AppWidth.content,
      onRefresh: _load,
      children: [
        if (_error != null) TeaBanner(icon: Icons.error_outline_rounded, text: _error!, color: c.danger),
        if (d == null) const AppCard(child: AppListSkeleton(items: 3, padding: EdgeInsets.zero)),
        if (d != null && (d.state == 'none' || d.state == 'queued') && d.items.isEmpty)
          AppCard(
            child: AppEmpty(
                icon: Icons.insights_rounded,
                title: d.state == 'queued' ? t('جارٍ الحساب…', 'Computing…') : t('احسب التحليلات بعد تصحيح المحاولات', 'Compute the analytics once attempts are graded'),
                actionLabel: _busy ? null : t('احسب الآن', 'Compute now'),
                onAction: _busy ? null : _refresh),
          ),
        if (d != null && d.items.isNotEmpty)
          ExamAnalyticsBody(
              data: d,
              onVoid: (it) => _busy ? null : _void(it, restore: false),
              onRestore: (it) => _busy ? null : _void(it, restore: true),
              onFixKey: (it) => _busy ? null : _fixKey(it),
              onOpenProctor: AppConfig.disableList.contains('exam.proctor.report')
                  ? null
                  : (aid, name) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProctorReportScreen(attemptId: aid, studentName: name)))),
      ],
    );
  }
}
