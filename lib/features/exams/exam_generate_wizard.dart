// "Generate the questions for me", v2: a five-step wizard (D-194 / D-195) — Sources → Chapters → Questions →
// Language → Generate. The pure parts (body, models, mapping, calls) are in exam_gen_api.dart; this file has the
// presentational steps (plain values, pumped by the layout harness), the wizard that owns the calls, and
// [ExamGenEntry], which falls back to the old sheet on an older server (outline answers a bare 404 / 405).
//
//   Sources    course documents (state, pick which to use) · the course's own materials ("Use" → a document) · upload
//   Chapters   the outline of each chosen document: tick sections, per-document "Exclude pages"
//   Questions  per type: on/off, how many, marks each · the difficulty mix (easy / medium / hard, sums to 100)
//   Language   the questions' language · focus under "Advanced"
//   Generate   a percentage and the phase (JobWatch on job_updated{kind: exam_draft}); the questions land in the builder
//
// D-301: generation is a background job the teacher never waits on blindly. The Generate step shows the status (waiting
// its turn · writing · done · stopped · failed), the ready count N / M with the time left, and the questions as they
// arrive; "Add the N ready now" (stops the rest), "Stop", "Keep it running" (leave; opening the generator again for the
// course resumes the job, `GET /exam-gen?course_id=`), "Try again" on a failure. No timeout turns into "try later".
// The Language step chooses Fast / Best quality; a course without files can be written from a topic (Sources step).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/exam_words.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/live/event_wait.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMap, t;
import 'package:flutter_education_app/features/rag/rag_library.dart';
import 'package:flutter_education_app/features/exams/exam_engine_api.dart' show EngineResult;
import 'package:flutter_education_app/features/exams/exam_gen_api.dart';
import 'package:flutter_education_app/features/exams/exam_generate.dart';
import 'package:flutter_education_app/features/exams/exam_generate_sheet.dart' show ExamGenSheet;
import 'package:flutter_education_app/features/exams/exam_quick.dart' show QuickQuestion;
import 'hub/tea_sections.dart';

/// The widest the wizard gets on a desktop (it is a sheet on phones).
const genWizardMaxWidth = 720.0;

enum GenWizardStep { sources, chapters, questions, language, generate }

String genWizardStepTitle(GenWizardStep s) => switch (s) {
      GenWizardStep.sources => t('المصادر', 'Sources'),
      GenWizardStep.chapters => t('الفصول', 'Chapters'),
      GenWizardStep.questions => t('الأسئلة', 'Questions'),
      GenWizardStep.language => t('اللغة', 'Language'),
      GenWizardStep.generate => t('الإنشاء', 'Generate'),
    };

IconData _typeIcon(String type) => switch (type) {
      'true_false' => Icons.rule_rounded,
      'fill_blank' => Icons.space_bar_rounded,
      'short_answer' => Icons.short_text_rounded,
      'matching' => Icons.compare_arrows_rounded,
      'essay' => Icons.notes_rounded,
      _ => Icons.radio_button_checked_rounded,
    };

TextStyle _label(BuildContext context) => appText(13, w: FontWeight.w700, c: context.colors.textDark);

// ── the steps (plain values) ────────────────────────────────────────────────────────────────────────────────────

/// "Step 2 of 5 · Chapters" and a segmented bar.
class GenStepHeader extends StatelessWidget {
  const GenStepHeader({super.key, required this.step});
  final GenWizardStep step;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = step.index, n = GenWizardStep.values.length;
    return Semantics(
      container: true,
      label: t('الخطوة ${i + 1} من $n: ${genWizardStepTitle(step)}', 'Step ${i + 1} of $n: ${genWizardStepTitle(step)}'),
      child: ExcludeSemantics(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            for (var k = 0; k < n; k++) ...[
              if (k > 0) const SizedBox(width: AppSpace.xxs),
              Expanded(
                child: AnimatedContainer(
                  duration: AppMotion.of(context).base,
                  height: AppSpace.xs,
                  decoration: BoxDecoration(color: k <= i ? AppAreaScope.of(context).a : AppAreaScope.of(context).tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
                ),
              ),
            ],
          ]),
          const SizedBox(height: AppSpace.xs),
          Text(teaDigits('${t('الخطوة ${i + 1} من $n', 'Step ${i + 1} of $n')} · ${genWizardStepTitle(step)}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(12.5, c: c.textMedium)),
        ]),
      ),
    );
  }
}

/// One tick row: a checkbox, a title, an optional second line and a trailing widget (≥ 48 high).
class GenPickRow extends StatelessWidget {
  const GenPickRow({super.key, required this.selected, required this.onChanged, required this.title, this.subtitle, this.trailing, this.indent = 0, this.icon});
  final bool selected;
  final ValueChanged<bool>? onChanged;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final double indent;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      checked: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.chip),
        onTap: onChanged == null ? null : () => onChanged!(!selected),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: indent),
            child: Row(children: [
              ExcludeSemantics(child: Checkbox(value: selected, onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false))),
              if (icon != null) ...[Icon(icon, size: 18, color: c.textMedium), const SizedBox(width: AppSpace.xs)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(13.5, w: FontWeight.w600, c: c.textDark)),
                  if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(12, c: c.textMedium)),
                ]),
              ),
              if (trailing != null) ...[const SizedBox(width: AppSpace.xs), trailing!],
            ]),
          ),
        ),
      ),
    );
  }
}

/// A course document in the Sources step.
class GenSourceRow {
  const GenSourceRow({required this.id, required this.title, required this.state, required this.selected});
  final int id;
  final String title;

  /// ready · processing · failed
  final String state;
  final bool selected;
}

String _stateText(String s) => switch (s) {
      'ready' => t('جاهز', 'Ready'),
      'processing' => t('قيد القراءة…', 'Being read…'),
      _ => t('تعذرت القراءة', 'Could not be read'),
    };

String _sizeText(int bytes) {
  if (bytes <= 0) return '';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  return '${(bytes / 1048576).toStringAsFixed(1)} MB';
}

/// Step 1: the course documents (tick which to use), the course's own materials, and an upload.
class GenSourcesStep extends StatelessWidget {
  const GenSourcesStep({
    super.key,
    required this.loading,
    required this.documents,
    required this.materials,
    required this.onToggle,
    required this.onUseMaterial,
    required this.onUpload,
    this.busyMaterials = const {},
    this.picked,
    this.warning,
    this.topic,
    this.onUseTopic,
    this.groups = const [],
    this.onUploadTo,
    this.onAll,
  });
  final bool loading;

  /// A multi-course exam (D-2463): the documents and materials of every course, under its name. Non-empty, these
  /// stand in for [documents] / [materials], and each course gets its own upload ([onUploadTo], or [onUpload]).
  final List<GenSourceGroup> groups;
  final ValueChanged<int>? onUploadTo;

  /// "Pick every ready document" (multi-course only); null hides it.
  final VoidCallback? onAll;

  /// Topic-only writing (D-301): the topic field and its button; null hides the option.
  final TextEditingController? topic;
  final VoidCallback? onUseTopic;
  final List<GenSourceRow> documents;
  final List<GenMaterial> materials;
  final Set<int> busyMaterials;
  final ValueChanged<int> onToggle;
  final ValueChanged<GenMaterial> onUseMaterial;
  final VoidCallback onUpload;
  final String? picked;
  final String? warning;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (loading) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(bottom: AppSpace.xs), child: AppSkeletonBox(height: 48)),
      ]);
    }
    if (groups.isNotEmpty) return _grouped(context);
    final free = materials.where((m) => !m.used).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('مستندات المقرر', 'Course documents'), style: _label(context)),
      const SizedBox(height: AppSpace.xxs),
      if (documents.isEmpty)
        TeaBanner(
            icon: Icons.upload_file_rounded,
            color: AppAreaScope.of(context).ink,
            text: t('لا يوجد مستند للمقرر بعد. استخدم أحد ملفات المقرر أو ارفع ملفاً، ونكتب الأسئلة منه.',
                'The course has no document yet. Use one of its files or upload one, and we write the questions from it.'))
      else
        for (final d in documents)
          GenPickRow(
            icon: Icons.description_outlined,
            selected: d.selected,
            onChanged: d.state == 'ready' ? (_) => onToggle(d.id) : null,
            title: d.title,
            subtitle: _stateText(d.state),
          ),
      if (warning != null) ...[const SizedBox(height: AppSpace.xs), TeaBanner(icon: Icons.document_scanner_outlined, color: c.warning, text: warning!)],
      if (free.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Text(t('ملفات المقرر', 'Course materials'), style: _label(context)),
        const SizedBox(height: AppSpace.xxs),
        for (final m in free)
          _materialRow(context, m),
      ],
      const SizedBox(height: AppSpace.sm),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.link(label: t('ارفع ملفاً جديداً', 'Upload a new file'), icon: Icons.attach_file_rounded, onPressed: onUpload),
      ),
      Text(ragFormatAdvice(picked), style: appText(12, c: c.textLight)),
      if (topic != null && onUseTopic != null) ...[
        const SizedBox(height: AppSpace.md),
        GenTopicCard(topic: topic!, onUse: onUseTopic!, prominent: documents.isEmpty),
      ],
    ]);
  }

  Widget _materialRow(BuildContext context, GenMaterial m) {
    final c = context.colors;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(children: [
        Icon(Icons.folder_open_rounded, size: 18, color: c.textMedium),
        const SizedBox(width: AppSpace.xs),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(m.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(13.5, w: FontWeight.w600, c: c.textDark)),
            Text([if (m.sessionTitle.isNotEmpty) m.sessionTitle, _sizeText(m.size)].where((e) => e.isNotEmpty).join(' · '),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(12, c: c.textMedium)),
          ]),
        ),
        const SizedBox(width: AppSpace.xs),
        if (busyMaterials.contains(m.id))
          Text(t('نقرأه…', 'Reading…'), style: appText(12.5, c: c.textMedium))
        else
          AppButton.link(label: t('استخدم', 'Use'), onPressed: () => onUseMaterial(m)),
      ]),
    );
  }

  /// Several courses (D-2463): one block per course, its name first, then its documents, its free materials and an
  /// upload into it.
  Widget _grouped(BuildContext context) {
    final c = context.colors;
    final empty = groups.every((g) => g.documents.isEmpty);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(t('مستندات المقررات', 'Documents of the courses'), style: _label(context))),
        if (onAll != null && !empty) AppButton.link(label: t('اختر الكل', 'Pick all'), onPressed: onAll),
      ]),
      if (empty) ...[
        const SizedBox(height: AppSpace.xxs),
        TeaBanner(
            icon: Icons.upload_file_rounded,
            color: AppAreaScope.of(context).ink,
            text: t('لا يوجد مستند لهذه المقررات بعد. استخدم أحد ملفاتها أو ارفع ملفاً، ونكتب الأسئلة منه.',
                'These courses have no document yet. Use one of their files or upload one, and we write the questions from it.')),
      ],
      for (final g in groups) ...[
        const SizedBox(height: AppSpace.sm),
        Row(children: [
          Icon(Icons.school_outlined, size: 18, color: AppAreaScope.of(context).ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(g.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w700, c: c.textDark))),
        ]),
        const SizedBox(height: AppSpace.xxs),
        if (g.documents.isEmpty && !empty)
          Text(t('ما فيه مستند لهذا المقرر للحين.', 'This course has no document yet.'), style: appText(12.5, c: c.textMedium)),
        for (final d in g.documents)
          GenPickRow(
            icon: Icons.description_outlined,
            selected: d.selected,
            onChanged: d.state == 'ready' ? (_) => onToggle(d.id) : null,
            title: d.title,
            subtitle: _stateText(d.state),
          ),
        for (final m in g.materials.where((m) => !m.used)) _materialRow(context, m),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppButton.link(
              label: t('ارفع ملف لهذا المقرر', 'Upload a file to this course'),
              icon: Icons.attach_file_rounded,
              onPressed: onUploadTo == null ? onUpload : () => onUploadTo!(g.courseId)),
        ),
      ],
      if (warning != null) ...[const SizedBox(height: AppSpace.xs), TeaBanner(icon: Icons.document_scanner_outlined, color: c.warning, text: warning!)],
      const SizedBox(height: AppSpace.xxs),
      Text(ragFormatAdvice(picked), style: appText(12, c: c.textLight)),
      if (topic != null && onUseTopic != null) ...[
        const SizedBox(height: AppSpace.md),
        GenTopicCard(topic: topic!, onUse: onUseTopic!, prominent: empty),
      ],
    ]);
  }
}

/// One course of a multi-course exam in the Sources step (D-2463).
class GenSourceGroup {
  const GenSourceGroup({required this.courseId, required this.name, this.documents = const [], this.materials = const []});
  final int courseId;
  final String name;
  final List<GenSourceRow> documents;
  final List<GenMaterial> materials;
}

/// "No file? Write from a topic": the model writes from the topic alone (no course passage), which the teacher is told.
class GenTopicCard extends StatelessWidget {
  const GenTopicCard({super.key, required this.topic, required this.onUse, this.prominent = false});
  final TextEditingController topic;
  final VoidCallback onUse;

  /// The course has no document: the card is the main way on, not a footnote.
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: prominent ? AppAreaScope.of(context).tint : c.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: prominent ? AppAreaScope.of(context).ink.withValues(alpha: 0.35) : c.divider),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(Icons.lightbulb_outline_rounded, size: 20, color: AppAreaScope.of(context).ink),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(t('لا يوجد ملف؟ اكتب من موضوع', 'No file? Write from a topic'), style: appText(14, w: FontWeight.w700, c: c.textDark))),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text(
            t('نكتب الأسئلة من الموضوع الذي تكتبه بمعرفة الكتب المعتمدة، دون ملفات المقرر — راجع كل إجابة قبل النشر.',
                'We write the questions from the topic you type, from standard textbook knowledge and without the course files — check every answer before publishing.'),
            style: appText(12.5, c: c.textMedium)),
        const SizedBox(height: AppSpace.xs),
        AppField(controller: topic, label: t('الموضوع', 'Topic'), hint: t('مثال: الخلية النباتية والتمثيل الضوئي', 'e.g. plant cells and photosynthesis')),
        const SizedBox(height: AppSpace.xs),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ValueListenableBuilder<TextEditingValue>(
            valueListenable: topic,
            builder: (_, v, _) => AppButton.secondary(label: t('اكتب من هذا الموضوع', 'Write from this topic'), icon: Icons.arrow_forward_rounded, onPressed: v.text.trim().length >= 3 ? onUse : null),
          ),
        ),
      ]),
    );
  }
}

/// Step 2: the outline of each chosen document. [excludes] holds one controller per document id.
class GenChaptersStep extends StatelessWidget {
  const GenChaptersStep({
    super.key,
    required this.loading,
    required this.outline,
    required this.selected,
    required this.excludes,
    required this.onToggle,
    required this.onAll,
    required this.onNone,
    this.onExcludeChanged,
  });
  final bool loading;
  final GenOutline outline;
  final Set<int> selected;
  final Map<int, TextEditingController> excludes;
  final ValueChanged<int> onToggle;
  final VoidCallback onAll, onNone;
  final VoidCallback? onExcludeChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (loading) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < 5; i++) const Padding(padding: EdgeInsets.only(bottom: AppSpace.xs), child: AppSkeletonBox(height: 40)),
      ]);
    }
    final all = outline.allSections;
    if (all.isEmpty) {
      return TeaBanner(
          icon: Icons.menu_book_outlined,
          color: c.warning,
          text: t('لم نجد فصولاً في المستندات المختارة بعد. ارجع واختر مستنداً جاهزاً.', 'No chapters were found in the chosen documents yet. Go back and pick a ready document.'));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Text(teaDigits(t('${selected.length} من ${all.length} محدد', '${selected.length} of ${all.length} selected')), style: appText(12.5, c: c.textMedium))),
        AppButton.link(label: t('الكل', 'All'), onPressed: onAll),
        AppButton.link(label: t('لا شيء', 'None'), onPressed: onNone),
      ]),
      for (final d in outline.documents) ...[
        if (d.sections.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(top: AppSpace.xs, bottom: AppSpace.xxs),
            child: Row(children: [
              Icon(Icons.description_outlined, size: 18, color: AppAreaScope.of(context).ink),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(d.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w800, c: c.textDark))),
            ]),
          ),
          for (final s in d.sections)
            GenPickRow(
              selected: selected.contains(s.id),
              onChanged: (_) => onToggle(s.id),
              indent: ((s.level - 1).clamp(0, 3)) * 12.0,
              title: s.title,
              subtitle: [s.pagesLabel, if (s.words > 0) t('${s.words} كلمة', '${s.words} words')].where((e) => e.isNotEmpty).join(' · '),
            ),
          if (excludes[d.id] != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xxs),
              child: AppField(
                controller: excludes[d.id]!,
                label: t('استبعد صفحات', 'Exclude pages'),
                hint: t('مثال: 1-3، 7، 10-12', 'e.g. 1-3, 7, 10-12'),
                onChanged: (_) => onExcludeChanged?.call(),
              ),
            ),
          if (excludes[d.id] != null && parseExcludeRanges(excludes[d.id]!.text).bad)
            Text(genV2CodeText('bad_pages', ''), style: appText(12, c: c.danger)),
        ],
      ],
    ]);
  }
}

/// A small − value + control; [label] is read out for the buttons.
class GenStepper extends StatelessWidget {
  const GenStepper({super.key, required this.label, required this.value, this.onMinus, this.onPlus, this.width = 52});
  final String label, value;
  final VoidCallback? onMinus, onPlus;
  final double width;

  @override
  Widget build(BuildContext context) {
    return TeaStepper(
        label: label, value: value, width: width, less: '${t('أقل', 'Fewer')} · $label', more: '${t('أكثر', 'More')} · $label', onMinus: onMinus, onPlus: onPlus);
  }
}

/// Step 3: one row per type (switch, how many, marks each) and the difficulty mix. [rows] are edited by the callbacks.
class GenQuestionsStep extends StatelessWidget {
  const GenQuestionsStep({
    super.key,
    required this.rows,
    required this.mix,
    required this.onToggle,
    required this.onCount,
    required this.onPoints,
    required this.onMix,
  });
  final List<GenTypeRow> rows;
  final GenMix mix;
  final void Function(int index, bool on) onToggle;
  final void Function(int index, int count) onCount;
  final void Function(int index, double points) onPoints;
  final ValueChanged<GenMix> onMix;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final total = genTotalQuestions(rows);
    final tooMany = total > genV2MaxTotal;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < rows.length; i++) _typeRow(context, i, rows[i]),
      const SizedBox(height: AppSpace.xs),
      Container(
        padding: const EdgeInsets.all(AppSpace.sm),
        decoration: BoxDecoration(color: (tooMany ? c.danger : AppAreaScope.of(context).a).withValues(alpha: .08), borderRadius: BorderRadius.circular(AppRadius.chip)),
        child: Text(
          tooMany
              ? genV2CodeText('too_many_questions', '')
              : t('المجموع: ${questionsText(total)} · ${genNum(genTotalMarks(rows))} درجة', 'Total: ${questionsText(total)} · ${genNum(genTotalMarks(rows))} marks'),
          style: appText(13.5, w: FontWeight.w700, c: tooMany ? c.danger : c.textDark),
        ),
      ),
      const SizedBox(height: AppSpace.md),
      Text(t('مزيج الصعوبة', 'Difficulty mix'), style: _label(context)),
      const SizedBox(height: AppSpace.xs),
      GenMixEditor(mix: mix, onChanged: onMix),
    ]);
  }

  Widget _typeRow(BuildContext context, int i, GenTypeRow r) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.xs),
      child: TeaBox(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            AppIconBox(icon: _typeIcon(r.type), tone: r.enabled ? null : appKitTone(context, AppTone.neutral)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(genV2TypeLabel(r.type), maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(14, w: FontWeight.w700, c: c.textDark))),
            AppSwitch(value: r.enabled, semanticLabel: genV2TypeLabel(r.type), onChanged: (v) => onToggle(i, v)),
          ]),
          if (r.enabled)
            Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(t('العدد', 'Count'), style: appText(12.5, c: c.textMedium)),
                const SizedBox(width: AppSpace.xxs),
                GenStepper(
                    label: t('عدد ${genV2TypeLabel(r.type)}', 'Number of ${genV2TypeLabel(r.type)}'),
                    value: '${r.count}',
                    onMinus: r.count > 1 ? () => onCount(i, r.count - 1) : null,
                    onPlus: r.count < genV2MaxPerType ? () => onCount(i, r.count + 1) : null),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(t('الدرجة', 'Marks'), style: appText(12.5, c: c.textMedium)),
                const SizedBox(width: AppSpace.xxs),
                GenStepper(
                    label: t('درجة ${genV2TypeLabel(r.type)}', 'Marks of ${genV2TypeLabel(r.type)}'),
                    value: genNum(r.points),
                    width: 56,
                    onMinus: r.points - 0.5 >= genV2MinPoints ? () => onPoints(i, r.points - 0.5) : null,
                    onPlus: r.points + 0.5 <= genV2MaxPoints ? () => onPoints(i, r.points + 0.5) : null),
              ]),
            ]),
        ]),
      ),
    );
  }
}

/// The easy / medium / hard percentages: a stacked bar, ± 5 per level (the others follow, the sum stays 100) and the
/// presets.
class GenMixEditor extends StatelessWidget {
  const GenMixEditor({super.key, required this.mix, required this.onChanged});
  final GenMix mix;
  final ValueChanged<GenMix> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Color colorOf(GenLevel l) => switch (l) { GenLevel.easy => c.success, GenLevel.medium => c.warning, GenLevel.hard => c.danger };
    final presetNames = [t('أسهل', 'Easier'), t('متوازن', 'Balanced'), t('أصعب', 'Harder')];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (var i = 0; i < GenMix.presets.length; i++) AppChoiceChip(label: presetNames[i], selected: mix == GenMix.presets[i], onTap: () => onChanged(GenMix.presets[i])),
      ]),
      const SizedBox(height: AppSpace.sm),
      ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: SizedBox(
          height: 8,
          child: Row(children: [
            for (final l in GenLevel.values)
              if (mix.of(l) > 0) Expanded(flex: mix.of(l), child: ColoredBox(color: colorOf(l))),
          ]),
        ),
      ),
      for (final l in GenLevel.values)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.xxs),
          child: Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: colorOf(l), shape: BoxShape.circle)),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(genLevelLabel(l), style: appText(13.5, w: FontWeight.w600, c: c.textDark))),
            GenStepper(
                label: genLevelLabel(l),
                value: '${mix.of(l)}%',
                width: 56,
                onMinus: mix.of(l) > 0 ? () => onChanged(mix.set(l, mix.of(l) - 5)) : null,
                onPlus: mix.of(l) < 100 ? () => onChanged(mix.set(l, mix.of(l) + 5)) : null),
          ]),
        ),
    ]);
  }
}

/// Step 4: the questions' language, and under "Advanced" the focus text.
class GenLanguageStep extends StatelessWidget {
  const GenLanguageStep(
      {super.key, required this.lang, required this.onLang, required this.focus, required this.advanced, required this.onAdvanced, this.speed, this.onSpeed});
  final GenLang lang;

  /// Fast / Best quality (D-301); null hides the choice (an older server).
  final GenSpeed? speed;
  final ValueChanged<GenSpeed>? onSpeed;
  final ValueChanged<GenLang> onLang;
  final TextEditingController focus;
  final bool advanced;
  final VoidCallback onAdvanced;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t('لغة الأسئلة', 'Question language'), style: _label(context)),
      const SizedBox(height: AppSpace.xs),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final l in GenLang.values) AppChoiceChip(label: genLangLabel(l), selected: lang == l, onTap: () => onLang(l)),
      ]),
      if (speed != null && onSpeed != null) ...[
        const SizedBox(height: AppSpace.md),
        Text(t('السرعة', 'Speed'), style: _label(context)),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final v in GenSpeed.values)
            AppChoiceChip(
                label: genSpeedLabel(v), icon: v == GenSpeed.fast ? Icons.bolt_rounded : Icons.workspace_premium_outlined, selected: speed == v, onTap: () => onSpeed!(v)),
        ]),
        const SizedBox(height: AppSpace.xxs),
        Text(genSpeedHint(speed!), style: appText(12, c: context.colors.textMedium)),
      ],
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: AppButton.link(label: t('خيارات متقدمة', 'Advanced'), icon: advanced ? Icons.expand_less_rounded : Icons.tune_rounded, onPressed: onAdvanced),
      ),
      if (advanced)
        AppField(controller: focus, label: t('ركّز على (اختياري)', 'Focus on (optional)'), hint: t('مثال: التعاريف فقط، أو موضوع التمثيل الضوئي', 'e.g. definitions only, or photosynthesis')),
    ]);
  }
}

/// One question that is ready, as the progress view lists it.
class GenReadyLine {
  const GenReadyLine(this.type, this.prompt);
  final String type, prompt;
}

/// The ready questions of a job (newest last) for [GenProgressView].
List<GenReadyLine> genReadyLines(GenJob job) =>
    [for (final q in job.readyItems) if ('${q['prompt'] ?? ''}'.trim().isNotEmpty) GenReadyLine('${q['type'] ?? ''}', '${q['prompt']}'.split('\n').last.trim())];

/// Step 5 (D-301): what the job is doing, N / M ready with the time left, the questions as they arrive, and what the
/// teacher can do now. Plain values; the actions are null when they do not apply.
class GenProgressView extends StatelessWidget {
  const GenProgressView({
    super.key,
    required this.progress,
    this.warnings = const [],
    this.status,
    this.ready = const [],
    this.onUseReady,
    this.onStop,
    this.onBackground,
    this.onRetry,
    this.onSettings,
    this.busy = false,
    this.courseLine,
    this.readyBefore = 0,
  });
  final GenProgress progress;

  /// A multi-course exam (D-2463): which course is being written now ("Course 2 of 3 · Name"); null hides the line.
  final String? courseLine;

  /// Questions already written for the earlier courses: the "Add" button hands them over too.
  final int readyBefore;
  final List<GenWarning> warnings;

  /// Null = the first answer has not come yet.
  final GenJobStatus? status;
  final List<GenReadyLine> ready;
  final VoidCallback? onUseReady, onStop, onBackground, onRetry, onSettings;

  /// An action is on its way (the buttons wait).
  final bool busy;

  static const _shown = 4;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final st = status;
    final running = st == null || st == GenJobStatus.queued || st == GenJobStatus.writing;
    final bad = st == GenJobStatus.failed || (st == GenJobStatus.cancelled && progress.readyCount == 0);
    final tone = bad ? c.danger : (st == GenJobStatus.cancelled || st == GenJobStatus.partial ? c.warning : (running ? AppAreaScope.of(context).ink : c.success));
    final readyN = progress.readyCount;
    final useN = readyN + readyBefore;
    final eta = running ? genEtaText(progress.etaSeconds) : null;
    final label = st == null ? genPhaseLabel(progress.phase) : genJobStatusLabel(st);
    final icon = switch (st) {
      GenJobStatus.queued => Icons.schedule_rounded,
      GenJobStatus.done => Icons.check_circle_rounded,
      GenJobStatus.partial => Icons.task_alt_rounded,
      GenJobStatus.cancelled => Icons.pause_circle_outline_rounded,
      GenJobStatus.failed => Icons.error_outline_rounded,
      _ => Icons.auto_awesome_rounded,
    };
    final shown = ready.length > _shown ? ready.sublist(ready.length - _shown) : ready;
    // the phase only while it says more than the status line above (planning, concepts)
    final sub = [
      if (running && st != null && progress.phase != 'writing') genPhaseLabel(progress.phase),
      ?eta,
      if (progress.failed > 0)
        countText(progress.failed,
            ar1: 'تعذّر سؤال واحد',
            ar2: 'تعذّر سؤالان',
            arFew: 'تعذّرت ${progress.failed} أسئلة',
            arMany: 'تعذّر ${progress.failed} سؤالاً',
            en1: '1 could not be written',
            en: '${progress.failed} could not be written'),
    ].join(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(
          color: tone.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: tone.withValues(alpha: 0.25)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (courseLine != null) ...[
            Text(courseLine!, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(12.5, w: FontWeight.w600, c: c.textMedium)),
            const SizedBox(height: AppSpace.xxs),
          ],
          Row(children: [
            Icon(icon, size: 20, color: tone),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Semantics(liveRegion: true, child: Text(label, style: appText(14.5, w: FontWeight.w700, c: c.textDark))),
            ),
          ]),
          const SizedBox(height: AppSpace.sm),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(progress.total > 0 ? '$readyN / ${progress.total}' : '${progress.percent}%', style: appText(30, w: FontWeight.w800, c: tone)),
            const SizedBox(width: AppSpace.xs),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(progress.total > 0 ? t('سؤالاً جاهزاً', 'questions ready') : '', maxLines: 1, overflow: TextOverflow.ellipsis, style: appText(13, c: c.textMedium)),
              ),
            ),
          ]),
          const SizedBox(height: AppSpace.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
                value: running && progress.percent == 0 ? null : progress.percent / 100,
                minHeight: 6,
                color: tone,
                backgroundColor: tone.withValues(alpha: 0.14)),
          ),
          if (sub.isNotEmpty) ...[const SizedBox(height: AppSpace.xs), Text(sub, style: appText(12.5, c: c.textMedium))],
        ]),
      ),
      if (shown.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        Text(t('جاهز حتى الآن', 'Ready so far'), style: _label(context)),
        const SizedBox(height: AppSpace.xxs),
        for (final q in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.xxs),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 2), child: Icon(_typeIcon(q.type), size: 16, color: c.success)),
              const SizedBox(width: AppSpace.xs),
              Expanded(child: Text(q.prompt, maxLines: 2, overflow: TextOverflow.ellipsis, style: appText(13, c: c.textDark))),
            ]),
          ),
        if (ready.length > shown.length)
          Text(teaDigits(t('و${ready.length - shown.length} غيرها', '+${ready.length - shown.length} more')), style: appText(12, c: c.textLight)),
      ],
      for (final w in warnings.take(3)) Padding(padding: const EdgeInsets.only(top: AppSpace.xs), child: TeaBanner(icon: Icons.info_outline_rounded, color: c.warning, text: w.text)),
      if (running && onBackground != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.sm),
          child: Text(
              t('يمكنك مغادرة هذه الصفحة: تستمر الكتابة، وتجد الأسئلة هنا عندما تعود إلى «أنشئ لي».',
                  'You can leave this page: the writing goes on, and the questions wait here when you come back to Generate for me.'),
              style: appText(12, c: c.textLight)),
        ),
      const SizedBox(height: AppSpace.sm),
      Wrap(alignment: WrapAlignment.end, spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (onSettings != null) AppButton.link(label: t('عدّل الإعدادات', 'Change the settings'), onPressed: busy ? null : onSettings),
        if (onBackground != null) AppButton.link(label: t('تابع في الخلفية', 'Keep it running'), onPressed: busy ? null : onBackground),
        if (onStop != null) AppButton.link(label: t('إيقاف', 'Stop'), onPressed: busy ? null : onStop),
        if (onRetry != null) AppPrimaryButton(label: t('حاول مرة أخرى', 'Try again'), icon: Icons.refresh_rounded, onPressed: busy ? null : onRetry),
        if (onUseReady != null && useN > 0)
          AppPrimaryButton(
              label: running
                  ? countText(useN, ar1: 'أضف السؤال الجاهز الآن', ar2: 'أضف السؤالين الجاهزين الآن', arFew: 'أضف $useN أسئلة جاهزة الآن', arMany: 'أضف $useN سؤالاً جاهزاً الآن', en1: 'Add the 1 ready now', en: 'Add the $useN ready now')
                  : countText(useN, ar1: 'أضف السؤال', ar2: 'أضف السؤالين', arFew: 'أضف $useN أسئلة', arMany: 'أضف $useN سؤالاً', en1: 'Add 1 question', en: 'Add $useN questions'),
              icon: Icons.playlist_add_rounded,
              onPressed: busy ? null : onUseReady),
      ]),
    ]);
  }
}

/// Back / Next (or Generate). [onBack] null hides Back.
class GenNavBar extends StatelessWidget {
  const GenNavBar({super.key, required this.primaryLabel, required this.onPrimary, this.onBack, this.primaryIcon});
  final String primaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onBack;
  final IconData? primaryIcon;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      if (onBack != null) ...[AppButton.secondary(label: t('رجوع', 'Back'), onPressed: onBack), AppSpace.gapSm],
      Expanded(child: AppPrimaryButton(label: primaryLabel, icon: primaryIcon, onPressed: onPrimary)),
    ]);
  }
}

// ── the wizard ──────────────────────────────────────────────────────────────────────────────────────────────────

/// The entry: asks the outline route whether the server has generation v2; an older server gets the old sheet.
class ExamGenEntry extends StatefulWidget {
  const ExamGenEntry({super.key, required this.courseId, this.orgId, this.api, this.library, this.pickFile, this.legacyApi, this.avoidPrompts = const [], this.courses = const []});
  final int courseId;
  final int? orgId;

  /// Every course of a multi-course exam (D-2463), the home course first, with its name. Two or more: the wizard
  /// lists the content of each and runs one job per course; fewer: exactly the one-course wizard.
  final List<(int, String)> courses;

  /// The questions already in the exam (D-301: never written again).
  final List<String> avoidPrompts;
  final ExamGenV2Api? api;
  final RagLibraryApi? library;
  final ExamGenApi? legacyApi;
  final Future<(String, Uint8List)?> Function()? pickFile;

  @override
  State<ExamGenEntry> createState() => _ExamGenEntryState();
}

class _ExamGenEntryState extends State<ExamGenEntry> {
  late final ExamGenV2Api _api = widget.api ?? ExamGenV2Api();
  EngineResult? _probe;

  /// A job of this course still being written, or finished and not taken (D-301): the wizard opens on it.
  GenJob? _resume;

  @override
  void initState() {
    super.initState();
    // the outline answers whether the server has v2; the job list (in parallel) whether a job waits for this course
    // several courses: each one's job list, the first job still worth taking is resumed
    final ids = widget.courses.length > 1 ? [for (final c in widget.courses) c.$1] : [widget.courseId];
    Future.wait([_api.outline(widget.courseId), for (final id in ids) _api.list(id)]).then((r) {
      if (!mounted) return;
      setState(() {
        for (var i = 0; i < ids.length && _resume == null; i++) {
          _resume = r[i + 1].ok ? genResumableOf(r[i + 1].map, courseId: ids[i]) : null;
        }
        _probe = r[0];
      });
    });
  }

  void _legacy() => setState(() => _probe = EngineResult.fail(404, null, 'Not Found'));

  @override
  Widget build(BuildContext context) {
    final p = _probe;
    if (p == null) {
      return AppSheetContent(title: t('أسئلة من مستندات المقرر', 'Questions from the course documents'), children: const [
        AppSkeletonBox(height: 18),
        SizedBox(height: AppSpace.sm),
        AppSkeletonBox(height: 48),
      ]);
    }
    if (!genUseWizard(p)) {
      return ExamGenSheet(courseId: widget.courseId, orgId: widget.orgId, api: widget.legacyApi, library: widget.library, pickFile: widget.pickFile);
    }
    return ExamGenWizard(
        courseId: widget.courseId,
        orgId: widget.orgId,
        api: _api,
        library: widget.library,
        pickFile: widget.pickFile,
        onOlderServer: _legacy,
        resume: _resume,
        avoidPrompts: widget.avoidPrompts,
        courses: widget.courses);
  }
}

class ExamGenWizard extends StatefulWidget {
  const ExamGenWizard(
      {super.key, required this.courseId, this.orgId, this.api, this.library, this.pickFile, this.onOlderServer, this.pollEvery, this.resume, this.avoidPrompts = const [], this.courses = const []});
  final int courseId;

  /// See [ExamGenEntry.courses].
  final List<(int, String)> courses;

  /// A job to open on (D-301): the wizard starts on its progress.
  final GenJob? resume;
  final List<String> avoidPrompts;
  final int? orgId;
  final ExamGenV2Api? api;
  final RagLibraryApi? library;
  final Future<(String, Uint8List)?> Function()? pickFile;

  /// The server turned out to lack generation v2 (a bare 404 / 405): the entry shows the old sheet.
  final VoidCallback? onOlderServer;

  /// Test seam: how often the job is fetched.
  final Duration? pollEvery;

  @override
  State<ExamGenWizard> createState() => _ExamGenWizardState();
}

class _ExamGenWizardState extends State<ExamGenWizard> {
  late final ExamGenV2Api _api = widget.api ?? ExamGenV2Api();
  late final RagLibraryApi _lib = widget.library ?? RagLibraryApi();

  GenWizardStep _step = GenWizardStep.sources;
  bool _loading = true, _outlineLoading = false;
  List<RagDocument> _docs = const [];
  List<GenMaterial> _materials = const [];
  final Set<int> _useDocs = {};
  final Set<int> _busyMaterials = {};
  GenOutline _outline = GenOutline.empty;
  final Set<int> _sections = {};
  final Map<int, TextEditingController> _excludes = {};
  final List<GenTypeRow> _rows = defaultGenRows();
  GenMix _mix = GenMix.balanced;
  GenLang _lang = GenLang.auto;
  final _focus = TextEditingController();
  bool _advanced = false, _seeded = false;
  GenProgress _progress = const GenProgress();
  List<GenWarning> _warnings = const [];
  String? _picked, _err;
  EventOrPoll? _poll;
  GenSpeed _speed = GenSpeed.fast;
  final _topic = TextEditingController();
  bool _topicMode = false;

  /// The job being followed (D-301); [_watchToken] ends a wait the wizard no longer needs.
  GenJob? _job;
  int _watchToken = 0;
  bool _acting = false;

  /// A job of ANOTHER course blocks this one (409 exam_gen_busy): the banner offers to stop it.
  int? _otherJob;

  // ── several courses (D-2463) ──
  /// Each course's own materials (one course: only [widget.courseId]).
  final Map<int, List<GenMaterial>> _materialsOf = {};

  /// The jobs still to start, one per course with picked content (one run per person, so one after another); the
  /// course being written now and where it stands; the jobs done with their ready questions, handed over together.
  final List<_GenRun> _runs = [];
  _GenRun? _run;
  int _runAt = 0, _runCount = 0;
  final List<(GenJob, List<(int, QuickQuestion)>)> _taken = [];

  bool get _multi => widget.courses.length > 1;
  List<int> get _courseIds => _multi ? [for (final c in widget.courses) c.$1] : [widget.courseId];
  String _courseName(int id) => widget.courses.where((c) => c.$1 == id).map((c) => c.$2).firstOrNull ?? '#$id';

  /// The course whose job is being written now (the home course with one course, or on a resumed job).
  int get _jobCourse => _run?.courseId ?? _job?.courseId ?? widget.courseId;

  int get _takenCount => _taken.fold(0, (n, x) => n + x.$2.length);

  @override
  void initState() {
    super.initState();
    _load();
    final r = widget.resume;
    if (r != null) {
      _step = GenWizardStep.generate;
      _job = r;
      _progress = r.progress;
      _warnings = r.warnings;
      unawaited(_watch(r.id));
    }
  }

  @override
  void dispose() {
    _watchToken++;
    _poll?.dispose();
    _topic.dispose();
    _focus.dispose();
    for (final c in _excludes.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<RagDocument> get _mine => _docs.where((d) => d.scope == 'course' && _courseIds.contains(d.courseId) && !d.archived).toList();

  Future<void> _load() async {
    final got = <(int, EngineResult, EngineResult)>[];
    for (final id in _courseIds) {
      final r = await _lib.list(courseId: id);
      final m = await _api.materials(id);
      got.add((id, r, m));
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      final docs = <RagDocument>[];
      for (final (id, r, m) in got) {
        if (!r.ok) {
          _err = r.unavailable ? t('هذي الميزة تحتاج تحديث للسيرفر', 'This feature needs a server update') : examGenCodeText(r.code, r.message);
        } else {
          docs.addAll(RagLibrary.fromJson(asMap(r.map)).items.where((d) => !docs.any((x) => x.id == d.id)));
        }
        if (m.ok) _materialsOf[id] = genMaterialsOf(m.map);
      }
      if (got.every((x) => x.$2.ok) || docs.isNotEmpty) _docs = docs;
      _materials = [for (final id in _courseIds) ...?_materialsOf[id]];
      final ready = _mine.where((d) => d.status == 'ready').map((d) => d.id);
      if (!_seeded) {
        _useDocs.addAll(ready);
        _seeded = ready.isNotEmpty;
      } else {
        // a document that just became ready is ticked for the person who waited for it
        _useDocs.addAll(ready.where((id) => _justReady.contains(id)));
      }
      _justReady
        ..clear()
        ..addAll(_mine.where((d) => d.busy).map((d) => d.id));
    });
    final busy = _mine.any((d) => d.busy) || _busyMaterials.isNotEmpty;
    if (busy) {
      (_poll ??= EventOrPoll(
              match: (e) => e.kind == 'rag_ingest' || e.kind == 'ingest',
              every: const Duration(seconds: 4),
              fallbackEvery: const Duration(seconds: 16),
              poll: _load))
          .start();
    } else {
      _poll?.stop();
    }
    _busyMaterials.removeWhere((id) => _materials.any((x) => x.id == id && x.used));
  }

  final Set<int> _justReady = {};

  Future<(String, Uint8List)?> _pick() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: ragUploadExtensions);
    if (f == null) return null;
    return (f.name, await f.readAsBytes());
  }

  /// [into]: the course the file goes to (several courses); the home course otherwise.
  Future<void> _upload([int? into]) async {
    final course = into ?? widget.courseId;
    final got = await (widget.pickFile ?? _pick)();
    if (got == null || !mounted) return;
    final d = RagUploadDraft(title: ragTitleOf(got.$1), scope: 'course', fileName: got.$1, fileBytes: got.$2, onConflict: RagConflictMode.keep);
    final bad = d.validate(fixedCourseId: course);
    if (bad != null) return setState(() => _err = examGenCodeText(bad, bad));
    setState(() {
      _picked = got.$1;
      _err = null;
    });
    final r = await _lib.upload(d, courseId: course);
    if (!mounted) return;
    if (!r.ok) return setState(() => _err = ragResultText(r));
    _load();
  }

  Future<void> _useMaterial(GenMaterial m) async {
    setState(() {
      _busyMaterials.add(m.id);
      _err = null;
    });
    final course = _courseIds.firstWhere((id) => (_materialsOf[id] ?? const []).any((x) => x.id == m.id), orElse: () => widget.courseId);
    final r = await _api.fromMaterial(course, m.id, orgId: widget.orgId);
    if (!mounted) return;
    if (!r.ok) {
      return setState(() {
        _busyMaterials.remove(m.id);
        _err = r.unavailable ? t('هذي الميزة تحتاج تحديث للسيرفر', 'This feature needs a server update') : genV2CodeText(r.code, examGenCodeText(r.code, r.message));
      });
    }
    _load();
  }

  /// The course a document belongs to (the home course when it is not known).
  int _courseOfDoc(int id) => _docs.where((d) => d.id == id).map((d) => d.courseId).whereType<int>().firstOrNull ?? widget.courseId;

  Future<void> _toChapters() async {
    setState(() {
      _err = null;
      _outlineLoading = true;
      _step = GenWizardStep.chapters;
    });
    // one outline per course with picked documents (the route is per course), merged in the courses' order
    final byCourse = <int, List<int>>{};
    if (_multi) {
      for (final id in _useDocs) {
        byCourse.putIfAbsent(_courseOfDoc(id), () => []).add(id);
      }
    } else {
      byCourse[widget.courseId] = _useDocs.toList();
    }
    final order = [for (final id in _courseIds) if (byCourse.containsKey(id)) id];
    final answers = await Future.wait([for (final id in order) _api.outline(id, documentIds: byCourse[id]!)]);
    if (!mounted) return;
    if (answers.any((r) => r.unavailable)) return widget.onOlderServer?.call();
    final bad = answers.where((r) => !r.ok).firstOrNull;
    setState(() {
      _outlineLoading = false;
      if (bad != null) {
        _err = genV2CodeText(bad.code, examGenCodeText(bad.code, bad.message));
        _outline = GenOutline.empty;
        return;
      }
      final before = _outline.allSections.map((s) => s.id).toSet();
      _outline = GenOutline([for (final r in answers) ...GenOutline.fromJson(r.map).documents]);
      // new sections are ticked; what the person unticked before stays unticked
      final ids = _outline.allSections.map((s) => s.id).toSet();
      _sections
        ..removeWhere((id) => !ids.contains(id))
        ..addAll(ids.where((id) => !before.contains(id)));
      for (final d in _outline.documents) {
        _excludes.putIfAbsent(d.id, TextEditingController.new);
      }
    });
  }

  Map<int, List<List<int>>> get _excludeRanges => {
        for (final e in _excludes.entries)
          if (_outline.documents.any((d) => d.id == e.key)) e.key: parseExcludeRanges(e.value.text).ranges,
      };

  String? get _problem => genV2Problem(
      sectionIds: _topicMode ? const [] : _sections.toList(),
      rows: _rows,
      mix: _mix,
      topic: _topicMode ? _topic.text : '',
      excludeTexts: _topicMode ? const [] : [for (final e in _excludes.entries) if (_outline.documents.any((d) => d.id == e.key)) e.value.text]);

  void _useTopic() => setState(() {
        _topicMode = true;
        _err = null;
        _step = GenWizardStep.questions;
      });

  void _next() {
    switch (_step) {
      case GenWizardStep.sources:
        return unawaited(_toChapters());
      case GenWizardStep.chapters:
        if (_sections.isEmpty || _excludes.values.any((c) => parseExcludeRanges(c.text).bad)) return;
        return setState(() {
          _err = null;
          _step = GenWizardStep.questions;
        });
      case GenWizardStep.questions:
        if (genTotalQuestions(_rows) < 1 || genTotalQuestions(_rows) > genV2MaxTotal) return;
        return setState(() {
          _err = null;
          _step = GenWizardStep.language;
        });
      case GenWizardStep.language:
        return unawaited(_generate());
      case GenWizardStep.generate:
        return;
    }
  }

  void _back() => setState(() {
        _err = null;
        // topic-only skips the chapters both ways
        if (_topicMode && _step == GenWizardStep.questions) {
          _topicMode = false;
          _step = GenWizardStep.sources;
          return;
        }
        _step = GenWizardStep.values[(_step.index - 1).clamp(0, GenWizardStep.values.length - 1)];
      });

  /// The jobs to run. One course (or a topic): one job, as before. Several courses (D-2463): one per course with
  /// ticked chapters, each with its own documents, and the question counts shared out so the total stays the asked one.
  List<_GenRun> _plan() {
    if (!_multi || _topicMode) {
      return [
        _GenRun(widget.courseId,
            documentIds: _topicMode ? const [] : _outline.documents.map((d) => d.id).toList(),
            sectionIds: _topicMode ? const [] : _sections.toList(),
            excludePages: _topicMode ? const {} : _excludeRanges,
            rows: _rows)
      ];
    }
    final excl = _excludeRanges;
    final per = <(int, List<int>, List<int>)>[];
    for (final cid in _courseIds) {
      final docs = [for (final d in _outline.documents) if (_courseOfDoc(d.id) == cid) d];
      final secs = [for (final d in docs) for (final s in d.sections) if (_sections.contains(s.id)) s.id];
      if (secs.isNotEmpty) per.add((cid, [for (final d in docs) d.id], secs));
    }
    return [
      for (var i = 0; i < per.length; i++)
        if (genTotalQuestions(genSplitRows(_rows, per.length, i)) > 0)
          _GenRun(per[i].$1,
              documentIds: per[i].$2,
              sectionIds: per[i].$3,
              excludePages: {for (final e in excl.entries) if (per[i].$2.contains(e.key)) e.key: e.value},
              rows: genSplitRows(_rows, per.length, i))
    ];
  }

  Future<void> _generate() async {
    final bad = _problem;
    if (bad != null) return setState(() => _err = genV2CodeText(bad, bad));
    final plan = _plan();
    if (plan.isEmpty) return setState(() => _err = genV2CodeText('no_sections', 'no_sections'));
    _runs
      ..clear()
      ..addAll(plan);
    _taken.clear();
    _runCount = plan.length;
    _runAt = 0;
    return _startNext();
  }

  /// Starts the next course's job (the only one with one course).
  Future<void> _startNext() async {
    final run = _runs.removeAt(0);
    _runAt++;
    setState(() {
      _run = run;
      _step = GenWizardStep.generate;
      _err = null;
      _otherJob = null;
      _job = null;
      _progress = const GenProgress();
      _warnings = const [];
    });
    final body = examGenV2Body(
        courseId: run.courseId,
        orgId: widget.orgId,
        documentIds: run.documentIds,
        sectionIds: run.sectionIds,
        excludePages: run.excludePages,
        rows: run.rows,
        mix: _mix,
        lang: _lang.name,
        focus: _focus.text,
        speed: _speed,
        // the questions of the courses written before are not written again either
        avoidPrompts: _taken.isEmpty ? widget.avoidPrompts : [...widget.avoidPrompts, for (final x in _taken) for (final (_, q) in x.$2) q.prompt],
        topic: _topicMode ? _topic.text : '');
    final r = await _api.create(body);
    if (!mounted) return;
    if (r.unavailable) return widget.onOlderServer?.call();
    if (!r.ok) {
      final other = r.detail['job_id'];
      final course = r.detail['course_id'];
      // one run per person: this course's own run is simply followed; another course's can be stopped from here
      if (r.code == 'exam_gen_busy' && other is num && course is num && course.toInt() == run.courseId) return _watch(other.toInt());
      final text = genV2CodeText(r.code, examGenCodeText(r.code, r.message));
      // a later course failed to start: the questions written for the earlier ones are not lost
      if (_taken.isNotEmpty) {
        appToast(t('${_courseName(run.courseId)}: $text', '${_courseName(run.courseId)}: $text'));
        return _runs.isNotEmpty ? _startNext() : _handOver();
      }
      if (r.code == 'exam_gen_busy' && other is num) {
        return setState(() {
          _step = GenWizardStep.language;
          _otherJob = other.toInt();
          _err = text;
        });
      }
      setState(() {
        _step = GenWizardStep.language;
        _err = text;
      });
      if (r.code == 'no_course_documents') _load();
      return;
    }
    final first = GenJob.fromJson(asMap(r.map));
    setState(() {
      _job = first;
      _progress = first.progress;
    });
    return _watch(first.id);
  }

  /// Follows job [id] until it is done (or the wizard stops caring): live progress, then the questions to the builder.
  Future<void> _watch(int id) async {
    final token = ++_watchToken;
    final done = await _api.waitFor(id,
        every: widget.pollEvery ?? const Duration(milliseconds: 1500),
        cancelled: () => !mounted || token != _watchToken,
        onJob: (j) {
          if (mounted && token == _watchToken) {
            setState(() {
              _job = j;
              _progress = j.progress;
              _warnings = j.warnings;
            });
          }
        });
    if (!mounted || token != _watchToken) return;
    if (!done.ok) {
      // the job goes on on the server; only this wait failed (network): say so, and let the person look again
      return setState(() => _err = examGenCodeText(done.code, done.message));
    }
    final job = GenJob.fromJson(asMap(done.map));
    setState(() => _job = job);
    if (!job.done || job.cancelled) return;
    final items = genItemsOf(job.questions);
    // the failed state stays on screen with its actions, unless other courses still run or already wrote questions
    if (items.isEmpty && _runs.isEmpty && _taken.isEmpty) return;
    _finish(job, items);
  }

  /// [job] is over: its questions join the batch; the next course starts, or the whole batch goes to the builder.
  void _finish(GenJob job, List<(int, QuickQuestion)> items) {
    if (items.isNotEmpty) _taken.add((job, items));
    if (_runs.isNotEmpty) {
      unawaited(_startNext());
      return;
    }
    _handOver();
  }

  /// Every job's ready questions, merged in the courses' order, to the builder (each item keeps its own job).
  void _handOver() {
    if (_taken.isEmpty) return;
    for (final (j, _) in _taken) {
      unawaited(_api.claim(j.id));
    }
    final all = [for (final x in _taken) ...x.$2];
    final left = _taken.fold(0, (n, x) => n + x.$1.questions.length - x.$2.length);
    appToast(left > 0
        ? t('${questionsReadyText(all.length)}، وتعذّر كتابة $left', '${questionsReadyText(all.length)}, $left could not be written')
        : questionsReadyText(all.length));
    final notice = [for (final x in _taken) for (final w in x.$1.warnings) if (w.code == 'rules_writer' || w.code == 'topic_only') w.text];
    Navigator.pop(
        context,
        ExamGenResult(_taken.first.$1.id, all,
            notice: notice.isEmpty ? '' : notice.first, itemDrafts: [for (final x in _taken) for (final _ in x.$2) x.$1.id]));
  }

  /// "Add the N ready now": the rest is stopped (and the courses not started yet are skipped), the ready questions go
  /// to the builder.
  Future<void> _useReady() async {
    final job = _job;
    if (job == null) return;
    setState(() => _acting = true);
    _watchToken++;
    final r = job.active ? await _api.cancel(job.id) : await _api.get(job.id);
    if (!mounted) return;
    final latest = r.ok ? GenJob.fromJson(asMap(r.map)) : job;
    final items = genItemsOf(latest.questions);
    setState(() => _acting = false);
    if (items.isEmpty && _taken.isEmpty) return setState(() => _err = t('ما فيه أسئلة جاهزة للحين', 'No question is ready yet'));
    _runs.clear();
    _finish(latest, items);
  }

  Future<void> _stop() async {
    final job = _job;
    if (job == null) return;
    setState(() => _acting = true);
    final r = await _api.cancel(job.id);
    if (!mounted) return;
    setState(() {
      _acting = false;
      if (r.ok) {
        _watchToken++;
        _runs.clear();
        _job = GenJob.fromJson(asMap(r.map));
        _progress = _job!.progress;
      } else if (r.code != 'draft_not_running') {
        _err = genV2CodeText(r.code, examGenCodeText(r.code, r.message));
      }
    });
  }

  /// Another course's run blocks this one: stop it, then try again.
  Future<void> _stopOther() async {
    final id = _otherJob;
    if (id == null) return;
    setState(() => _acting = true);
    await _api.cancel(id);
    if (!mounted) return;
    setState(() {
      _acting = false;
      _otherJob = null;
    });
    unawaited(_generate());
  }

  void _keepRunning() {
    _watchToken++;
    appToast(t('نتابع كتابة الأسئلة. افتح «أنشئ لي» في هذا المقرر لاحقاً لتضيفها.', 'We keep writing the questions. Open Generate for me in this course later to add them.'));
    Navigator.pop(context);
  }

  void _toSettings() => setState(() {
        _watchToken++;
        _job = null;
        _err = null;
        _runs.clear();
        _taken.clear();
        _run = null;
        _step = GenWizardStep.language;
      });

  bool get _canNext => switch (_step) {
        GenWizardStep.sources => _useDocs.isNotEmpty && !_loading,
        GenWizardStep.chapters => !_outlineLoading && _sections.isNotEmpty && !_excludes.values.any((c) => parseExcludeRanges(c.text).bad),
        GenWizardStep.questions => genTotalQuestions(_rows) >= 1 && genTotalQuestions(_rows) <= genV2MaxTotal,
        GenWizardStep.language => true,
        GenWizardStep.generate => false,
      };

  String get _primaryLabel => switch (_step) {
        GenWizardStep.language => t('أنشئ ${questionsText(genTotalQuestions(_rows))}', 'Generate ${questionsText(genTotalQuestions(_rows))}'),
        _ => t('التالي', 'Next'),
      };

  Widget _body() {
    switch (_step) {
      case GenWizardStep.sources:
        final mine = _mine;
        return GenSourcesStep(
          topic: _topic,
          onUseTopic: _useTopic,
          loading: _loading,
          documents: [
            for (final d in mine)
              GenSourceRow(id: d.id, title: d.displayTitle, state: d.status == 'ready' ? 'ready' : (d.busy ? 'processing' : 'failed'), selected: _useDocs.contains(d.id))
          ],
          materials: _materials,
          busyMaterials: _busyMaterials,
          picked: _picked,
          warning: mine.map(ragOcrWarning).whereType<String>().firstOrNull,
          onToggle: (id) => setState(() => _useDocs.contains(id) ? _useDocs.remove(id) : _useDocs.add(id)),
          onUseMaterial: _useMaterial,
          onUpload: _upload,
          groups: !_multi
              ? const []
              : [
                  for (final (id, name) in widget.courses)
                    GenSourceGroup(courseId: id, name: name, materials: _materialsOf[id] ?? const [], documents: [
                      for (final d in mine)
                        if (d.courseId == id)
                          GenSourceRow(id: d.id, title: d.displayTitle, state: d.status == 'ready' ? 'ready' : (d.busy ? 'processing' : 'failed'), selected: _useDocs.contains(d.id))
                    ])
                ],
          onUploadTo: _multi ? (id) => _upload(id) : null,
          onAll: _multi ? () => setState(() => _useDocs.addAll(mine.where((d) => d.status == 'ready').map((d) => d.id))) : null,
        );
      case GenWizardStep.chapters:
        return GenChaptersStep(
          loading: _outlineLoading,
          outline: _outline,
          selected: _sections,
          excludes: _excludes,
          onToggle: (id) => setState(() => _sections.contains(id) ? _sections.remove(id) : _sections.add(id)),
          onAll: () => setState(() => _sections.addAll(_outline.allSections.map((s) => s.id))),
          onNone: () => setState(_sections.clear),
          onExcludeChanged: () => setState(() {}),
        );
      case GenWizardStep.questions:
        return GenQuestionsStep(
          rows: _rows,
          mix: _mix,
          onToggle: (i, on) => setState(() => _rows[i].enabled = on),
          onCount: (i, v) => setState(() => _rows[i].count = v.clamp(1, genV2MaxPerType)),
          onPoints: (i, v) => setState(() => _rows[i].points = double.parse(v.clamp(genV2MinPoints, genV2MaxPoints).toStringAsFixed(2))),
          onMix: (m) => setState(() => _mix = m),
        );
      case GenWizardStep.language:
        return GenLanguageStep(
            lang: _lang,
            onLang: (v) => setState(() => _lang = v),
            focus: _focus,
            advanced: _advanced,
            onAdvanced: () => setState(() => _advanced = !_advanced),
            speed: _speed,
            onSpeed: (v) => setState(() => _speed = v));
      case GenWizardStep.generate:
        final job = _job;
        final st = job?.status;
        final running = job == null || job.active;
        final stopped = st == GenJobStatus.cancelled || st == GenJobStatus.failed;
        return GenProgressView(
          progress: _progress,
          warnings: _warnings,
          status: st,
          ready: job == null ? const [] : genReadyLines(job),
          busy: _acting,
          onUseReady: job == null ? null : _useReady,
          onStop: job != null && running ? _stop : null,
          onBackground: job != null && running && _runs.isEmpty && _taken.isEmpty ? _keepRunning : null,
          onRetry: stopped && _progress.readyCount == 0 && _taken.isEmpty ? _generate : null,
          onSettings: stopped ? _toSettings : null,
          readyBefore: _takenCount,
          courseLine: !_multi
              ? null
              : (_runCount > 1 && _run != null
                  ? t('المقرر $_runAt من $_runCount · ${_courseName(_jobCourse)}', 'Course $_runAt of $_runCount · ${_courseName(_jobCourse)}')
                  : _courseName(_jobCourse)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final generating = _step == GenWizardStep.generate;
    return AppSheetContent(
      icon: Icons.auto_awesome_rounded,
      title: t('أسئلة من مستندات المقرر', 'Questions from the course documents'),
      footer: generating
          ? null
          : GenNavBar(
              primaryLabel: _primaryLabel,
              primaryIcon: _step == GenWizardStep.language ? Icons.auto_awesome_rounded : null,
              onPrimary: _canNext ? _next : null,
              onBack: _step == GenWizardStep.sources ? null : _back,
            ),
      children: [
        GenStepHeader(step: _step),
        const SizedBox(height: AppSpace.md),
        _body(),
        if (_err != null) Padding(padding: const EdgeInsets.only(top: AppSpace.sm), child: TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: _err!)),
        if (_otherJob != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton.link(label: t('أوقف الأخرى وابدأ هنا', 'Stop the other one and start here'), onPressed: _acting ? null : _stopOther),
          ),
      ],
    );
  }
}

/// One course's job of a multi-course exam (D-2463): what it is written from and how many of each type.
class _GenRun {
  const _GenRun(this.courseId, {required this.documentIds, required this.sectionIds, required this.excludePages, required this.rows});
  final int courseId;
  final List<int> documentIds, sectionIds;
  final Map<int, List<List<int>>> excludePages;
  final List<GenTypeRow> rows;
}

/// Job [i]'s share of [rows] when [n] courses share the questions (D-2463): every type's count split evenly, the
/// remainder going round the jobs type by type; a type left with none is off for that job.
List<GenTypeRow> genSplitRows(List<GenTypeRow> rows, int n, int i) {
  if (n <= 1) return rows;
  return [
    for (var k = 0; k < rows.length; k++) _shareOf(rows[k], n, ((i - k) % n + n) % n),
  ];
}

GenTypeRow _shareOf(GenTypeRow r, int n, int slot) {
  final c = r.effectiveCount ~/ n + (slot < r.effectiveCount % n ? 1 : 0);
  return GenTypeRow(r.type, enabled: c > 0, count: c > 0 ? c : r.count, points: r.points);
}
