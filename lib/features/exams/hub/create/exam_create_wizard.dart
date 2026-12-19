// "New exam" in the Exam Hub: ONE wizard. Online (D-661): Where → How → Questions → Settings. On paper (D-697, the
// owner's flow): Where → How → Questions → Answer sheet (four layouts, the best fit for the questions preselected) →
// Bubble form (layouts 2 / 3) → Copies → Students (per student, no course) → Attributes → Paper design → Review. A step
// that does not apply is not shown; the choices so far are always in view and editable (a rail on a wide window, chips on
// a phone), Back and forward keep them, and the device remembers the last ones (`exam_create_prefs.dart`). What is pure
// is in exam_create_logic / offline_flow, the server's one draft in exam_create_sync, the drawn parts in
// exam_create_parts / offline_steps.
//
// The draft exists from the first moment something needs it (the students, the attributes, the paper design, a Google
// Forms import, "Full editor", "Save as a draft") and is the same draft after that, however often the teacher goes Back.
// Leaving asks what to do with it. Paper exams finish in Deliver (`openExamDeliver`), which owns preview, print and email.
library;

import 'dart:async' show unawaited;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/admin/admin_common.dart' show asMapList, t;
import 'package:flutter_education_app/features/rag/rag_learning.dart' show LearningApi, kRagLearningFeatureKey;
import 'package:flutter_education_app/features/exams/shared/exam_shared.dart';
import 'package:flutter_education_app/features/exams/exam_policy.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart' show kProctorPresets, newExamProctorPreset;
import 'package:flutter_education_app/features/exams/exam_info_fields_widgets.dart' show ExamInfoFieldsEditor;
import 'package:flutter_education_app/features/exams/exam_all.dart';
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' show staffOrgs;
import 'package:flutter_education_app/features/exams/exam_authoring.dart';
import 'package:flutter_education_app/features/exams/exam_authoring_screen.dart' show ExamEditorScreen, ExcelImportSheet;
import 'package:flutter_education_app/features/exams/hub/create/create_other_ways.dart';
import 'package:flutter_education_app/features/exams/hub/hub_duplicate.dart' show ExamDuplicateApi, duplicatedExamId, duplicateErrorText;
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show examWorkspaceRoute;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsTab;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart';
import 'package:flutter_education_app/features/exams/exam_forms_import.dart' show GoogleFormsImportSheet, formExamTitle;
import 'package:flutter_education_app/features/exams/exam_gen_api.dart' show genMetaOf, kExamAutoCreateKey;
import 'package:flutter_education_app/features/exams/exam_generate.dart' show ExamGenReview, GenMark, deleteGenItem, regenerateGenItem, sendGenFeedback;
import 'package:flutter_education_app/features/exams/exam_generate_sheet.dart' show GenRejectSheet, GenReviewBar, openExamGenerator;
import 'package:flutter_education_app/features/exams/exam_preview_screen.dart' show openExamPreview;
import 'package:flutter_education_app/features/exams/exam_quick.dart';
import 'package:flutter_education_app/features/exams/exam_quick_screen.dart' show QuickAdvancedPanel, QuickFilePanel, QuickQuestionCard, paperFileExtensions, quickFormsAvailable, quickTypeIcon;
import 'package:flutter_education_app/features/exams/exam_results_screen.dart';
import 'package:flutter_education_app/features/exams/paper/exam_setup.dart';
import 'package:flutter_education_app/features/exams/paper/exam_setup_wizard.dart' show TemplateStepBody;
import 'package:flutter_education_app/features/exams/paper/omr_counts.dart' show omrMinutesText;
import 'package:flutter_education_app/features/exams/paper/bubble/bubble_import_screen.dart' show openBubbleSheetFinder;
import 'package:flutter_education_app/features/exams/paper/templates/omr_template_learn.dart' show openOmrTemplateLearn;
import 'package:flutter_education_app/design/engine/design_engine.dart' show DesignPurpose;
import 'package:flutter_education_app/design/export_layout/layout_api.dart' show LayoutApi;
import 'package:flutter_education_app/features/exams/exam_cover_picker.dart' show ExamCoverEditor;
import 'package:flutter_education_app/features/exams/exam_paper_design_api.dart';
import 'package:flutter_education_app/features/exams/exam_paper_designer.dart' show PaperConflictChoice, blankPaperDoc, openPaperDesigner, paperDocFrom, paperSampleRow, paperStartChoices, showPaperConflictDialog;
import 'package:flutter_education_app/features/exams/exam_paper_bands.dart' show PaperPrintedId;
import 'package:flutter_education_app/features/exams/hub/deliver/exam_deliver_screen.dart' show openExamDeliver;
import 'package:flutter_education_app/features/exams/hub/create/answer_sheet_widgets.dart';
import 'package:flutter_education_app/features/exams/hub/create/attributes_step.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_logic.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_parts.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_prefs.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_sync.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_scope_step.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_audience_step.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_invites.dart' show inviteOutcomeText;
import 'package:flutter_education_app/features/certificates/issue/cert_issue_api.dart' show CertIssueApi;
import 'package:flutter_education_app/features/courses/course_profile/course_page_api.dart' show CoursePageApi;
import 'package:flutter_education_app/features/exams/exam_gen_api.dart' show ExamGenV2Api, GenJob, genResumableOf;
import 'package:flutter_education_app/features/exams/hub/create/marks_exam_sheet.dart' show openMarksExamSheet;
import 'package:flutter_education_app/features/exams/hub/create/offline_steps.dart';
import 'package:flutter_education_app/features/exams/hub/hub_degrees_import_sheet.dart' show openHubDegreesImport;
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart' show kHubImportKey;
import 'package:flutter_education_app/features/exams/hub/create/paper_preview.dart';
import 'package:flutter_education_app/features/exams/hub/create/question_sources.dart';
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import '../tea_sections.dart';

/// Opens the wizard. [courseId] / [orgId] fix or narrow where the exam goes.
Future<void> openExamCreateWizard(BuildContext context, {int? orgId, int? courseId}) async {
  await ExamPolicy.load(orgId: orgId);  // D-1130 / D-1133: the platform's (or the organization's) defaults
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
    // the name the paper setup already uses: the browser's Back belongs to this page, not to a deep link
    settings: const RouteSettings(name: '/exam-setup'),
    builder: (_) => ExamCreateWizard(orgId: orgId, courseId: courseId),
  ));
}

/// Every place an exam can go: the courses, then each organization the person works in, then personal.
List<NewExamPlace> createPlaces(AllExamsData data, Map<int, String> orgs, {int? orgId}) {
  final courses = newExamPlaces(data);
  final personal = courses.removeLast();
  // grouped by space (own courses first), by name inside: the «الدورات» step heads each space (D-2463)
  courses.sort((a, b) {
    final o = (a.orgId ?? -1).compareTo(b.orgId ?? -1);
    return o != 0 ? o : a.name.compareTo(b.name);
  });
  final out = <NewExamPlace>[
    ...courses,
    for (final e in (orgs.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))) (courseId: null, orgId: e.key, name: e.value),
    personal,
  ];
  if (orgId == null) return out;
  final here = [for (final p in out) if (p.orgId == orgId) p];
  return here.isEmpty ? [(courseId: null, orgId: orgId, name: orgs[orgId] ?? t('المؤسسة', 'The organization'))] : here;
}

/// The sheet types as the wizard needs them, so a render can hand them over without a server.
typedef CreateTemplates = ({List<OmrTemplateItem>? items, String? error});

class ExamCreateWizard extends StatelessWidget {
  const ExamCreateWizard({super.key, this.orgId, this.courseId, this.sync, this.placesLoader, this.templatesLoader, this.initialPlan, this.initialStep, this.startedQuestions, this.genApi});
  final int? orgId;
  final int? courseId;

  /// Tests and renders.
  final ExamCreateSync? sync;
  final Future<(List<NewExamPlace>, Map<int, String>)> Function()? placesLoader;
  final Future<CreateTemplates> Function()? templatesLoader;
  final ExamCreatePlan? initialPlan;
  final CreateStep? initialStep;
  final bool? startedQuestions;
  final ExamGenV2Api? genApi;

  @override
  Widget build(BuildContext context) => T2Scope(child: _ExamCreateWizardPage(this));
}

/// The page under the teacher's scope: what it opens from its own context (sheets, dialogs) keeps the teacher's colour.
class _ExamCreateWizardPage extends StatefulWidget {
  const _ExamCreateWizardPage(this.page);
  final ExamCreateWizard page;

  @override
  State<_ExamCreateWizardPage> createState() => _ExamCreateWizardState();
}

class _ExamCreateWizardState extends State<_ExamCreateWizardPage> {
  late final ExamCreateSync _sync = widget.page.sync ?? ExamCreateSync();
  late final ExamAuthoringApi _api = _sync.api;
  final _setupApi = ExamSetupApi();
  late final ExamCreatePlan _plan = widget.page.initialPlan ?? ExamCreatePlan(title: quickKindTitle(QuickKind.quiz));
  final _review = ExamGenReview();
  late final _learning = LearningApi();
  late final _title = TextEditingController(text: _plan.exam.title);

  bool _loading = true;
  String? _loadError;
  List<NewExamPlace>? _places;
  Map<int, String> _orgNames = const {};
  bool _whereNeeded = true;
  CreateStep _step = CreateStep.answer;

  // remembered from this teacher's previous exam (D-661)
  ExamCreatePrefs? _prefs;
  AnswerFormat? _lastAnswer;
  int? _lastTemplate;
  SheetCopies? _lastCopies;
  PaperLayout? _lastLayout;
  List<String> _lastAttributes = const [];
  CreateStep? _furthest;
  bool _busy = false;
  String? _error;
  bool _tried = false;
  final bool _identifierValid = true;   // nothing in the paper flow waits on the identifier plan any more (D-697)
  final _designApi = ExamPaperDesignApi();
  bool _designing = false;
  int _designRev = 0;   // a saved design reloads the print preview

  /// The teacher picked the layout: kept while it fits. Until then it follows the questions (the best fit).
  late bool _layoutPicked = _plan.layout != null;
  List<LockSession> _sessions = const [];
  int? _sessionsFor;

  // scope / certificate pickers (PROCTOR_PLAN A5)
  final _scopeApi = ExamScopeApi();
  List<ScopeSession> _scopeSessions = const [];
  List<ScopeVideo> _scopeVideos = const [];
  List<ScopeCertificate> _certs = const [];
  int? _scopeFor;
  int? _videosFor;
  bool _loadingVideos = false;

  // template
  List<OmrTemplateItem>? _templates;
  List<OmrTemplateItem> _pending = const [];
  String? _templatesError;
  bool _justSent = false;

  /// The teacher chose the bubble form by hand: it stays. Until then the form follows the number of questions.
  late bool _templatePicked = _plan.template != null;

  // questions
  late bool _started = widget.page.startedQuestions ?? _plan.hasContent;
  String _genNotice = '';
  bool _feedbackSent = false;

  /// The course's generation that is still running, or finished and not taken (the bar above the list).
  GenJob? _genJob;
  bool _genLooking = false, _genOpen = false;

  // the end
  bool _published = false;

  bool get _omrOn => !AppConfig.disableList.contains(kExamOmrFeatureKey);
  bool get _identifiersOn => !AppConfig.disableList.contains(kExamIdentifiersFeatureKey);
  bool get _canGenerate => !AppConfig.disableList.contains(kExamAutoCreateKey);
  bool get _answerSheetOn => !AppConfig.disableList.contains(kExamAnswerSheetFeatureKey);

  /// `exam.shared_courses` (D-2463): the «الدورات» multi-select, the «الظهور» step and the Settings step's audience and
  /// purpose. Off, the wizard is exactly the one before.
  bool get _sharedOn => examSharedCoursesOn();
  bool get _guestsOn => !AppConfig.disableList.contains(kExamGuestInvitesKey);

  /// The exam's own courses, the home course first, with their names.
  List<SharedCourse> get _chosen {
    final names = {for (final p in _places ?? const <NewExamPlace>[]) if (p.courseId != null) p.courseId!: p.name};
    return [for (final id in _plan.courseIds) SharedCourse(id: id, title: names[id] ?? (_plan.place?.courseId == id ? _plan.place!.name : '#$id'), home: id == _plan.exam.courseId)];
  }

  /// The steps the teacher sees (T02): «الظهور» lives inside the courses step, and the bubble form inside the first step
  /// (or the answer-sheet step), so the logic's longer list is folded here. How students answer is asked first, and an
  /// exam taken in the app ends on a review, as a printed one does (five steps). Logic stays in `exam_create_logic.dart`.
  List<CreateStep> get _steps {
    final all = createSteps(_plan, whereNeeded: _whereNeeded, omrOn: _omrOn, identifiersOn: _identifiersOn, sharedOn: _sharedOn);
    final hasWhere = all.contains(CreateStep.where);
    // no answer-sheet step to ask it in (`exam.answer_sheet` off): a form still missing after the first step has its own
    final formStep = !all.contains(CreateStep.layout) && (_plan.template == null || _step == CreateStep.template);
    return [
      CreateStep.answer,
      for (final s in all)
        if (s != CreateStep.answer && (s != CreateStep.template || formStep) && !(s == CreateStep.visibility && hasWhere)) s,
      if (!all.contains(CreateStep.review)) CreateStep.review,
    ];
  }

  bool get _visibilityMerged => _whereNeeded && needsVisibilityStep(_plan, sharedOn: _sharedOn);

  /// [createStepReady] for the folded steps: a merged step is ready when every part of it is.
  bool _ready(CreateStep s) {
    bool base(CreateStep x) => createStepReady(x, _plan, identifierValid: _identifierValid, omrOn: _omrOn);
    var ok = base(s);
    if (s == CreateStep.where && _visibilityMerged) ok = ok && base(CreateStep.visibility);
    if ((s == CreateStep.answer || s == CreateStep.layout) && _plan.isBubble && _omrOn) ok = ok && _plan.template != null;
    if ((s == CreateStep.questions || s == CreateStep.layout) && _plan.isBubble && _omrOn && _plan.template != null) ok = ok && !bubbleCheckOf(_plan).blocks;
    return ok;
  }

  /// A tap on a place in the «الدورات» step. With the switch on, courses of one space are ticked and unticked (the first
  /// one ticked is the home course, never shown as such); a course of another space, or a place without a course,
  /// starts over from it.
  void _pickPlace(NewExamPlace p) {
    final home = _plan.exam.courseId;
    final cid = p.courseId;
    final space = _plan.exam.orgId;
    setState(() {
      if (_sharedOn && cid != null && home != null && p.orgId != _plan.place?.orgId && _plan.extraCourseIds.isNotEmpty) {
        // several courses are ticked: a course of another space is refused in words, the ticks stay
        showAppNotice(t('هذه الدورة في مكان آخر. الاختبار الواحد يجمع دورات من المكان نفسه فقط (دوراتك الشخصية أو دورات مؤسسة واحدة)',
            'This course is in another space. One exam joins courses of the same space only (your own courses, or one organization\'s)'), error: true);
        return;
      }
      if (!_sharedOn || cid == null || home == null || p.orgId != _plan.place?.orgId) {
        _plan.setPlace(p);
        return;
      }
      if (cid == home) {
        if (_plan.extraCourseIds.isEmpty) return;   // the last course stays: the step needs one
        final rest = _plan.extraCourseIds.toList();
        final next = (_places ?? const <NewExamPlace>[]).firstWhere((x) => x.courseId == rest.first, orElse: () => (courseId: rest.first, orgId: p.orgId, name: ''));
        _plan.setPlace(next);
        _plan.extraCourseIds = {...rest.skip(1)};
      } else if (_plan.extraCourseIds.contains(cid)) {
        _plan.extraCourseIds = {..._plan.extraCourseIds}..remove(cid);
      } else {
        if (_plan.courseIds.length >= kExamSharedMaxCourses) {
          showAppNotice(examSharedCodeText('too_many_courses')!, error: true);
          return;
        }
        _plan.extraCourseIds = {..._plan.extraCourseIds, cid};
        if (_plan.isPaper) {
          _pickMode(AnswerFormat.online);   // a shared exam is taken online: said, because the way was chosen first
          showAppNotice(xw('xw_p9_shared_online'));
        }
        _plan.exam.scope = const ExamScopeRef.course();      // the extra courses are whole-course: so is the home one
      }
      _plan.normalize();
    });
    _spaceMoved(space);
    unawaited(_loadScopeLists());
  }

  /// The bubble forms belong to a space: after a move to another one its own are read (the chosen form stays if it is
  /// there too, else the best fit is taken).
  void _spaceMoved(int? before) {
    if (before == _plan.exam.orgId || _templates == null) return;
    _templates = null;
    if (_plan.isBubble && _omrOn) unawaited(_loadTemplates());
  }

  /// The chosen courses' students matching [q] (each course's roster, as the teacher already sees it).
  Future<List<AudienceStudent>> _searchStudents(String q) async {
    final api = CertIssueApi();
    final out = <int, AudienceStudent>{};
    await Future.wait([
      for (final c in _plan.courseIds)
        api.students(courseId: c, q: q, size: 10).then((r) {
          for (final s in r.items) {
            out[s.id] = AudienceStudent(id: s.id, name: s.name, hint: s.hint);
          }
        }).catchError((_) {}),
    ]);
    return out.values.toList();
  }

  final Map<int, List<(int, String)>> _groups = {};

  /// The groups of the audience's course, once per course.
  List<(int, String)>? _groupsOf(int? courseId) {
    if (courseId == null) return const [];
    final hit = _groups[courseId];
    if (hit != null) return hit;
    _groups[courseId] = const [];
    CoursePageApi(courseId).sections().then((s) {
      if (mounted) setState(() => _groups[courseId] = [for (final g in s.groups) (g.groupNo, g.labelFor(AppConfig.lang != 'en'))]);
    }).catchError((_) {});
    return null;
  }

  /// Whatever changed (a question added, imported, removed; the layout), a form nobody picked still holds the questions.
  @override
  void setState(VoidCallback fn) => super.setState(() {
        fn();
        final all = _templates;
        if (_plan.isBubble && !_templatePicked && all != null) _plan.template = refitTemplate(_plan, all);
      });

  @override
  void initState() {
    super.initState();
    _seedProctor();
    _load();
  }

  /// A new exam starts from the platform's (or the organization's) hall defaults; a platform that never chose one gives
  /// `off`, and then the wizard proposes the strict hall «صارم» (D-2493: the owner wants new proctored exams strict;
  /// it was `standard`, owner decision 12), also over a `standard` default. While `exam.proctor.strict` is off it
  /// proposes `standard`. Custom defaults, or a teacher who may not change the hall, keep what the server seeds
  /// (nothing is sent).
  bool get _hallOn => !AppConfig.disableList.contains('exam.proctor');

  void _seedProctor() {
    if (_plan.proctorPreset != null || !_hallOn) return;
    final part = ExamPolicy.current.proctor;
    final d = part.defaults.preset;
    if (!part.limits.teacherCanChange || !kProctorPresets.contains(d)) return;
    _plan.proctorPreset = newExamProctorPreset(d, strictOn: !AppConfig.disableList.contains('exam.proctor.strict'));
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<(List<NewExamPlace>, Map<int, String>)> _loadPlaces() async {
    final mode = AppModeController.instance;
    if (!mode.loaded) await mode.ready();
    final orgs = staffOrgs();
    final data = await loadAllExams(orgs: orgs);
    return (createPlaces(data, orgs, orgId: widget.page.orgId), orgs);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    final fixedCourse = widget.page.courseId;
    _plan.answerSheetOn = _answerSheetOn;
    _plan.sharedOn = _sharedOn;
    try {
      if (widget.page.initialPlan != null && widget.page.placesLoader == null) {
        _places = const [];
        _whereNeeded = false;
      } else {
        final (places, orgs) = await (widget.page.placesLoader?.call() ?? _loadPlaces());
        if (!mounted) return;
        _places = places;
        _orgNames = orgs;
      }
      final places = _places ?? const <NewExamPlace>[];
      if (fixedCourse != null) {
        final known = places.where((p) => p.courseId == fixedCourse).firstOrNull;
        _plan.setPlace(known ?? (courseId: fixedCourse, orgId: widget.page.orgId, name: ''));
        // opened from a course: with shared exams on, the «الدورات» step stays (the course ticked) when the same
        // space has another course to add
        final more = known != null && places.any((p) => p.courseId != null && p.courseId != fixedCourse && p.orgId == known.orgId);
        _whereNeeded = _sharedOn && more;
      } else if (places.length == 1) {
        _plan.setPlace(places.first);
        _whereNeeded = false;
      }
    } catch (e) {
      if (!mounted) return;
      if (fixedCourse == null) {
        setState(() {
          _loading = false;
          _loadError = ApiException.from(e).message;
        });
        return;
      }
      // only the course's name was missing: the wizard works without it
      _plan.setPlace((courseId: fixedCourse, orgId: widget.page.orgId, name: ''));
      _whereNeeded = false;
    }
    if (!mounted) return;
    unawaited(_remember());   // never holds the first step back: a slow store only means nothing is preselected
    final steps = _steps;
    final initial = widget.page.initialStep;
    setState(() {
      _loading = false;
      _step = initial != null && steps.contains(initial) ? initial : steps.first;
      _furthest = _step;
    });
    _enter(_step);
  }

  /// This teacher's last choices on this device: the way of taking the exam is preselected while nothing is chosen; the
  /// layout, the copies and the attributes become the defaults of their steps.
  Future<void> _remember() async {
    int uid = 0;
    try {
      uid = context.read<MyAuthProvider>().currentUser?.id ?? 0;
    } catch (_) {
      // no auth in scope (tests, renders): remembered on the device alone
    }
    final prefs = _prefs = ExamCreatePrefs(uid);
    final got = await prefs.load();
    if (!mounted) return;
    final last = got.answer;
    setState(() {
      _lastAnswer = rememberedAnswer(last, omrOn: _omrOn);
      _lastTemplate = got.templateId;
      _lastCopies = got.copies;
      _lastLayout = got.layout;
      _lastAttributes = got.attributes;
      // the answer sheets as last time, while nothing was chosen here (D-687)
      if (got.bubble != null) _plan.bubbleSource = got.bubble!;
      if (got.idSource != null) _plan.idSource = got.idSource!;
      if (_plan.copies == null && got.copies != null) _plan.copies = got.copies;
      // only while the teacher has not answered yet
      if (_plan.answer == null && _lastAnswer != null) _pickAnswer(_lastAnswer!);
    });
    if (_step == CreateStep.answer && _plan.isBubble && _omrOn && _templates == null) unawaited(_loadTemplates());
  }

  void _enter(CreateStep s) {
    if (s == CreateStep.layout) _ensureLayout();
    if (const {CreateStep.answer, CreateStep.layout, CreateStep.template}.contains(s) && _plan.isBubble && _templates == null) _loadTemplates();
    if (s == CreateStep.where || s == CreateStep.publish) unawaited(_loadScopeLists());
    if (s == CreateStep.publish && !_scopeOn) _loadSessions();    // with the scope on, the Where step asked it
    if (s == CreateStep.questions) unawaited(_followGen());
  }

  /// Finds the course's running generation and follows it while this page is open. Quiet: without it there is no bar.
  Future<void> _followGen() async {
    final course = _plan.exam.courseId;
    if (course == null || !_canGenerate || _genLooking || _genOpen) return;
    if (widget.page.genApi == null && widget.page.sync != null) return;   // a render without a server
    final api = widget.page.genApi ?? ExamGenV2Api();
    _genLooking = true;
    final r = await api.list(course);
    final job = r.ok ? genResumableOf(r.map, courseId: course) : null;
    if (mounted && !_genOpen) setState(() => _genJob = job);
    if (job != null && job.active && mounted && !_genOpen) {
      await api.waitFor(job.id,
          cancelled: () => !mounted || _genOpen || _plan.exam.courseId != course,
          onJob: (j) {
            if (mounted && !_genOpen) setState(() => _genJob = j.resumable ? j : null);
          });
    }
    _genLooking = false;
  }

  /// Online or on paper: every other answer is kept, so a sheet chosen earlier stays chosen on the way back.
  void _pickMode(AnswerFormat v) => _plan.setOffline(v != AnswerFormat.online);

  /// T02: the four choices of the first step are the answer format itself; the layout step still refines it.
  void _pickAnswer(AnswerFormat v) {
    if (v == AnswerFormat.online) return _pickMode(v);
    _layoutPicked = true;
    _plan.setAnswer(v);
  }

  /// The layout once the questions are known: kept while it still fits them, else the best fit (D-697). Without the
  /// answer-sheet step (`exam.answer_sheet` off) the best fit is taken as it is.
  void _ensureLayout() {
    if (!_plan.isPaper) return;
    final mix = _plan.mix;
    final l = _plan.layout;
    if (l != null && _layoutPicked && paperLayoutAvailable(l, mix, omrOn: _omrOn)) return;
    final best = recommendedPaperLayout(mix, omrOn: _omrOn);
    if (l == best) return;
    setState(() => _plan.setLayout(best));
  }

  bool get _scopeOn => !AppConfig.disableList.contains(kExamScopeFeatureKey);
  bool get _certOn => !AppConfig.disableList.contains(kExamCertificateLinkFeatureKey);
  bool get _entryOn => !AppConfig.disableList.contains(kCourseEntryExamFeatureKey);

  /// The course's sessions and certificates for the pickers (once per course).
  Future<void> _loadScopeLists() async {
    final id = _plan.exam.courseId;
    if (id == null || id == _scopeFor || !(_scopeOn || _certOn)) return;
    _scopeFor = id;
    final sessions = _scopeOn ? await _scopeApi.sessions(id) : const <ScopeSession>[];
    final certs = _certOn ? await _scopeApi.certificates(id) : const <ScopeCertificate>[];
    if (!mounted || _scopeFor != id) return;
    setState(() {
      _scopeSessions = sessions;
      _certs = certs;
    });
  }

  Future<void> _loadVideos(int sessionId) async {
    if (sessionId == _videosFor) return;
    _videosFor = sessionId;
    setState(() {
      _loadingVideos = true;
      _scopeVideos = const [];
    });
    final v = await _scopeApi.videos(sessionId);
    if (!mounted || _videosFor != sessionId) return;
    setState(() {
      _scopeVideos = v;
      _loadingVideos = false;
    });
  }

  void _setScope(ExamScopeRef s) {
    setState(() => _plan.exam.scope = s);
    if (s.kind == ExamScopeKind.material && s.sessionId != null) unawaited(_loadVideos(s.sessionId!));
  }

  /// The Where step: the place, then (for a course) what in it the exam is about.
  Widget _whereBody() {
    final multi = _sharedOn;
    final where = CreateWhereBody(
      places: _places,
      selected: _plan.place,
      orgNames: _orgNames,
      selectedCourseIds: multi ? _plan.courseIds.toSet() : const {},
      multi: multi,
      onPick: multi
          ? _pickPlace
          : (p) {
              final space = _plan.exam.orgId;
              setState(() => _plan.setPlace(p));
              _spaceMoved(space);
              unawaited(_loadScopeLists());
            },
    );
    if (!_scopeOn || !_plan.hasCourse || _plan.extraCourseIds.isNotEmpty) return where;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      where,
      const SizedBox(height: AppSpace.md),
      ExamScopePicker(
        key: const ValueKey('create.scope'),
        scope: _plan.exam.scope,
        sessions: _scopeSessions,
        videos: _scopeVideos,
        loadingVideos: _loadingVideos,
        locked: _plan.exam.isEntry,
        onChanged: _setScope,
      ),
    ]);
  }

  /// The «الظهور» step: which course pages show the exam (D-2463).
  Widget _visibilityBody() => CreateVisibilityBody(
        key: const ValueKey('create.visibility'),
        courses: _chosen,
        value: _plan.visibility,
        shownIds: _plan.visibility == ExamVisibility.some ? _plan.shownCourseIds : _plan.courseIds.toSet(),
        onChanged: (v) => setState(() {
          if (v == ExamVisibility.some && _plan.visibility != ExamVisibility.some) _plan.shownIds = _plan.courseIds.toSet();
          _plan.visibility = v;
        }),
        onShown: (ids) => setState(() => _plan.shownIds = ids),
      );

  /// The Settings step with the switch on (D-2463): when it starts, who can take it, the purpose, and the invitation.
  Widget _settingsExtras() {
    if (!_sharedOn || !_plan.hasCourse) return _scopeExtras();
    final q = _plan.exam;
    final shared = _plan.extraCourseIds.isNotEmpty;
    final certPicker = ExamCertificatePicker(certificates: _certs, selected: q.certificateId, onChanged: (v) => setState(() => q.certificateId = v));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_plan.isElectronic) ...[
        StartWhenPicker(
          key: const ValueKey('create.when'),
          scheduled: q.startsAt != null,
          onChanged: (v) => setState(() {
            if (!v) {
              q.startsAt = null;
            } else if (q.startsAt == null) {
              final n = DateTime.now().add(const Duration(hours: 1));
              q.startsAt = DateTime(n.year, n.month, n.day, n.hour);
            }
          }),
        ),
        const SizedBox(height: AppSpace.md),
      ],
      PurposePicker(
        key: const ValueKey('create.purpose'),
        value: _plan.purpose,
        shared: shared,
        entryOn: _entryOn,
        entryReason: _plan.isPaper ? examScopeCodeText('entry_online_only') : null,
        certOn: _certOn,
        giveCertificate: _giveCert || q.certificateId != null,
        onGiveCertificate: (v) => setState(() {
          _giveCert = v;
          if (!v) q.certificateId = null;
        }),
        certificatePicker: _certs.isEmpty
            ? Text(t('ما فيه شهادات في الدورة الأساسية للحين. أضفها من صفحة الدورة.', 'The home course has no certificates yet. Add one from the course page.'), style: AppType.meta(context))
            : certPicker,
        onChanged: (v) => setState(() {
          _plan.setPurpose(v);
          if (v != ExamPurpose.finalExam) _giveCert = false;
        }),
      ),
      if (shared && _plan.purpose == ExamPurpose.finalExam && (_giveCert || q.certificateId != null)) ...[
        const SizedBox(height: AppSpace.xs),
        Text(t('تُمنح الشهادة لطلاب الدورة الأساسية فقط', 'The certificate goes to the home course\'s students only'), style: AppType.meta(context)),
      ],
      if (!q.isEntry) ...[
        const SizedBox(height: AppSpace.md),
        AudiencePicker(
          key: const ValueKey('create.audience'),
          audience: _plan.audience,
          courses: _chosen,
          groups: _plan.audience.kind == AudienceKind.group ? _groupsOf(_plan.audience.courseId) : const [],
          guestsOn: _guestsOn,
          search: _searchStudents,
          onChanged: () => setState(() {}),
        ),
        if (_plan.audience.kind == AudienceKind.students)
          AppSwitchTile(
            key: const ValueKey('create.invite_code'),
            title: t('إرسال الرمز في الدعوة', 'Send the code in the invitation'),
            subtitle: t('يُكتب رمز الدخول في رسالة الدعوة إن وضعت رمزًا', 'The access code is written in the invitation, if you set one'),
            value: _plan.inviteSendCode,
            onChanged: (v) => setState(() => _plan.inviteSendCode = v),
          ),
      ],
      const SizedBox(height: AppSpace.md),
    ]);
  }

  bool _giveCert = false;

  /// The Settings step's two extras: the certificate on passing and "this is the course's entry exam".
  Widget _scopeExtras() {
    final hasCourse = _plan.hasCourse;
    final entry = _entryOn && hasCourse;
    final cert = _certOn && hasCourse;
    if (!entry && !cert) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (cert) ExamCertificatePicker(certificates: _certs, selected: _plan.exam.certificateId, onChanged: (v) => setState(() => _plan.exam.certificateId = v)),
      if (entry)
        EntryExamSwitch(
          value: _plan.exam.isEntry,
          enabled: !_plan.isPaper && _plan.extraCourseIds.isEmpty,
          reason: _plan.isPaper ? examScopeCodeText('entry_online_only') : (_plan.extraCourseIds.isNotEmpty ? examSharedCodeText('shared_no_entry') : null),
          onChanged: (v) => setState(() => _plan.exam.setEntry(v)),
        ),
      const SizedBox(height: AppSpace.sm),
    ]);
  }

  Future<void> _loadSessions() async {
    final id = _plan.exam.courseId;
    if (id == null || id == _sessionsFor) return;
    _sessionsFor = id;
    final s = await _api.courseSessions(id);
    if (mounted) setState(() => _sessions = s);
  }

  void _go(CreateStep s) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = s;
      _error = null;
      _tried = false;
      final steps = _steps;
      if (_furthest == null || steps.indexOf(s) > steps.indexOf(_furthest!)) _furthest = s;
    });
    _enter(s);
  }

  /// The steps that read the exam on the server (the student list, the attributes, the paper design): the draft is
  /// brought up to date first.
  Future<void> _open(CreateStep s) async {
    // an exam taken in the app is reviewed from the answers alone: its draft is made by the last button, so the review
    // can still go back and change its courses
    final reads = s == CreateStep.review ? _plan.isPaper : const {CreateStep.identify, CreateStep.attributes, CreateStep.design}.contains(s);
    if (reads && !await _syncDraft()) return;
    if (mounted) _go(s);
  }

  // ── moving ──

  void _back() {
    final steps = _steps;
    final i = steps.indexOf(_step);
    if (i <= 0) {
      _askLeave();
      return;
    }
    _go(steps[i - 1]);
  }

  Future<void> _next() async {
    if (_busy) return;
    final s = _step;
    if (!_ready(s)) {
      setState(() => _tried = true);
      if (s == CreateStep.questions) _showProblem();
      return;
    }
    // the steps after the questions follow the layout
    if (s == CreateStep.questions) _ensureLayout();
    final steps = _steps;
    final i = steps.indexOf(s);
    if (i == steps.length - 1) return _finish();
    await _open(steps[i + 1]);
  }

  /// The draft now matches the answers; false = the error is on the page.
  Future<bool> _syncDraft() async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = await _sync.ensure(_plan);
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _error = e;
    });
    return e == null;
  }

  Future<void> _finish() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    _plan.exam.title = _title.text;
    final e = await _sync.finish(_plan);
    if (!mounted) return;
    if (_sync.examId != null && !_feedbackSent) {
      _feedbackSent = true;
      unawaited(sendGenFeedback(_learning, _review, _review.onSave(_plan.exam.questions)));
    }
    if (e != null) {
      setState(() {
        _busy = false;
        _error = e;
      });
      return;
    }
    setState(() {
      _busy = false;
      _published = true;
    });
    if (_sync.invites.isNotEmpty) {
      final o = inviteOutcomeText(_sync.invites);
      showAppNotice(o.text, error: o.warn);
    }
    unawaited(_prefs?.save(
      answer: _plan.answer,
      templateId: _plan.isBubble ? _plan.template?.id : null,
      bubble: _plan.isBubble ? _plan.bubbleSource : null,
      copies: _plan.asksCopies ? _plan.effectiveCopies : null,
      idSource: _plan.isPaper && _plan.hasCourse ? _plan.idSource : null,
      layout: _layoutPicked ? _plan.layout : null,
      attributes: [for (final a in _plan.attributes) a.key],
    ));
    if (_plan.isPaper) {
      final course = _plan.exam.courseId == null ? '' : (_plan.place?.name ?? '');   // a place without a course is named for the organization
      await openExamDeliver(context, examId: _sync.examId!, title: _plan.exam.title.trim(), courseId: _plan.exam.courseId, course: course);
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<void> _askLeave() async {
    if (await _mayLeave() && mounted) Navigator.of(context).pop();
  }

  /// Asks what to do with the work (save, keep, delete) and does it; true = the page may close.
  Future<bool> _mayLeave() async {
    if (_busy) return false;
    final hasDraft = _sync.examId != null;
    if (!hasDraft && !_plan.hasContent) return true;
    final (errors, perQ) = questionStepErrors(_plan);
    final canSave = errors.isEmpty && perQ.isEmpty;
    final pick = await showAppSheet<CreateLeave>(
        context,
        (ctx) => AppSheetContent(tone: AppTone.warning, icon: Icons.warning_amber_rounded, title: t('الخروج من إنشاء الاختبار؟', 'Leave this exam?'), children: [
              CreateLeaveBody(hasDraft: hasDraft, canSave: canSave, onPick: (v) => Navigator.pop(ctx, v), onStay: () => Navigator.pop(ctx)),
            ]));
    if (pick == null || !mounted) return false;
    switch (pick) {
      case CreateLeave.keep:
        if (canSave) await _sync.ensure(_plan);   // best effort: the draft keeps the latest answers
        return true;
      case CreateLeave.save:
        if (!await _syncDraft() || !mounted) return false;
        showAppNotice(t('حُفظ كمسودة في صفحة الاختبارات', 'Saved as a draft on the Exams page'));
        return true;
      case CreateLeave.delete:
        setState(() => _busy = true);
        final e = await _sync.discard();
        if (!mounted) return false;
        setState(() {
          _busy = false;
          _error = e;
        });
        return e == null;
      case CreateLeave.discard:
        return true;
    }
  }

  // ── template ──

  /// [before]: the ids known before the teacher taught a sheet, to find the one just made.
  Future<void> _loadTemplates({Set<int>? before}) async {
    setState(() => _templatesError = null);
    List<OmrTemplateItem>? got;
    String? error;
    if (widget.page.templatesLoader != null) {
      final r = await widget.page.templatesLoader!();
      got = r.items;
      error = r.error;
    } else {
      final org = _plan.exam.orgId;
      var r = await _setupApi.templates(orgId: org);
      // no exams right in the organization, or a suspended one: the global sheets still
      if (!r.ok && org != null && (r.status == 403 || r.status == 423)) r = await _setupApi.templates();
      if (r.ok) {
        got = [for (final m in asMapList(r.map['items'])) OmrTemplateItem.fromJson(m)];
      } else {
        error = setupErrorText(r);
      }
    }
    if (!mounted) return;
    final all = got;
    setState(() {
      _templatesError = error;
      if (all == null) return;
      final usable = choosableTemplates(all);
      _templates = usable;
      _pending = pendingTemplates(all);
      final made = before == null ? null : [for (final x in all) if (!before.contains(x.id)) x].lastOrNull;
      _justSent = made?.status == 'pending_approval';
      final tid = _plan.template?.id;
      final keep = usable.where((x) => x.id == tid).firstOrNull;
      // then the sheet of the previous bubble exam, if it still holds these questions
      final last = usable.where((x) => x.id == _lastTemplate && (x.questions <= 0 || x.questions >= _plan.questionCount)).firstOrNull;
      _templatePicked = made != null && made.published || _templatePicked && keep != null;
      _plan.template = made != null && made.published ? made : (keep ?? last ?? recommendedTemplate(usable, _plan.questionCount));
      _plan.normalize();
    });
  }

  /// "Import an example sheet": one photo of a sheet the teacher has (D-340 / D-500).
  Future<void> _ownSheet() async {
    final made = await openBubbleSheetFinder(context, orgId: _plan.exam.orgId);
    if (!mounted || made == null) return;
    setState(() {
      _plan.template = made;
      _templatePicked = true;
      _plan.bubbleForm = BubbleFormSource.imported;
      _plan.normalize();
    });
    await _loadTemplates();
  }

  /// "Design a new sheet": a layout learned from an upload (published, or waiting for approval).
  Future<void> _designSheet() async {
    final before = {for (final x in [...?_templates, ..._pending]) x.id};
    final saved = await openOmrTemplateLearn(context);
    if (!mounted || saved != true) return;
    await _loadTemplates(before: before);
    if (mounted && _plan.template != null && !before.contains(_plan.template!.id)) setState(() => _plan.bubbleForm = BubbleFormSource.designed);
  }

  /// Out of the bubble sheet: everything is answered in the question paper (layout 1).
  void _usePaper() {
    setState(() {
      _layoutPicked = true;
      _plan.setLayout(PaperLayout.allInPaper);
    });
  }

  // ── questions ──

  Future<void> _generate() async {
    final q = _plan.exam;
    _genOpen = true;   // the generator follows the job itself while it is open
    // several courses (D-2463): the generator lists every course's content and writes from each one picked
    final got = await openExamGenerator(context,
        courseId: q.courseId!, orgId: q.orgId, avoidPrompts: [for (final x in q.questions) x.prompt], courses: [for (final c in _chosen) (c.id, c.title)]);
    _genOpen = false;
    if (!mounted) return;
    if (got == null || got.items.isEmpty) {
      unawaited(_followGen());   // closed while it was still writing: the bar shows how far it is
      return;
    }
    setState(() => _genJob = null);
    _review.track(got);
    setState(() {
      for (final x in got.questions) {
        _plan.markOrigin(x, QuestionOrigin.generated);
      }
      q.questions.addAll(got.questions);   // appended after whatever came from the other sources (D-717)
      _genNotice = got.notice;
      _started = true;
    });
    final cant = got.questions.where((x) => !bubbleCanHold(x.type)).length;
    showAppNotice(_plan.isBubble && cant > 0
        ? t('أُضيف ${questionsCountText(got.items.length)}، منها ${questionsCountText(cant)} لا تناسب ورقة التظليل', '${questionsCountText(got.items.length)} added; ${questionsCountText(cant)} do not fit a bubble sheet')
        : t('أُضيف ${questionsCountText(got.items.length)}. راجعها قبل النشر', '${questionsCountText(got.items.length)} added. Review them before publishing'));
  }

  List<NewExamPlace> get _markPlaces => [for (final p in _places ?? const <NewExamPlace>[]) if (p.courseId != null) p];

  /// An exam held outside: make it, then the hub's one totals import. The wizard is done either way.
  Future<void> _marksFromExcel() async {
    // asked on the first step, before the course: the marks belong to a course's students, so it is asked here
    var course = _plan.exam.courseId, org = _plan.exam.orgId;
    if (course == null) {
      final p = _markPlaces.length == 1 ? _markPlaces.single : await pickMarksCourse(context, _markPlaces, orgNames: _orgNames);
      if (p == null || !mounted) return;
      course = p.courseId;
      org = p.orgId;
    }
    final made = await openMarksExamSheet(context, api: _api, courseId: course!, orgId: org, title: _plan.exam.title);
    if (made == null || !mounted) return;
    final saved = await openHubDegreesImport(context, examId: made.id, title: made.title);
    if (!mounted) return;
    if (!saved) {
      showAppNotice(t('بقي الاختبار في صفحة الاختبارات، واستورد درجاته متى شئت', 'The exam is on the Exams page; import its marks whenever you like'));
    }
    Navigator.of(context).pop();
  }

  Future<void> _pickFile() async {
    final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: paperFileExtensions);
    if (f == null) return;
    final bytes = kIsWeb || f.path == null ? await f.readAsBytes() : null;
    if (!mounted) return;
    setState(() {
      final q = _plan.exam;
      q.fileName = f.name;
      q.fileBytes = bytes;
      q.filePath = kIsWeb ? null : f.path;
      _plan.normalize();
    });
  }

  Future<void> _importForms() async {
    var done = false;
    await showAppSheet<bool>(
        context,
        (_) => GoogleFormsImportSheet(
              api: _api,
              orgId: _plan.exam.orgId,
              createExam: (form) async {
                final q = _plan.exam;
                // the form names the exam only when it is the first source (D-717): later it only adds questions
                if (!_plan.hasContent) {
                  q.title = formExamTitle(form, q.title);
                  _title.text = q.title;
                }
                final e = await _sync.ensure(_plan);
                done = e == null;
                return QuickResult(examId: _sync.examId, error: e);
              },
            ));
    if (done && mounted) {
      setState(() => _started = true);
      await _refreshImported(QuestionOrigin.forms);
    }
  }

  /// "From an Excel file": the questions on the questions template are read into the same draft, after the others.
  Future<void> _importExcel() async {
    if (!await _syncDraft() || !mounted) return;
    final added = await showAppSheet<bool>(context, (_) => ExcelImportSheet(api: _api, examId: _sync.examId!, sections: const []));
    if (!mounted) return;
    if (added == true) setState(() => _started = true);
    await _refreshImported(QuestionOrigin.excel);
  }

  /// The questions the server holds beyond the written ones; new ones are tagged [origin].
  Future<void> _refreshImported([QuestionOrigin origin = QuestionOrigin.editor]) async {
    final r = await _sync.imported();
    if (r == null || !mounted) return;
    setState(() => _plan.setHeld(r, origin));
  }

  Future<void> _removeHeld(HeldQuestion h) async {
    if (_busy) return;
    setState(() => _busy = true);
    final e = await _sync.removeHeld(h);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (e == null) {
        _plan.held = [for (final x in _plan.held) if (x.placementId != h.placementId) x];
      } else {
        _error = e;
      }
    });
  }

  /// In-app questions, or the ready exam file as the paper. The file cannot sit beside imported questions on the server,
  /// so they are taken off the draft first, after asking; the written ones stay here for the way back.
  Future<void> _setSource(QuickSource s) async {
    final q = _plan.exam;
    if (s == q.source) return;
    if (s == QuickSource.file && _plan.held.isNotEmpty) {
      final ok = await appConfirm(context,
          danger: true,
          confirmLabel: t('استخدم الملف', 'Use the file'),
          message: teaDigits(t('ملف الامتحان يُطبع كما هو، فتُحذف من هذا الاختبار ${questionsCountText(_plan.held.length)} مستوردة. أسئلتك المكتوبة تبقى محفوظة.',
              'The exam file prints as it is, so ${questionsCountText(_plan.held.length)} imported into this exam will be removed. Your written questions are kept.')));
      if (!ok || !mounted) return;
      for (final h in List.of(_plan.held)) {
        await _removeHeld(h);
        if (!mounted || _error != null) return;
      }
    }
    setState(() {
      _started = true;
      q.source = s;
      _plan.normalize();
    });
  }

  Future<void> _openEditor() async {
    if (_busy || !await _syncDraft() || !mounted) return;
    final q = _plan.exam;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: _sync.examId, courseId: q.courseId, orgId: q.orgId)));
    if (mounted) await _refreshImported();
  }

  void _way(CreateQuestionWay w) {
    switch (w) {
      case CreateQuestionWay.automatic:
        _generate();
      case CreateQuestionWay.manual:
        if (_plan.exam.source == QuickSource.questions) {
          setState(() => _started = true);
        } else {
          _setSource(QuickSource.questions);
        }
        _reveal(_typesKey, alignment: 0.6);
      case CreateQuestionWay.file:
        _setSource(QuickSource.file);
      case CreateQuestionWay.forms:
        _importForms();
      case CreateQuestionWay.excel:
        _importExcel();
    }
  }

  void _removeNotHeld() => setState(() {
        final out = bubbleCheckOf(_plan).notHeld.toSet();
        _plan.exam.questions.removeWhere(out.contains);
      });

  bool _reviewing(QuickQuestion x) => _review.supported && _review.isGenerated(x) && !AppConfig.disableList.contains(kRagLearningFeatureKey);

  Future<void> _reject(QuickQuestion x) async {
    final reason = await showAppSheet<String>(context, (_) => const GenRejectSheet());
    if (reason == null || !mounted) return;
    final ref = _review.of(x);
    final v2 = genMetaOf(x) != null;
    final call = _review.reject(x, reason.isEmpty ? null : reason);
    setState(() => _plan.exam.questions.remove(x));
    if (call != null) unawaited(sendGenFeedback(_learning, _review, [call]));
    if (ref != null && v2 && ref.serverN != null) unawaited(deleteGenItem(ref.draftId, ref.serverN!));
  }

  Future<QuickQuestion?> _regenerate(QuickQuestion old) async {
    final ref = _review.of(old);
    if (ref == null || ref.serverN == null) return null;
    final fresh = await regenerateGenItem(ref.draftId, ref.serverN!);
    if (fresh == null || !mounted) return null;
    setState(() {
      final list = _plan.exam.questions;
      final at = list.indexOf(old);
      if (at >= 0) list[at] = fresh;
      _review.replace(old, fresh);
    });
    return fresh;
  }

  // ── the page ──

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget page;
    if (_loading) {
      page = const SafeArea(child: AppListSkeleton(items: 5, withAvatar: false));
    } else if (_loadError != null) {
      page = AppEmpty(icon: Icons.error_outline_rounded, title: _loadError!, actionLabel: t('إعادة المحاولة', 'Try again'), onAction: _load);
    } else if (_published && _plan.isElectronic) {
      page = _done();
    } else if (_published) {
      page = const SafeArea(child: AppListSkeleton(items: 3, withAvatar: false));   // behind Deliver, for the moment it opens
    } else {
      page = _shell();
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_published) {
          Navigator.of(context).pop();
        } else {
          _back();   // the system / browser Back walks the steps, then asks before leaving
        }
      },
      child: T2Scope(child: BasePage(key: const ValueKey('exam.create'), enableFooterWidget: false, child: ColoredBox(color: c.background, child: page))),
    );
  }

  Widget _done() {
    final q = _plan.exam;
    final id = _sync.examId!;
    final nav = Navigator.of(context);
    final where = _plan.place?.name ?? '';
    return CreateDoneBody(
      title: q.title.trim(),
      place: where.isEmpty ? null : where,
      lines: [
        ...createEstimate(_plan),
        (t('يبدأ', 'Opens'), q.startsAt == null ? t('الآن', 'Now') : AppTime.dateTime(q.startsAt!)),
      ],
      onDone: () => nav.pop(),
      onPreview: () => openExamPreview(context, examId: id, title: q.title.trim()),
      onOpen: () => nav.pushReplacement(examWorkspaceOn()
          ? examWorkspaceRoute(examId: id, course: where)
          : MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: id, courseId: q.courseId, orgId: q.orgId))),
      onFollow: () => nav.pushReplacement(examWorkspaceOn()
          ? examWorkspaceRoute(examId: id, course: where, tab: WsTab.students)
          : MaterialPageRoute(builder: (_) => ExamResultsScreen(examId: id, examTitle: q.title.trim(), courseId: q.courseId))),
      onShare: () async {
        await Clipboard.setData(ClipboardData(
            text: teaDigits(t('الاختبار «${q.title.trim()}» متاح الآن في $where على الفهيم.', 'The exam "${q.title.trim()}" is now open in $where on Alfaheem.'))));
        showAppNotice(t('نسخنا الرسالة. الصقها حيث تكلّم طلابك.', 'Message copied. Paste it wherever you talk to your students.'));
      },
    );
  }

  Widget _shell() {
    final steps = _steps;
    final i = steps.indexOf(_step).clamp(0, steps.length - 1);
    final furthestAt = _furthest == null ? i : steps.indexOf(_furthest!);
    final items = <CreateSummaryItem>[];
    var allBeforeReady = true;
    for (var k = 0; k < steps.length; k++) {
      final s = steps[k];
      final ready = _ready(s);
      final locked = _locked(s);
      final reachable = !locked && !_busy && k != i && allBeforeReady && k <= furthestAt + 1;
      items.add(CreateSummaryItem(
        label: _label(s),
        value: createStepValue(s, _plan),
        state: k == i ? CreateItemState.current : (ready && k <= furthestAt ? CreateItemState.done : CreateItemState.todo),
        locked: locked,
        onTap: reachable ? () => _open(s) : (locked ? _lockedNotice : null),
      ));
      if (!ready) allBeforeReady = false;
    }
    final last = i == steps.length - 1;
    final ready = _ready(_step);
    final (title, subtitle) = _texts();
    return ExamCreateShell(
      stepKey: _step,
      items: items,
      index: i,
      stepLabel: _label(_step),
      title: title,
      subtitle: subtitle,
      error: _error,
      hint: ready ? null : _hint(),
      body: _body(),
      bare: _step == CreateStep.answer,
      primaryLabel: last ? (_plan.isElectronic ? t('انشر الاختبار', 'Publish the exam') : t('أنشئ وجهّز الطباعة', 'Create and print')) : xwFill('xw_p9_next', {'step': _label(steps[i + 1])}),
      primaryIcon: last && _plan.isElectronic ? Icons.send_rounded : null,
      // the questions step takes the press even when not ready: it is what shows which question needs what
      onPrimary: _busy || !(ready || _step == CreateStep.questions) ? null : _next,
      busy: _busy,
      backLabel: i == 0 ? t('إغلاق', 'Close') : t('رجوع', 'Back'),
      onBack: _busy ? null : _back,
      onClose: _askLeave,
      // the questions and their marks have a line of their own once that step is done
      estimate: i > steps.indexOf(CreateStep.questions) ? createEstimate(_plan).where((e) => e.$1 != questionsWord() && e.$1 != totalWord()).toList() : createEstimate(_plan),
    );
  }

  /// The stepper's words (T02): the logic's labels, but the merged steps take the names of the design.
  String _label(CreateStep s) => switch (s) {
        CreateStep.where when _visibilityMerged => xw('xw_p7_step_where'),
        CreateStep.answer => xw('xw_p7_step_answer'),
        CreateStep.publish => xw('xw_p7_step_when'),
        CreateStep.visibility => xw('xw_p7_step_where'),
        CreateStep.review when !_plan.isPaper => xw('xw_p9_step_send'),
        _ => createStepLabel(s),
      };

  /// «انسخ اختبارًا سابقًا»: pick an exam, make a draft copy of it (D-665), open it in the editor; the wizard is done.
  Future<void> _copyEarlier() async {
    final e = await pickExamToCopy(context);
    if (e == null || !mounted || !await _mayLeave() || !mounted) return;   // the copy replaces this page: its work is asked about first
    setState(() => _busy = true);
    final r = await ExamDuplicateApi().duplicate(e.id);
    if (!mounted) return;
    setState(() => _busy = false);
    final id = duplicatedExamId(r);
    if (id == null) {
      showAppNotice(r.ok ? t('ما قدرنا نفتح النسخة', 'The copy could not be opened') : duplicateErrorText(r), error: true);
      return;
    }
    showAppNotice(t('سوّينا نسخة مسودة من «${e.displayTitle}»', 'A draft copy of "${e.displayTitle}" is ready'));
    final nav = Navigator.of(context);
    nav.pop();
    await nav.push(examWorkspaceOn() ? examWorkspaceRoute(examId: id) : MaterialPageRoute(builder: (_) => ExamEditorScreen(examId: id, courseId: e.courseId, orgId: e.orgId)));
  }

  /// The place is fixed once its draft exists on the server.
  bool _locked(CreateStep s) => s == CreateStep.where && _sync.examId != null;

  void _lockedNotice() => showAppNotice(t('المسودة أُنشئت بالفعل في هذا المكان. لتغييره ابدأ اختبارًا جديدًا.', 'The draft already exists here. To change this, start a new exam.'));

  (String, String?) _texts() => switch (_step) {
        CreateStep.where when _visibilityMerged => (xw('xw_p7_where_title'), xw('xw_p7_where_sub')),
        CreateStep.where => _sharedOn
            ? (t('لأي الدورات هذا الاختبار؟', 'Which courses is this exam for?'), t('اختر دورة أو أكثر من المساحة نفسها. يؤدي الطالب الاختبار مرة واحدة، وتُحتسب نتيجته في كل دورة مسجَّل فيها.', 'Pick one course or more from the same space. A student takes it once; the result counts in every course they are enrolled in.'))
            : (t('لأي مقرر هذا الاختبار؟', 'Where does this exam belong?'), t('يحدد المكان طلاب الاختبار', 'The place decides who the students are')),
        CreateStep.visibility => (t('أين يظهر الاختبار؟', 'Where does the exam show?'), null),
        CreateStep.answer => (xw('xw_p7_answer_title'), xw('xw_p7_answer_sub')),
        CreateStep.questions => (t('ما الأسئلة؟', 'What are the questions?'), null),
        CreateStep.layout => (t('أين يجيب الطلاب؟', 'Where do students answer?'), null),
        CreateStep.template => (t('نموذج ورقة التظليل', 'The bubble form'), t('ورقة جاهزة، أو استورد ورقة لديك، أو صمّم ورقة جديدة', 'A ready sheet, one you already have, or a new design')),
        CreateStep.publish => (t('متى وكيف يفتح؟', 'When and how does it open?'), null),
        CreateStep.sheets => (t('كم نسخة تُطبع؟', 'Which copies are printed?'), t('نسخة عامة واحدة، أو نسخة باسم كل طالب', 'One generic copy, or one named for each student')),
        CreateStep.identify => (t('من هم الطلاب؟', 'Who are the students?'), t('تُطبع النسخ من القائمة التي ترفعها', 'The copies are printed from the list you upload')),
        CreateStep.attributes => (t('ماذا يُطبع عن كل طالب؟', 'What is printed about each student?'), null),
        CreateStep.design => (t('تصميم الورقة', 'The paper design'), t('الرأس والشعار وبيانات الطالب', 'The header, the logo and the student details')),
        CreateStep.review when !_plan.isPaper => (xw('xw_p9_step_send'), t('اضغط على أي سطر لتغييره', 'Tap any line to change it')),
        CreateStep.review => (t('راجع وأنشئ', 'Review and create'), t('اضغط على أي سطر لتغييره', 'Tap any line to change it')),
      };

  String? _hint() => switch (_step) {
        CreateStep.where => _sharedOn ? t('اختر دورة وحدة على الأقل عشان تكمل', 'Choose at least one course to continue') : t('اختر المكان عشان تكمل', 'Choose a place to continue'),
        CreateStep.visibility => t('اختر دورة وحدة على الأقل عشان تكمل', 'Choose at least one course to continue'),
        CreateStep.publish when !_plan.exam.isEntry && !_plan.audience.ready => t('كمّل «من يؤدي الاختبار؟» عشان تكمل', 'Finish "Who can take it?" to continue'),
        CreateStep.answer when _plan.isBubble && _omrOn => t('اختر ورقة معتمدة للمتابعة', 'Choose an approved sheet to continue'),
        CreateStep.answer => t('اختر طريقة الاختبار للمتابعة', 'Choose how the exam is taken to continue'),
        CreateStep.layout => t('اختر ورقة الإجابة للمتابعة', 'Choose the answer sheet to continue'),
        CreateStep.template => t('اختر ورقة معتمدة للمتابعة', 'Choose an approved sheet to continue'),
        CreateStep.identify => t('ارفع قائمة الطلاب للمتابعة', 'Upload the student list to continue'),
        _ => null,
      };

  Widget _body() => switch (_step) {
        CreateStep.where => _visibilityMerged
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_whereBody(), const SizedBox(height: AppSpace.md), _visibilityBody()])
            : _whereBody(),
        CreateStep.visibility => _visibilityBody(),
        CreateStep.answer => CreateAnswerBody(
            formats: _plan.extraCourseIds.isEmpty ? answerFormatsFor(omrOn: _omrOn) : const [AnswerFormat.online],
            value: _plan.answer,
            lastUsed: _lastAnswer,
            onPick: (v) {
              setState(() {
                // leaving the "exam file" card: back to questions in the app, the file stays for the way back
                if (_plan.exam.isFile && _plan.isElectronic) _plan.exam.source = QuickSource.questions;
                _pickAnswer(v);
              });
              if (_plan.isBubble && _omrOn && _templates == null) unawaited(_loadTemplates());
            },
            file: _plan.exam.isFile && _plan.isElectronic,
            onFile: _plan.held.isNotEmpty
                ? null
                : () => setState(() {
                      _plan.exam.source = QuickSource.file;
                      _started = true;
                      _pickMode(AnswerFormat.online);
                    }),
            onMarks: !_busy && (_plan.hasCourse || _markPlaces.isNotEmpty) && !AppConfig.disableList.contains(kHubImportKey) ? _marksFromExcel : null,
            onCopy: _busy ? null : _copyEarlier,
            below: _plan.isBubble && _omrOn ? _templateBody() : null,
          ),
        CreateStep.questions => _questionsBody(),
        CreateStep.layout => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [CreateLayoutBody(
            options: paperLayoutOptions(_plan.mix, omrOn: _omrOn),
            value: _plan.layout,
            recommended: recommendedPaperLayout(_plan.mix, omrOn: _omrOn),
            lastUsed: _lastLayout,
            mix: _plan.mix,
            onPick: (l) => setState(() {
              _layoutPicked = true;
              _plan.setLayout(l);
              if (_plan.isBubble && _templates == null) unawaited(_loadTemplates());
            }),
          ),
          if (_plan.isBubble && _omrOn) ...[const SizedBox(height: AppSpace.md), _templateBody()],
        ]),
        CreateStep.template => _templateBody(),
        CreateStep.publish => _publishBody(),
        CreateStep.sheets => CreateCopiesBody(
            copies: _plan.effectiveCopies,
            hasCourse: _plan.hasCourse,
            personalAllowed: _plan.personalAllowed,
            whyNotPersonal: t('الملف المرفوع يُطبع كما هو، فلا يحمل اسم الطالب', 'An uploaded file prints as it is, so it cannot carry a name'),
            parts: _plan.copyParts(_plan.effectiveCopies),
            lastUsed: _lastCopies,
            onCopies: (v) => setState(() => _plan.setCopies(v)),
            versions: CreateVersionsPanel(
              plan: _plan,
              onVersions: (n) => setState(() => _plan.versions = n),
              onShuffleQuestions: (v) => setState(() => _plan.shuffleQuestions = v),
              onShuffleOptions: (v) => setState(() => _plan.shuffleOptions = v),
            ),
          ),
        CreateStep.identify => PeopleFileStep(
            examId: _sync.examId!,
            onCount: (n) {
              if (mounted && n != _plan.peopleCount) setState(() => _plan.peopleCount = n);
            },
          ),
        CreateStep.attributes => AttributesStep(
            key: ValueKey('create.attributes.${_sync.examId}.${_plan.effectiveCopies.name}.${_plan.peopleCount}'),
            examId: _sync.examId!,
            courseId: _plan.exam.courseId,
            initial: [for (final a in _plan.attributes) a.key],
            remembered: _lastAttributes,
            idSource: asksIdSource(_plan) ? _plan.idSource : null,
            onIdSource: (v) => setState(() => _plan.idSource = v),
            onChanged: (list) {
              if (mounted) setState(() => _plan.attributes = list);
            },
          ),
        CreateStep.design => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CreatePaperDesignBody(
              designed: _plan.designed,
              attributes: [for (final a in _plan.attributes) a.label],
              busy: _designing,
              onDesign: _designing ? null : _designPaper,
            ),
            if (_sync.examId != null && !AppConfig.disableList.contains('exam.paper_designer')) ...[
              const SizedBox(height: AppSpace.md),
              Text(t('صفحة الغلاف', 'Cover page'), style: AppType.section(context)),
              const SizedBox(height: AppSpace.xs),
              ExamCoverEditor(
                key: ValueKey('create.cover.${_sync.examId}.$_designRev'),
                examId: _sync.examId!,
                title: _plan.exam.title.trim(),
                sample: paperSampleRow(
                    institution: _orgNames[_plan.exam.orgId] ?? '', course: _plan.exam.courseId == null ? '' : (_plan.place?.name ?? ''), title: _plan.exam.title.trim(),
                    date: '', duration: omrMinutesText(_plan.exam.durationMinutes), total: fmtPoints(_plan.totalPoints), instructions: ''),
                orgId: _plan.exam.orgId,
              ),
            ],
            const SizedBox(height: AppSpace.md),
            _printPreview(),
          ]),
        CreateStep.review => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            CreateReviewBody(lines: _reviewLines(), onEdit: _busy ? null : (s) => _locked(s) ? _lockedNotice() : _open(s)),
            if (_plan.isPaper) ...[const SizedBox(height: AppSpace.md), _printPreview()],
          ]),
      };

  /// The server's real page 1 of the sheet it prints (contract §5), the client's header preview when it cannot.
  Widget _printPreview() {
    final fallback = AttributeHeaderPreview(name: '', lines: [for (final a in _plan.attributes) if (a.key != 'name') (a.label, '')]);
    final id = _sync.examId;
    final parts = [if (_plan.wantsAnswerSheet) PreviewPart.nb2, if (_plan.printsBubbleSheets) PreviewPart.bubble];
    if (id == null || parts.isEmpty) return fallback;
    return PaperPreviewPane(
      key: ValueKey('create.preview.$id.$_designRev'),
      examId: id,
      parts: parts,
      attributes: [for (final a in _plan.attributes) a.key],
      fallback: fallback,
    );
  }

  /// Each step taken, in a line: tapping one goes back to it with every answer kept.
  List<ReviewLine> _reviewLines() => [
        for (final s in _steps)
          if (s != CreateStep.review && createStepValue(s, _plan) != null) (step: s, label: _label(s), value: createStepValue(s, _plan)!),
      ];

  /// The paper's design (D-196) in the design engine, with this exam's attributes in the sample header; saved on the
  /// draft, so Deliver prints with it.
  Future<void> _designPaper() async {
    final id = _sync.examId;
    if (id == null) return;
    setState(() => _designing = true);
    try {
      final held = await _designApi.load(id);
      var doc = held?.document;
      if (doc == null) {
        final r = await LayoutApi.instance.starters(purpose: DesignPurpose.examPaper);
        final choices = r.ok ? paperStartChoices(r.data!, const []) : const [];
        doc = choices.isEmpty ? blankPaperDoc(purpose: DesignPurpose.examPaper) : paperDocFrom(choices.first.document, purpose: DesignPurpose.examPaper);
      }
      if (!mounted) return;
      final q = _plan.exam;
      final sample = paperSampleRow(
        institution: _orgNames[q.orgId] ?? '',
        course: q.courseId == null ? '' : (_plan.place?.name ?? ''),
        title: q.title.trim(),
        date: '',
        duration: omrMinutesText(q.durationMinutes),
        total: fmtPoints(_plan.totalPoints),
        instructions: '',
        identifiers: [
          for (final a in _plan.attributes)
            if (a.key != 'name') PaperPrintedId(labelAr: a.label, labelEn: a.label),
        ],
      );
      final out = await openPaperDesigner(context, purpose: DesignPurpose.examPaper, title: q.title.trim(), initial: doc, sample: sample, orgId: q.orgId);
      if (out == null || !mounted) return;
      var r = await _designApi.save(id, document: out, cover: held?.cover, version: held?.version ?? 0);
      if (!mounted) return;
      if (r.conflict) {
        final pick = await showPaperConflictDialog(context);
        if (!mounted || pick == null || pick == PaperConflictChoice.reload) return;
        final cur = await _designApi.load(id);
        if (!mounted || cur == null) return;
        r = await _designApi.save(id, document: out, cover: cur.cover, version: cur.version);
        if (!mounted) return;
      }
      if (!r.ok) {
        showAppNotice(r.error ?? t('تعذّر حفظ التصميم', 'Could not save the design'), error: true);
        return;
      }
      setState(() {
        _plan.designed = true;
        _designRev++;
      });
    } finally {
      if (mounted) setState(() => _designing = false);
    }
  }

  /// «اختر ورقة أكبر»: the smallest form with room for every question; from then on it follows them.
  VoidCallback? _largerSheet() {
    final x = largerTemplate(_plan, _templates ?? const []);
    return x == null
        ? null
        : () => setState(() {
              _templatePicked = false;
              _plan.template = x;
              _plan.bubbleForm = BubbleFormSource.template;
              _plan.normalize();
            });
  }

  Widget _templateBody() {
    final check = bubbleCheckOf(_plan);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CreateBubbleSourceBody(value: _plan.bubbleSource, onPick: (v) => setState(() => _plan.bubbleSource = v)),
      const SizedBox(height: AppSpace.sm),
      CreateBubbleWays(onImport: _ownSheet, onDesign: _designSheet),
      const SizedBox(height: AppSpace.md),
      TemplateStepBody(
        templates: _templates,
        error: _templatesError,
        selectedId: _plan.template?.id,
        onPick: (x) => setState(() {
          _templatePicked = true;
          _plan.template = x;
          _plan.bubbleForm = BubbleFormSource.template;
          _plan.normalize();
        }),
        onRetry: _loadTemplates,
        onLearn: null,
        onOwnSheet: null,   // "Import an example sheet" above
        onPaperOnly: _usePaper,
      ),
      // what is waiting comes after what can be used now
      if (_pending.isNotEmpty || _justSent) ...[
        const SizedBox(height: AppSpace.sm),
        CreatePendingTemplates(items: _pending, justSent: _justSent),
      ],
      if (_plan.ownSheet) ...[const SizedBox(height: AppSpace.sm), const CreateOwnSheetNote()],
      if (_plan.template != null && check.speaks) ...[const SizedBox(height: AppSpace.sm), CreateBubbleProblems(check: check, onLarger: _largerSheet())],
    ]);
  }

  Widget _questionsBody() {
    final c = context.colors;
    final q = _plan.exam;
    final job = _genJob;
    final jobBar = job == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpace.md),
            child: CreateGenJobBar(
              key: const ValueKey('create.gen_job'),
              ready: job.progress.readyCount,
              total: job.progress.total,
              percent: job.progress.percent,
              running: job.active,
              onTap: _busy ? null : _generate,
            ),
          );
    // the layout follows the questions (D-697): only an exam made the D-661 way, its bubble sheet chosen first, is held to it
    final bubble = _plan.isBubble && _plan.layout == null;
    if (!_started) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (bubble) ...[const CreateBubbleRules(), const SizedBox(height: AppSpace.md)],
        if (_plan.answerBooklet) ...[const CreateTableRules(), const SizedBox(height: AppSpace.md)],
        ?jobBar,
        CreateQuestionWayBody(onPick: _way, hasCourse: _plan.hasCourse, canGenerate: _canGenerate, canImportForms: quickFormsAvailable, bubble: bubble),
      ]);
    }
    final (rawErrors, perQ) = _tried ? questionStepErrors(_plan) : (const <String>[], const <int, List<String>>{});
    final check = bubbleCheckOf(_plan);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppField(key: const ValueKey('create.title'), controller: _title, label: t('اسم الاختبار', 'Exam name'), onChanged: (v) => setState(() => q.title = v)),
      const SizedBox(height: AppSpace.sm),
      if (bubble) ...[const CreateBubbleRules(), const SizedBox(height: AppSpace.sm)],
      if (bubble && _plan.answerSheetOn) ...[
        TeaBanner(
          key: const ValueKey('create.bubble.written'),
          icon: Icons.edit_note_rounded,
          text: t('الأسئلة الكتابية (رقم، كلمة، إجابة قصيرة أو طويلة) تُطبع في ورقة إجابة منفصلة يقرؤها الماسح.',
              'Written questions (a number, a word, a short or long answer) go on a separate answer sheet the scanner reads.'),
        ),
        const SizedBox(height: AppSpace.sm),
      ],
      if (_plan.answerBooklet) ...[const CreateTableRules(), const SizedBox(height: AppSpace.sm)],
      if (check.blocks) ...[
        CreateBubbleProblems(check: check, onRemove: _removeNotHeld, onNormal: _usePaper, onEditor: _openEditor, onLarger: _largerSheet()),
        const SizedBox(height: AppSpace.xs),
      ],
      if (q.isFile) ...[
        QuickFilePanel(fileName: q.fileName, points: q.filePoints, offline: _plan.isPaper, onPick: _busy ? null : _pickFile, onPoints: (v) => setState(() => q.filePoints = v)),
        const SizedBox(height: AppSpace.sm),
        CreatePaperFileChoice(usingFile: true, questionsKept: q.questions.length, onTap: _busy ? null : () => _setSource(QuickSource.questions)),
      ] else ...[
        if (_genNotice.isNotEmpty)
          Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm), child: TeaBanner(icon: Icons.info_outline_rounded, color: c.warning, text: _genNotice)),
        CreateSourceBar(
          bubble: bubble,
          onWrite: _busy ? null : () => _addQuestion('mcq_single'),
          onGenerate: _plan.hasCourse && _canGenerate && !_busy ? _generate : null,
          onForms: quickFormsAvailable && !_busy ? _importForms : null,
          onExcel: _busy ? null : _importExcel,
        ),
        const SizedBox(height: AppSpace.md),
        ?jobBar,
        QuestionListHead(count: _plan.questionCount, total: marksCountText(_plan.totalPoints)),
        AppSpace.gapSm,
        ..._questionRows(perQ),
        if (q.questions.isEmpty && _plan.held.isEmpty)
          AppEmpty(icon: Icons.post_add_rounded, title: t('أضف أول سؤال', 'Add the first question'), message: t('اكتب سؤالًا، أو أضف أسئلة من مصدر آخر', 'Write one, or add questions from another source')),
        Text(key: _typesKey, t('أضف سؤالًا من نوع', 'Add a question of type'), style: AppType.label(context).copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final ty in bubble ? [...kBubbleQuestionTypes, if (_plan.answerSheetOn) ...kWrittenQuestionTypes] : quickQuestionTypes)
            AppChip(key: ValueKey('create.add.$ty'), icon: quickTypeIcon(ty), label: quickTypeLabel(ty), onTap: () => _addQuestion(ty)),
        ]),
        if (!bubble) ...[
          const SizedBox(height: AppSpace.md),
          CreatePaperFileChoice(usingFile: false, onTap: _busy ? null : () => _setSource(QuickSource.file)),
        ],
      ],
      if (_tried && rawErrors.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(key: _problemKey, icon: Icons.error_outline_rounded, color: c.danger, text: rawErrors.map(quickCodeText).join('\n')),
      ],
      if (_tried && rawErrors.isEmpty && perQ.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: t('أكمل الأسئلة المعلّمة', 'Complete the marked questions')),
      ],
    ]);
  }

  /// The written questions open for editing; the others are closed rows. A new one opens, one with a problem stays open.
  final Set<QuickQuestion> _editing = Set.identity();

  final GlobalKey _typesKey = GlobalKey();
  final GlobalKey _problemKey = GlobalKey();

  void _addQuestion(String type) {
    final x = QuickQuestion.ofType(type);
    setState(() {
      _plan.exam.questions.add(x);
      _editing
        ..clear()
        ..add(x);
    });
    _reveal(GlobalObjectKey(x));
  }

  /// Brings part of the questions step into sight after the next frame: on a phone it is usually below the fold.
  void _reveal(GlobalKey key, {double alignment = 0.1}) => WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = key.currentContext;
        if (!mounted || at == null) return;
        Scrollable.ensureVisible(at, alignment: alignment, duration: AppMotion.of(context).base, curve: AppMotion.curve);
      });

  /// «Next» with something missing goes to the first question that needs work, or to the message.
  void _showProblem() {
    final (rawErrors, perQ) = questionStepErrors(_plan);
    final marked = [for (final e in perQ.entries) if (e.value.isNotEmpty) e.key]..sort();
    final questions = _plan.exam.questions;
    _reveal(rawErrors.isEmpty && marked.isNotEmpty && marked.first < questions.length ? GlobalObjectKey(questions[marked.first]) : _problemKey);
  }

  /// The one list (D-717): written questions as rows that open to their editor, held ones (imports) as compact cards, each with where it
  /// came from and up / down; numbered in the exam's order.
  List<Widget> _questionRows(Map<int, List<String>> perQ) {
    final q = _plan.exam;
    final entries = _plan.entries;
    final out = <Widget>[];
    for (var k = 0; k < entries.length; k++) {
      final e = entries[k];
      final up = k == 0 || _busy ? null : () => setState(() => _plan.moveEntry(k, k - 1));
      final down = k == entries.length - 1 || _busy ? null : () => setState(() => _plan.moveEntry(k, k + 1));
      final h = e.held;
      if (h != null) {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.sm),
          child: HeldQuestionCard(
            number: k + 1,
            question: h,
            marks: marksCountText(h.points),
            onUp: up,
            onDown: down,
            onRemove: _busy ? null : () => _removeHeld(h),
            onEdit: _busy ? null : _openEditor,
          ),
        ));
        continue;
      }
      final x = e.local!;
      final i = q.questions.indexOf(x);
      final hasProblem = (perQ[i] ?? const []).isNotEmpty;
      if (x.prompt.trim().isEmpty || hasProblem) _editing.add(x); // stays open while it is typed into
      final open = _editing.contains(x);
      final remove = _reviewing(x) ? () => _reject(x) : () => setState(() => q.questions.remove(x));
      out.add(Padding(
        key: GlobalObjectKey(x),
        padding: const EdgeInsets.only(bottom: AppSpace.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_reviewing(x))
            GenReviewBar(
              key: ObjectKey(_review.of(x)),
              mark: _review.of(x)!.mark,
              onAccept: () => setState(() => _review.mark(x, GenMark.accepted)),
              onEdit: () => setState(() => _review.mark(x, GenMark.edited)),
              onReject: () => _reject(x),
              meta: genMetaOf(x),
              onRegenerate: genMetaOf(x) == null ? null : () => _regenerate(x),
            ),
          if (!open)
            QuestionRowCard(
              key: ValueKey('create.entry.$k'),
              number: k + 1,
              prompt: x.prompt,
              type: x.type,
              origin: _plan.originOf(x),
              marks: marksCountText(x.points),
              onUp: up,
              onDown: down,
              onRemove: remove,
              editKey: ValueKey('create.entry.$k.edit'),
              onEdit: () => setState(() => _editing.add(x)),
            )
          else ...[
            CreateEntryStrip(
                key: ValueKey('create.entry.$k'),
                origin: _plan.originOf(x),
                onUp: up,
                onDown: down,
                onDone: hasProblem || x.prompt.trim().isEmpty ? null : () => setState(() => _editing.remove(x))),
            QuickQuestionCard(
            key: ObjectKey(x),
            index: k,
            question: x,
            orgId: q.orgId,
            courseId: q.courseId,
            errors: perQ[i] ?? const [],
            onChanged: () => setState(() {}),
            onRemove: remove,
            ),
          ],
        ]),
      ));
    }
    return out;
  }

  Widget _publishBody() {
    final c = context.colors;
    final errors = publishStepErrors(_plan);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _settingsExtras(),
      CreatePublishBody(
        plan: _plan,
        onPaperPlan: (v) => setState(() {
          _plan.paperPlan = v;
          _plan.normalize();
        }),
        onVersions: (n) => setState(() => _plan.versions = n),
        onShuffleQuestions: (v) => setState(() => _plan.shuffleQuestions = v),
        onShuffleOptions: (v) => setState(() => _plan.shuffleOptions = v),
        electronicDetail: QuickAdvancedPanel(open: true, totalText: marksCountText(_plan.totalPoints), exam: _plan.exam, sessions: _sessions, lessonLock: !_scopeOn, onChanged: () => setState(() {}), onFullEditor: _busy ? null : _openEditor),
        proctorPreset: _plan.proctorPreset ?? ExamPolicy.current.proctor.defaults.preset,
        onProctorPreset: _hallOn ? (v) => setState(() => _plan.proctorPreset = v) : null,
        proctorLimits: ExamPolicy.current.proctor.limits,
      ),
      if (_plan.isElectronic) ...[
        const SizedBox(height: AppSpace.md),
        ExamInfoFieldsEditor(
          key: const ValueKey('create.info_fields'),
          fields: _plan.infoFields,
          onChanged: (v) => setState(() => _plan
            ..infoFields = v
            ..infoFieldsEdited = true),
        ),
      ],
      if (errors.isNotEmpty) ...[
        const SizedBox(height: AppSpace.sm),
        TeaBanner(icon: Icons.error_outline_rounded, color: c.danger, text: errors.map(quickCodeText).join('\n')),
      ],
    ]);
  }
}
