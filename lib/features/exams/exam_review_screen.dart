// Teacher review of Exam Engine answers (Phase 6, brief §7.4): lowest confidence first, the proposal with its
// per-criterion justification and the evidence highlighted in the student's own words, one-action accept or edit,
// bulk approval of high-confidence proposals, the grading policy. Scanned answers open the page side by side.
// Students are named (the exam's audience, `GET …/omr/students`, then the course roster for anyone not listed), never
// "#10"; answers read from a paper exam's scans (bubble marks, handwriting) lead to the OMR review page, where each
// one is shown next to its crop.
import 'dart:typed_data';

import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show parseSharedInfo;
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show openExamWorkspace;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show openProctorReport;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_bidi.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_tokens.dart' show AppSpace;
import 'package:flutter_education_app/utils/page_return.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asInt, asMap, asMapList, t;
import 'package:flutter_education_app/features/exams/exam_review.dart';
import 'package:flutter_education_app/features/exams/exam_autograde_widgets.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_grade_log_screen.dart' show ExamGradeLogScreen;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi, ExamView, authoringError, examStatusLabel;
import 'package:flutter_education_app/features/exams/exam_info_fields.dart';
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen, QuestionBankScreen;
import 'package:flutter_education_app/features/exams/exam_insights.dart' show Appeal, ExamInsightsApi;
import 'package:flutter_education_app/features/exams/exam_insights_screen.dart' show ExamAnalyticsScreen, ExamAppealsScreen;
import 'package:flutter_education_app/features/exams/exam_scan_review.dart';
import 'package:flutter_education_app/features/exams/marks/marks_links.dart' show openGradeReviewForExam;
import 'package:flutter_education_app/features/exams/offline/offline_exam_teacher.dart';
import 'package:flutter_education_app/features/exams/exam_taking.dart' show examCodeText;
import 'package:flutter_education_app/features/exams/exam_quick_screen.dart' show openQuickExam;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart' show ExamResultsScreen;
import 'package:flutter_education_app/features/exams/paper/omr_counts.dart' show omrAttemptsText;
import 'package:flutter_education_app/features/exams/paper/review/omr_review.dart' show OmrAudience, OmrReviewApi;
import 'package:flutter_education_app/features/exams/paper/scan/omr_audience_picker.dart' show kOmrAudiencePage;
import 'package:flutter_education_app/features/exams/paper/scan/omr_routes.dart' show OmrRoutes, openOmrReview;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';
import 'hub/tea_sections.dart';

String _pts(double v) => appNumber(v, decimals: v == v.roundToDouble() ? 0 : (v * 2 == (v * 2).roundToDouble() ? 1 : 2));

/// Confidence as a coloured pill.
class ConfidencePill extends StatelessWidget {
  const ConfidencePill({super.key, required this.confidence, required this.threshold, this.abstain = false});
  final double? confidence;
  final double threshold;
  final bool abstain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final band = confidenceBand(confidence, threshold: threshold, abstain: abstain);
    final color = switch (band) { 'high' => c.success, 'medium' => c.warning, 'low' => c.danger, _ => c.textLight };
    final label = confidence == null ? t('بلا اقتراح', 'No proposal') : t('ثقة ${(confidence! * 100).round()}%', 'Confidence ${(confidence! * 100).round()}%');
    return TeaBadge(abstain ? t('$label · غير متأكد', '$label · unsure') : label, color: color, icon: Icons.insights_rounded);
  }
}

/// The student's answer with the grader's evidence highlighted.
class EvidenceText extends StatelessWidget {
  const EvidenceText({super.key, required this.text, required this.spans});
  final String text;
  final List<EvidenceSpan> spans;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (text.trim().isEmpty) return Text(t('— لا توجد إجابة —', '— no answer —'), style: appText(13.5, c: c.textLight));
    // the student's own words in their own direction: an English answer in the Arabic page ends with its full stop on
    // the right side ("darkness.", not ". darkness")
    final (dir, align) = autoDirOf(context, text);
    return SelectableText.rich(
        TextSpan(style: appText(14, c: c.textDark, h: 1.5), children: [
          for (final (s, hi) in highlightRuns(text, spans))
            TextSpan(text: s, style: hi ? TextStyle(backgroundColor: AppAreaScope.of(context).tint, color: AppAreaScope.of(context).ink, fontWeight: FontWeight.w600) : null),
        ]),
        textDirection: dir,
        textAlign: align);
  }
}

/// "تم اعتماد 3 اقتراحات" / "Approved 3 proposals" (Arabic 1 / 2 / 3–10 / 11+ forms).
String approvedProposalsText(int n) => countText(n,
    ar0: 'لم يُعتمد أي اقتراح', ar1: 'تم اعتماد اقتراح واحد', ar2: 'تم اعتماد اقتراحين', arFew: 'تم اعتماد {n} اقتراحات', arMany: 'تم اعتماد {n} اقتراحًا',
    en0: 'No proposal was approved', en1: 'Approved 1 proposal', en: 'Approved {n} proposals');

/// The bulk-approval banner: how many high-confidence proposals can be approved at once.
String approvableProposalsText(int n) => countText(n,
    ar1: 'اقتراح واحد بثقة عالية يمكن اعتماده الآن',
    ar2: 'اقتراحان بثقة عالية يمكن اعتمادهما دفعة واحدة',
    arFew: '{n} اقتراحات بثقة عالية يمكن اعتمادها دفعة واحدة',
    arMany: '{n} اقتراحًا بثقة عالية يمكن اعتمادها دفعة واحدة',
    en1: '1 high-confidence proposal can be approved now',
    en: '{n} high-confidence proposals can be approved at once');

/// Fills [names] (student id → name) for the ids in [want]: the exam's audience first, then the course roster for
/// anyone it did not list (a class larger than one audience page), then the engine's `people/names` for whoever is on
/// neither (invited without a course, left the course, a guest). Best effort: a failed read leaves the ids out.
Future<void> loadExamStudentNames(int examId, Set<int> want, Map<int, String> names, {bool audience = true, bool roster = true}) async {
  Set<int> missing() => {for (final id in want) if ((names[id] ?? '').trim().isEmpty) id};
  if (missing().isEmpty) return;
  await _loadKnownNames(examId, missing(), names, audience: audience, roster: roster);
  want = missing();
  if (want.isEmpty) return;
  final r = await ExamAuthoringApi().peopleNames(examId, want);
  if (!r.ok) return;
  asMap(r.map['names']).forEach((k, v) {
    final id = int.tryParse(k), n = '${v ?? ''}'.trim();
    if (id != null && n.isNotEmpty) names[id] = n;
  });
}

Future<void> _loadKnownNames(int examId, Set<int> want, Map<int, String> names, {required bool audience, required bool roster}) async {
  if (audience) {
    final r = await OmrReviewApi().audience(examId, '', limit: kOmrAudiencePage);
    if (r.ok) {
      for (final s in OmrAudience.fromJson(r.map).items) {
        if (s.name.trim().isNotEmpty) names[s.id] = s.name;
      }
    }
    want.removeWhere((id) => (names[id] ?? '').trim().isNotEmpty);
  }
  if (want.isNotEmpty && roster) {
    final api = ExamAuthoringApi();
    final ex = await api.exam(examId);
    final home = ex.ok ? ExamView.fromJson(ex.map).exam.courseId : null;
    // every course of a shared exam (D-2463): its students sit in any of them
    final shared = ex.ok ? parseSharedInfo(ex.map['exam'] is Map ? asMap(ex.map['exam']) : ex.map).courseIds : const <int>[];
    final courses = {if (home != null) home, ...shared};
    final lists = await Future.wait([for (final id in courses) api.courseStudents(id)]);
    for (final r in lists) {
      if (!r.ok) continue;
      final list = r.map['value'] is List ? asMapList(r.map['value']) : asMapList(r.map['items']);
      for (final s in list) {
        final name = '${s['name'] ?? ''}'.trim();
        if (name.isNotEmpty && (names[asInt(s['id'])] ?? '').trim().isEmpty) names[asInt(s['id'])] = name;
      }
    }
  }
}

/// Who an answer belongs to, in words: the student's name, the pseudonym under anonymous marking, else "Student #n".
String reviewStudentText(ReviewItem item, Map<int, String> names) {
  final id = item.studentId;
  if (id == null) return item.studentLabel;
  final n = names[id]?.trim() ?? '';
  return n.isNotEmpty ? n : t('طالب #$id', 'Student #$id');
}

/// Plain-values card of one answer to review (under the layout harness).
class ReviewAnswerCard extends StatelessWidget {
  const ReviewAnswerCard({super.key, required this.item, required this.threshold, this.studentName, this.onAccept, this.onEdit, this.onScan, this.onSheet,
      this.busy = false, this.crop, this.onMemory, this.studentInfo = ''});
  final ReviewItem item;
  final double threshold;

  /// The information fields the student filled in, in one line (back D-2730); empty for none.
  final String studentInfo;

  /// The student in words ([reviewStudentText]); the item's own label when null.
  final String? studentName;
  final VoidCallback? onAccept, onEdit, onScan;

  /// An answer read from a paper exam's scan: its review next to the crop (the OMR review page).
  final VoidCallback? onSheet;
  final bool busy;

  /// The answer's crop from the scanned page (D-688), drawn above the recognised text; null for a typed answer.
  final Widget? crop;

  /// The question's answer memory (what the grader reuses from earlier marks).
  final VoidCallback? onMemory;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final spans = [for (final cr in item.criteria) if (cr.evidence != null && (cr.fraction ?? 0) >= .3) cr.evidence!];
    final auto = item.auto;
    final pointsShown = auto != null && auto.points.isNotEmpty;
    final band = confidenceBand(item.confidence, threshold: threshold, abstain: item.abstain);
    // Tea2Exams grade: the unsure ones wear the warm tint so the eye starts there
    final unsure = item.isOpen && (band == 'low' || band == 'medium');
    final name = studentName ?? item.studentLabel;
    final why = [for (final cr in item.criteria) if (cr.justification.trim().isNotEmpty) cr.justification.trim()].firstOrNull;
    final edit = AppButton.secondary(label: t('عدّل', 'Edit'), icon: Icons.edit_outlined, size: AppButtonSize.sm, onPressed: busy ? null : onEdit);
    final accept = item.hasProposal && item.isOpen
        ? AppButton.primary(label: t('اعتمد', 'Approve'), icon: Icons.check_rounded, size: AppButtonSize.sm, busy: busy, onPressed: busy ? null : onAccept)
        : null;
    final suggestion = item.proposedScore == null
        ? t('الدرجة من ${_pts(item.points)}', 'Score out of ${_pts(item.points)}')
        : t('الاقتراح: ${_pts(item.proposedScore!)} من ${_pts(item.points)}', 'Suggested: ${_pts(item.proposedScore!)} of ${_pts(item.points)}');
    final extras = <Widget>[
      if (item.fromScan && item.scanPageId != null)
        AppButton.ghost(label: t('الورقة الأصلية', 'Original page'), icon: Icons.image_search_rounded, size: AppButtonSize.sm, onPressed: onScan),
      if (item.fromPaperReader && onSheet != null)
        AppButton.ghost(
            key: ValueKey('review.sheet.${item.answerId}'), label: t('راجعها على صورة الورقة', 'Review it on the paper image'), icon: Icons.crop_rounded, size: AppButtonSize.sm, onPressed: onSheet),
      if (onMemory != null && auto != null)
        AppButton.ghost(key: ValueKey('review.memory.${item.answerId}'), label: t('ذاكرة الإجابات', 'Answer memory'), icon: Icons.history_rounded, size: AppButtonSize.sm, onPressed: onMemory),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.md),
      child: AppCard(
        key: ValueKey('review.answer.${item.answerId}'),
        variant: unsure ? AppCardVariant.tint : AppCardVariant.raised,
        tone: unsure ? c.kit.warn : null,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // the confidence beside the name, or under it when the card is narrow
          LayoutBuilder(builder: (context, box) {
            // a mark was suggested without a figure: "No proposal" would contradict it
            final bar = item.confidence != null || item.proposedScore == null;
            final conf = ReviewConfidenceBar(confidence: item.confidence, threshold: threshold, abstain: item.abstain);
            final side = box.maxWidth >= 260 * MediaQuery.textScalerOf(context).scale(1);
            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TeaFace(name: name),
              AppSpace.gapSm,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
                  if (studentInfo.isNotEmpty)
                    Text(studentInfo, key: ValueKey('review.info.${item.answerId}'), maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                  AutoDirText(item.prompt, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  if (bar && !side) ...[const SizedBox(height: AppSpace.xxs), conf],
                ]),
              ),
              if (bar && side) ...[AppSpace.gapSm, conf],
            ]);
          }),
          if (!item.isOpen || item.fromScan || item.fromPaperReader || item.abstain) ...[
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              if (!item.isOpen) AppStatusBadge(label: reviewStateText(item.reviewState), tone: AppTone.success, dense: true),
              if (item.abstain) AppStatusBadge(label: t('غير متأكد', 'Unsure'), tone: AppTone.warning, dense: true),
              if (item.fromScan || item.fromPaperReader) AppStatusBadge(label: t('ورقي ممسوح', 'Scanned paper'), tone: AppTone.info, dense: true),
            ]),
          ],
          AppSpace.gapMd,
          if (crop != null) ...[crop!, AppSpace.gapXs],
          if (item.nb2 != null && item.nb2!.chars.isNotEmpty) ...[Nb2CharsView(reading: item.nb2!), AppSpace.gapXs],
          Container(
            padding: const EdgeInsets.all(AppSpace.md),
            decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
            child: pointsShown ? AutoAnswerText(text: item.answerText, auto: auto) : EvidenceText(text: item.answerText, spans: spans),
          ),
          if (item.flags.isNotEmpty) ...[
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final f in item.flags) AppStatusBadge(label: flagText(f), tone: AppTone.danger, dense: true)]),
          ],
          if (auto != null) ...[
            AppSpace.gapSm,
            AutoGradePanel(auto: auto),
          ],
          if (item.criteria.length > 1 && !pointsShown) ...[
            AppSpace.gapSm,
            for (final cr in item.criteria) _CriterionRow(cr: cr),
          ],
          AppSpace.gapMd,
          LayoutBuilder(builder: (context, box) {
            final tag = AppStatusBadge(label: suggestion, tone: AppTone.brand);
            final final_ = item.finalScore == null ? null : Text(teaDigits(t('النهائية ${_pts(item.finalScore!)}', 'Final ${_pts(item.finalScore!)}')), style: AppType.label(context).copyWith(color: c.kit.ok.ink, fontWeight: FontWeight.w700));
            final note = why == null || item.criteria.length > 1 ? null : AutoDirText(why, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context));
            if (box.maxWidth < 640) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [tag, ?note, ?final_]),
                AppSpace.gapMd,
                Row(children: [
                  Expanded(child: AppButton.secondary(label: t('عدّل', 'Edit'), icon: Icons.edit_outlined, expand: true, onPressed: busy ? null : onEdit)),
                  if (accept != null) ...[
                    AppSpace.gapSm,
                    Expanded(child: AppButton.primary(label: t('اعتمد', 'Approve'), icon: Icons.check_rounded, expand: true, busy: busy, onPressed: busy ? null : onAccept)),
                  ],
                ]),
              ]);
            }
            return Row(children: [
              ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth * .3), child: tag),
              AppSpace.gapSm,
              Expanded(child: note ?? const SizedBox.shrink()),
              if (final_ != null) ...[AppSpace.gapSm, final_],
              AppSpace.gapSm,
              edit,
              if (accept != null) ...[AppSpace.gapXs, accept],
            ]);
          }),
          if (extras.isNotEmpty) ...[
            AppSpace.gapXs,
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: extras),
          ],
        ]),
      ),
    );
  }
}

/// "ثقة ▬▬▬ 41٪": the grader's confidence as a short bar (the unsure ones in the warm tone), or "No proposal".
class ReviewConfidenceBar extends StatelessWidget {
  const ReviewConfidenceBar({super.key, required this.confidence, required this.threshold, this.abstain = false});
  final double? confidence;
  final double threshold;
  final bool abstain;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = confidence;
    if (v == null) return AppStatusBadge(label: t('بلا اقتراح', 'No proposal'), tone: AppTone.neutral, dense: true);
    final band = confidenceBand(v, threshold: threshold, abstain: abstain);
    final pct = (v * 100).round();
    return Semantics(
      label: t('ثقة ${appPercent(pct)}', 'Confidence $pct%'),
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Flexible(child: Text(t('ثقة', 'Confidence'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        AppSpace.gapXs,
        Flexible(
          flex: 2,
          child: SizedBox(width: AppSpace.xxxl, child: AppProgressBar(value: v * 100, height: AppSpace.xs, color: band == 'high' ? null : c.kit.warn.color)),
        ),
        AppSpace.gapXs,
        Text(omrLtrPct(pct), style: AppType.meta(context).copyWith(color: c.textDark)),
      ]),
    );
  }
}

String omrLtrPct(int pct) => AppConfig.lang == 'ar' ? '${String.fromCharCode(0x2066)}${appPercent(pct)}${String.fromCharCode(0x2069)}' : '$pct%';

class _CriterionRow extends StatelessWidget {
  const _CriterionRow({required this.cr});
  final ReviewCriterion cr;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final full = (cr.score ?? 0) >= cr.points - 1e-9;
    final none = (cr.score ?? 0) <= 1e-9;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(full ? Icons.check_circle_rounded : (none ? Icons.cancel_outlined : Icons.adjust_rounded), size: 18,
            color: full ? c.success : (none ? c.danger : c.warning)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AutoDirText(cr.criterion, style: appText(13, w: FontWeight.w700, c: c.textDark)),
            if (cr.justification.isNotEmpty) AutoDirText(cr.justification, style: appText(12.5, c: c.textMedium)),
          ]),
        ),
        const SizedBox(width: 8),
        Text(appDigits('${_pts(cr.score ?? 0)}/${_pts(cr.points)}'), style: appText(13, w: FontWeight.w800, c: c.textDark)),
      ]),
    );
  }
}

/// Edit a mark: one stepper per rubric criterion (half points) or a single score, and a comment.
class MarkEditor extends StatefulWidget {
  const MarkEditor({super.key, required this.item, required this.onSave});
  final ReviewItem item;
  final Future<bool> Function({double? score, Map<String, double>? criteria, String? comment}) onSave;

  @override
  State<MarkEditor> createState() => _MarkEditorState();
}

class _MarkEditorState extends State<MarkEditor> {
  late final Map<String, double> _crit = {
    for (final r in widget.item.rubric)
      r.id: widget.item.criteria.firstWhere((x) => x.id == r.id, orElse: () => ReviewCriterion(id: r.id, criterion: r.criterion, points: r.points, score: 0)).score ?? 0,
  };
  late final _score = TextEditingController(text: widget.item.proposedScore == null ? '' : _pts(widget.item.proposedScore!));
  final _comment = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _score.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rubric = widget.item.rubric.isNotEmpty;
    if (!rubric) {
      _error = scoreError(_score.text, widget.item.points);
      if (_error != null) return setState(() {});
    }
    setState(() => _busy = true);
    final ok = await widget.onSave(
      score: rubric ? null : double.parse(_score.text.trim().replaceAll('٫', '.').replaceAll(',', '.')),
      criteria: rubric ? Map.of(_crit) : null,
      comment: _comment.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final it = widget.item;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSectionTitle(t('تعديل الدرجة', 'Edit the mark'), subtitle: it.prompt),
        if (it.rubric.isNotEmpty) ...[
          for (final r in it.rubric)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Expanded(child: Text(r.criterion, style: appText(13.5, c: c.textDark))),
                IconButton(onPressed: (_crit[r.id] ?? 0) <= 0 ? null : () => setState(() => _crit[r.id] = (_crit[r.id]! - .5).clamp(0, r.points)),
                    icon: const Icon(Icons.remove_circle_outline_rounded), tooltip: t('أقل', 'Less')),
                SizedBox(width: 56, child: Text(appDigits('${_pts(_crit[r.id] ?? 0)}/${_pts(r.points)}'), textAlign: TextAlign.center, style: appText(13.5, w: FontWeight.w800))),
                IconButton(onPressed: (_crit[r.id] ?? 0) >= r.points ? null : () => setState(() => _crit[r.id] = (_crit[r.id]! + .5).clamp(0, r.points)),
                    icon: const Icon(Icons.add_circle_outline_rounded), tooltip: t('أكثر', 'More')),
              ]),
            ),
          Text(teaDigits(t('المجموع ${_pts(criteriaTotal(_crit, it.scale))} من ${_pts(it.points)}', 'Total ${_pts(criteriaTotal(_crit, it.scale))} of ${_pts(it.points)}')),
              style: appText(14, w: FontWeight.w800, c: AppAreaScope.of(context).ink)),
        ] else
          Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: AppNumberField(controller: _score, label: t('الدرجة (من ${_pts(it.points)})', 'Score (of ${_pts(it.points)})'), min: 0, max: it.points, step: 0.5, decimals: 2)),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: appText(12.5, c: c.danger))),
        const SizedBox(height: 10),
        AppField(controller: _comment, label: t('تعليق للطالب (اختياري)', 'Comment for the student (optional)'), maxLines: 3),
        const SizedBox(height: 14),
        AppPrimaryButton(label: t('حفظ الدرجة', 'Save the mark'), onPressed: _busy ? null : _save, busy: _busy, icon: Icons.save_rounded),
      ]),
    );
  }
}

/// Grading policy of one exam.
class GradingPolicySheet extends StatefulWidget {
  const GradingPolicySheet({super.key, required this.examId, required this.policy, required this.api});
  final int examId;
  final Map<String, dynamic> policy;
  final ExamReviewApi api;

  @override
  State<GradingPolicySheet> createState() => _GradingPolicySheetState();
}

class _GradingPolicySheetState extends State<GradingPolicySheet> {
  late bool _auto = widget.policy['auto_accept'] == true;
  late bool _double = widget.policy['double_marking'] == true;
  late bool _feedback = widget.policy['show_feedback'] == true;
  late double? _threshold = (widget.policy['accept_threshold'] as num?)?.toDouble();
  late String _scanMode = '${widget.policy['scan_mode'] ?? 'handwritten'}';
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final r = await widget.api.setPolicy(widget.examId, {
      'auto_accept': _auto, 'double_marking': _double, 'show_feedback': _feedback, 'scan_mode': _scanMode,
      'accept_threshold': ?_threshold,
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (!r.ok) return appToast(examCodeText(r.code ?? r.message), error: true);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppSectionTitle(t('سياسة التصحيح', 'Grading policy')),
          AppSwitchTile(title: t('قبول الاقتراحات الواثقة آلياً', 'Accept confident proposals automatically'),
              subtitle: t('لا يُطبَّق على الاختبارات المصيرية ولا مع التصحيح المزدوج', 'Never on high-stakes exams or with double marking'),
              value: _auto && !_double, onChanged: _double ? null : (v) => setState(() => _auto = v)),
          AppSwitchTile(title: t('تصحيح مزدوج', 'Double marking'), subtitle: t('مصححان مختلفان، ومشرف عند الخلاف', 'Two markers, a moderator when they disagree'),
              value: _double, onChanged: (v) => setState(() => _double = v)),
          AppSwitchTile(title: t('إظهار ملاحظات المعايير للطلاب', 'Show per-criterion feedback to students'), value: _feedback,
              onChanged: (v) => setState(() => _feedback = v)),
          const SizedBox(height: 6),
          AppDropdown<double?>(
            value: _threshold,
            items: [
              DropdownMenuItem(value: null, child: Text(t('حد القبول الافتراضي (من القياس)', 'Default threshold (from the benchmark)'))),
              for (final v in {0.9, 0.95, 0.98, ?_threshold}) DropdownMenuItem(value: v, child: Text(teaDigits(t('ثقة ≥ ${(v * 100).round()}%', 'Confidence ≥ ${(v * 100).round()}%')))),
            ],
            onChanged: (v) => setState(() => _threshold = v),
          ),
          const SizedBox(height: 10),
          AppDropdown<String>(
            value: _scanMode,
            items: [
              DropdownMenuItem(value: 'handwritten', child: Text(t('الأوراق مكتوبة بخط اليد', 'Answer sheets are handwritten'))),
              DropdownMenuItem(value: 'printed', child: Text(t('الأوراق مطبوعة', 'Answer sheets are printed'))),
            ],
            onChanged: (v) => setState(() => _scanMode = v ?? 'handwritten'),
          ),
          const SizedBox(height: 14),
          AppPrimaryButton(label: t('حفظ', 'Save'), onPressed: _busy ? null : _save, busy: _busy, icon: Icons.save_rounded),
        ]),
      );
}

class ExamReviewScreen extends StatelessWidget {
  const ExamReviewScreen({super.key, required this.examId, required this.examTitle, this.onOpenGradeReview});
  final int examId;
  final String examTitle;

  /// "Grade review by camera" (the marks sessions, agent FB2): the lead wires it at integration — either per screen
  /// here or once through [openGradeReviewHook]. The button shows only when one of them is set.
  final void Function(BuildContext context, int examId, String examTitle)? onOpenGradeReview;

  /// The app-wide opener (set once by the code that owns `marks/**`).
  static void Function(BuildContext context, int examId, String examTitle)? openGradeReviewHook;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamReviewPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamReviewPage extends StatefulWidget {
  const _ExamReviewPage(this.page);
  final ExamReviewScreen page;

  @override
  State<_ExamReviewPage> createState() => _ExamReviewScreenState();
}

class _ExamReviewScreenState extends State<_ExamReviewPage> {
  final _api = ExamReviewApi();
  ReviewQueue? _queue;
  String _state = 'open';
  String? _error;
  final Set<int> _busy = {};

  /// student id → name (the exam's audience, then the course roster for anyone it did not list).
  final Map<int, String> _names = {};
  bool _audienceTried = false, _rosterTried = false;

  /// The open appeals (the hero's figure and the rail card); null until read.
  List<Appeal>? _appeals;

  /// attempt id → the information fields in one line (back D-2730), read once.
  final Map<int, String> _info = {};
  bool _infoTried = false;

  Future<void> _loadInfo() async {
    if (_infoTried) return;
    _infoTried = true;
    final api = ExamAuthoringApi();
    final at = await api.attempts(widget.page.examId);
    if (!at.ok) return;
    final rows = {for (final a in asMapList(at.map['items'])) asInt(a['id']): infoValuesOf(a['info'])}..removeWhere((_, v) => v.isEmpty);
    if (rows.isEmpty) return;
    final ex = await api.exam(widget.page.examId);
    final cols = infoColumnsOf(ex.ok ? examInfoFieldsOf(asMap(ex.map['settings'])['info_fields']) : const [], rows.values);
    if (!mounted) return;
    setState(() => _info.addAll({for (final e in rows.entries) e.key: infoSummary(cols, e.value)}));
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadNames(List<ReviewItem> items) async {
    final want = {for (final it in items) ?it.studentId}..removeAll(_names.keys);
    if (want.isEmpty) return;
    final tries = (audience: !_audienceTried, roster: !_rosterTried);
    _audienceTried = true;
    _rosterTried = true;
    await loadExamStudentNames(widget.page.examId, want, _names, audience: tries.audience, roster: tries.roster);
    if (mounted) setState(() {});
  }

  bool get _omrReview => OmrRoutes.review != null;

  /// Scanned pages already fetched (image + regions), one request per page however many answers it holds.
  final Map<int, Future<(Uint8List?, ScanPageInfo?)>> _pages = {};

  Future<(Uint8List?, ScanPageInfo?)> _page(int id) => _pages.putIfAbsent(id, () async {
        final f = await Future.wait<Object?>([_api.scanImage(id), _api.scan(id)]);
        final info = f[1] as EngineResult;
        return (f[0] as Uint8List?, info.ok ? ScanPageInfo.fromJson(info.map) : null);
      });

  /// The answer's crop on its scanned page (the region of its question; the whole page when none is listed).
  Widget? _crop(ReviewItem it) {
    final pid = it.scanPageId;
    if (pid == null || !(it.fromScan || it.fromPaperReader)) return null;
    return FutureBuilder<(Uint8List?, ScanPageInfo?)>(
      future: _page(pid),
      builder: (_, s) {
        final regions = s.data?.$2?.regions ?? const <OcrRegion>[];
        final box = regions.where((r) => r.questionId == it.questionId).map((r) => r.box).firstOrNull;
        return ScanCropView(bytes: s.data?.$1, box: box, loading: s.connectionState != ConnectionState.done, onTap: () => _scans(pageId: pid));
      },
    );
  }

  /// Answer memory of the questions on this page of the queue (the tapped one first).
  void _memory([ReviewItem? it]) {
    final qs = <int, String>{
      if (it != null) it.questionId: it.prompt,
      for (final x in _queue?.items ?? const <ReviewItem>[]) if (x.auto != null || x.type == 'short_answer' || x.type == 'essay') x.questionId: x.prompt,
    };
    if (qs.isEmpty) {
      appToast(t('لا أسئلة مفتوحة الإجابة هنا', 'No open-answer questions here'));
      return;
    }
    showAppSheet<void>(context, (_) => AnswerMemorySheet(questions: qs, initial: it?.questionId));
  }

  /// The OMR review page, on [it]'s own item when given (the answer the teacher clicked, not the queue's first).
  Future<void> _openSheetReview([ReviewItem? it]) async {
    await openOmrReview(context, widget.page.examId,
        focus: it == null ? null : (attemptId: it.attemptId, questionId: it.questionId, code: it.studentId == null ? it.studentLabel : null));
    if (mounted) _load();
  }

  Future<void> _load() async {
    final r = await _api.review(widget.page.examId, state: _state);
    if (!mounted) return;
    setState(() {
      _error = r.ok ? null : r.message;
      if (r.ok) _queue = ReviewQueue.fromJson(r.map);
    });
    final q = _queue;
    if (r.ok && q != null) _loadNames(q.items);
    _loadAppeals();
    _loadInfo();
  }

  Future<void> _loadAppeals() async {
    final r = await ExamInsightsApi().examAppeals(widget.page.examId);
    if (!mounted || !r.ok) return;
    final items = asMapList(r.map['items']).map(Appeal.fromJson).toList();
    setState(() => _appeals = items);
    final want = {for (final a in items) ?a.studentId}..removeAll(_names.keys);
    if (want.isNotEmpty) {
      await loadExamStudentNames(widget.page.examId, want, _names, audience: false);
      if (mounted) setState(() {});
    }
  }

  void _openAppeals() => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => ExamAppealsScreen(examId: widget.page.examId, examTitle: widget.page.examTitle,
          pointsOf: {for (final it in _queue?.items ?? const <ReviewItem>[]) it.questionId: it.points})))
      .then((_) => _load());

  Future<void> _accept(ReviewItem it) async {
    setState(() => _busy.add(it.answerId));
    final r = await _api.mark(it.answerId, accept: true);
    if (!mounted) return;
    setState(() => _busy.remove(it.answerId));
    if (!r.ok) return appToast(examCodeText(r.code ?? r.message), error: true);
    appToast(t('تم اعتماد الدرجة', 'The mark is saved'));
    _load();
  }

  Future<void> _edit(ReviewItem it) async {
    final saved = await showAppSheet<bool>(context, mode: AppSheetMode.side, (_) => MarkEditor(item: it, onSave: ({score, criteria, comment}) async {
          final r = await _api.mark(it.answerId, score: score, criteria: criteria, comment: comment);
          if (!r.ok) appToast(examCodeText(r.code ?? r.message), error: true);
          return r.ok;
        }));
    if (saved == true) _load();
  }

  Future<void> _bulk() async {
    final q = _queue;
    if (q == null) return;
    final dry = await _api.bulkApprove(widget.page.examId, minConfidence: q.threshold, dryRun: true);
    if (!mounted) return;
    final n = dry.ok ? asInt(dry.map['approvable']) : q.approvable(q.threshold);
    final ok = await appConfirm(context,
        message: teaDigits(t('اعتماد $n اقتراحاً بثقة ${(q.threshold * 100).round()}% أو أكثر؟ يُسجَّل باسمك.',
            'Approve $n proposals with confidence ${(q.threshold * 100).round()}% or more? Recorded under your name.')),
        confirmLabel: t('اعتماد', 'Approve'));
    if (!ok) return;
    final r = await _api.bulkApprove(widget.page.examId, minConfidence: q.threshold);
    if (!mounted) return;
    if (!r.ok) return appToast(examCodeText(r.code ?? r.message), error: true);
    appToast(approvedProposalsText(asInt(r.map['approved'])));
    _load();
  }

  Future<void> _policy() async {
    final g = await _api.grading(widget.page.examId);
    if (!mounted || !g.ok) return;
    final changed = await showAppSheet<bool>(context, (_) => GradingPolicySheet(examId: widget.page.examId, policy: asMap(g.map['policy']), api: _api));
    if (changed == true) _load();
  }

  void _scans({int? pageId}) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamScansScreen(examId: widget.page.examId, examTitle: widget.page.examTitle, openPageId: pageId)));

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label, {Key? key}) => PopupMenuItem<String>(
      key: key, value: value, child: Row(children: [Icon(icon, size: 20), const SizedBox(width: 12), Flexible(child: Text(label))]));

  @override
  Widget build(BuildContext context) {
    final q = _queue;
    final gradeReview = widget.page.onOpenGradeReview ?? ExamReviewScreen.openGradeReviewHook ?? openGradeReviewForExam;
    return T2Scope(
      child: BasePage(
      key: const ValueKey('exam.review'),
      appBar: AppHeader(title: t('مراجعة الدرجات', 'Review grades'), actions: [
        IconButton(onPressed: _scans, icon: const Icon(Icons.document_scanner_outlined), tooltip: t('الأوراق الممسوحة', 'Scanned pages')),
        IconButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamAppealsScreen(examId: widget.page.examId, examTitle: widget.page.examTitle,
                pointsOf: {for (final it in _queue?.items ?? const <ReviewItem>[]) it.questionId: it.points}))),
            icon: const Icon(Icons.gavel_rounded), tooltip: t('التظلمات', 'Appeals')),
        IconButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamAnalyticsScreen(examId: widget.page.examId, examTitle: widget.page.examTitle))),
            icon: const Icon(Icons.insights_rounded), tooltip: t('التحليلات', 'Analytics')),
        // the less frequent tools in one menu, so the bar fits a 320 px phone
        PopupMenuButton<String>(
          key: const ValueKey('review.more'),
          tooltip: t('المزيد', 'More'),
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (v) {
            switch (v) {
              case 'log':
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamGradeLogScreen(examId: widget.page.examId, examTitle: widget.page.examTitle)));
              case 'camera':
                gradeReview(context, widget.page.examId, widget.page.examTitle);
              case 'policy':
                _policy();
              case 'offline':
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => OfflineExamPanel(examId: widget.page.examId, title: widget.page.examTitle))).then((_) => _load());
              case 'memory':
                _memory();
              case 'proctor':
                openProctorReport(context, examId: widget.page.examId, examTitle: widget.page.examTitle);
            }
          },
          itemBuilder: (_) => [
            _menuItem('log', Icons.history_rounded, t('سجل الدرجات', 'Grade log'), key: const ValueKey('review.gradeLog')),
            if (!AppConfig.disableList.contains('exam.grade_review'))
              _menuItem('camera', Icons.fact_check_outlined, t('مراجعة الدرجات بالكاميرا', 'Grade review by camera'), key: const ValueKey('review.gradeReview')),
            _menuItem('policy', Icons.tune_rounded, t('سياسة التصحيح', 'Grading policy')),
            _menuItem('offline', Icons.offline_pin_rounded, t('الاختبار دون اتصال', 'Offline sitting')),
            _menuItem('memory', Icons.psychology_alt_outlined, t('ذاكرة الإجابات', 'Answer memory'), key: const ValueKey('review.memoryMenu')),
            if (!AppConfig.disableList.contains('exam.proctor.report'))
              _menuItem('proctor', Icons.visibility_outlined, t('تقرير المراقبة', 'Proctoring report'), key: const ValueKey('review.proctorReport')),
          ],
        ),
      ]),
      child: AppRefresh(
        onRefresh: _load,
        child: ReviewPageView(
          examTitle: widget.page.examTitle,
          queue: q,
          error: _error,
          state: _state,
          onState: (v) => setState(() {
            _state = v;
            _load();
          }),
          appeals: _appeals,
          names: _names,
          onBulk: _bulk,
          onAppeals: _openAppeals,
          onSheets: _omrReview && (q?.items.any((it) => it.fromPaperReader) ?? false) ? _openSheetReview : null,
          cards: [
            if (q != null)
              for (final it in q.items)
                ReviewAnswerCard(item: it, threshold: q.threshold, studentName: reviewStudentText(it, _names), studentInfo: _info[it.attemptId] ?? '', busy: _busy.contains(it.answerId),
                    onAccept: () => _accept(it), onEdit: () => _edit(it),
                    onScan: it.scanPageId == null ? null : () => _scans(pageId: it.scanPageId),
                    onSheet: _omrReview && it.fromPaperReader ? () => _openSheetReview(it) : null,
                    crop: _crop(it), onMemory: () => _memory(it)),
          ],
        ),
      ),
    ),
    );
  }
}

/// The grade review page in plain values (Tea2Exams grade; what the screen draws and the visual renders pump): the hero
/// with its four figures and the one bulk approval, the answers lowest confidence first, and beside them on a wide
/// window the progress, the students' appeals and the scanned sheets.
class ReviewPageView extends StatelessWidget {
  const ReviewPageView({
    super.key,
    required this.examTitle,
    required this.cards,
    this.queue,
    this.error,
    this.state = 'open',
    this.onState,
    this.appeals,
    this.names = const {},
    this.onBulk,
    this.onAppeals,
    this.onSheets,
  });

  final String examTitle;
  final ReviewQueue? queue;
  final String? error;
  final String state;
  final ValueChanged<String>? onState;
  final List<Widget> cards;

  /// The open appeals; null while not read (or not readable).
  final List<Appeal>? appeals;
  final Map<int, String> names;
  final VoidCallback? onBulk, onAppeals, onSheets;

  static const _openStates = {'needs_review', 'queued', 'proposed', 'second_pending', 'moderation'};

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final q = queue;
    final counts = q?.counts ?? const <String, int>{};
    final waiting = counts.isEmpty ? (q?.items.where((i) => i.isOpen).length ?? 0) : counts.entries.where((e) => _openStates.contains(e.key)).fold<int>(0, (a, e) => a + e.value);
    final done = counts.isEmpty ? (q?.items.where((i) => !i.isOpen).length ?? 0) : counts.entries.where((e) => !_openStates.contains(e.key)).fold<int>(0, (a, e) => a + e.value);
    final total = waiting + done;
    final approvable = q == null || q.doubleMarking ? 0 : q.approvable(q.threshold);
    final open = appeals ?? const <Appeal>[];
    final hero = TeaHero(
      kicker: t('مراجعة الدرجات', 'Review grades'),
      title: examTitle,
      subtitle: t('اقترح المصحّح الذكي درجة لكل إجابة. بدأنا بالأقل ثقة لتراجعها أولًا.', 'The grader suggested a mark for every answer. The least sure come first, so you check them first.'),
      // an empty queue (an exam of only objective questions is marked on submit, D-2820) shows no row of zeros: in
      // Arabic digits «٠» reads as a dot, and the empty state below already says it
      stats: q == null || (total == 0 && open.isEmpty)
          ? const []
          : [
              (value: appNumber(total), label: t('إجابة', 'Answers')),
              (value: appNumber(waiting), label: t('تنتظرك', 'Waiting for you')),
              (value: appNumber(approvable), label: t('ثقة عالية', 'High confidence')),
              if (appeals != null) (value: appNumber(open.length), label: t('اعتراضات', 'Appeals')),
            ],
      primary: approvable > 0 && onBulk != null
          ? AppButton.hot(key: const ValueKey('review.bulk'), label: bulkApproveLabel(approvable), icon: Icons.check_rounded, onPressed: onBulk)
          : null,
    );
    final main = <Widget>[
      if (error != null) TeaBanner(icon: Icons.error_outline_rounded, text: error!, color: c.danger),
      if (q == null && error == null) const AppListSkeleton(items: 3),
      if (q != null && q.items.isEmpty) AppEmpty(
            icon: Icons.task_alt_rounded,
            title: t('لا توجد إجابات تنتظر التصحيح', 'Nothing waits for marking'),
            message: total == 0
                ? t('أسئلة الاختيار تُصحَّح تلقائيًا عند التسليم، وتظهر هنا الإجابات المقالية فقط.',
                    'Choice questions are marked automatically on submit; only written answers come here.')
                : null),
      ...cards,
      // which answers: under the list, so the first one to check is the first thing on the page
      if (q != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.secondary(
              key: const ValueKey('review.state'),
              size: AppButtonSize.sm,
              icon: state == 'open' ? Icons.done_all_rounded : Icons.filter_alt_outlined,
              label: state == 'open' ? t('اعرض المعتمدة أيضًا', 'Show approved ones too') : t('المفتوحة فقط', 'Open ones only'),
              onPressed: () => onState?.call(state == 'open' ? 'all' : 'open')),
        ),
    ];
    final rail = <Widget>[
      if (q != null)
        AppCard(
          key: const ValueKey('review.progress'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _RailHead(t('التقدّم', 'Progress'), trailing: Text(teaDigits(t('${appNumber(done)} من ${appNumber(total)}', '$done of $total')), style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700))),
            AppSpace.gapSm,
            AppProgressBar(value: done.toDouble(), max: total == 0 ? 1 : total.toDouble(), height: AppSpace.xs),
            AppSpace.gapXs,
            TeaKv(label: t('اعتمدتها', 'Approved'), value: appNumber(done)),
            TeaKv(label: t('تنتظرك', 'Waiting for you'), value: appNumber(waiting), last: true),
          ]),
        ),
      if (open.isNotEmpty)
        AppCard(
          key: const ValueKey('review.appeals'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _RailHead(t('اعتراضات الطلاب', 'Student appeals'), trailing: TeaTag(appNumber(open.length), tone: c.kit.warmTone)),
            for (final (i, a) in open.take(4).indexed)
              TeaRow(
                leading: TeaFace(name: _appealName(a)),
                title: _appealName(a),
                subtitle: appDigits(a.reason.trim().isEmpty ? a.questionLabel : '${a.questionLabel}: «${a.reason.trim()}»'),
                last: i == open.length.clamp(0, 4) - 1,
                trailing: TeaLink(t('راجع', 'Review'), plain: true, onTap: onAppeals),
              ),
          ]),
        ),
      if (onSheets != null)
        AppCard(
          key: const ValueKey('review.sheetBanner'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _RailHead(t('أوراق التظليل', 'Scanned sheets')),
            AppSpace.gapXs,
            Text(t('بعض هذه الإجابات قُرئت من أوراق ممسوحة، انظر إلى المقتطف بجانب كل إجابة.', 'Some of these answers were read from scanned papers: see the crop next to each answer.'),
                style: AppType.meta(context).copyWith(height: 1.5)),
            AppSpace.gapSm,
            AppButton.secondary(label: t('مراجعة القراءة', 'Review the reading'), icon: Icons.document_scanner_outlined, expand: true, onPressed: onSheets),
          ]),
        ),
    ];
    return T2HeroScroll(
      hero: hero,
      children: [
        TeaSplit(main: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: main)], aside: rail),
      ],
    );
  }

  String _appealName(Appeal a) {
    final id = a.studentId;
    final n = id == null ? '' : (names[id]?.trim() ?? '');
    if (n.isNotEmpty) return n;
    return id == null ? (a.studentCode ?? '—') : t('طالب #$id', 'Student #$id');
  }
}

/// "Approve 22 high-confidence proposals" (Arabic 1 / 2 / 3–10 / 11+ forms).
String bulkApproveLabel(int n) => countText(n,
    ar1: 'اعتمد اقتراحًا واحدًا عالي الثقة',
    ar2: 'اعتمد اقتراحين عاليي الثقة',
    arFew: 'اعتمد {n} اقتراحات عالية الثقة',
    arMany: 'اعتمد {n} اقتراح عالي الثقة',
    en1: 'Approve 1 high-confidence proposal',
    en: 'Approve {n} high-confidence proposals');

class _RailHead extends StatelessWidget {
  const _RailHead(this.title, {this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
        ?trailing,
      ]);
}

/// "Locks after: <session>" on an exam card (plain values; under the layout harness). [name] null = still loading.
class SessionLockChip extends StatelessWidget {
  const SessionLockChip({super.key, this.name});
  final String? name;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.lock_clock_rounded, size: 14, color: c.textMedium),
      const SizedBox(width: 4),
      Flexible(
        child: Text(name == null ? t('يقفل ما بعد جلسة', 'Locks after a session') : t('يقفل ما بعد: $name', 'Locks after: $name'),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(12, c: c.textMedium)),
      ),
    ]);
  }
}

/// The engine exams a teacher manages for a course, with how many answers wait for them. Hidden when the engine is
/// not deployed or the course has no engine exams, so the legacy hub stays as it was.
class EngineReviewSection extends StatefulWidget {
  const EngineReviewSection({super.key, required this.courseId, this.onItems, this.showEmpty = false, this.showCreate = true, this.onAvailable, this.api});
  final int courseId;

  /// The "+" (new exam). The teacher's hub turns it off: its floating button is the ONE entry (D-197).
  final bool showCreate;

  /// Whether the engine answered for this course (false = unavailable or refused): the hub falls back to its legacy
  /// create sheet then.
  final ValueChanged<bool>? onAvailable;

  /// Tests.
  final ExamAuthoringApi? api;

  /// Says "No exams for this course yet" when there are none: the admin's course page, where nothing else would. The
  /// teacher's hub keeps it off (its own list and empty state follow the section).
  final bool showEmpty;

  /// The engine exams once loaded: the exam hub counts them in its header and drops its legacy "No exams yet" when
  /// there are some (it showed 0 / 0 / 0 and "No exams yet" under a list of exams).
  final ValueChanged<List<Map<String, dynamic>>>? onItems;

  @override
  State<EngineReviewSection> createState() => _EngineReviewSectionState();
}

class _EngineReviewSectionState extends State<EngineReviewSection> with PageReturnAware {
  late final _api = widget.api ?? ExamAuthoringApi();
  List<Map<String, dynamic>> _items = const [];
  Map<int, String> _sessionNames = const {};
  bool _ready = false;
  String? _reason;
  int? _orgId;
  Future<void>? _loading;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The hub is on screen again (a page above it closed, or its tab came back): an exam created or published from
  /// another page shows up without a pull (round 3 of the paper-exam e2e). One load at a time: the pop of a page this
  /// section opened also reloads it.
  @override
  void onPageReturn() => _load();

  Future<void> _load() => _loading ??= _fetch().whenComplete(() => _loading = null);

  // The course's space comes from the server: an organization's course answers 409 course_not_in_org naming it.
  Future<void> _fetch() async {
    final s = await _api.resolveScope(widget.courseId);
    if (!mounted) return;
    if (!s.list.ok) {
      // not silent: the "+" stays, disabled, with the reason under the title
      setState(() => _reason = authoringError(s.list));
      widget.onAvailable?.call(false);
      return;
    }
    setState(() {
      _reason = null;
      _ready = true;
      _orgId = s.orgId;
      _items = asMapList(s.list.map['items']);
    });
    widget.onItems?.call(_items);
    widget.onAvailable?.call(true);
    _loadSessionNames();
  }

  /// The names for the "Locks after: …" chip, asked only when some exam is tied to a session.
  Future<void> _loadSessionNames() async {
    if (!_items.any((e) => asMap(e['settings'])['session_id'] != null)) return;
    final s = await _api.courseSessions(widget.courseId);
    if (mounted && s.isNotEmpty) setState(() => _sessionNames = {for (final x in s) x.id: x.name});
  }

  void _open(Widget page) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)).then((_) => _load());

  void _edit([int? examId]) => _open(ExamEditorScreen(examId: examId, courseId: widget.courseId, orgId: _orgId));

  Future<void> _quick() async {
    await openQuickExam(context, courseId: widget.courseId, orgId: _orgId);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready && (_reason == null || !widget.showCreate)) return const SizedBox.shrink();
    final c = context.colors;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        TeaHead(t('اختبارات المقرر', 'Course exams'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              TeaRound(icon: Icons.quiz_outlined, tooltip: t('بنك الأسئلة', 'Question bank'), onTap: _ready ? () => _open(QuestionBankScreen(orgId: _orgId, courseId: widget.courseId)) : null),
              if (widget.showCreate) TeaRound(icon: Icons.add_rounded, tooltip: t('اختبار جديد', 'New exam'), onTap: _ready ? _quick : null),
            ])),
        if (!_ready)
          TeaBanner(icon: Icons.info_outline_rounded, color: c.warning, text: t('لا يمكن إنشاء اختبار الآن: $_reason', 'Can\'t create an exam right now: $_reason')),
        if (widget.showEmpty && _ready && _items.isEmpty)
          Text(t('لا اختبارات لهذا المقرر بعد. أنشئ أولها بزر +', 'No exams for this course yet. Create the first one with the + button'), style: AppType.meta(context)),
        // every exam at its natural height: the hub scrolls them with the rest of the tab (a box of a quarter of the
        // screen cut the list after two and a half rows, with empty space under it)
        for (final e in _items)
          InkWell(
            onTap: examWorkspaceOn() && e['can_manage'] != false
                ? () => openExamWorkspace(context, examId: asInt(e['id']), row: AllExam(e)).then((_) => _load())
                : e['status'] == 'draft'
                ? () => _edit(asInt(e['id']))
                : () => _open(ExamResultsScreen(examId: asInt(e['id']), examTitle: '${e['title'] ?? ''}', courseId: widget.courseId)),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
              decoration: e == _items.last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
              child: Row(children: [
                AppIconBox(icon: e['status'] == 'draft' ? Icons.edit_note_rounded : Icons.rate_review_outlined, tone: AppAreaScope.of(context).tone, size: TeaRow.glyph),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${e['title'] ?? ''}', style: AppType.bodyStrong(context), maxLines: 2, overflow: TextOverflow.ellipsis),
                    // the attempts sit under the title: beside it they pushed the row past a phone's width
                    Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(examStatusLabel('${e['status'] ?? ''}'), style: AppType.meta(context)),
                      if (e['status'] != 'draft') TeaBadge(omrAttemptsText(asInt(asMap(e['attempts'])['total'])), color: c.textMedium),
                    ]),
                    if (asMap(e['settings'])['session_id'] != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.xxs),
                        child: SessionLockChip(name: _sessionNames[asInt(asMap(e['settings'])['session_id'])]),
                      ),
                  ]),
                ),
                AppSpace.gapXs,
                IconButton(onPressed: () => _edit(asInt(e['id'])), icon: Icon(Icons.edit_outlined, color: c.textMedium), tooltip: t('تعديل', 'Edit')),
              ]),
            ),
          ),
      ]),
    );
  }
}
