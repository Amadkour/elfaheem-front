// The Exam Hub (D-350): the ONE place for every exam a person manages. Opened from the Profile tab (`deferredExamHub`),
// the organization's and the super admin's menus, and every "All exams" entry. Kill switch `exam.hub`.
//
// Made plain for a teacher who is not technical (D-700 – D-703), top to bottom:
//   the header           "Exams", ONE primary New exam; Grade paper sheets (a labelled button while paper exams exist,
//                        quieter otherwise) and Review grades (without an exam) as labelled header actions
//   Needs you now        a card per thing owed (to grade, grading to finish, results to publish, drafts), only above 0;
//                        a card for one exam opens it straight away, for several it narrows the list to them
//   the list             three stage tabs (Drafts / Running / Finished), search, course, one Filter; every exam with
//                        one sentence, ONE next step and ⋯ for the rest
//   the detail           the selected exam as four steps beside the list on a wide window, its own page on a phone
//
// One list call for all of it; on return from any flow the list is read again. Decisions: `hub_logic.dart`, drawing:
// `hub_widgets.dart`. The flows themselves live under `hub/create`, `hub/deliver`, `hub/correct`, `hub/result`,
// `hub/revision`, `hub/grade`.
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/chrome_button.dart' show ChromeIconButton;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/utils/widget/base_page.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' show staffOrgs;
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen;
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart' show openExamPreview;
import 'package:flutter_education_app/features/exams/exam_paper_sheet.dart' show openExamPaper;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart';
import 'package:flutter_education_app/features/exams/exam_run_control.dart' show ExamRunInfo, runExamOpen, runExamResume, runExamStop;
import 'package:flutter_education_app/features/exams/hub/correct/exam_correct_flow.dart' show openExamCorrection;
import 'package:flutter_education_app/features/exams/hub/grade/essay_run_screen.dart' show openEssayRunScreen;
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart' show openExamCreateWizard;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry.dart' show gradeCamAllowedFor;
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry_row.dart';
import 'package:provider/provider.dart' show Provider;
import 'package:flutter_education_app/features/exams/hub/grade/grade_papers_sheet.dart' show openGradePapers;
import 'package:flutter_education_app/features/exams/hub/hub_degrees_import_sheet.dart' show openHubDegreesImport;
import 'package:flutter_education_app/features/exams/exam_live_settings_screen.dart' show openExamLiveSettings;
import 'package:flutter_education_app/features/exams/hub/create/exam_invites.dart' show openExamStudentsSheet;
import 'package:flutter_education_app/features/exams/hub/hub_duplicate.dart';
import 'package:flutter_education_app/features/exams/shared/exam_courses_drawer.dart' show examCoursesMenuOn, openExamCoursesDrawer;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse, examSharedCoursesOn;
import 'package:flutter_education_app/features/exams/hub/hub_entry.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/exams/hub/hub_widgets.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart';
import 'package:flutter_education_app/features/exams/hub/result/exam_get_result_screen.dart' show openExamGetResult;
import 'package:flutter_education_app/features/exams/hub/revision/exam_revision_flow.dart' show openExamRevision;
import 'package:flutter_education_app/features/exams/proctor/proctor_report_screen.dart' show openProctorReport;

/// "Run this once that page is on top again" (`whenBackOn` bound to the page a flow started from).
typedef HubBackOn = void Function(VoidCallback act);

/// Runs [a] on [e] as the Exam Hub does: opens the step's flow (editor, results, paper, deliver, grading, getting
/// the result, degrees, revision, a copy) or publishes. [flow] wraps a pushed flow (default: run it, then [onDone]);
/// [onDone] reads the caller's list again after a change made in place; [onBusy] marks the exam busy while a publish
/// or a copy talks to the server. Shared by the hub and any page that lists exams (a course's exams).
Future<void> runHubStep(
  BuildContext context,
  AllExam e,
  HubAction a, {
  String course = '',
  VoidCallback? onDone,
  Future<void> Function(Future<void> Function() open)? flow,
  ValueChanged<bool>? onBusy,
}) async {
  final nav = Navigator.of(context);
  Future<void> run(Future<void> Function() open) async {
    if (flow != null) return flow(open);
    await open();
    onDone?.call();
  }

  // the step is done on the exam's own page now (exams redesign); a linked course's teacher keeps the results page
  final tab = wsTabForStep(a);
  if (tab != null && examWorkspaceFor(e)) return run(() => openExamWorkspace(context, examId: e.id, row: e, course: course, tab: tab));

  switch (a) {
    case HubAction.edit:
      await run(() => nav.push(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: e.id, courseId: e.courseId, orgId: e.orgId))));
    case HubAction.results:
      await run(() => nav.push(MaterialPageRoute(builder: (_) => ExamResultsScreen(examId: e.id, examTitle: e.displayTitle, courseId: e.courseId))));
    case HubAction.paper:
      await run(() => openExamPaper(context, examId: e.id, course: course));
    case HubAction.publish:
      await _hubPublish(context, e, onDone: onDone, onBusy: onBusy);
    case HubAction.deliver:
      await run(() => openExamDeliver(context, examId: e.id, title: e.displayTitle, courseId: e.courseId, course: course));
    case HubAction.correct:
      // grading, after the question an exam still running deserves
      if (hubCorrectionOf(e) == HubCorrection.notEnded) {
        final anyway = await showAppSheet<bool>(
            context,
            (ctx) => AppSheetContent(tone: AppTone.warning, icon: Icons.warning_amber_rounded, title: t('لم ينتهِ هذا الاختبار بعد', 'This exam has not ended yet'), children: [
                  HubNotEndedBody(text: hubNotEndedText(e), onWait: () => Navigator.pop(ctx, false), onCorrectAnyway: () => Navigator.pop(ctx, true)),
                ]));
        if (anyway != true || !context.mounted) return;
      }
      // a written-papers run has its own screen (D-662); everything else decides its route in the correction flow
      if (e.grading?.run == 'essay') return run(() => openEssayRunScreen(context, examId: e.id));
      await run(() => openExamCorrection(context, examId: e.id, title: e.displayTitle, courseId: e.courseId));
    case HubAction.getResult:
      await run(() => openExamGetResult(context, examId: e.id, title: e.displayTitle, courseId: e.courseId, manages: e.canManage));
    case HubAction.addDegrees:
      // no degrees yet: from a file, or by grading
      final pick = await showAppSheet<HubAction>(
          context,
          (ctx) => AppSheetContent(tone: AppTone.warning, icon: Icons.warning_amber_rounded, title: t('لا درجات لهذا الاختبار بعد', 'This exam has no grades yet'), children: [
                HubNoDegreesBody(
                  canImport: hubCanImport(e),
                  importRecommended: hubImportRecommended(e),
                  noCourse: e.courseId == null,
                  onImport: () => Navigator.pop(ctx, HubAction.importDegrees),
                  onCorrect: () => Navigator.pop(ctx, HubAction.correct),
                ),
              ]));
      if (pick != null && context.mounted) await runHubStep(context, e, pick, course: course, onDone: onDone, flow: flow, onBusy: onBusy);
    case HubAction.importDegrees:
      if (await openHubDegreesImport(context, examId: e.id, title: e.displayTitle)) onDone?.call();
    case HubAction.revision:
      await run(() => openExamRevision(context, examId: e.id, courseId: e.courseId, orgId: e.orgId, title: e.displayTitle));
    case HubAction.settings:
      await run(() => openHubExamSettings(context, e, course: course, onSaved: onDone));
    case HubAction.preview:
      await run(() => openExamPreview(context, examId: e.id, title: e.displayTitle));
    case HubAction.sendKey:
      if (!await hubSendKeyGate(context, e, onCorrect: () => runHubStep(context, e, HubAction.correct, course: course, onDone: onDone, flow: flow, onBusy: onBusy))) return;
      await run(() => openExamGetResult(context, examId: e.id, title: e.displayTitle, courseId: e.courseId, manages: e.canManage));
    case HubAction.stop:
      await runExamStop(context, ExamRunInfo.fromAllExam(e), onChanged: onDone, onBusy: onBusy);
    case HubAction.resume:
      await runExamResume(context, ExamRunInfo.fromAllExam(e), onChanged: onDone, onBusy: onBusy);
    case HubAction.reopen:
      await hubReopen(context, e, onDone: onDone, onBusy: onBusy);
    case HubAction.duplicate:
      // a new draft with the same questions (D-665), opened in the editor like any draft; the list shows it on return
      onBusy?.call(true);
      final r = await ExamDuplicateApi().duplicate(e.id);
      if (!context.mounted) return;
      onBusy?.call(false);
      final id = duplicatedExamId(r);
      if (id == null) {
        showAppNotice(r.ok ? t('تعذر فتح النسخة', 'The copy could not be opened') : duplicateErrorText(r), error: true);
        if (r.ok) onDone?.call();
        return;
      }
      showAppNotice(t('أُنشئت نسخة مسودة من «${e.displayTitle}»', 'A draft copy of "${e.displayTitle}" is ready'));
      await run(() => examWorkspaceOn()
          ? openExamWorkspace(context, examId: id, course: course)
          : nav.push(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: id, courseId: e.courseId, orgId: e.orgId))));
  }
}

/// «إعدادات الاختبار» of [e] with the hub's own drawers for its students and courses.
Future<void> openHubExamSettings(BuildContext context, AllExam e, {String course = '', VoidCallback? onSaved}) async {
  final courses = [for (final id in {?e.courseId, ...e.courseIds}) SharedCourse(id: id, title: id == e.courseId && course.isNotEmpty ? course : t('دورة #$id', 'Course #$id'), home: id == e.courseId)];
  Future<void> refresh() async => onSaved?.call();
  final students = e.studentsAudience && examSharedCoursesOn() && e.status != 'closed'
      ? () => openExamStudentsSheet(context, examId: e.id, courses: courses, onSaved: refresh)
      : null;
  final coursesOn = examCoursesMenuOn(e, courses.length) ? () => openExamCoursesDrawer(context, exam: e, candidates: courses, onSaved: refresh) : null;
  await openExamLiveSettings(context, examId: e.id, title: e.displayTitle, onStudents: students, onCourses: coursesOn);
}

/// «فتح الاختبار» from the detail panel or the ⋯ menu: the question «هل تعزل الطلاب السابقين؟» (D-2804, paper exams:
/// today's confirm), then `POST /exams/{id}/reopen`.
Future<void> hubReopen(BuildContext context, AllExam e, {VoidCallback? onDone, ValueChanged<bool>? onBusy}) =>
    runExamOpen(context, ExamRunInfo.fromAllExam(e), onChanged: onDone, onBusy: onBusy);

Future<void> _hubPublish(BuildContext context, AllExam e, {VoidCallback? onDone, ValueChanged<bool>? onBusy}) async {
  if (e.questionCount == 0) {
    showAppNotice(t('أضف أسئلة قبل النشر، افتح الاختبار في المحرر', 'Add questions before publishing: open the exam in the editor'), error: true);
    return;
  }
  final online = e.type == AllExamType.online;
  final ok = await appConfirm(context,
      message: online
          ? t('إرسال «${e.displayTitle}» للطلاب؟ يرونه ويمكنهم أداؤه في موعده.', 'Send "${e.displayTitle}" to students? They will see it and can take it when it opens.')
          : t('نشر «${e.displayTitle}»؟ يصبح جاهزاً للطباعة والتسليم.', 'Publish "${e.displayTitle}"? It becomes ready to print and hand out.'),
      confirmLabel: online ? t('أرسل', 'Send') : t('نشر', 'Publish'));
  if (!ok || !context.mounted) return;
  onBusy?.call(true);
  final r = await ExamAuthoringApi().lifecycle(e.id, ExamAction.publish);
  if (!context.mounted) return;
  onBusy?.call(false);
  showAppNotice(r.ok ? (online ? t('أُرسل الاختبار للطلاب', 'The exam is sent to students') : t('نُشر الاختبار', 'The exam is published')) : authoringError(r),
      error: !r.ok);
  if (r.ok) onDone?.call();
}

class ExamHubScreen extends StatelessWidget {
  const ExamHubScreen({super.key, this.orgId, this.orgName, this.initialTab = 0, this.loader, this.now});

  /// Opened from an organization's dashboard: only that organization's exams, and new exams are made there.
  final int? orgId;
  final String? orgName;

  /// 0: the stage that fits (Running, else Drafts, else Finished) · 1: Finished (where the older "Results & Correction"
  /// tab led).
  final int initialTab;

  /// Tests: replaces [loadAllExams].
  final Future<AllExamsData> Function()? loader;

  /// Tests and renders: the instant "now" is (null: the clock).
  final DateTime? now;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamHubPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamHubPage extends StatefulWidget {
  const _ExamHubPage(this.page);
  final ExamHubScreen page;

  @override
  State<_ExamHubPage> createState() => _ExamHubScreenState();
}

class _ExamHubScreenState extends State<_ExamHubPage> {
  final _search = TextEditingController();

  /// Bumped on every change a pushed detail page draws (the list, the busy set).
  final _changes = ValueNotifier<int>(0);
  AllExamsData? _data;
  Object? _error;
  HubStage? _stage;
  HubAttentionKind? _focus;
  AllExamsFilter _filter = const AllExamsFilter();
  final Set<int> _busy = {};
  int? _selected;

  @override
  void initState() {
    super.initState();
    _load();
    unawaited(ExamPolicy.load());      // D-1130: read ahead, so New exam opens at once with the platform's defaults
  }

  @override
  void dispose() {
    _search.dispose();
    _changes.dispose();
    super.dispose();
  }

  void _changed(VoidCallback fn) {
    setState(fn);
    _changes.value++;
  }

  Future<void> _load() async {
    try {
      if (widget.page.loader == null) {
        final mode = AppModeController.instance;
        if (!mode.loaded) await mode.ready();
      }
      final orgs = {...staffOrgs(), if (widget.page.orgId != null) widget.page.orgId!: widget.page.orgName ?? ''};
      final d = await (widget.page.loader?.call() ?? loadAllExams(orgs: orgs));
      if (!mounted) return;
      _changed(() {
        _data = hubScoped(d, widget.page.orgId);
        _error = null;
        _stage ??= widget.page.initialTab == 1 ? HubStage.finished : hubInitialStage(_data!, now: widget.page.now);
        // a card whose exams are all dealt with has nothing left to show
        if (_focus != null && !_data!.exams.any((e) => hubInFocus(e, _focus!))) _focus = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e);
      if (_data != null) showAppNotice(ApiException.from(e).message, error: true); // the list stays, the failure still shows
    }
  }

  /// Runs a pushed flow, then reads the list again once the page it started from ([from]: the exam's own page; else the
  /// hub) is on top: whatever it changed shows at once.
  Future<void> _flow(Future<void> Function() open, {HubBackOn? from}) async {
    await open();
    if (!mounted) return;
    if (from != null) return from(_load);
    whenBackOn(context, _load);
  }

  int? get _courseFilter => _filter.courseId == null || _filter.courseId == AllExamsFilter.noCourse ? null : _filter.courseId;

  Future<void> _newExam() {
    final course = _courseFilter;
    final org = widget.page.orgId ?? (course == null ? null : _data?.courseOrgs[course]);
    return _flow(() => openExamCreateWizard(context, orgId: org, courseId: course));
  }

  Future<void> _gradePapers() {
    final d = _data;
    return _flow(() => openGradePapers(context, courses: d == null ? const [] : hubGradePlaces(d), orgNames: staffOrgs(), initialCourseId: _courseFilter));
  }

  /// An attention card: one exam opens straight into its step, several narrow the list to them.
  void _attention(HubAttentionKind k) {
    final d = _data;
    if (d == null) return;
    final exams = d.exams.where((e) => hubInFocus(e, k)).toList();
    if (k == HubAttentionKind.locked && exams.length == 1) {
      // the locked students' list straight away: each opens its report with «فتح الاختبار له» (D-2495)
      final e = exams.single;
      _flow(() => openProctorReport(context, examId: e.id, examTitle: e.displayTitle, currentRound: e.currentRound));
      return;
    }
    if (exams.length == 1) {
      final e = exams.single;
      _act(e, switch (k) {
        HubAttentionKind.locked => HubAction.results,
        HubAttentionKind.toCorrect || HubAttentionKind.inCorrection => HubAction.correct,
        HubAttentionKind.unpublished => HubAction.getResult,
        HubAttentionKind.drafts => HubAction.edit,
      });
      return;
    }
    _search.clear();
    setState(() {
      _filter = const AllExamsFilter();
      _focus = k;
      _selected = null;
    });
  }

  /// One step of [e], through the shared runner: the list is read again when the flow's page is back on top
  /// ([from]: the exam's own page; else the hub), and the row shows busy while a publish or a copy runs.
  Future<void> _act(AllExam e, HubAction a, {HubBackOn? from}) => runHubStep(
        context,
        e,
        a,
        course: _data?.courseName(e) ?? '',
        onDone: _load,
        flow: (open) => _flow(open, from: from),
        onBusy: (on) => _changed(() => on ? _busy.add(e.id) : _busy.remove(e.id)),
      );

  /// A phone: the exam's steps as their own page, kept current while flows run from it.
  void _openPage(AllExam e) {
    Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => HubExamPage(
              examId: e.id,
              changes: _changes,
              exam: () => _data?.exams.where((x) => x.id == e.id).firstOrNull,
              course: () => _data?.courseName(e),
              org: () => _data?.orgName(e),
              busy: () => _busy.contains(e.id),
              now: widget.page.now,
              onAction: (x, a, from) => _act(x, a, from: from),
            )));
  }

  /// Tea2Exams: one line on what the hub holds (the organization's name first when the hub is scoped to one).
  String? get _subtitle {
    final line = t('إلكتروني أو ورقي أو درجات من Excel، بنفس الخطوات ونفس الشكل.', 'Online, on paper or grades from Excel: the same steps and the same look.');
    final org = widget.page.orgName ?? '';
    return org.isEmpty ? line : '$org · $line';
  }

  /// The hero's figures: exams, running now, attempts, and the pass rate (what waits to be graded when the server does
  /// not say who passed).
  List<TeaStat> _stats() {
    final d = _data;
    if (d == null || d.exams.isEmpty) return const [];
    final live = d.exams.where((e) => e.status != 'archived').toList();
    final pass = hubPassPercent(d);
    return [
      (value: appNumber(live.length), label: t('اختبار', 'Exams')),
      (value: appNumber(hubStageCounts(d, now: widget.page.now)[HubStage.running] ?? 0), label: t('جارية الآن', 'Running now')),
      (value: appNumber(d.exams.fold<int>(0, (n, e) => n + e.attempts)), label: t('محاولة', 'Attempts')),
      pass == null
          ? (value: appNumber(d.exams.where((e) => hubInFocus(e, HubAttentionKind.toCorrect)).length), label: t('تنتظر التصحيح', 'To grade'))
          : (value: appPercent(pass.round()), label: t('نسبة النجاح', 'Pass rate')),
    ];
  }

  /// The signed-in account's role; null where there is no auth provider (a test pumping the hub alone).
  String? _role(BuildContext context) {
    try {
      return Provider.of<MyAuthProvider>(context, listen: false).currentUser?.role;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final empty = _data != null && _data!.exams.isEmpty;
    final canGrade = hubGradeKinds().isNotEmpty;
    final canReview = !AppConfig.disableList.contains(kHubRevisionKey);
    void review() => _flow(() => openExamRevision(context, orgId: widget.page.orgId));
    // a wide page carries all three on the hero; a phone keeps the one primary there, the other two in its bar
    final wide = teaWide(context);
    final hero = TeaHero(
      kicker: t('الاختبارات', 'Exams'),
      title: t('كل اختبار تديره في مكان واحد', 'Every exam you run, in one place'),
      subtitle: _subtitle,
      stats: _stats(),
      // D-1134: with no exam at all the empty state carries New exam; two identical primaries on one screen was one too many
      // the Grade Cam control room (D-2341): every non-student account, hidden by `exam.grade_cam`
      below: gradeCamAllowedFor(_role(context)) ? GradeCamEntryRow(role: _role(context)) : null,
      primary: empty ? null : AppButton.hot(key: const ValueKey('exam.hub.new'), label: t('اختبار جديد', 'New exam'), icon: Icons.add_rounded, onPressed: _newExam),
      ghosts: [
        if (canGrade)
          TeaGlass(key: wide ? const ValueKey('exam.hub.quick.grade') : null, label: t('تصحيح أوراق', 'Grade papers'), icon: Icons.document_scanner_outlined, onTap: _gradePapers),
        if (canReview)
          TeaGlass(key: wide ? const ValueKey('exam.hub.start_revision') : null, label: t('مراجعة الدرجات', 'Review grades'), icon: Icons.check_rounded, onTap: review),
      ],
    );
    return T2Scope(
      child: BasePage(
        key: const ValueKey(kExamHubFeatureKey),
        enableFooterWidget: false,
        appBar: AppHeader(
          title: t('الاختبارات', 'Exams'),
          actions: [
            if (!wide && canGrade)
              ChromeIconButton(
                  key: const ValueKey('exam.hub.quick.grade'), icon: Icons.document_scanner_outlined, label: t('تصحيح أوراق', 'Grade papers'), onTap: _gradePapers),
            if (!wide && canReview)
              ChromeIconButton(
                  key: const ValueKey('exam.hub.start_revision'), icon: Icons.compare_arrows_rounded, label: t('مراجعة الدرجات', 'Review grades'), onTap: review),
            AppRefreshAction(onRefresh: _load),
          ],
        ),
        child: ExamHubBody(
          hero: hero,
          data: _data,
          error: _error == null ? null : ApiException.from(_error!).message,
          stage: _stage ?? HubStage.running,
          focus: _focus,
          filter: _filter,
          busy: _busy,
          selectedId: _selected,
          searchController: _search,
          now: widget.page.now,
          onSelect: (e) => setState(() => _selected = e.id),
          onOpen: _openPage,
          onStage: (s) => setState(() {
            _stage = s;
            _selected = null;
          }),
          onFilter: (f) => setState(() {
            _filter = f;
            if (f.query.isEmpty && _search.text.isNotEmpty) _search.clear();
          }),
          onClearFocus: () => setState(() {
            _focus = null;
            _selected = null;
          }),
          onAttention: _attention,
          onAction: (e, a) => _act(e, a),
          onRetry: _load,
          onRefresh: _load,
          onNew: _newExam,
        ),
      ),
    );
  }
}

/// One exam on a phone: its steps on a page of its own. It reads the hub's list through [exam] and redraws on
/// [changes], so a flow run from here shows its result here; an exam no longer in the list closes the page.
class HubExamPage extends StatelessWidget {
  const HubExamPage({
    super.key,
    required this.examId,
    required this.changes,
    required this.exam,
    required this.course,
    required this.org,
    required this.busy,
    required this.onAction,
    this.now,
  });

  final int examId;
  final Listenable changes;
  final AllExam? Function() exam;
  final String? Function() course, org;
  final bool Function() busy;
  final void Function(AllExam, HubAction, HubBackOn) onAction;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: changes,
      builder: (context, _) {
        final e = exam();
        return T2Scope(
          child: BasePage(
            key: ValueKey('exam.hub.page.$examId'),
            enableFooterWidget: false,
            appBar: AppHeader(title: e?.displayTitle ?? t('الاختبار', 'Exam')),
            child: LayoutBuilder(builder: (context, box) {
              final side = AppSpace.gutter(box.maxWidth);
              return ListView(padding: EdgeInsets.fromLTRB(side, AppSpace.md, side, AppSpace.xl), children: [
                if (e == null)
                  AppEmpty(icon: Icons.fact_check_outlined, title: t('هذا الاختبار لم يعد في القائمة', 'This exam is no longer in the list'))
                else
                  HubExamDetail(
                      exam: e, course: course(), org: org(), busy: busy(), now: now, showTitle: false, onAction: (a) => onAction(e, a, (act) => whenBackOn(context, act))),
              ]);
            }),
          ),
        );
      },
    );
  }
}
