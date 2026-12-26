// teacher_sessions_screen.dart
//
// The teacher's course studio, drawn by the shared course page (CourseSpace, the same component as the student's
// course details) as THE COURSE DESK (COURSE_PROFILE_PLAN §1): the slim masthead (back · «My courses» · ⋮), the book
// box (CourseTeacherHero: the course's book holds the six figures and nothing else repeats them), the now strip
// (archived · live now · attendance), then FIVE side tabs (rail ≥ 1000 · compact ≥ 700 · bottom dock):
//   Home (overview)          the Next card, the setup bar, appointments, the weekly schedule, exams, the book shelf
//   Classes (sessions)       the sessions timeline
//   Students (people)        a segment: the students (students) · attendance (class); only the open one is built
//   Announcements            unchanged
//   About (about)            boxes: details (open) · rules and sections (rules) · team · reviews · path · archive
// The old tab ids (deep links, notifications, the hub's opening tab) map onto a tab and a section: courseDeskResolve.
// The course profile's parts load when first opened (D-111, course_profile_hub.dart); Path = the roadmap editor of a
// personal course (D-120). The server's caps decide Edit (course_settings) once the profile is known; a TA opening the
// page from an old profile entry point has it loaded.
//
// REBUILD SCOPING
// ─────────────────────────────────────────────────────────────────────────
// TeacherCourseScreenProvider is a "mega provider" (course header, sessions, per-session materials, upload flags,
// live state) and notifies for all of it. Nothing at the top watches it:
//   • the page is built from a `Selector` over a record of only what the hero / actions / spotlight / side card
//     need (course, reel, session count, the running live session, first-load flag). Records compare
//     structurally, so material uploads and live-flag churn on other sessions never rebuild the hero;
//   • the Sessions tab body (`TeacherSessionsBody`) does its own `watch` — it is the one part that legitimately
//     reacts to almost everything;
//   • the attendance spotlight selects (type, session count) on its own.
// ─────────────────────────────────────────────────────────────────────────

import 'package:flutter_education_app/features/exams/shared/exam_shared.dart' show SharedCourse, SharedInfo;
import 'package:flutter_education_app/features/exams/shared/exam_shared_parts.dart' show showSharedCoursesSheet;
import 'dart:async' show unawaited;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_education_app/features/help/help_info_button.dart' show helpAvailableForMenu, showHelpForPage;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_enrolled_card.dart';
import 'package:flutter_education_app/features/courses/seats/seat_course_requests.dart';
import 'package:flutter_education_app/features/courses/packages_desk/course_packages_desk.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart' show MyAuthProvider;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/design/app_tokens.dart' show AppWidth;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/rating_widget.dart';
import 'package:flutter_education_app/features/attendance/attendance_course_entry.dart';
import 'package:flutter_education_app/features/attendance/attendance_live_screen.dart' show openAttendanceLive;
import 'package:flutter_education_app/features/attendance/attendance_widgets.dart' show showTeacherAttendanceSheet;
import 'package:flutter_education_app/features/attendance/teacher_attendance_controller.dart';
import 'package:flutter_education_app/features/attendance/teacher_attendance_launcher.dart';
import 'package:flutter_education_app/features/courses/course_space/course_space.dart';
import 'package:flutter_education_app/features/courses/course_space/course_teacher_hero.dart';
import 'package:flutter_education_app/features/courses/course_space/course_staff_book.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2Scope;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show RmCourse, kRoadmapTab;
import 'package:flutter_education_app/features/courses/roadmap/roadmap_tab.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/session_form_sheet.dart';
import 'package:flutter_education_app/features/courses/teacher/component/certificate_manager_sheet.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_api.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/home/teacher/schedules/schedules_screen.dart';
import 'package:flutter_education_app/features/courses/student/details/components/share_link.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_api.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_models.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_profile_parts.dart' show CpArchiveTab, CpTeamTab;
import 'package:flutter_education_app/features/courses/course_profile/t1_class_attendance.dart' show ClassAttendancePage;
import 'package:flutter_education_app/features/courses/course_space/course_section_box.dart';
import 'package:flutter_education_app/features/courses/course_space/course_exams_tab.dart';
import 'package:flutter_education_app/features/analytics/teacher/course_analytics_panel.dart';
import 'package:flutter_education_app/features/exams/hub/create/exam_create_wizard.dart' show openExamCreateWizard;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_rules.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_sheets.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_attendance_flag.dart' show courseAttendanceFlagAvailable, showCourseAttendanceFlagSheet;
import 'package:flutter_education_app/features/sessions/teacher/components/course_reel_player.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/sessions_section.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/teacher_course_parts.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_screen.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam, kAllExamsFeatureKey;
import 'package:flutter_education_app/features/exams/workspace/ws_open.dart' show openExamInWorkspace;
import 'package:flutter_education_app/features/exams/hub/hub_course.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The book's tile tint for a header figure: petrol, orange or plain paper only (never purple or pink).
CourseBookTone _bookTone(String? featureKey) => switch (featureKey) {
      'course_stats.students' || 'course_stats.price' => CourseBookTone.petrol,
      'course_stats.rating' => CourseBookTone.orange,
      _ => CourseBookTone.neutral,
    };

const _tabSessions = 'sessions';
const _tabDetails = 'details';
const _tabRules = 'rules';
const _tabStudents = 'students';

/// The desk's seven tabs.
const kDeskHome = kCpTabOverview;
const kDeskSessions = _tabSessions;
const kDeskPeople = 'people';
const kDeskAnnouncements = kCpTabAnnouncements;
const kDeskAbout = 'about';
const kDeskExams = 'exams';
const kDeskAnalytics = 'analytics';
const kDeskProjects = kCpTabProjects;

/// The About tab's boxes, in order (their ids are the old tab ids).
const kDeskAboutBoxes = [_tabDetails, _tabRules, kCpTabTeam, 'reviews', kRoadmapTab, kCpTabArchive];

/// An old tab id (a deep link, a notification, the hub's opening tab, a card's link) → the desk's tab and the section
/// inside it: class / students → Students and that segment; rules · team · archive · path · details → About with
/// that box open; the five tabs map to themselves; anything else → Home.
({String tab, String? section}) courseDeskResolve(String? id) => switch (id) {
      kCpTabClass || _tabStudents => (tab: kDeskPeople, section: id),
      _tabRules || kCpTabTeam || kCpTabArchive || kRoadmapTab || _tabDetails || 'reviews' => (tab: kDeskAbout, section: id),
      kDeskSessions || kDeskAnnouncements || kDeskPeople || kDeskAbout || kDeskHome || kDeskExams || kDeskAnalytics || kDeskProjects => (tab: id!, section: null),
      'lecture' || 'section' => (tab: kDeskSessions, section: null),
      'attendance' || 'certificates' => (tab: kDeskPeople, section: kCpTabClass),
      _ => (tab: kDeskHome, section: null),
    };

/// Opens one of the teacher's OWN courses (a course on this course's path — the backend guarantees it is
/// this teacher's) in the normal course-management screen. Deliberately does NOT reuse the student-facing
/// CourseDetailScreen, which shows an "Enroll" CTA that makes no sense for a teacher looking at their own course.
void _openOwnCoursePreview(BuildContext context, RmCourse course) {
  final stub = TeacherCourse(
    id: course.id,
    titleAr: course.nameAr ?? course.name,
    titleEn: course.nameEn ?? course.name,
    imageUrl: course.imageUrl ?? '',
    totalHours: 0,
    type: 'recorded',
    price: course.finalPrice,
    currency: course.currency,
    expectedHours: 0,
    progress: 0,
  );
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider(
        create: (_) => TeacherCourseScreenProvider(initialCourse: stub),
        child: const TeacherSessionsScreen(),
      ),
    ),
  );
}


/// What the page (everything but the Sessions tab body) depends on.
typedef _PageData = ({
  TeacherCourse course,
  String? reelUrl,
  int sessionCount,
  int liveId,
  String liveName,
  bool loadingAll,
});

_PageData _select(TeacherCourseScreenProvider p) {
  final live = p.sessions.where((s) => s.isLiveActive).firstOrNull;
  return (
    course: p.course,
    reelUrl: p.reelUrl,
    sessionCount: p.sessionCount,
    liveId: live?.id ?? -1,
    liveName: live?.name ?? '',
    loadingAll: p.loadingAllPage,
  );
}

class TeacherSessionsScreen extends StatefulWidget {
  const TeacherSessionsScreen({super.key, this.expandDetails, this.profileHub, this.initialTab});

  /// Open on the Details tab.
  final bool? expandDetails;

  /// The course profile already loaded (an old profile entry point); null → loaded on demand.
  final CourseProfileHub? profileHub;

  /// Open on this tab (sessions · details · announcements · class · team · archive).
  final String? initialTab;

  @override
  State<TeacherSessionsScreen> createState() => _TeacherSessionsScreenState();
}

class _TeacherSessionsScreenState extends State<TeacherSessionsScreen> {
  late final _first = courseDeskResolve(widget.initialTab ?? (widget.expandDetails == true ? _tabDetails : kCpTabOverview));

  /// The open desk tab (one of the five).
  late String _tab = _first.tab;

  /// The old id last asked for (the profile tabs keep a forced tab such as the archive).
  late String? _forced = widget.initialTab;

  /// Students tab: 0 = the students, 1 = attendance.
  late int _peopleSeg = _first.section == kCpTabClass ? 1 : 0;

  /// About tab: the box opened by a link (details by default).
  late String _aboutOpen = _first.tab == kDeskAbout ? _first.section ?? _tabDetails : _tabDetails;

  final _segKey = GlobalKey<CourseSegmentState>();
  final _boxKeys = {for (final id in kDeskAboutBoxes) id: GlobalKey<CourseSectionBoxState>()};

  /// The opening tab was decided (CourseProfileHub.openingTab), or the person / a link chose one.
  late bool _openingDone = widget.initialTab != null || widget.expandDetails == true;

  /// The course profile's parts (announcements · class · team · archive), loaded when one of them opens.
  CourseProfileHub? _hubOrNull;
  CourseProfileHub get _hub => _hubOrNull ??= (widget.profileHub ?? CourseProfileHub(_provider.course.id))
    ..addListener(_onHub);

  void _onHub() {
    if (!mounted) return;
    setState(() {
      // the smart opening tab, once, from the course payload (D-111): unread announcements
      if (_openingDone) return;
      final open = _hubOrNull?.openingTab();
      if (open == null) return;
      _openingDone = true;
      if (open.isNotEmpty) _apply(open);
    });
  }

  /// The course payload's page state (closed · unread announcements) → the profile hub.
  void _seedHub() => _hub.seed(_provider.pageState);

  @override
  void dispose() {
    _hubOrNull?.removeListener(_onHub);
    if (widget.profileHub == null) _hubOrNull?.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait([_provider.refresh(), _hub.refresh()]);
    if (mounted) _seedHub();
  }

  /// First load finished (later refreshes keep the page on screen).
  bool _loaded = false;

  /// Data Lab switched on for this course (DlConfig.enabled); unknown until loaded.
  bool _dataLab = false;

  /// The course's exams with their next step (the Overview's Exams card, Tea1Course); null = not loaded or failed.
  List<AllExam>? _exams;

  Future<void> _loadExams() async {
    final course = _provider.course;
    final list = await loadCourseExams(course.id, orgId: course.org?.id).catchError((_) => null);
    if (mounted) setState(() => _exams = list);
  }

  List<CourseExamItem>? _examItems(String title) => _exams == null
      ? null
      : [
          for (final e in _exams!)
            CourseExamItem(
              id: e.id,
              title: e.displayTitle,
              status: hubStatusText(e),
              action: hubNextLabel(e),
              urgent: hubCourseUrgent(e),
              onAction: () => runHubStep(context, e, hubNextStep(e), course: title, onDone: _loadExams),
              onOpen: () async {
                if (!await openExamInWorkspace(context, e, course: title)) return _openExams(title);
                if (mounted) unawaited(_loadExams());
              },
              sharedCount: e.shared ? e.courseCount : 0,
              managedFrom: e.canManage ? null : '${e.raw['course_title'] ?? e.raw['course_name'] ?? ''}'.trim(),
              onShared: e.shared
                  ? () => showSharedCoursesSheet(
                        context,
                        SharedInfo(
                          courseIds: e.courseIds,
                          shared: true,
                          sharedCount: e.courseCount,
                          courses: [SharedCourse(id: _provider.course.id, title: title, home: e.courseId == _provider.course.id)],
                        ),
                      )
                  : null,
            ),
        ];

  TeacherCourseScreenProvider get _provider => context.read<TeacherCourseScreenProvider>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = _provider;
      provider.refresh().whenComplete(() {
        if (!mounted) return;
        setState(() => _loaded = true);
        _seedHub();
        // the Overview (the opening tab, D-1090) and its spotlight cards read the profile's page block
        _hub.ensure();
      });
      DataLabApi()
          .config(courseId: provider.course.id)
          .catchError((_) => const DlConfig())
          .then((cfg) {
        if (mounted) setState(() => _dataLab = cfg.enabled);
      });
      unawaited(_loadExams());
    });
  }

  // ── Navigation ────────────────────────────────────────────────────────────

  /// Opens an old or new tab id ([courseDeskResolve]): the desk tab, then its segment or its box.
  void _setTab(String id) => setState(() {
    _openingDone = true;
    _apply(id);
  });

  void _apply(String id) {
    final r = courseDeskResolve(id);
    _tab = r.tab;
    _forced = id;
    final section = r.section;
    if (r.tab == kDeskPeople && section != null) _peopleSeg = section == kCpTabClass ? 1 : 0;
    if (r.tab == kDeskAbout && section != null) _aboutOpen = section;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (r.tab == kDeskPeople) _segKey.currentState?.select(_peopleSeg);
      if (r.tab == kDeskAbout && section != null) _boxKeys[section]?.currentState?.open();
    });
  }

  void _openAddSheet() => showSessionFormSheet(context);

  /// The cover's "Preview" pill: the course's intro reel in a dialog.
  void _previewReel(BuildContext context, String url, String poster) => showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: AppWidthBox(
        width: AppWidth.content,
        gutters: false,
        child: CourseReelPlayer(url: url, posterUrl: poster.isNotEmpty ? poster : null),
      ),
    ),
  );

  Future<void> _openEditCourse() async {
    final provider = _provider;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => deferredCourseForm(course: provider.course)),
    );
    // Refresh header + sessions after editing
    await provider.refresh();
  }

  Future<void> _openSchedules() async {
    final provider = _provider;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TeacherSchedulesScreen(course: provider.course)),
    );
    if (mounted) await provider.refreshCourse();
  }

  void _openRules() => showCourseRulesSheet(context, courseId: _provider.course.id, onChanged: _hub.load);

  Future<void> _openExams(String title) async {
    final course = _provider.course;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => deferredTeacherExamHub(courseId: course.id, courseTitle: title, orgId: course.org?.id)),
    );
    if (mounted) unawaited(_loadExams());
  }

  /// The setup bar's next step (D-1090).
  void _onSetupStep(String key) {
    final ar = AppConfig.lang == 'ar';
    final course = _provider.course;
    switch (key) {
      case 'schedule':
        // D-3100: a course sold by package has no course-level times (the server drops the step too)
        if (!course.sellsByPackage) _openSchedules();
      case 'rules':
        _openRules();
      case 'first_exam':
        _openExams((ar ? course.titleAr : course.titleEn) ?? course.titleEn ?? course.titleAr ?? '');
      default:
        _openEditCourse();
    }
  }

  void _openStudents() => _setTab(_tabStudents);

  void _openCertificate(CourseCertificate cert) => showCertificateManagerSheet(
    context,
    courseId: _provider.course.id,
    certificateId: cert.id,
    certificateTitle: cert.title,
    templateUrl: cert.templateUrl,
  );

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return BasePage(
      key: const ValueKey('teacher_sessions'),
      useWebCard: true,
      width: AppWidth.wide,
      child: SafeArea(
        top: false,
        child: Selector<TeacherCourseScreenProvider, _PageData>(
          selector: (_, p) => _select(p),
          builder: (context, d, _) =>
              T2Scope(child: !_loaded && d.loadingAll ? const CourseSpaceSkeleton() : _page(context, d)),
        ),
      ),
    );
  }

  Widget _page(BuildContext context, _PageData d) {
    final course = d.course;
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    final title = (ar ? course.titleAr : course.titleEn) ?? course.titleEn ?? course.titleAr ?? '';
    final description = (ar ? course.descriptionAr : course.descriptionEn) ?? '';
    final reel = d.reelUrl;
    final hasReel = reel != null && reel.isNotEmpty && !AppConfig.disableList.contains('course_hero.reel');
    final live = course.type == 'live';
    final rate = course.rateSummary;
    final me = context.read<MyAuthProvider>().currentUser;
    final hub = _hub;
    // Edit: the server's course_settings once the profile is known; the course's own teacher before that
    final canEdit = hub.profile?.caps.courseSettings ?? true;
    // the Overview's data (D-1090), once the profile is in
    final page = hub.profile?.page;
    final earnings = page?.personal?.earningsWeeks;

    // D-941: the header carries the page's ONE New session, its ONE Edit course and Share; the price and the rating are
    // figures of its stats (the side card that repeated them is gone, D-943)
    final hero = CourseSpaceHeroData(
      title: title,
      subtitle: description,
      imageUrl: course.imageUrl,
      category: course.category == null ? null : (ar ? course.category!.nameAr : course.category!.nameEn),
      isPrivate: course.isPrivate,
      privateLabel: 'course_hero_private'.tr,
      // the teacher sees the course as students do: their own name and picture under the title (D-945)
      teacherName: me?.name,
      teacherImageUrl: me?.imageUrl,
      badges: [
        course.isPublished
            ? CourseSpaceBadge(label: _t('منشورة', 'Published'), color: c.success)
            : CourseSpaceBadge(label: _t('مسودة', 'Draft'), icon: Icons.edit_note_rounded, color: c.warning),
        if (live)
          CourseSpaceBadge(label: _t('بث مباشر', 'Live'), icon: Icons.sensors_rounded, color: c.accent2)
        else if (course.type == 'recorded')
          CourseSpaceBadge(label: _t('دروس مسجّلة', 'Recorded lessons'), icon: Icons.play_circle_outline_rounded),
      ],
      stats: [
        CourseSpaceStat(
          featureKey: 'course_stats.students',
          icon: Icons.groups_outlined,
          value: '${course.studentsCount}',
          label: courseStatNoun(course.studentsCount, 'course_hero_students'),
          onTap: _openStudents,
        ),
        if (earnings != null)
          CourseSpaceStat(
            icon: Icons.account_balance_wallet_outlined,
            value: coursePriceLabel(
              page!.personal!.earningsCurrency == null ? course.currency : AppCurrencyX.fromCode(page.personal!.earningsCurrency),
              page.personal!.earningsTotal ?? 0,
            ),
            label: _t('الأرباح', 'Earnings'),
            bars: earnings,
            barsCaption: _t('آخر 8 أسابيع', 'Last 8 weeks'),
          ),
        CourseSpaceStat(
          featureKey: 'course_stats.sessions',
          icon: Icons.videocam_outlined,
          value: page == null ? '${d.sessionCount}' : '${page.counts.sessionsDone}/${page.counts.sessionsTotal}',
          label: _t('حصة', 'classes'),
          footer: page == null || page.counts.sections == 0
              ? null
              : _t('${page.counts.lectures} محاضرة · ${page.counts.sections} سكشن', '${page.counts.lectures} lectures · ${page.counts.sections} sections'),
        ),
        CourseSpaceStat(
          featureKey: 'course_stats.duration',
          icon: Icons.schedule_rounded,
          value: courseHoursLabel(page == null ? course.totalHours : page.counts.hours),
          label: _t('ساعة', 'hours'),
        ),
        CourseSpaceStat(
          featureKey: 'course_stats.price',
          icon: Icons.sell_outlined,
          value: coursePriceLabel(course.currency, course.finalPrice ?? 0),
          label: _t('السعر', 'price'),
        ),
        if (rate != null && rate.total > 0)
          CourseSpaceStat(
            featureKey: 'course_stats.rating',
            icon: Icons.star_outline_rounded,
            tone: c.accent2,
            value: rate.average.toStringAsFixed(1),
            label: courseRatingCount(rate.total),
          ),
      ],
      cta: CourseSpaceCta(
        primary: CourseSpaceButton(label: 'add_session_btn'.tr, icon: Icons.add_rounded, onTap: _openAddSheet),
        secondary: canEdit
            ? CourseSpaceButton(label: _t('تعديل الدورة', 'Edit course'), icon: Icons.edit_rounded, onTap: _openEditCourse)
            : null,
        icons: [
          CourseSpaceTopAction(
            icon: Icons.ios_share_rounded,
            tooltip: 'course_hero_share'.tr,
            onTap: () => shareCourseLink(context, course.toCourseModel),
          ),
        ],
        // a draft says once why nobody sees it yet
        caption: course.isPublished
            ? null
            : _t('الطلاب لا يرون الدورة حتى تنشرها.', 'Students cannot see the course until you publish it.'),
      ),
    );

    final showRefresh = kIsWeb || MediaQuery.sizeOf(context).width >= Breakpoints.desktop;

    final askDocs = courseAskDocsAction(context, course.id, title);
    final dataLab = _dataLab && !AppConfig.disableList.contains('data_lab.entry')
        ? CourseSpaceTopAction(
            icon: Icons.science_rounded,
            tooltip: 'dl_title'.tr,
            overflow: true,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => deferredDataLab(courseId: course.id, courseTitle: title)),
            ),
          )
        : null;
    final topActions = <CourseSpaceTopAction>[
      if (helpAvailableForMenu(context, 'teacher.session'))
        CourseSpaceTopAction(
          icon: Icons.info_outline_rounded,
          tooltip: _t('معلومات عن هذه الصفحة', 'About this page'),
          onTap: () => unawaited(showHelpForPage(context, 'teacher.session')),
        ),
      // rarer: the ⋮ menu (refresh is pull-to-refresh on phones)
      askDocs,
      ?dataLab,
      // D-1110: the course's attendance switch (every session on, or off except the ones already taken)
      if (canEdit && courseAttendanceFlagAvailable && course.type != 'recorded')
        CourseSpaceTopAction(
          icon: Icons.how_to_reg_rounded,
          tooltip: _t('الحضور في الدورة', 'Course attendance'),
          overflow: true,
          onTap: () => showCourseAttendanceFlagSheet(context, courseId: course.id, onChanged: () => unawaited(_refresh())),
        ),
      if (showRefresh)
        CourseSpaceTopAction(icon: Icons.refresh_rounded, tooltip: 'refresh'.tr, overflow: true, onTap: _refresh),
    ];
    final cta = hero.cta!;
    final heroData = CourseTeacherHeroData(
        title: title,
        subtitle: description,
        crumbRoot: _t('دوراتي', 'My courses'),
        badges: [
          ...hero.badges,
          if (course.isPrivate) CourseSpaceBadge(label: 'course_hero_private'.tr, icon: Icons.lock_rounded, color: c.primary),
        ],
        teacherName: me?.name,
        teacherLine: hero.category,
        teacherImageUrl: me?.imageUrl,
        imageUrl: course.imageUrl,
        primary: cta.primary,
        secondary: cta.secondary,
        icons: cta.icons,
        menu: topActions,
        previewLabel: hasReel ? _t('العرض الأولي', 'Preview') : null,
        onPreview: hasReel ? () => _previewReel(context, reel, course.imageUrl) : null,
        notice: cta.caption,
        onBack: Navigator.of(context).canPop() ? () => Navigator.maybePop(context) : null,
        // CP1: the course as the student's book, opening on the header's own figures (no request of its own)
        book: CourseStaffBookData(
          title: title,
          subject: course.setup.subject?.nameEn ?? course.setup.subject?.nameAr ?? course.category?.nameEn ?? course.category?.nameAr,
          grade: hero.category,
          teacher: me?.name,
          imageUrl: course.imageUrl,
          stats: [
            for (final st in hero.stats)
              if (st.featureKey == null || !AppConfig.disableList.contains(st.featureKey))
                CourseBookStat(
                  icon: st.icon,
                  value: st.value,
                  label: st.label,
                  tone: st.bars != null ? CourseBookTone.orange : _bookTone(st.featureKey),
                  footer: st.footer,
                  bars: st.bars,
                  barsCaption: st.barsCaption,
                  onTap: st.onTap,
                  warn: st.warn,
                ),
          ],
          progress: page != null && page.counts.sessionsTotal > 0
              ? (page.counts.sessionsDone / page.counts.sessionsTotal).clamp(0.0, 1.0)
              : null,
          progressLabel: page != null && page.counts.sessionsTotal > 0
              ? appDigits('cp1_book_done'.tr
                  .replaceAll('{d}', '${page.counts.sessionsDone}')
                  .replaceAll('{t}', '${page.counts.sessionsTotal}'))
              : null,
        ),
      );

    // Tea1Course: the Next card and the draft's steps open the Overview's main column
    final lead = <Widget>[
      if (page != null && page.next != null && !page.next!.liveNow && d.liveId == -1)
        ListenableBuilder(
          listenable: TeacherAttendanceController.instance,
          builder: (context, _) {
            final next = page.next!;
            final running = TeacherAttendanceController.instance.isOpen;
            // D-1110: a session with attendance off offers Sessions instead of Start attendance
            final canAttend = course.type != 'recorded' && next.attendanceEnabled;
            final group = coursePageGroupLabel(page, next.track, next.groupNo);
            final live = course.type != 'recorded';
            return CourseNextCard(
              staff: true,
              title: next.name,
              when: coursePageWhen(next.at),
              at: next.at,
              minutes: next.minutes,
              // "بث مباشر، ٥٠ دقيقة، سكشن ١" (the reference's meta line)
              caption: [
                if (live) _t('بث مباشر', 'Live stream'),
                if ((next.minutes ?? 0) > 0) countText(next.minutes!, ar1: 'دقيقة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes'),
                ?group,
              ].join(_t('، ', ', ')),
              section: next.isSection,
              // the stream starts from here as from the session row (start, then the pre-join page)
              hotLabel: live ? _t('ابدأ البث', 'Start the stream') : null,
              hotIcon: Icons.sensors_rounded,
              onHot: live
                  ? () async {
                      await _provider.startLive(next.id);
                      if (context.mounted) await _provider.joinLive(context, next.id, course.id, 200, false);
                    }
                  : null,
              actionLabel: !canAttend
                  ? _t('الحصص', 'Classes')
                  : running
                  ? _t('الحضور الجاري', 'Attendance running')
                  : _t('ابدأ الحضور', 'Start attendance'),
              actionIcon: canAttend ? Icons.qr_code_2_rounded : Icons.play_lesson_rounded,
              // the same calls as the attendance entry (TeacherAttendanceCourseEntry)
              onAction: !canAttend
                  ? () => _setTab(_tabSessions)
                  : running
                  ? () => openAttendanceLive(context)
                  : () => showTeacherAttendanceSheet(context, next.id, title: next.name),
              onTap: () => _setTab(_tabSessions),
            );
          },
        ),
      if (page?.setup != null)
        CourseSetupBar(
            steps: [for (final st in page!.setup!) if (st.key != 'schedule' || !course.sellsByPackage) st],
            onStep: _onSetupStep, badge: course.isPublished ? null : _t('مسودة', 'Draft'))
    ];

    final readiness = _loaded && page == null
        ? CourseReadinessCard(
            items: [
              CourseReadinessItem(
                label: _t('صورة الغلاف', 'Cover image'),
                done: course.imageUrl.isNotEmpty,
                icon: Icons.image_rounded,
                onTap: _openEditCourse,
              ),
              CourseReadinessItem(
                label: _t('وصف الدورة', 'Description'),
                done: (course.descriptionAr ?? '').trim().isNotEmpty || (course.descriptionEn ?? '').trim().isNotEmpty,
                icon: Icons.notes_rounded,
                onTap: _openEditCourse,
              ),
              if (live && !course.sellsByPackage)
                CourseReadinessItem(
                  label: 'weekly_schedule'.tr,
                  done: course.schedules.isNotEmpty,
                  icon: Icons.calendar_month_rounded,
                  onTap: _openSchedules,
                ),
              CourseReadinessItem(
                label: _t('أضف أول حصة', 'Add the first class'),
                done: d.sessionCount > 0,
                icon: Icons.add_circle_outline_rounded,
                onTap: _openAddSheet,
              ),
              CourseReadinessItem(
                label: _t('انشر الدورة', 'Publish the course'),
                done: course.isPublished,
                icon: Icons.public_rounded,
                onTap: _openEditCourse,
              ),
            ],
          )
        : null;

    final overview = courseOverviewTab(
      hub: hub,
      staff: true,
      desk: true,
      lead: (_) => lead,
      actions: (p) => CourseOverviewActions(
        onOpenSession: (_) => _setTab(_tabSessions),
        onAllSessions: () => _setTab(_tabSessions),
        onNewSession: _openAddSheet,
        // D-3100: the packages desk holds a package course's times
        onEditSchedule: course.type == 'recorded' || course.sellsByPackage ? null : _openSchedules,
        onOpenExams: () => _setTab(kDeskExams),
        examItems: _examItems(title),
        onEditRules: p.caps.courseSettings && !p.closed ? () => _openRules() : null,
        onManageSections: p.caps.manageSection && !p.closed ? () => showCourseSectionsSheet(context, courseId: course.id, onChanged: hub.load) : null,
        onAttendance: p.isStaff ? () => _setTab(kCpTabClass) : null,
        onTeam: () => _setTab(kCpTabTeam),
        onReviews: () => _setTab('reviews'),
        onProjects: () => _setTab(kDeskProjects),
        onEditPath: course.org == null && roadmapAllowedHere(context) ? () => _setTab(kRoadmapTab) : null,
      ),
    );
    final profileTabs = {
      for (final t in courseProfileTabs(
        hub: hub,
        staff: true,
        org: course.org != null,
        enrolled: false,
        forced: _forced,
        onOpenTab: _setTab,
      ))
        t.id: t,
    };
    final announcements = profileTabs[kCpTabAnnouncements];
    final roadmap = course.org == null && roadmapAllowedHere(context)
        ? courseRoadmapTab(courseId: course.id, staff: true, onOpenCourse: (rc) => _openOwnCoursePreview(context, rc))
        : null;

    return CourseSpace(
      hero: hero,
      heroOverride: CourseTeacherHero(data: heroData, withMasthead: false),
      sideTabs: true,
      masthead: _DeskMasthead(data: heroData),
      heroBackground: hasReel
          ? CourseReelPlayer(
              key: ValueKey(reel),
              url: reel,
              posterUrl: course.imageUrl.isNotEmpty ? course.imageUrl : null,
            )
          : null,
      onBack: Navigator.of(context).canPop() ? () => Navigator.maybePop(context) : null,
      onRefresh: _refresh,
      topActions: topActions,
      // the now strip, on every tab
      spotlight: [
        CourseArchiveSpot(hub: hub, onOpenTab: _setTab),
        if (d.liveId != -1)
          CourseSpotlightCard(
            icon: Icons.sensors_rounded,
            title: '${_t('بث مباشر الآن', 'Live now')}: ${d.liveName}',
            subtitle: _t('الحصة تعمل الآن — ادخل الغرفة لإدارة البث', 'The session is running — enter the room to manage the stream'),
            color: c.primary,
            filled: true,
            live: true,
            actionLabel: _t('دخول الغرفة', 'Enter room'),
            actionIcon: DirIcons.login,
            // The same call the session row's join button makes for a running session.
            onAction: () => _provider.joinLive(context, d.liveId, course.id, 100, true),
            onTap: () => _setTab(_tabSessions),
          ),
        // with the page block the Next card starts attendance; the entry stays only as the fallback (and while a web
        // session waits for this phone's location: its card must stay reachable)
        _AttendanceSpot(pageMode: page != null),
      ],
      tabs: [
        CourseSpaceTab(
          id: kDeskHome,
          label: 'cd_tab_home'.tr,
          hint: 'cd_tab_home_hint'.tr,
          icon: Icons.home_outlined,
          builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (readiness != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, 0),
                child: readiness,
              ),
            overview.builder(context),
            // the course's packages: prices, who asked and who paid, accept / decline per package (D-2960); the
            // server answers the course's own teacher only, and a course without packages draws nothing
            CoursePackagesDesk(
              courseId: course.id,
              sellsByPackage: course.sellsByPackage,
              padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.md, kCourseGutter, 0),
            ),
            // the students' booking requests of this course: accept or decline here (D-2910)
            // (the server answers only the course's own teacher: anyone else gets nothing drawn)
            CourseSeatRequestsBlock(
              courseId: course.id,
              padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.md, kCourseGutter, 0),
            ),
            // who is enrolled (X2): the count the page has, the avatars when the Students tab already loaded them
            if (!AppConfig.disableList.contains('course_stats.students'))
              Padding(
                padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.md, kCourseGutter, 0),
                child: CourseEnrolledCard(courseId: course.id, count: course.studentsCount, onShowAll: _openStudents),
              ),
          ]),
        ),
        CourseSpaceTab(
          id: kDeskSessions,
          label: _t('الحصص', 'Classes'),
          hint: 'cd_tab_sessions_hint'.tr,
          icon: Icons.videocam_outlined,
          live: d.liveId != -1,
          builder: (_) => TeacherSessionsBody(onAdd: _openAddSheet),
        ),
        if (!AppConfig.disableList.contains(kAllExamsFeatureKey))
          CourseSpaceTab(
            id: kDeskExams,
            label: 'r2_tab_exams'.tr,
            hint: 'r2_tab_exams_hint'.tr,
            icon: Icons.quiz_outlined,
            builder: (_) => Padding(
              padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, 0),
              child: CourseExamsTab(
                items: CourseExamsTab.needsActionFirst(_examItems(title) ?? const []),
                onNew: () => openExamCreateWizard(context, orgId: course.org?.id, courseId: course.id),
                onOpenHub: () => _openExams(title),
              ),
            ),
          ),
        // the course's projects (D-2760): the page block says whether there is the feature (switch off → no tab)
        if (profileTabs[kCpTabProjects] case final projectsTab?)
          CourseSpaceTab(
            id: kDeskProjects,
            label: projectsTab.label,
            hint: _t('مشاريع الطلاب: التعريف والفرق والتصحيح', 'Student projects: the brief, the teams and the grading'),
            icon: projectsTab.icon,
            featureKey: projectsTab.featureKey,
            builder: projectsTab.builder,
          ),
        CourseSpaceTab(
          id: kDeskPeople,
          label: 'cd_tab_people'.tr,
          hint: 'cd_tab_people_hint'.tr,
          icon: Icons.groups_outlined,
          builder: (_) => _people(hub, course, attendance: profileTabs.containsKey(kCpTabClass)),
        ),
        if (announcements != null)
          CourseSpaceTab(
            id: kDeskAnnouncements,
            label: announcements.label,
            hint: 'cd_tab_ann_hint'.tr,
            icon: announcements.icon,
            count: announcements.count,
            alert: announcements.alert,
            builder: announcements.builder,
          ),
        if (_dataLab && !AppConfig.disableList.contains('data_lab.entry'))
          CourseSpaceTab(
            id: kDeskAnalytics,
            label: 'r2_tab_analytics'.tr,
            hint: 'r2_tab_analytics_hint'.tr,
            icon: Icons.insights_outlined,
            builder: (_) => Padding(
              padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, 0),
              child: CourseAnalyticsPanel(course: course),
            ),
          ),
        CourseSpaceTab(
          id: kDeskAbout,
          label: 'cd_tab_about'.tr,
          hint: 'cd_tab_about_hint'.tr,
          icon: Icons.info_outline_rounded,
          builder: (_) => _about(
            hub,
            course,
            team: profileTabs.containsKey(kCpTabTeam),
            archive: profileTabs.containsKey(kCpTabArchive),
            roadmap: roadmap,
          ),
        ),
      ],
      activeTab: _tab,
      onTab: _setTab,
    );
  }

  /// Students: the big two-segment switch (the students · attendance); only the open segment is built. Without the
  /// attendance part (a role that cannot see it) the students alone.
  Widget _people(CourseProfileHub hub, TeacherCourse course, {required bool attendance}) {
    final students = CourseStudentsTab(course: course);
    return Padding(
      padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, AppSpace.xs),
      child: !attendance
          ? students
          : CourseSegment(
              key: _segKey,
              initialIndex: _peopleSeg,
              onChanged: (i) => _peopleSeg = i,
              items: [
                CourseSegmentItem(label: 'cd_seg_students'.tr, icon: Icons.groups_outlined),
                CourseSegmentItem(label: 'cd_seg_attendance'.tr, icon: Icons.fact_check_outlined),
              ],
              builder: (context, i) => i == 0
                  ? KeyedSubtree(key: const ValueKey('course_desk.students'), child: students)
                  : Column(
                      key: const ValueKey('course_desk.attendance'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // the Overview's attendance card heads the segment
                        CoursePageSpot(
                          hub: hub,
                          builder: (p, page) => Padding(
                            padding: const EdgeInsets.only(bottom: AppSpace.md),
                            child: CourseAttendanceCard(attendance: page.attendance, staff: true),
                          ),
                        ),
                        _HubBody(hub: hub, builder: (p) => ClassAttendancePage(profile: p, onChanged: hub.load)),
                      ],
                    ),
            ),
    );
  }

  /// About: one column of boxes; details open, every other box builds its body only when it opens.
  Widget _about(CourseProfileHub hub, TeacherCourse course, {required bool team, required bool archive, CourseSpaceTab? roadmap}) {
    CourseSectionBox box(String id, {required IconData icon, required String title, required WidgetBuilder builder, Widget? summary}) =>
        CourseSectionBox(
          key: _boxKeys[id],
          icon: icon,
          title: title,
          summary: summary,
          initiallyOpen: _aboutOpen == id,
          builder: builder,
        );
    Widget line(String text) => Builder(
          builder: (context) => Text(text,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: context.colors.textMedium)),
        );
    Widget spot(Widget Function(CoursePage page) b) => CoursePageSpot(hub: hub, builder: (_, page) => b(page));
    return Padding(
      padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, AppSpace.xs),
      child: CourseSectionStack(children: [
        box(
          _tabDetails,
          icon: Icons.info_outline_rounded,
          title: 'cd_box_details'.tr,
          builder: (_) => TeacherCourseDetails(framed: false, showWeeklySchedule: false, course: course, onManageSchedule: course.sellsByPackage ? null : _openSchedules, onManageCertificate: _openCertificate),
        ),
        ParentComponent(
          featureKey: 'course.rules',
          child: box(
            _tabRules,
            icon: Icons.balance_rounded,
            title: 'cd_box_rules'.tr,
            summary: spot((page) => line(page.rules.isEmpty
                ? 'cd_rules_none'.tr
                : countText(page.rules.count, ar1: 'بند واحد', ar2: 'بندان', arFew: '{n} بنود', arMany: '{n} بندًا', en1: '1 rule', en: '{n} rules'))),
            builder: (_) => _HubBody(
              hub: hub,
              builder: (p) {
                final api = CoursePageApi(course.id);
                final canRules = p.caps.courseSettings && !p.closed;
                final canSections = p.caps.manageSection && !p.closed;
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (canRules)
                    ClassRulesCard(api: api, onChanged: hub.load)
                  else if (p.page != null)
                    CourseRulesCard(rules: p.page!.rules, staff: true),
                  if (canSections) ...[const SizedBox(height: AppSpace.md), ClassSectionsCard(api: api, onChanged: hub.load)],
                ]);
              },
            ),
          ),
        ),
        box(
          kCpTabTeam,
          icon: Icons.school_outlined,
          title: 'cd_box_team'.tr,
          summary: spot((page) => line([
                if (page.team.instructor != null) page.team.instructor!.name,
                if (page.team.assistants.isNotEmpty)
                  countText(page.team.assistants.length, ar1: 'مساعد واحد', ar2: 'مساعدان', arFew: '{n} مساعدين', arMany: '{n} مساعدًا', en1: '1 assistant', en: '{n} assistants'),
              ].join(_t('، ', ', ')))),
          builder: (_) => team
              ? _HubBody(hub: hub, builder: (p) => CpTeamTab(profile: p, onChanged: hub.load))
              : spot((page) => CourseTeamCard(page: page, staff: true)),
        ),
        box(
          'reviews',
          icon: Icons.star_outline_rounded,
          title: 'cd_box_reviews'.tr,
          // the average and the count live in the book; the box keeps the bars and the list
          builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            spot((page) => page.personal == null
                ? const SizedBox.shrink()
                : Padding(padding: const EdgeInsets.only(bottom: AppSpace.md), child: CourseReviewsCard(personal: page.personal!))),
            RatingWidget(type: RateType.course, sourceId: course.id.toString(), canEdit: false, compact: false),
          ]),
        ),
        if (roadmap != null)
          box(
            kRoadmapTab,
            icon: Icons.route_rounded,
            title: 'cd_box_path'.tr,
            summary: spot((page) {
              final path = page.personal?.path ?? const <CoursePathStep>[];
              final ar = AppConfig.lang == 'ar';
              return line(path.isEmpty ? 'cd_path_none'.tr : path.map((s) => s.name(ar)).join(' ‹ '));
            }),
            builder: roadmap.builder,
          ),
        if (archive)
          box(
            kCpTabArchive,
            icon: Icons.archive_outlined,
            title: 'cd_box_archive'.tr,
            builder: (_) => _HubBody(hub: hub, builder: (p) => CpArchiveTab(profile: p, onChanged: hub.load)),
          ),
      ]),
    );
  }
}

/// The desk's masthead: flush in the centred group from 700 (the page pads it), the phone's gutter and the status
/// bar below that.
class _DeskMasthead extends StatelessWidget {
  const _DeskMasthead({required this.data});

  final CourseTeacherHeroData data;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => CourseTeacherMasthead(
          data: data,
          padding: box.maxWidth + kCourseGutter * 2 >= AppSideTab.compactFrom ? EdgeInsets.zero : null,
        ),
      );
}

/// A profile part inside a segment or a box: asks the hub for the profile on first build, then draws [builder] (no
/// gutter of its own: the tab pads it).
class _HubBody extends StatefulWidget {
  const _HubBody({required this.hub, required this.builder});

  final CourseProfileHub hub;
  final Widget Function(CourseProfile p) builder;

  @override
  State<_HubBody> createState() => _HubBodyState();
}

class _HubBodyState extends State<_HubBody> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.hub.ensure();
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.hub,
        builder: (context, _) {
          final h = widget.hub;
          final p = h.profile;
          if (p != null) return widget.builder(p);
          if (h.error != null) {
            return AppEmpty(icon: Icons.cloud_off_rounded, title: h.error!, actionLabel: 'retry'.tr, onAction: h.load);
          }
          return const AppListSkeleton(items: 3);
        },
      );
}

/// ONE attendance entry for the whole course: hidden for recorded / empty courses — unless a web session is
/// waiting for this phone's location, then the entry (with its "share location" card) must always be reachable.
class _AttendanceSpot extends StatelessWidget {
  const _AttendanceSpot({this.pageMode = false});

  /// The page block is in: the Next card starts attendance, so this entry shows only while a web session waits for
  /// this phone's location.
  final bool pageMode;

  @override
  Widget build(BuildContext context) {
    final p = context.select<TeacherCourseScreenProvider, (String?, int)>(
      (p) => (p.course.type, p.sessions.length),
    );
    return ListenableBuilder(
      listenable: TeacherAttendanceController.instance,
      builder: (ctx, _) {
        final waiting = TeacherAttendanceController.instance.webLocationRequested;
        if (!waiting && (pageMode || p.$1 == 'recorded' || p.$2 == 0)) return const SizedBox.shrink();
        final sessions = ctx.read<TeacherCourseScreenProvider>().sessions;
        final course = ctx.read<TeacherCourseScreenProvider>().course;
        return TeacherAttendanceCourseEntry(
          padding: EdgeInsets.zero,
          courseId: course.id,
          courseTitle: AppConfig.lang == 'ar' ? (course.titleAr ?? course.titleEn) : (course.titleEn ?? course.titleAr),
          sessions: [
            for (var i = 0; i < sessions.length; i++)
              LauncherSession(id: sessions[i].id, number: i + 1, name: sessions[i].name, date: sessions[i].scheduledAt),
          ],
        );
      },
    );
  }
}
