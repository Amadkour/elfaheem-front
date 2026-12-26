// features/teacher/exam/teacher_exam_hub_screen.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_time_picker.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredBubbleHome, deferredExamsHome;
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/exams/legacy/exam_model.dart';
import 'package:flutter_education_app/features/exams/legacy/teacher/exam_files.dart';
import 'package:flutter_education_app/features/exams/legacy/teacher/teacher_exam_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/teacher/component/number_pair.dart';
import 'package:flutter_education_app/design/app_notice.dart';
import 'package:flutter_education_app/features/exams/exam_review_screen.dart' show EngineReviewSection;
import 'package:flutter_education_app/features/exams/exam_authoring.dart' show ExamAuthoringApi;
import 'package:flutter_education_app/features/exams/exam_quick_screen.dart' show openQuickExam;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_chip.dart';
import 'package:flutter_education_app/design/master_detail/entity_panel_controller.dart';
import 'package:flutter_education_app/design/master_detail/master_detail_scaffold.dart';
import '../../hub/tea_sections.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_overlays.dart' show showAppDialog;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart';

class TeacherExamHubScreen extends StatelessWidget {
  final int courseId;
  final String courseTitle;

  /// When set, the "new exam" sheet pre-selects this session.
  final int? initialSessionId;

  /// When true, the CLASSIC "new exam" sheet (live quiz in the room, legacy Excel) opens automatically as soon as the
  /// hub appears (the session menu's "Classic exam" link, and its fallback when the Exam Engine is unavailable).
  final bool openCreateOnStart;

  const TeacherExamHubScreen({
    super.key,
    required this.courseId,
    required this.courseTitle,
    this.initialSessionId,
    this.openCreateOnStart = false,
    this.orgId,
  });

  /// The course's organization when the caller knows it (the engine's exam list is asked under it at once).
  final int? orgId;

  @override
  Widget build(BuildContext context) {
    ExamAuthoringApi.knowScope(courseId, orgId);
    return _build(context);
  }

  Widget _build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => TeacherExamProvider(courseId: courseId)..loadExams(),
    child: _HubView(
      orgId: orgId,
      courseTitle: courseTitle,
      initialSessionId: initialSessionId,
      openCreateOnStart: openCreateOnStart,
    ),
  );
}

// ══════════════════════════════════════════════════════════════════════════════
// Hub view
// ══════════════════════════════════════════════════════════════════════════════

class _HubView extends StatelessWidget {
  final String courseTitle;
  final int? initialSessionId;
  final bool openCreateOnStart;
  final int? orgId;

  const _HubView({
    required this.courseTitle,
    this.initialSessionId,
    this.openCreateOnStart = false,
    this.orgId,
  });

  @override
  Widget build(BuildContext context) => T2Scope(child: _HubViewPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _HubViewPage extends StatefulWidget {
  const _HubViewPage(this.page);
  final _HubView page;

  @override
  State<_HubViewPage> createState() => _HubViewState();
}

class _HubViewState extends State<_HubViewPage> {
  List<Map<String, dynamic>> _engineExams = const [];      // the Exam Engine section's exams (counted in the header)
  bool? _engineOk;                                          // the engine answered for this course (null = not asked yet)
  // A result's student chip opens the student in the shared panel (D-290); the card itself still opens the answers.
  final _panel = EntityPanelController(rowKind: EntityKind.student);

  @override
  void initState() {
    super.initState();
    if (widget.page.openCreateOnStart) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showCreateSheet(context);      // the classic sheet: the session menu's "Classic exam" link and its fallback
      });
    }
  }

  @override
  void dispose() {
    _panel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<TeacherExamProvider>();
    // the Exam Engine's exams of the course count too (the section above the legacy list reports them)
    final published = prov.exams.where((e) => e.isPublished).length + _engineExams.where((e) => e['status'] == 'published').length;
    final third = examHubThirdStat(prov.exams, _engineExams);
    final ar = AppConfig.lang == 'ar';
    return T2Scope(
      child: BasePage(
        key: const ValueKey('teacher_exams_hub'),
        appBar: AppHeader(title: 'exam_hub_title'.tr, actions: [
          // correct bubble sheets, any sheet, a whole class (D-340)
          ParentComponent(
            featureKey: 'exam.bubble',
            child: IconButton(
              key: const ValueKey('exam_hub.bubble'),
              icon: const Icon(Icons.grading_rounded),
              tooltip: ar ? 'تصحيح أوراق التظليل' : 'Correct bubble sheets',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => deferredBubbleHome(courseId: prov.courseId, courseTitle: widget.page.courseTitle, orgId: widget.page.orgId))),
            ),
          ),
          // every exam across the courses (D-300)
          ParentComponent(
            featureKey: 'exam.all_exams',
            child: IconButton(
              key: const ValueKey('exam_hub.all_exams'),
              icon: const Icon(Icons.fact_check_rounded),
              tooltip: ar ? 'كل الاختبارات' : 'All exams',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => deferredExamsHome())),
            ),
          ),
        ]),
        child: MasterDetailScaffold(
          controller: _panel,
          rootLabel: 'tab_student_results'.tr,
          list: T2HeroScroll(
            key: const ValueKey('teacher_exams_tab_scroll'),
            hero: TeaHero(
              kicker: 'exam_hub_title'.tr,
              title: widget.page.courseTitle,
              primary: AppButton.onHero(key: const ValueKey('teacher_exam_float'), label: 'new_exam'.tr, icon: Icons.add_rounded, onPressed: _newExam),
              stats: [
                (value: appNumber(prov.exams.length + _engineExams.length), label: 'tab_exams'.tr),
                (value: appNumber(published), label: 'exam_published_badge'.tr),
                (value: teaDigits(third.value), label: third.label),
              ],
              tail: AppTabs(
                onHero: true,
                narrow: true,
                index: prov.tab,
                onChanged: prov.setTab,
                items: [
                  AppTabItem('tab_exams'.tr, icon: Icons.quiz_rounded),
                  AppTabItem('tab_student_results'.tr, icon: Icons.bar_chart_rounded),
                ],
              ),
            ),
            children: prov.tab == 0 ? _examsTab(prov) : _resultsTab(prov),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Tab 1 — Exams list
  // ══════════════════════════════════════════════════════════════════════════

  // Exam Engine exams (Phase 6 review) sit above the legacy list; the section hides itself when there are none.
  List<Widget> _examsTab(TeacherExamProvider prov) => [
        EngineReviewSection(
          courseId: prov.courseId,
          showCreate: false, // ONE entry: the "New exam" button (D-197)
          onAvailable: (ok) {
            if (ok) _engineOk = true; // a failure is asked again on the tap (it may have been the network)
          },
          onItems: (items) {
            if (mounted) setState(() => _engineExams = items);
          },
        ),
        ?_legacyExams(prov),
      ];

  Widget? _legacyExams(TeacherExamProvider prov) {
    if (prov.loadingExams) return const AppCard(child: SizedBox(height: 260, child: AppListSkeleton(withAvatar: false, items: 3)));
    if (prov.examsError != null && prov.exams.isEmpty) return AppCard(child: _ErrorView(message: prov.examsError, onRetry: prov.loadExams));
    if (prov.exams.isEmpty) {
      if (_engineExams.isNotEmpty) return null; // the engine section above lists them
      return AppCard(child: AppEmpty(icon: Icons.quiz_outlined, title: 'no_exams_yet'.tr, message: 'no_exams_empty_hint'.tr));
    }
    return LayoutBuilder(builder: (_, box) {
      final gap = teaGap(context);
      final w = box.maxWidth > 720 ? (box.maxWidth - gap) / 2 : box.maxWidth;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final e in prov.exams) SizedBox(width: w, child: _examCard(prov, e))]);
    });
  }

  Widget _examCard(TeacherExamProvider prov, ExamModel exam) => _ExamCard(
    key: ValueKey(exam.id),
    exam: exam,
    sessionName: prov.sessionNameFor(exam),
    onPickSession: () => _showSessionPicker(prov, exam),
    onToggle: () => _toggle(prov, exam),
    onResults: () => prov.loadResults(exam),
    onDelete: () => _confirmDelete(prov, exam.id),
    onManageQuestions: () => _showQuestionsSheet(context, prov, exam),
    onEditRules: () => _showRulesSheet(prov, exam),
    onExport: (kind) => _exportFlow(context, prov, exam, kind),
  );

  // ══════════════════════════════════════════════════════════════════════════
  // Tab 2 — Results
  // ══════════════════════════════════════════════════════════════════════════

  List<Widget> _resultsTab(TeacherExamProvider prov) {
    final exam = prov.selectedExam;
    if (exam == null) return [AppCard(child: AppEmpty(icon: Icons.bar_chart_rounded, title: 'select_exam_to_view_results'.tr))];
    if (prov.loadingResults) return const [AppCard(child: SizedBox(height: 320, child: AppListSkeleton(withAvatar: false)))];
    if (prov.resultsError != null) return [AppCard(child: _ErrorView(message: prov.resultsError, onRetry: () => prov.loadResults(exam)))];
    return [
      AppCard(
        title: exam.name,
        action: PopupMenuButton<String>(
          tooltip: 'menu_export'.tr,
          icon: TeaRound.face(context, Icons.file_download_outlined),
          onSelected: (kind) => _exportFlow(context, prov, exam, kind),
          itemBuilder: (_) => [
            _menuItem('marks', Icons.grading_rounded, 'menu_export_marks'.tr),
            _menuItem('answers', Icons.fact_check_outlined, 'menu_export_answers'.tr),
            _menuItem('all', Icons.table_view_rounded, 'menu_export_all'.tr),
          ],
        ),
        child: LayoutBuilder(builder: (context, box) {
          final figures = [
            (value: '${prov.results.length}', label: 'stat_enrolled'.tr),
            (value: '${prov.attendedCount}', label: 'stat_attended'.tr),
            (value: '${prov.attemptedCount}', label: 'stat_answered'.tr),
            (value: '${prov.passedCount}', label: 'stat_passed'.tr),
            (value: '${prov.avgScore.toStringAsFixed(0)}%', label: 'stat_average'.tr),
          ];
          final cols = box.maxWidth > 620 ? figures.length : 3;
          final w = (box.maxWidth - AppSpace.xs * (cols - 1)) / cols;
          return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
            for (final x in figures) SizedBox(width: w, child: TeaFigure(value: teaDigits(x.value), label: x.label)),
          ]);
        }),
      ),
      AppCard(
        title: 'tab_student_results'.tr,
        child: prov.results.isEmpty
            ? AppEmpty(icon: Icons.people_outline_rounded, title: 'no_results_yet'.tr)
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                for (final r in prov.results) _ResultTile(result: r, last: r == prov.results.last, onViewAnswers: () => _showAnswers(r, exam)),
              ]),
      ),
    ];
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Actions
  // ══════════════════════════════════════════════════════════════════════════

  Future<void> _toggle(TeacherExamProvider prov, ExamModel exam) async {
    final err = await prov.togglePublish(exam);
    if (!context.mounted) return;
    _snack(
      err ??
          (exam.isPublished
              ? 'exam_published_snack'.tr
              : 'exam_unpublished_snack'.tr),
      err != null
          ? context.colors.danger
          : (exam.isPublished ? context.colors.success : context.colors.warning),
    );
  }

  Future<void> _confirmDelete(TeacherExamProvider prov, int examId) async {
    final ok = await appConfirm(context, danger: true, confirmLabel: 'btn_delete'.tr, message: 'delete_exam_confirm_body'.tr);
    if (ok && context.mounted) {
      final deleted = await prov.deleteExam(examId);
      if (context.mounted) {
        _snack(
          deleted ? 'exam_deleted_snack'.tr : 'exam_delete_failed_snack'.tr,
          deleted ? context.colors.success : context.colors.danger,
        );
      }
    }
  }

  /// ONE "New exam" entry (D-197): the quick builder; the legacy sheet (live quiz in the room, legacy Excel) opens from
  /// its quiet "Classic exam" link, or here when the engine is unavailable for this course.
  Future<void> _newExam() async {
    final courseId = context.read<TeacherExamProvider>().courseId;
    if (_engineOk != true) {
      final r = (await ExamAuthoringApi().resolveScope(courseId)).list;
      if (!mounted) return;
      if (r.ok) {
        _engineOk = true;
      } else if (r.unavailable || r.code != null || r.status == 403) {
        // the engine is not deployed or refuses this course: the legacy sheet, as before D-197
        return _showCreateSheet(context);
      } else {
        // the network or a server error: not a reason to drop the teacher into the old form
        showAppNotice(AppConfig.lang == 'ar' ? 'تعذّر الوصول إلى الخادم، حاول مرة أخرى' : 'Could not reach the server, try again', error: true);
        return;
      }
    }
    await openQuickExam(context,
        courseId: courseId,
        sessionId: widget.page.initialSessionId,
        course: widget.page.courseTitle,
        onClassic: () {
          if (mounted) _showCreateSheet(context);
        });
  }

  void _showCreateSheet(BuildContext ctx) => showAppSheet(ctx, mode: AppSheetMode.side, (_) => _CreateExamSheet(
      provider: ctx.read<TeacherExamProvider>(),
      initialSessionId: widget.page.initialSessionId,
    ),
  );

  /// Attach the exam to a session (or detach it). Students must PASS a
  /// published, attached exam before the sessions after it unlock.
  Future<void> _showSessionPicker(
    TeacherExamProvider prov,
    ExamModel exam,
  ) async {
    if (!prov.sessionsLoaded) await prov.loadSessions();
    if (!mounted) return;
    // -1 = "no session" (detach); null = dismissed
    final picked = await showAppSheet<int>(context, mode: AppSheetMode.side, (_) => _SessionPickerSheet(
        sessions: prov.sessions,
        selectedId: exam.sessionId,
      ),
    );
    if (picked == null || !mounted) return;
    final newId = picked == -1 ? null : picked;
    if (newId == exam.sessionId) return;
    final err = await prov.assignSession(exam, newId);
    if (!mounted) return;
    _snack(
      err ??
          (newId == null
              ? 'exam_session_detached'.tr
              : 'exam_session_attached'.tr),
      err == null ? context.colors.success : context.colors.danger,
    );
  }

  void _showQuestionsSheet(
    BuildContext ctx,
    TeacherExamProvider prov,
    ExamModel exam,
  ) {
    // Load questions if not already loaded
    prov.loadQuestions(exam.id);
    showAppSheet(ctx, mode: AppSheetMode.side, (_) => ChangeNotifierProvider.value(
        value: prov,
        child: _ManageQuestionsSheet(exam: exam),
      ),
    );
  }

  void _showAnswers(StudentExamResult r, ExamModel exam) =>
      showAppSheet(context, mode: AppSheetMode.side, (_) => _AnswersSheet(result: r, exam: exam),
      );

  /// Attempts + random-paper rules of an existing exam.
  void _showRulesSheet(TeacherExamProvider prov, ExamModel exam) =>
      showAppSheet(context, mode: AppSheetMode.side, (_) => _ExamRulesSheet(provider: prov, exam: exam),
      );

  void _snack(String msg, Color color) =>
      showAppNotice(msg);
}

// ══════════════════════════════════════════════════════════════════════════════
// _ExamCard
// ══════════════════════════════════════════════════════════════════════════════

/// Keeps a long session name from overflowing its chip.
String _shorten(String s, [int max = 22]) =>
    s.length <= max ? s : '${s.substring(0, max - 1)}…';

class _ExamCard extends StatelessWidget {
  final ExamModel exam;
  final String? sessionName;
  final VoidCallback onPickSession;
  final VoidCallback onToggle, onResults, onDelete, onManageQuestions;
  final VoidCallback onEditRules;
  final ValueChanged<String> onExport; // questions | marks | answers | all

  const _ExamCard({
    super.key,
    required this.exam,
    required this.sessionName,
    required this.onPickSession,
    required this.onToggle,
    required this.onResults,
    required this.onDelete,
    required this.onManageQuestions,
    required this.onEditRules,
    required this.onExport,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = exam.isPublished ? c.success : c.warning;

    Widget fact(IconData icon, String label, {VoidCallback? onTap, Color? color}) {
      final badge = TeaBadge(label, icon: icon, color: color ?? c.textMedium);
      return onTap == null ? badge : InkWell(onTap: onTap, borderRadius: BorderRadius.circular(AppRadius.chip), child: badge);
    }

    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppIconBox(icon: Icons.quiz_rounded, tone: AppAreaScope.of(context).tone, size: AppTouch.min),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(exam.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
              const SizedBox(height: AppSpace.xxs),
              TeaBadge(exam.isPublished ? 'exam_published_badge'.tr : 'exam_unpublished_badge'.tr, color: accent),
            ]),
          ),
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            icon: TeaRound.face(context, Icons.more_vert_rounded),
            onSelected: (v) => switch (v) { 'rules' => onEditRules(), 'delete' => onDelete(), _ => onExport(v) },
            itemBuilder: (_) => [
              _menuItem('rules', Icons.tune_rounded, 'menu_exam_settings'.tr),
              const PopupMenuDivider(),
              _menuItem('questions', Icons.quiz_outlined, 'menu_export_questions'.tr),
              _menuItem('marks', Icons.grading_rounded, 'menu_export_marks'.tr),
              _menuItem('answers', Icons.fact_check_outlined, 'menu_export_answers'.tr),
              _menuItem('all', Icons.table_view_rounded, 'menu_export_all'.tr),
              const PopupMenuDivider(),
              _menuItem('delete', Icons.delete_outline_rounded, 'btn_delete'.tr, danger: true),
            ],
          ),
        ]),
        if (exam.description != null && exam.description!.isNotEmpty) ...[
          AppSpace.gapSm,
          Text(exam.description!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ],
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          fact(Icons.help_outline_rounded, '${exam.questionCount} ${'question_count_chip'.tr.split(' ').last}'),
          fact(Icons.timer_outlined, '${exam.duration ?? 0} ${'duration_chip'.tr.split(' ').last}'),
          // Which session this exam gates (tap to change / detach).
          fact(Icons.play_lesson_rounded, exam.sessionId == null ? 'exam_no_session'.tr : _shorten(sessionName ?? 'session'.tr),
              onTap: onPickSession, color: exam.sessionId == null ? null : AppAreaScope.of(context).ink),
          // Attempts + random-paper rules (tap to edit).
          fact(Icons.repeat_rounded, (exam.maxSubmissions ?? 0) > 0 ? '${'chip_attempts_label'.tr}: ${exam.maxSubmissions}' : 'chip_attempts_unlimited'.tr, onTap: onEditRules),
          if (exam.questionsPerStudent != null)
            fact(Icons.filter_list_rounded, '${'chip_random_questions_label'.tr}: ${exam.questionsPerStudent} / ${exam.questionCount}', onTap: onEditRules),
          if (exam.shuffleQuestions || exam.shuffleOptions) fact(Icons.shuffle_rounded, 'chip_shuffled_label'.tr, onTap: onEditRules),
          if (exam.passcode != null) fact(Icons.lock_outline_rounded, exam.passcode!),
          if (exam.startDate != null) fact(Icons.schedule_rounded, _fmtDate(exam.startDate!), color: c.warning),
        ]),
        Divider(height: AppSpace.lg, thickness: AppBorder.hairline, color: c.kit.line),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          AppButton.tonal(label: 'btn_results'.tr, icon: Icons.bar_chart_rounded, size: AppButtonSize.sm, onPressed: onResults),
          AppButton.secondary(label: 'btn_questions'.tr, icon: Icons.edit_note_rounded, size: AppButtonSize.sm, onPressed: onManageQuestions),
          AppButton.secondary(
              label: exam.isPublished ? 'exam_toggle_hide'.tr : 'exam_toggle_publish'.tr,
              icon: exam.isPublished ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              size: AppButtonSize.sm,
              onPressed: onToggle),
        ]),
      ]),
    );
  }

  // The server sends naive UTC (no "Z"), which DateTime.tryParse reads as a local wall time: shown as-is it was
  // the UTC clock. Read it as UTC and show it in the platform zone + 12h/24h.
  String _fmtDate(DateTime d) => AppTime.dateTime(
      d.isUtc ? d : DateTime.utc(d.year, d.month, d.day, d.hour, d.minute, d.second));
}

// ══════════════════════════════════════════════════════════════════════════════
// _ManageQuestionsSheet  — lists questions + add / edit / delete
// ══════════════════════════════════════════════════════════════════════════════

class _ManageQuestionsSheet extends StatelessWidget {
  final ExamModel exam;

  const _ManageQuestionsSheet({required this.exam});

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<TeacherExamProvider>();
    final questions = prov.questionsFor(exam.id);
    final loading = prov.loadingQuestionsFor(exam.id);
    final error = prov.questionErrorFor(exam.id);

    return AppSheetContent(
      icon: Icons.edit_note_rounded,
      title: 'manage_questions_title'.tr,
      subtitle: exam.name,
      footer: AppButton.primary(
          label: 'btn_add'.tr, icon: Icons.add_rounded, expand: true, onPressed: () => _showQuestionForm(context, prov, examId: exam.id, existing: null)),
      children: [
        // Import from Excel / CSV · sample file · export
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          TeaPill(icon: Icons.upload_file_rounded, label: 'btn_import_questions'.tr, onTap: () => _importQuestionsFlow(context, prov, exam)),
          TeaPill(icon: Icons.description_outlined, label: 'btn_download_template'.tr, onTap: () => _downloadTemplateFlow(context, prov)),
          TeaPill(icon: Icons.download_rounded, label: 'btn_export_questions'.tr, onTap: () => _exportFlow(context, prov, exam, 'questions')),
        ]),
        AppSpace.gapMd,
        if (loading || prov.saving)
          const SizedBox(height: 320, child: AppListSkeleton(items: 4, withAvatar: false, padding: EdgeInsets.zero))
        else if (error != null)
          AppEmpty(icon: Icons.wifi_off_rounded, title: error, actionLabel: 'retry'.tr, onAction: () => prov.loadQuestions(exam.id))
        else if (questions.isEmpty)
          AppEmpty(icon: Icons.quiz_outlined, title: 'no_questions_yet'.tr, message: 'no_questions_hint'.tr)
        else
          for (final (i, q) in questions.indexed)
            _QuestionTile(
              key: ValueKey(q.id),
              question: q,
              index: i,
              onEdit: () => _showQuestionForm(context, prov, examId: exam.id, existing: q),
              onDelete: () => _confirmDeleteQuestion(context, prov, q, exam.id),
            ),
      ],
    );
  }

  void _showQuestionForm(
    BuildContext ctx,
    TeacherExamProvider prov, {
    required int examId,
    required Question? existing,
  }) => showAppSheet(ctx, mode: AppSheetMode.side, (_) => ChangeNotifierProvider.value(
      value: prov,
      child: _QuestionFormSheet(examId: examId, existing: existing),
    ),
  );

  Future<void> _confirmDeleteQuestion(
    BuildContext ctx,
    TeacherExamProvider prov,
    Question q,
    int examId,
  ) async {
    final ok = await appConfirm(ctx, danger: true, confirmLabel: 'btn_delete'.tr, message: 'delete_question_title'.tr);
    if (ok) {
      await prov.deleteQuestion(questionId: q.id, examId: examId);
    }
  }
}

// ── Question tile inside the manage sheet ─────────────────────────────────────
class _QuestionTile extends StatelessWidget {
  final Question question;
  final int index;
  final VoidCallback onEdit, onDelete;

  const _QuestionTile({
    super.key,
    required this.question,
    required this.index,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TeaBox(
      margin: const EdgeInsets.only(bottom: AppSpace.xs),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TeaNumber(index + 1),
        AppSpace.gapSm,
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(question.title, style: AppType.bodyStrong(context)),
            const SizedBox(height: AppSpace.xxs),
            // MCQ options (if any)
            Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
              if (question.isMcq)
                for (final opt in question.options)
                  TeaBadge(opt, color: opt == question.correctAnswer ? c.success : c.textMedium, icon: opt == question.correctAnswer ? Icons.check_circle_rounded : null),
              TeaBadge('${question.marks.toStringAsFixed(question.marks % 1 == 0 ? 0 : 1)} ${'marks_label'.tr}'),
            ]),
          ]),
        ),
        PopupMenuButton<String>(
          icon: Icon(Icons.more_vert_rounded, size: AppIconSize.md, color: c.textMedium),
          onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
          itemBuilder: (_) => [
            _menuItem('edit', Icons.edit_rounded, 'btn_edit'.tr),
            _menuItem('delete', Icons.delete_outline, 'btn_delete'.tr, danger: true),
          ],
        ),
      ]),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _QuestionFormSheet — add OR edit a question
// ══════════════════════════════════════════════════════════════════════════════

class _QuestionFormSheet extends StatefulWidget {
  final int examId;
  final Question? existing; // null → adding new

  const _QuestionFormSheet({required this.examId, required this.existing});

  @override
  State<_QuestionFormSheet> createState() => _QuestionFormSheetState();
}

class _QuestionFormSheetState extends State<_QuestionFormSheet> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _marksCtrl;
  late final TextEditingController _correctCtrl;
  final List<TextEditingController> _optionCtrls = [];
  bool _isMcq = true;

  @override
  void initState() {
    super.initState();
    final q = widget.existing;
    _titleCtrl = TextEditingController(text: q?.title ?? '');
    _marksCtrl = TextEditingController(text: q?.marks.toString() ?? '1');
    _correctCtrl = TextEditingController(text: q?.correctAnswer ?? '');

    if (q != null && q.options.isNotEmpty) {
      _isMcq = true;
      for (final o in q.options) {
        _optionCtrls.add(TextEditingController(text: o));
      }
    } else if (q != null && q.options.isEmpty) {
      _isMcq = false;
    }

    // Ensure at least 2 option fields when MCQ
    while (_isMcq && _optionCtrls.length < 2) {
      _optionCtrls.add(TextEditingController());
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _marksCtrl.dispose();
    _correctCtrl.dispose();
    for (final c in _optionCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    if (mounted)
      if (mounted) {
        setState(() => _optionCtrls.add(TextEditingController()));
      }
  }

  void _removeOption(int i) {
    if (_optionCtrls.length <= 2) return;
    setState(() {
      _optionCtrls[i].dispose();
      _optionCtrls.removeAt(i);
    });
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;

    final prov = context.read<TeacherExamProvider>();
    final title = _titleCtrl.text.trim();
    final marks = double.tryParse(_marksCtrl.text.trim()) ?? 1.0;
    final options = _isMcq
        ? _optionCtrls
              .map((c) => c.text.trim())
              .where((s) => s.isNotEmpty)
              .toList()
        : <String>[];
    final correct = _isMcq && _correctCtrl.text.trim().isNotEmpty
        ? _correctCtrl.text.trim()
        : null;

    if (widget.existing == null) {
      // ADD
      final q = await prov.addQuestion(
        examId: widget.examId,
        title: title,
        options: options,
        correctAnswer: correct,
        marks: marks,
      );
      if (!context.mounted) return;
      if (q != null) {
        Navigator.pop(context);
        _snack('question_added_snack'.tr, context.colors.success);
      } else {
        _snack('question_add_failed_snack'.tr, context.colors.danger);
      }
    } else {
      // EDIT
      final q = await prov.updateQuestion(
        questionId: widget.existing!.id,
        examId: widget.examId,
        title: title,
        options: options,
        correctAnswer: correct,
        marks: marks,
      );
      if (!context.mounted) return;
      if (q != null) {
        Navigator.pop(context);
        _snack('question_updated_snack'.tr, context.colors.success);
      } else {
        _snack('question_update_failed_snack'.tr, context.colors.danger);
      }
    }
  }

  void _snack(String msg, Color color) {
    if (!context.mounted) return;
    showAppNotice(msg);
  }

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<TeacherExamProvider>();
    final isEditing = widget.existing != null;

    return Form(
      key: _form,
      child: AppSheetContent(
        icon: isEditing ? Icons.edit_rounded : Icons.add_circle_outline_rounded,
        title: isEditing ? 'edit_question_title'.tr : 'add_question_title'.tr,
        footer: AppButton.primary(
            label: isEditing ? 'btn_save_edits'.tr : 'btn_add_question'.tr, icon: Icons.save_rounded, expand: true, busy: prov.saving, onPressed: prov.saving ? null : _submit),
        children: [
          _Field(
            ctrl: _titleCtrl,
            label: 'field_question_text_label'.tr,
            hint: 'field_question_text_hint'.tr,
            maxLines: 3,
            validator: (v) => v == null || v.trim().isEmpty ? 'field_required'.tr : null,
          ),
          AppSpace.gapSm,
          AppNumberField(controller: _marksCtrl, label: 'field_marks_label'.tr, hint: '1', min: 0, step: 0.5, decimals: 2, required: true),
          AppSpace.gapSm,
          _Toggle(
            icon: Icons.format_list_bulleted_rounded,
            label: 'toggle_mcq'.tr,
            value: _isMcq,
            onChanged: (v) => setState(() {
              _isMcq = v;
              while (v && _optionCtrls.length < 2) {
                _optionCtrls.add(TextEditingController());
              }
            }),
          ),
          if (_isMcq) ...[
            AppSpace.gapSm,
            AppFieldLabel('options_label'.tr),
            for (var i = 0; i < _optionCtrls.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.xs),
                child: Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: _optionCtrls[i],
                      textDirection: Helpers.pageDirection,
                      validator: (v) => v == null || v.trim().isEmpty ? 'field_required'.tr : null,
                      decoration: InputDecoration(hintText: teaDigits('option_hint'.tr.replaceAll('{num}', '${i + 1}'))),
                    ),
                  ),
                  if (_optionCtrls.length > 2)
                    IconButton(tooltip: 'remove'.tr, onPressed: () => _removeOption(i), icon: Icon(Icons.remove_circle_outline, color: context.colors.danger, size: AppIconSize.md)),
                ]),
              ),
            Align(alignment: AlignmentDirectional.centerStart, child: AppButton.link(label: 'btn_add_option'.tr, icon: Icons.add_rounded, onPressed: _addOption)),
            AppSpace.gapSm,
          ],
          _Field(ctrl: _correctCtrl, label: 'correct_answer_label'.tr, hint: 'correct_answer_hint'.tr),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _CreateExamSheet  (unchanged from before)
// ══════════════════════════════════════════════════════════════════════════════

class _CreateExamSheet extends StatefulWidget {
  final TeacherExamProvider provider;
  final int? initialSessionId;

  const _CreateExamSheet({required this.provider, this.initialSessionId});

  @override
  State<_CreateExamSheet> createState() => _CreateExamSheetState();
}

class _CreateExamSheetState extends State<_CreateExamSheet> {
  final _form = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _passcodeCtrl = TextEditingController();
  final _totalMarksCtrl = TextEditingController(text: '100');
  final _passingCtrl = TextEditingController(text: '60');
  final _durationCtrl = TextEditingController(text: '60');
  bool _hasPasscode = false;
  bool _hasSchedule = false;
  bool _hasDeadline = false;
  ExamRules _rules = const ExamRules(); // attempts + random-paper rules
  DateTime? _scheduleDate;
  DateTime? _deadlineDate;
  int? _sessionId; // optional: the session this exam belongs to

  @override
  void initState() {
    super.initState();
    _sessionId = widget.initialSessionId;
    if (!widget.provider.sessionsLoaded) {
      widget.provider.loadSessions().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    _passcodeCtrl.dispose();
    _totalMarksCtrl.dispose();
    _passingCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !context.mounted) return;
    final t = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (t == null) return;
    if (mounted)
      if (mounted) {
        setState(
          () => _scheduleDate = DateTime(
            d.year,
            d.month,
            d.day,
            t.hour,
            t.minute,
          ),
        );
      }
  }

  Future<void> _pickDeadline() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !context.mounted) return;
    final t = await showAppTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 23, minute: 59),
    );
    if (t == null) return;
    if (mounted)
      if (mounted) {
        setState(
          () => _deadlineDate = DateTime(
            d.year,
            d.month,
            d.day,
            t.hour,
            t.minute,
          ),
        );
      }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    if (_hasSchedule && _scheduleDate == null) {
      showAppNotice('snack_pick_start_date'.tr);
      return;
    }
    if (_hasDeadline && _deadlineDate == null) {
      showAppNotice('snack_pick_deadline'.tr);
      return;
    }
    final ok = await widget.provider.createExam(
      name: _nameCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
      sessionId: _sessionId,
      startDate: _hasSchedule ? _scheduleDate : null,
      endDate: _hasDeadline ? _deadlineDate : null,
      duration: int.tryParse(_durationCtrl.text),
      totalMarks: double.tryParse(_totalMarksCtrl.text),
      passingScore: double.tryParse(_passingCtrl.text),
      passcode: _hasPasscode && _passcodeCtrl.text.trim().isNotEmpty
          ? _passcodeCtrl.text.trim()
          : null,
      maxSubmissions: _rules.maxSubmissions,
      // 0 = unlimited
      questionsPerStudent: _rules.questionsPerStudent,
      shuffleQuestions: _rules.shuffleQuestions,
      shuffleOptions: _rules.shuffleOptions,
    );
    if (ok && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final sessions = widget.provider.sessions;
    String? when(DateTime? d) => d == null ? null : '${d.day}/${d.month}/${d.year}  ${AppTime.clockMinutes(d.hour * 60 + d.minute)}';
    return Form(
      key: _form,
      child: AppSheetContent(
        icon: Icons.add_circle_outline_rounded,
        title: 'create_exam_sheet_title'.tr,
        footer: AppButton.primary(
            label: 'btn_create_exam'.tr, icon: Icons.check_rounded, expand: true, busy: widget.provider.saving, onPressed: widget.provider.saving ? null : _submit),
        children: [
          _Field(ctrl: _nameCtrl, label: 'field_exam_name_label'.tr, hint: 'field_exam_name_hint'.tr, validator: (v) => v!.isEmpty ? 'field_required'.tr : null),
          AppSpace.gapSm,
          _Field(ctrl: _descCtrl, label: 'field_desc_optional_label'.tr, hint: 'field_desc_hint_short'.tr, maxLines: 2),
          AppSpace.gapSm,
          NumberPair(
            first: AppNumberField(controller: _totalMarksCtrl, label: 'field_total_marks_label'.tr, hint: '100', min: 0, step: 5, decimals: 2),
            second: AppNumberField(controller: _passingCtrl, label: 'field_passing_label'.tr, hint: '60', min: 0, step: 5, decimals: 2),
          ),
          AppSpace.gapSm,
          AppNumberField(controller: _durationCtrl, label: 'field_duration_label'.tr, hint: '60', min: 1, step: 5),
          AppSpace.gapSm,
          // ── Attach to a session (optional) ─────────────────────
          if (sessions.isNotEmpty) ...[
            AppDropdown<int?>(
              initialValue: _sessionId,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'field_exam_session_label'.tr),
              items: [
                DropdownMenuItem<int?>(value: null, child: Text('exam_no_session'.tr)),
                for (final s in sessions) DropdownMenuItem<int?>(value: s.id, child: Text(s.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) {
                if (mounted) setState(() => _sessionId = v);
              },
            ),
            if (_sessionId != null) ...[AppSpace.gapXs, TeaNote(text: 'exam_session_gate_hint'.tr)],
            AppSpace.gapSm,
          ],
          _Toggle(
            icon: Icons.lock_outline_rounded,
            label: 'toggle_passcode'.tr,
            value: _hasPasscode,
            onChanged: (v) {
              if (mounted) setState(() => _hasPasscode = v);
            },
            child: _Field(
              ctrl: _passcodeCtrl,
              label: 'field_passcode_label'.tr,
              hint: '123456',
              maxLength: 6,
              keyboardType: TextInputType.number,
              validator: (v) => v!.isEmpty ? 'field_required'.tr : (!RegExp(r'^\d+$').hasMatch(v) ? 'passcode_digits_only'.tr : null),
            ),
          ),
          AppSpace.gapXs,
          _Toggle(
            icon: Icons.schedule_rounded,
            label: 'toggle_schedule'.tr,
            value: _hasSchedule,
            onChanged: (v) {
              if (mounted) setState(() => _hasSchedule = v);
            },
            child: TeaPick(label: 'pick_start_datetime'.tr, icon: Icons.calendar_today_outlined, value: when(_scheduleDate), hint: 'pick_start_datetime'.tr, onTap: _pickDate),
          ),
          AppSpace.gapXs,
          // ── Deadline (end_date) ────────────────────────────────────
          _Toggle(
            icon: Icons.hourglass_bottom_rounded,
            label: 'toggle_deadline'.tr,
            value: _hasDeadline,
            onChanged: (v) {
              if (mounted) setState(() => _hasDeadline = v);
            },
            child: TeaPick(label: 'pick_deadline'.tr, icon: Icons.event_busy_rounded, value: when(_deadlineDate), hint: 'pick_deadline'.tr, onTap: _pickDeadline),
          ),
          AppSpace.gapXs,
          // ── Attempts + per-student random papers ──────────────────
          _ExamRulesFields(initial: _rules, onChanged: (r) => _rules = r),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// _SessionPickerSheet — attach an exam to a session / detach it
// ══════════════════════════════════════════════════════════════════════════════

class _SessionPickerSheet extends StatelessWidget {
  final List<SessionOption> sessions;
  final int? selectedId;

  const _SessionPickerSheet({required this.sessions, required this.selectedId});

  @override
  Widget build(BuildContext context) => AppSheetContent(
        icon: Icons.play_lesson_rounded,
        title: 'exam_pick_session_title'.tr,
        subtitle: 'exam_session_gate_hint'.tr,
        children: [
          _tile(context, -1, 'exam_no_session'.tr, Icons.link_off_rounded, selectedId == null),
          for (final s in sessions) _tile(context, s.id, s.name, Icons.play_circle_outline_rounded, selectedId == s.id),
          if (sessions.isEmpty) AppEmpty(icon: Icons.play_lesson_outlined, title: 'no_sessions_yet'.tr),
        ],
      );

  Widget _tile(BuildContext context, int value, String label, IconData icon, bool selected) => TeaBox(
        margin: const EdgeInsets.only(bottom: AppSpace.xs),
        selected: selected,
        onTap: () => Navigator.pop(context, value),
        child: Row(children: [
          AppIconBox(icon: icon, tone: AppAreaScope.of(context).tone, size: TeaRow.glyph),
          AppSpace.gapSm,
          Expanded(child: Text(label, style: AppType.bodyStrong(context))),
          if (selected) Icon(Icons.check_circle_rounded, color: AppAreaScope.of(context).ink),
        ]),
      );
}

// ══════════════════════════════════════════════════════════════════════════════
// _AnswersSheet — view a student's answers
// ══════════════════════════════════════════════════════════════════════════════

class _AnswersSheet extends StatelessWidget {
  final StudentExamResult result;
  final ExamModel exam;

  const _AnswersSheet({required this.result, required this.exam});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final passed = result.passed == true;
    return AppSheetContent(
      icon: Icons.person_outline_rounded,
      title: result.studentName,
      subtitle: teaDigits('${result.marksObtained?.toStringAsFixed(0) ?? 0} / ${result.totalMarks?.toStringAsFixed(0) ?? 0} ${'marks_label'.tr}'
          '  •  ${result.percentage?.toStringAsFixed(1) ?? 0}%'),
      headerTrailing: TeaBadge(passed ? 'result_passed_badge'.tr : 'result_failed_badge'.tr, color: passed ? c.success : c.danger),
      children: [
        if (result.answers.isEmpty) AppEmpty(icon: Icons.inbox_outlined, title: 'no_answers'.tr),
        for (final a in result.answers)
          TeaRow(
            icon: a.isCorrect == true ? Icons.check_rounded : Icons.close_rounded,
            tone: a.isCorrect == true ? c.kit.ok : c.kit.error,
            title: a.answer ?? 'no_answer_given'.tr,
            subtitle: '${'question_prefix'.tr} ${a.questionId}',
            last: a == result.answers.last,
            trailing: TeaBadge('${a.marksObtained?.toStringAsFixed(1) ?? 0} ${'marks_label'.tr}', color: a.isCorrect == true ? c.success : c.danger),
          ),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Result tile
// ══════════════════════════════════════════════════════════════════════════════

class _ResultTile extends StatelessWidget {
  final StudentExamResult result;
  final VoidCallback onViewAnswers;

  final bool last;

  const _ResultTile({required this.result, required this.onViewAnswers, this.last = false});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final pct = result.percentage;
    final passed = result.passed;
    final color = passed == true ? c.success : (passed == false ? c.danger : AppAreaScope.of(context).ink);
    return InkWell(
      onTap: result.attempted ? onViewAnswers : null,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.kit.line, width: AppBorder.hairline))),
        child: Row(children: [
          TeaFace(name: result.studentName, url: result.studentImage, size: AppTouch.min - AppSpace.xxs),
          AppSpace.gapSm,
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // the student's name opens the student (a link once the server says so); the card opens the answers
              EntityGuardedChip(
                key: ValueKey('md.exam_result.student.${result.studentId}'),
                EntityRef(EntityKind.student, result.studentId, label: result.studentName, imageUrl: result.studentImage),
                showIcon: false,
              ),
              const SizedBox(height: AppSpace.hair),
              Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
                TeaBadge(result.isAttended ? 'attended_badge'.tr : 'absent_badge'.tr, color: result.isAttended ? c.success : c.danger),
                if (result.attempted)
                  TeaBadge(passed == true ? 'result_passed_badge'.tr : 'result_failed_badge'.tr, color: color)
                else
                  TeaBadge('not_attempted_badge'.tr, color: c.textMedium),
              ]),
            ]),
          ),
          AppSpace.gapSm,
          Text(pct == null ? '—' : teaDigits('${pct.toStringAsFixed(0)}%'), style: AppType.figure(context).copyWith(color: teaTone(context, color).ink)),
        ]),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared micro-widgets
// ══════════════════════════════════════════════════════════════════════════════

class _Field extends StatelessWidget {
  final TextEditingController ctrl;
  final String label, hint;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _Field({
    required this.ctrl,
    required this.label,
    required this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppFieldLabel(label),
        TextFormField(
          controller: ctrl,
          maxLines: maxLines,
          maxLength: maxLength,
          buildCounter: appFieldCounter,
          keyboardType: keyboardType,
          textDirection: Helpers.pageDirection,
          validator: validator,
          decoration: InputDecoration(hintText: hint),
        ),
      ]);
}

class _Toggle extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? child;

  const _Toggle({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.child,
  });

  @override
  Widget build(BuildContext context) => TeaBox(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          AppSwitchTile(icon: icon, title: label, value: value, onChanged: onChanged),
          if (value && child != null) Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: child!),
        ]),
      );
}

/// The hero's third figure: the course's questions, legacy + engine (`GET /api/v1/exam/exams` items carry
/// `question_count` since round 3 of the paper-exam e2e). An older engine without that figure leaves the tile on the
/// engine exams' attempts — a real number — rather than a false "0 Questions".
({IconData icon, String value, String label}) examHubThirdStat(List<ExamModel> legacy, List<Map<String, dynamic>> engine) {
  final legacyQuestions = legacy.fold<int>(0, (a, e) => a + e.questionCount);
  if (engine.every((e) => e['question_count'] is num)) {
    final engineQuestions = engine.fold<int>(0, (a, e) => a + (e['question_count'] as num).toInt());
    return (icon: Icons.help_outline_rounded, value: '${legacyQuestions + engineQuestions}', label: 'btn_questions'.tr);
  }
  var attempts = 0;
  for (final e in engine) {
    final a = e['attempts'];
    final n = a is Map ? a['total'] : null;
    if (n is num) attempts += n.toInt();
  }
  return (icon: Icons.assignment_turned_in_outlined, value: '$attempts', label: 'exam_hub_attempts'.tr);
}

class _ErrorView extends StatelessWidget {
  final String? message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) =>
      AppEmpty(icon: Icons.wifi_off_rounded, title: message ?? 'error_occurred'.tr, actionLabel: 'retry'.tr, onAction: onRetry);
}

// ══════════════════════════════════════════════════════════════════════════════
// Shared helpers — menu item, toast, import / export flows
// ══════════════════════════════════════════════════════════════════════════════

PopupMenuItem<String> _menuItem(String value, IconData icon, String label, {bool danger = false}) => PopupMenuItem<String>(
      value: value,
      child: Builder(builder: (context) {
        final c = context.colors;
        return Row(children: [
          Icon(icon, size: AppIconSize.sm, color: danger ? c.danger : c.textMedium),
          AppSpace.gapXs,
          Flexible(child: Text(label, style: AppType.row(context).copyWith(color: danger ? c.danger : null))),
        ]);
      }),
    );

void _toast(BuildContext context, String msg, Color color) {
  if (!context.mounted) return;
  showAppNotice(msg);
}

/// Pick an .xlsx / .csv, upload it, show what was imported / skipped.
Future<void> _importQuestionsFlow(
  BuildContext context,
  TeacherExamProvider prov,
  ExamModel exam,
) async {
  final file = await pickQuestionsFile();
  if (file == null || !context.mounted) return;
  final out = await prov.importQuestions(exam.id, file);
  if (!context.mounted) return;
  if (out.result == null) {
    _toast(context, out.error ?? 'import_failed_snack'.tr, context.colors.danger);
    return;
  }
  final r = out.result!;
  await showAppDialog<void>(
    context,
    title: 'import_result_title'.tr,
    icon: Icons.upload_file_rounded,
    body: Builder(
      builder: (ctx) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TeaBanner(icon: Icons.check_circle_outline_rounded, color: ctx.colors.success, text: '${'import_added_label'.tr}: ${r.created}'),
        if (r.skipped > 0) ...[
          AppSpace.gapXs,
          TeaBanner(icon: Icons.error_outline_rounded, color: ctx.colors.danger, text: '${'import_skipped_label'.tr}: ${r.skipped}'),
          AppSpace.gapXs,
          for (final e in r.errors) Text(teaDigits('${'import_row_label'.tr} ${e.row}: ${e.message}'), style: AppType.meta(ctx)),
        ],
      ]),
    ),
    actions: [Builder(builder: (ctx) => AppButton.primary(label: 'btn_ok'.tr, onPressed: () => Navigator.pop(ctx)))],
  );
}

Future<void> _downloadTemplateFlow(
  BuildContext context,
  TeacherExamProvider prov,
) async {
  final err = await prov.downloadTemplate();
  _toast(
    context,
    err ?? 'template_saved_snack'.tr,
    err == null ? context.colors.success : context.colors.danger,
  );
}

/// kind: questions | marks | answers | all
Future<void> _exportFlow(
  BuildContext context,
  TeacherExamProvider prov,
  ExamModel exam,
  String kind,
) async {
  final err = await prov.exportExam(exam.id, kind);
  _toast(
    context,
    err ?? 'export_saved_snack'.tr,
    err == null ? context.colors.success : context.colors.danger,
  );
}

// ══════════════════════════════════════════════════════════════════════════════
// Exam rules — attempts (unlimited / limited) + per-student random papers
// ══════════════════════════════════════════════════════════════════════════════

/// Attempts and random-paper switches. Reports every change through
/// [onChanged] (no setState needed in the parent). Put it inside a [Form]:
/// the number fields validate themselves.
class _ExamRulesFields extends StatefulWidget {
  final ExamRules initial;
  final ValueChanged<ExamRules> onChanged;

  /// Number of questions in the pool, when known (only used for a warning).
  final int? poolSize;

  const _ExamRulesFields({
    required this.initial,
    required this.onChanged,
    this.poolSize,
  });

  @override
  State<_ExamRulesFields> createState() => _ExamRulesFieldsState();
}

class _ExamRulesFieldsState extends State<_ExamRulesFields> {
  late bool _limitAttempts;
  late bool _limitQuestions;
  late bool _shuffleQ;
  late bool _shuffleO;
  late final TextEditingController _attemptsCtrl;
  late final TextEditingController _perStudentCtrl;

  @override
  void initState() {
    super.initState();
    final r = widget.initial;
    _limitAttempts = !r.unlimitedAttempts;
    _limitQuestions = r.questionsPerStudent != null;
    _shuffleQ = r.shuffleQuestions;
    _shuffleO = r.shuffleOptions;
    _attemptsCtrl = TextEditingController(
      text: _limitAttempts ? '${r.maxSubmissions}' : '1',
    );
    _perStudentCtrl = TextEditingController(
      text: _limitQuestions ? '${r.questionsPerStudent}' : '10',
    );
    _attemptsCtrl.addListener(_emit);
    _perStudentCtrl.addListener(() {
      _emit();
      if (mounted) setState(() {}); // refresh the "more than the pool" warning
    });
  }

  @override
  void dispose() {
    _attemptsCtrl.dispose();
    _perStudentCtrl.dispose();
    super.dispose();
  }

  void _emit() {
    final attempts = int.tryParse(_attemptsCtrl.text.trim());
    final perStudent = int.tryParse(_perStudentCtrl.text.trim());
    widget.onChanged(
      ExamRules(
        maxSubmissions: _limitAttempts
            ? (attempts != null && attempts > 0 ? attempts : 1)
            : 0,
        questionsPerStudent:
            _limitQuestions && perStudent != null && perStudent > 0
            ? perStudent
            : null,
        shuffleQuestions: _shuffleQ,
        shuffleOptions: _shuffleO,
      ),
    );
  }

  void _set(VoidCallback change) {
    setState(change);
    _emit();
  }

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(_perStudentCtrl.text.trim());
    final pool = widget.poolSize;
    final tooMany =
        _limitQuestions && n != null && pool != null && pool > 0 && n > pool;
    final hintStyle = AppType.meta(context);

    return Column(
      children: [
        // ── Attempts: unlimited (off) or limited to N (on) ─────────────────────
        _Toggle(
          icon: Icons.repeat_rounded,
          label: 'toggle_max_submissions'.tr,
          value: _limitAttempts,
          onChanged: (v) => _set(() => _limitAttempts = v),
          child: _limitAttempts
              ? AppNumberField(
                  controller: _attemptsCtrl,
                  label: 'field_max_submissions_label'.tr,
                  hint: '1',
                  min: 1,
                  required: true,
                )
              : null,
        ),
        if (!_limitAttempts)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('attempts_unlimited_hint'.tr, style: hintStyle),
            ),
          ),
        const SizedBox(height: 10),

        // ── How many questions each student gets ───────────────────────────────
        _Toggle(
          icon: Icons.filter_list_rounded,
          label: 'toggle_limit_questions'.tr,
          value: _limitQuestions,
          onChanged: (v) => _set(() => _limitQuestions = v),
          child: _limitQuestions
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppNumberField(
                      controller: _perStudentCtrl,
                      label: 'field_questions_per_student_label'.tr,
                      hint: '10',
                      min: 1,
                      required: true,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      tooMany
                          ? 'questions_exceed_pool_warning'.tr
                          : 'questions_per_student_hint'.tr,
                      style: hintStyle.copyWith(
                        color: tooMany ? context.colors.warning : context.colors.textLight,
                      ),
                    ),
                  ],
                )
              : null,
        ),
        const SizedBox(height: 10),

        // ── Random order ────────────────────────────────────────────────────────
        _Toggle(
          icon: Icons.shuffle_rounded,
          label: 'toggle_shuffle_questions'.tr,
          value: _shuffleQ,
          onChanged: (v) => _set(() => _shuffleQ = v),
        ),
        const SizedBox(height: 10),
        _Toggle(
          icon: Icons.sort_rounded,
          label: 'toggle_shuffle_options'.tr,
          value: _shuffleO,
          onChanged: (v) => _set(() => _shuffleO = v),
        ),
      ],
    );
  }
}

/// Edit the rules of an existing exam (opened from the card's chips / ⋮ menu).
class _ExamRulesSheet extends StatefulWidget {
  final TeacherExamProvider provider;
  final ExamModel exam;

  const _ExamRulesSheet({required this.provider, required this.exam});

  @override
  State<_ExamRulesSheet> createState() => _ExamRulesSheetState();
}

class _ExamRulesSheetState extends State<_ExamRulesSheet> {
  final _form = GlobalKey<FormState>();
  late ExamRules _rules;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final e = widget.exam;
    _rules = ExamRules(
      maxSubmissions: e.maxSubmissions ?? 0,
      questionsPerStudent: e.questionsPerStudent,
      shuffleQuestions: e.shuffleQuestions,
      shuffleOptions: e.shuffleOptions,
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final err = await widget.provider.updateExamRules(widget.exam, _rules);
    if (!mounted) return;
    setState(() => _busy = false);
    _toast(
      context,
      err ?? 'exam_rules_saved_snack'.tr,
      err == null ? context.colors.success : context.colors.danger,
    );
    if (err == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Form(
        key: _form,
        child: AppSheetContent(
          icon: Icons.tune_rounded,
          title: 'exam_rules_title'.tr,
          subtitle: 'exam_rules_apply_note'.tr,
          footer: AppButton.primary(label: 'btn_save_changes'.tr, icon: Icons.save_rounded, expand: true, busy: _busy, onPressed: _busy ? null : _save),
          children: [_ExamRulesFields(initial: _rules, poolSize: widget.exam.questionCount, onChanged: (r) => _rules = r)],
        ),
      );
}
