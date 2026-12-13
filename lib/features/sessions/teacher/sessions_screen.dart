// teacher_sessions_screen.dart
//
// The teacher's course studio, drawn by the shared course page (CourseSpace, the same component as the student's
// course details): hero · spotlight (archived · live now · attendance · setup checklist) · quick actions · tabs Sessions ·
// Announcements · Class · Team · Archive · Path · About (the course profile's parts are tabs of THIS page, D-111,
// course_profile_hub.dart, loaded when first opened; Path = the roadmap editor of a personal course, D-120,
// shared/roadmap/roadmap_tab.dart). The header carries New session · Edit course · Share and the price / rating figures
// (D-941, D-943: no side card repeats them). The server's caps decide Edit (course_settings) once the profile is known; a TA opening the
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

import 'dart:async' show unawaited;
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_education_app/features/help/help_info_button.dart' show helpAvailableForMenu, showHelpForPage;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/sessions/teacher/sessions_provider.dart';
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
import 'package:flutter_education_app/features/courses/course_profile/t1_class_parts.dart';
import 'package:flutter_education_app/features/courses/course_profile/t1_class_rules.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_page_sheets.dart';
import 'package:flutter_education_app/features/courses/course_profile/course_attendance_flag.dart' show courseAttendanceFlagAvailable, showCourseAttendanceFlagSheet;
import 'package:flutter_education_app/features/sessions/teacher/components/course_reel_player.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/sessions_section.dart';
import 'package:flutter_education_app/features/sessions/teacher/components/teacher_course_parts.dart';
import 'package:flutter_education_app/features/sessions/teacher/students/course_student_screen.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam;
import 'package:flutter_education_app/features/exams/hub/hub_course.dart';
import 'package:flutter_education_app/features/exams/hub/hub_logic.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

/// The book's tile colour for a header figure (CP1): petrol-friendly accents, never the purple one.
AppAccent _bookAccent(String? featureKey) => switch (featureKey) {
      'course_stats.students' => AppAccent.mint,
      'course_stats.sessions' => AppAccent.pink,
      'course_stats.duration' => AppAccent.sky,
      'course_stats.price' => AppAccent.lime,
      _ => AppAccent.sun,
    };

const _tabSessions = 'sessions';
const _tabDetails = 'details';
const _tabRules = 'rules';
const _tabStudents = 'students';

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
  late String _tab = widget.initialTab ?? (widget.expandDetails == true ? _tabDetails : kCpTabOverview);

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
      if (open.isNotEmpty) _tab = open;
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
              onOpen: () => _openExams(title),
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

  void _setTab(String id) => setState(() {
    _tab = id;
    _openingDone = true;
  });

  /// Tea1Course's tab row also has "Rules and sections" and "Students" between Attendance and Team (Tea1Class), both
  /// worked in place.
  List<CourseSpaceTab> _withStaffTabs(List<CourseSpaceTab> tabs, {required CourseProfileHub hub, required TeacherCourse course}) {
    final extra = [
      CourseSpaceTab(
        id: _tabRules,
        label: _t('القواعد والسكاشن', 'Rules and sections'),
        icon: Icons.balance_rounded,
        builder: (_) => CourseProfileTabBody(
          hub: hub,
          builder: (p) {
            final page = p.page;
            final api = CoursePageApi(course.id);
            final canRules = p.caps.courseSettings && !p.closed;
            final canSections = p.caps.manageSection && !p.closed;
            return ClHalves(start: [
              if (canRules)
                ClassRulesCard(api: api, onChanged: hub.load)
              else if (page != null)
                CourseRulesCard(rules: page.rules, staff: true),
            ], end: [
              if (canSections) ClassSectionsCard(api: api, onChanged: hub.load),
            ]);
          },
        ),
      ),
      CourseSpaceTab(
        id: _tabStudents,
        label: _t('الطلاب', 'Students'),
        icon: Icons.groups_outlined,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(kCourseGutter, AppSpace.xs, kCourseGutter, AppSpace.xs),
          child: CourseStudentsTab(course: course),
        ),
      ),
    ];
    final at = tabs.indexWhere((t) => t.id == kCpTabClass);
    return [...tabs.take(at + 1), ...extra, ...tabs.skip(at + 1)];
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
        _openSchedules();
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
          CourseSpaceBadge(label: _t('بث مباشر', 'Live'), color: c.danger)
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
    final teacherHero = CourseTeacherHero(
      data: CourseTeacherHeroData(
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
        pills: [
          for (final st in hero.stats)
            if (st.featureKey == null || !AppConfig.disableList.contains(st.featureKey))
              CourseTeacherPill(icon: st.icon, value: st.value, label: st.label, onTap: st.onTap),
        ],
        imageUrl: course.imageUrl,
        primary: cta.primary,
        secondary: cta.secondary,
        icons: cta.icons,
        menu: topActions,
        ghosts: [?dataLab, askDocs],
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
                CourseBookStat(icon: st.icon, value: st.value, label: st.label, accent: _bookAccent(st.featureKey)),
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
        CourseSetupBar(steps: page!.setup!, onStep: _onSetupStep, badge: course.isPublished ? null : _t('مسودة', 'Draft'))
    ];

    return CourseSpace(
      hero: hero,
      heroOverride: teacherHero,
      pillTabs: true,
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
      spotlight: [
        CourseArchiveSpot(hub: hub, onOpenTab: _setTab),
        if (d.liveId != -1)
          CourseSpotlightCard(
            icon: Icons.sensors_rounded,
            title: '${_t('بث مباشر الآن', 'Live now')}: ${d.liveName}',
            subtitle: _t('الحصة تعمل الآن — ادخل الغرفة لإدارة البث', 'The session is running — enter the room to manage the stream'),
            color: c.danger,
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
        if (_loaded && page == null)
          CourseReadinessCard(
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
              if (live)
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
          ),
      ],
      // D-1090: no shortcut strip — students are the first figure, exams / schedule / rules are Overview cards,
      // Data Lab sits in the ⋮ menu
      tabs: [
        courseOverviewTab(
          hub: hub,
          staff: true,
          lead: (_) => lead,
          actions: (p) => CourseOverviewActions(
            onOpenSession: (_) => _setTab(_tabSessions),
            onAllSessions: () => _setTab(_tabSessions),
            onNewSession: _openAddSheet,
            onEditSchedule: course.type == 'recorded' ? null : _openSchedules,
            onOpenExams: () => _openExams(title),
            examItems: _examItems(title),
            onEditRules: p.caps.courseSettings && !p.closed ? () => _openRules() : null,
            onManageSections: p.caps.manageSection && !p.closed ? () => showCourseSectionsSheet(context, courseId: course.id, onChanged: hub.load) : null,
            onAttendance: p.isStaff ? () => _setTab(kCpTabClass) : null,
            onTeam: () => _setTab(course.org != null ? kCpTabTeam : _tabDetails),
            onReviews: () => _setTab(_tabDetails),
            onEditPath: course.org == null && roadmapAllowedHere(context) ? () => _setTab(kRoadmapTab) : null,
          ),
        ),
        CourseSpaceTab(
          id: _tabSessions,
          label: _t('الحصص', 'Classes'),
          icon: Icons.videocam_outlined,
          live: d.liveId != -1,
          builder: (_) => TeacherSessionsBody(onAdd: _openAddSheet),
        ),
        ..._withStaffTabs(
          courseProfileTabs(
            hub: hub,
            staff: true,
            org: course.org != null,
            enrolled: false,
            forced: _tab,
            onOpenTab: (id) => _setTab(id == 'sessions' ? _tabSessions : id),
          ),
          hub: hub,
          course: course,
        ),
        // the course roadmap of a personal course of a personal account (D-120): next courses, prerequisites, level
        if (course.org == null && roadmapAllowedHere(context))
          ?courseRoadmapTab(courseId: course.id, staff: true, onOpenCourse: (rc) => _openOwnCoursePreview(context, rc)),
        CourseSpaceTab(
          id: _tabDetails,
          label: _t('عن الدورة', 'About'),
          icon: Icons.info_outline_rounded,
          builder: (_) => TeacherCourseDetails(
            course: course,
            rating: RatingWidget(
              type: RateType.course,
              sourceId: course.id.toString(),
              canEdit: false,
              compact: false,
            ),
            onManageSchedule: _openSchedules,
            onManageCertificate: _openCertificate,
          ),
        ),
      ],
      activeTab: _tab,
      onTab: _setTab,
    );
  }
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
