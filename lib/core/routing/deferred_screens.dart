// lib/core/routing/deferred_screens.dart
//
// Deferred loading (web start-up). `main.dart.js` used to hold the whole app (18 MB: the organization console, the
// admin console, the exam authoring tools, the export designers, the live room ...), so every visitor paid for all
// of it before the first frame. A screen only one role (or one rare action) opens is now a `deferred as` library:
// dart2js moves it, and everything only it reaches, into a `main.dart.js_N.part.js` that is fetched the first time
// the screen opens. On Android / iOS `loadLibrary()` completes at once, so nothing changes there.
//
// Rules
//   * An eager file never builds a heavy screen directly: it calls one of the factories below.
//   * Types and constants a caller needs stay in eager libraries (a `deferred as` prefix can't give a type or a
//     const), so the factories take plain values only.
//   * [DeferredPage] shows the look the person already sees while the part downloads (see [DeferredLook]) and a
//     retry when the download fails; a page draws nothing for its first 150 ms, so a fast load never flashes.
library;

import 'package:flutter_education_app/features/org/govorg/go_requests_pages.dart' deferred as go_requests;
import 'dart:async';

import 'package:flutter/foundation.dart' show SynchronousFuture, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppListSkeleton;
import 'package:flutter_education_app/design/app_tokens.dart' show AppSpace;
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_education_app/design/boot_splash.dart' show BootSplash;
import 'package:flutter_education_app/utils/widget/url_strategy.dart' show reloadPage;
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart' show CourseProfileHub;
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart' show TeacherCourse;
import 'package:flutter_education_app/core/entities/entity_models.dart' show EntitySummary;
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityRef;

import '../../features/admin/admin_dashboard_screen.dart' deferred as admin_dashboard;
import '../../features/admin/admin_entity_manage.dart' deferred as admin_entity_manage;
import '../../features/admin/app_releases/app_release_detail.dart' deferred as app_release_detail;
import '../../features/admin/app_releases/app_releases_page.dart' deferred as app_releases_page;
import '../../design/gallery/kit_gallery_page.dart' deferred as kit_gallery;
import '../../design/master_detail/entity_detail_page.dart' deferred as entity_page;
import '../../features/org/org_academic_pages.dart' deferred as org_academic;
import '../../features/org/org_access_joining.dart' deferred as org_access_joining;
import '../../features/org/org_availability_pages.dart' deferred as org_availability;
import '../../features/org/org_billing_page.dart' deferred as org_billing_page;
import '../../features/org/org_dashboard_screen.dart' deferred as org_dashboard;
import '../../features/org/org_invitations_pages.dart' deferred as org_invitations_pages;
import '../../features/org/onboarding/onboarding_applicant.dart' deferred as onboarding_applicant;
import '../../features/org/onboarding/onboarding_review.dart' deferred as onboarding_review;
import '../../features/org/org_member_dashboard.dart' deferred as org_member_dashboard;
import '../../features/org/org_member_pages.dart' deferred as org_member_pages;
import '../../features/org/org_member_space.dart' deferred as org_member_space;
import '../../features/org/org_my_exams.dart' deferred as org_my_exams;
import '../../features/org/showcase/sc_routes.dart' deferred as sc_routes;
import '../../features/org/org_reports/report_page.dart' deferred as org_report_page;
import '../../features/parent/parent_dashboard_screen.dart' deferred as parent_dashboard;
import '../../features/parent/parent_org_view.dart' deferred as parent_org_view;
import 'package:flutter_education_app/features/exams/legacy/teacher/teacher_exam_hub_screen.dart' deferred as exam_hub;
import 'package:flutter_education_app/features/exams/paper/bubble/bubble_run_screen.dart' deferred as bubble_home;
import 'package:flutter_education_app/features/exams/exam_all_screen.dart' deferred as exam_all;
import 'package:flutter_education_app/features/exams/hub/exam_hub_screen.dart' deferred as exam_hub_screen;
import 'package:flutter_education_app/features/exams/exam_all.dart' show AllExam;
import 'package:flutter_education_app/features/exams/workspace/frame/ws_page.dart' deferred as exam_workspace;
import 'package:flutter_education_app/features/exams/workspace/list/exams_list_screen.dart' deferred as exams_list;
import 'package:flutter_education_app/features/exams/workspace/ws_state.dart' show WsTab;
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/certificates/certificate_requests_screen.dart' deferred as cert_requests;
import 'package:flutter_education_app/features/certificates/designer/certificate_designs_screen.dart' deferred as cert_designs;
import 'package:flutter_education_app/features/courses/teacher/course_form_screen.dart' deferred as course_form;
import 'package:flutter_education_app/features/home/teacher/dashboard/teacher_dashboard_screen.dart' deferred as teacher_dashboard;
import 'package:flutter_education_app/features/data_lab/data_lab_screen.dart' deferred as data_lab;
import 'package:flutter_education_app/features/live/room/join_args.dart' show JoinArgs;
import 'package:flutter_education_app/features/live/room/prejoin.dart' deferred as prejoin;
import 'package:flutter_education_app/features/sessions/teacher/sessions_screen.dart' deferred as sessions;
import 'package:flutter_education_app/features/courses/projects/grading/prj_grading_page.dart' deferred as prj_grading;
import 'package:flutter_education_app/features/courses/projects/prj_api.dart' show PrjApi, RemotePrjApi;
import 'package:flutter_education_app/features/courses/projects/prj_models.dart' show PrjMe, PrjMeUnlocked;
import 'package:flutter_education_app/features/courses/projects/workspace/prj_workspace_page.dart' deferred as prj_workspace;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart' show TodoItem;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_page.dart' deferred as teacher_todo;
import 'package:flutter_education_app/features/messaging/chat/chat_page.dart' deferred as chat_page;
import 'package:flutter_education_app/features/messaging/chat/chat_sheets.dart' deferred as chat_sheets;
// round 2026-12-03: the leaf pages of main.dart's `_router` / AppNavigator.openModule and the student home's
// Learning tabs (their tab bodies are lazy already, so a part per tab costs nothing until the tab opens)
import 'package:flutter_education_app/features/guest/guest_live_page.dart' deferred as guest_live;
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart' deferred as cert_verify;
import 'package:flutter_education_app/features/exports/export_link_open_page.dart' deferred as export_link_open;
import 'package:flutter_education_app/features/exports/exports_center_page.dart' deferred as exports_center;
import 'package:flutter_education_app/features/exports/export_log_page.dart' deferred as export_log;
import 'package:flutter_education_app/features/exports/export_schedules_page.dart' deferred as export_schedules;
import 'package:flutter_education_app/features/exports/export_links_page.dart' deferred as export_links;
import 'package:flutter_education_app/features/records/record_guest_page.dart' deferred as record_guest;
import 'package:flutter_education_app/features/records/records_page.dart' deferred as records_page;
import 'package:flutter_education_app/features/records/records_share.dart' deferred as records_share;
import 'package:flutter_education_app/features/store/store_item_page.dart' deferred as store_item;
import 'package:flutter_education_app/features/store/store_tab.dart' deferred as store_tab;
import 'package:flutter_education_app/features/games/games_tab.dart' deferred as games_tab;
import 'package:flutter_education_app/features/games/games_progress.dart' deferred as games_progress;
import 'package:flutter_education_app/features/games/learner/challenges.dart' deferred as games_challenge;
import 'package:flutter_education_app/features/games/game_play_page.dart' deferred as game_play;
import 'package:flutter_education_app/features/games/games_models.dart' show GameSummary;
import 'package:flutter_education_app/features/nahw/nahw_tab.dart' deferred as nahw_tab;
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart' deferred as nahw_lesson;
import 'package:flutter_education_app/features/quran/quran_tab.dart' deferred as quran_tab;
import 'package:flutter_education_app/features/quran/quran_progress.dart' deferred as quran_progress;
import 'package:flutter_education_app/features/quran/quran_teacher_page.dart' deferred as quran_teacher;
import 'package:flutter_education_app/features/self_learning/self_learning_page.dart' deferred as self_learning;
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart' deferred as teacher_discovery;
import 'package:flutter_education_app/features/teachers/centers/center_links_admin.dart' deferred as center_links_admin;
import 'package:flutter_education_app/features/teachers/centers/centers_page.dart' deferred as teacher_centers;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' deferred as teacher_onboarding;
import 'package:flutter_education_app/features/analytics/student/student_analytics_screen.dart' deferred as student_analytics;
import 'package:flutter_education_app/features/live/meeting_links_page.dart' deferred as meeting_links;
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart' deferred as package_bookings;
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart' deferred as pa_packages;
import 'package:flutter_education_app/features/rewards/my_rewards_page.dart' deferred as my_rewards;
import 'package:flutter_education_app/features/payments/points/points_wallet_page.dart' deferred as points_wallet;
import 'package:flutter_education_app/features/calendar/calendar_screen.dart' deferred as calendar_screen;

/// What the person sees while a part downloads.
enum DeferredLook {
  /// A role home right after sign-in / app start: the boot splash they were just looking at.
  splash,

  /// An inner page: the page background, then (after 150 ms) list skeletons.
  page,

  /// A block inside a page that already shows this skeleton while its data loads (the organization home).
  inline,
}

/// How long a page placeholder stays blank before the skeleton appears.
const Duration kDeferredQuietTime = Duration(milliseconds: 150);

final Map<String, Future<void>> _loading = {};
final Set<String> _loaded = {};

/// Loads the part [id] once (every caller shares the future); a failure is forgotten so the next call retries.
Future<void> loadDeferred(String id, Future<void> Function() load) {
  if (_loaded.contains(id)) return SynchronousFuture<void>(null);
  return _loading[id] ??= load().then((_) {
    _loaded.add(id);
    _loading.remove(id);
  }, onError: (Object e, StackTrace s) {
    _loading.remove(id);
    Error.throwWithStackTrace(e, s);
  });
}

final Set<String> _shown = {};

/// Loads the part [id] for a TAP (D-1936): the person sees it working. After [kDeferredQuietTime] a thin progress
/// bar runs along the top of the app (the root overlay, above every page and sheet) until the part is there. True =
/// go on; false = a load of [id] started by an earlier tap is still running, so this tap is ignored (a second tap
/// would open the page twice). A download error is rethrown, like [loadDeferred].
Future<bool> loadDeferredShown(String id, Future<void> Function() load) async {
  if (_loaded.contains(id)) return true;
  if (!_shown.add(id)) return false;
  OverlayEntry? bar;
  final timer = Timer(kDeferredQuietTime, () {
    final overlay = navigatorKey.currentState?.overlay;
    if (overlay == null || !overlay.mounted) return;
    bar = OverlayEntry(builder: (_) => const _DeferredProgressBar());
    overlay.insert(bar!);
  });
  try {
    await loadDeferred(id, load);
    return true;
  } finally {
    timer.cancel();
    bar?.remove();
    _shown.remove(id);
  }
}

class _DeferredProgressBar extends StatelessWidget {
  const _DeferredProgressBar();

  @override
  Widget build(BuildContext context) => Positioned(
        top: 0,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: SafeArea(
            bottom: false,
            child: Semantics(
              liveRegion: true,
              label: AppConfig.lang == 'ar' ? 'جارٍ التحميل' : 'Loading',
              child: LinearProgressIndicator(
                minHeight: AppSpace.xxs,
                color: context.colors.primary,
                backgroundColor: Colors.transparent,
              ),
            ),
          ),
        ),
      );
}

/// True once the part [id] is loaded (a second open needs no feedback).
bool isDeferredLoaded(String id) => _loaded.contains(id);

/// Forgets what was loaded (tests).
void resetDeferredLoads() {
  _loading.clear();
  _loaded.clear();
  _shown.clear();
  _prefetched = false;
}

bool _prefetched = false;

/// How long after the first home frame the prefetch waits, so it never competes with the home's own requests.
const Duration kDeferredPrefetchDelay = Duration(seconds: 4);

/// The parts a signed-in [role] most likely opens next, fetched one by one while the home is idle (D-1936), so its
/// first tap does not wait for a download. Web only (a phone has every part already); once per app run; a failure
/// is dropped (the tap loads it again). Phones on a slow link pay a few hundred KB in the background, accepted.
void prefetchRoleParts(String? role) {
  if (!kIsWeb || _prefetched || role == null) return;
  _prefetched = true;
  final parts = <(String, Future<void> Function())>[
    ('chat', chat_page.loadLibrary),
    if (role == 'teacher') ...[
      ('sessions', sessions.loadLibrary),
      ('exams_list', exams_list.loadLibrary),
      ('teacher_todo', teacher_todo.loadLibrary),
      ('course_form', course_form.loadLibrary),
    ],
    if (role == 'student') ('exam_all', exam_all.loadLibrary),
    if (role == 'admin' || role == 'super-admin' || role == 'developer') ('entity_page', entity_page.loadLibrary),
    if (role == 'org-admin' || role == 'org-staff') ...[
      ('org_report_page', org_report_page.loadLibrary),
      ('entity_page', entity_page.loadLibrary),
    ],
  ];
  Timer(kDeferredPrefetchDelay, () async {
    for (final (id, load) in parts) {
      try {
        await loadDeferred(id, load);
      } catch (_) {/* the tap loads it again */}
    }
  });
}

/// Builds [builder] once the part [id] is loaded. [load] is the library's `loadLibrary`.
class DeferredPage extends StatefulWidget {
  const DeferredPage({super.key, required this.id, required this.load, required this.builder, this.look = DeferredLook.page});

  /// Names the part (one per library) so a second open builds at once.
  final String id;
  final Future<void> Function() load;
  final WidgetBuilder builder;
  final DeferredLook look;

  @override
  State<DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<DeferredPage> {
  bool _ready = false, _failed = false, _quiet = true;
  int _failures = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _ready = _loaded.contains(widget.id);
    if (!_ready) _start();
  }

  void _start() {
    _failed = false;
    _quiet = widget.look == DeferredLook.page;
    _timer?.cancel();
    if (_quiet) {
      _timer = Timer(kDeferredQuietTime, () {
        if (mounted) setState(() => _quiet = false);
      });
    }
    loadDeferred(widget.id, widget.load).then((_) {
      if (mounted) setState(() => _ready = true);
    }, onError: (Object _) {
      _failures++;
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) return widget.builder(context);
    // a part that fails twice is most likely gone from the server (a deploy since this page loaded): the retry reloads
    // the page onto the new build instead of asking for the old file again
    if (_failed) return _DeferredFailed(onRetry: () => kIsWeb && _failures >= 2 ? reloadPage() : setState(_start));
    if (widget.look == DeferredLook.splash) return const BootSplash();
    if (widget.look == DeferredLook.inline) return const SizedBox(height: 320, child: AppListSkeleton(items: 4));
    return Scaffold(
      backgroundColor: context.colors.background,
      body: _quiet ? const SizedBox.shrink() : const SafeArea(child: AppListSkeleton()),
    );
  }
}

/// A small block of an eager page that lives in a deferred part: nothing while it downloads, nothing if it fails
/// (the block is a nicety), the block once loaded.
class DeferredSlot extends StatefulWidget {
  const DeferredSlot({super.key, required this.id, required this.load, required this.builder});
  final String id;
  final Future<void> Function() load;
  final WidgetBuilder builder;

  @override
  State<DeferredSlot> createState() => _DeferredSlotState();
}

class _DeferredSlotState extends State<DeferredSlot> {
  late bool _ready = _loaded.contains(widget.id);

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      loadDeferred(widget.id, widget.load).then((_) {
        if (mounted) setState(() => _ready = true);
      }, onError: (Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) => _ready ? widget.builder(context) : const SizedBox.shrink();
}

class _DeferredFailed extends StatelessWidget {
  const _DeferredFailed({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ar = AppConfig.lang == 'ar';
    return Scaffold(
      backgroundColor: context.colors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_rounded, size: 48),
            const SizedBox(height: 12),
            Text(ar ? 'تعذّر تحميل الصفحة. تحقق من الاتصال وحاول مجدداً.' : 'This page could not be loaded. Check the connection and try again.',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: Text(ar ? 'إعادة المحاولة' : 'Retry')),
          ]),
        ),
      ),
    );
  }
}

// ─── role homes (main.dart `_router`) ───────────────────────────────────────────────────────────────────────────

Widget deferredAdminDashboard() => DeferredPage(
    id: 'admin_dashboard', load: admin_dashboard.loadLibrary, look: DeferredLook.splash, builder: (_) => admin_dashboard.AdminDashboardScreen());

Widget deferredTeacherDashboard() => DeferredPage(
    id: 'teacher_dashboard', load: teacher_dashboard.loadLibrary, look: DeferredLook.splash, builder: (_) => teacher_dashboard.TeacherDashboardScreen());

Widget deferredParentDashboard() => DeferredPage(
    id: 'parent_dashboard', load: parent_dashboard.loadLibrary, look: DeferredLook.splash, builder: (_) => parent_dashboard.ParentDashboardScreen());

Widget deferredOrgDashboard() => DeferredPage(
    id: 'org_dashboard', load: org_dashboard.loadLibrary, look: DeferredLook.splash, builder: (_) => org_dashboard.OrgDashboardScreen());

Widget deferredOrgMemberDashboard({int? orgId}) => DeferredPage(
    id: 'org_member_dashboard',
    load: org_member_dashboard.loadLibrary,
    look: DeferredLook.splash,
    builder: (_) => org_member_dashboard.OrgMemberDashboardScreen(orgId: orgId));

/// `/my-organizations` (D-283): memberships, join requests and the invitations waiting for me.
Widget deferredOrgMemberships() => DeferredPage(
    id: 'org_memberships', load: org_member_pages.loadLibrary, builder: (_) => org_member_pages.OrgMembershipScreen());

/// `/j/<CODE>` (D-283): the join page with the code filled in; a signed-out visitor is asked to sign in first.
Widget deferredOrgJoinLink({required String code}) => DeferredPage(
    id: 'org_join_link', load: org_access_joining.loadLibrary, builder: (_) => org_access_joining.OrgJoinLinkPage(code: code));

/// `/i/<token>` (D-283): an organization invitation; the preview needs no account, accepting does.
Widget deferredOrgInvitation({required String token}) => DeferredPage(
    id: 'org_invitation', load: org_invitations_pages.loadLibrary, builder: (_) => org_invitations_pages.OrgInviteePage(token: token));

/// Invitations (D-283): the invitee's page, the admin's list / invite sheet and "my invitations" card are ONE part,
/// fetched when the first of them opens; the eager org screens reach them only through these.
const _kInvitationsPart = 'org_invitation';
Future<void> _loadInvitationsPart() => loadDeferred(_kInvitationsPart, org_invitations_pages.loadLibrary);

/// The invite sheet (`GET`-free: it only draws a form); resolves when the sheet is closed.
Future<void> showDeferredOrgInviteSheet(BuildContext context, {required int orgId, String orgName = '', String initialRole = 'student'}) async {
  await _loadInvitationsPart();
  if (!context.mounted) return;
  await org_invitations_pages.showOrgInviteSheet(context, orgId: orgId, orgName: orgName, initialRole: initialRole);
}

/// The admin's list of sent invitations (push it inside the OrgSession provider).
Widget deferredOrgInvitationsPage({required int orgId, String orgName = ''}) => DeferredPage(
    id: _kInvitationsPart,
    load: org_invitations_pages.loadLibrary,
    builder: (_) => org_invitations_pages.OrgInvitationsPage(orgId: orgId, orgName: orgName));

/// "Invitations waiting for me" on the memberships page; nothing while the part downloads (or if it can't).
Widget deferredOrgMyInvitationsCard({VoidCallback? onChanged}) => DeferredSlot(
    id: _kInvitationsPart,
    load: org_invitations_pages.loadLibrary,
    builder: (_) => org_invitations_pages.OrgMyInvitationsCard(onChanged: onChanged == null ? null : (_) => onChanged()));

/// The organization's billing page (read-only), pushed from the dashboard's settings.
Widget deferredOrgBillingPage({required int? orgId}) =>
    DeferredPage(id: 'org_billing', load: org_billing_page.loadLibrary, builder: (_) => org_billing_page.OrgBillingPage(orgId: orgId));

/// The parent home's "my children's organizations" strip: asks nothing (and downloads nothing) while organizations
/// are off or `parent.org_view` is switched off; draws nothing while the part downloads.
Widget deferredParentOrgChildrenCard() {
  if (!AppConfig.orgsEnabled || AppConfig.disableList.contains('parent.org_view')) return const SizedBox.shrink();
  return const _ParentOrgChildrenSlot();
}

/// The card's request starts with the parent home (in parallel with its own call), not after the card's deferred
/// part arrived: on the web that part is one more round trip. The first load reads that answer; Retry calls again.
class _ParentOrgChildrenSlot extends StatefulWidget {
  const _ParentOrgChildrenSlot();

  @override
  State<_ParentOrgChildrenSlot> createState() => _ParentOrgChildrenSlotState();
}

class _ParentOrgChildrenSlotState extends State<_ParentOrgChildrenSlot> {
  static const _path = '/api/v1/org/parent/children';
  Future<dynamic>? _first;

  @override
  void initState() {
    super.initState();
    _first = ApiClient().get(_path)..ignore();       // its error is read by the card's first load
  }

  Future<dynamic> _answer() {
    final first = _first;
    _first = null;
    return first ?? ApiClient().get(_path);
  }

  @override
  Widget build(BuildContext context) => DeferredSlot(
      id: 'parent_org_view', load: parent_org_view.loadLibrary,
      // a closure, not a method: a deferred type cannot be named in a declaration
      builder: (_) => parent_org_view.ParentOrgChildrenCard(
          loader: () async => parent_org_view.parseParentChildren(await _answer())));
}

// ─── inner pages ────────────────────────────────────────────────────────────────────────────────────────────────

Widget deferredTeacherSessionsScreen({bool? expandDetails, CourseProfileHub? profileHub, String? initialTab}) => DeferredPage(
    id: 'sessions',
    load: sessions.loadLibrary,
    builder: (_) => sessions.TeacherSessionsScreen(expandDetails: expandDetails, profileHub: profileHub, initialTab: initialTab));

/// Course projects (D-2760): the workspace (the code editor and the runner come with it) and the grading page, one part
/// each; the project lists, the student page and the staff panel stay eager (no editor in them).
Widget deferredPrjWorkspace({
  required int courseId,
  required int projectId,
  PrjMeUnlocked? me,
  Widget? help,
  Future<PrjMe?> Function(BuildContext context, PrjMeUnlocked me)? onSubmit,
}) => DeferredPage(
    id: 'prj_workspace',
    load: prj_workspace.loadLibrary,
    builder: (_) => prj_workspace.PrjWorkspacePage(courseId: courseId, projectId: projectId, me: me, help: help, onSubmit: onSubmit));

Widget deferredPrjGrading({required int courseId, required int projectId, required String title, Widget? help, PrjApi? api}) => DeferredPage(
    id: 'prj_grading',
    load: prj_grading.loadLibrary,
    builder: (_) => prj_grading.PrjGradingPage(courseId: courseId, projectId: projectId, api: api ?? RemotePrjApi(), title: title, help: help));

/// The teacher's whole to-do list (D-303).
Widget deferredTeacherTodoPage() => DeferredPage(id: 'teacher_todo', load: teacher_todo.loadLibrary, builder: (_) => teacher_todo.TeacherTodoPage());

/// Alfaheem Messages (D-330). [args]: a conversation id (int), or {peer_id, course_id?, org_id?} to open that person's chat.
Widget deferredChatHome(Object? args) => DeferredPage(
    id: 'chat',
    load: chat_page.loadLibrary,
    builder: (_) {
      if (args is Map) {
        return chat_page.ChatHomePage(startPeerId: args['peer_id'] as int?, startCourseId: args['course_id'] as int?, startOrgId: args['org_id'] as int?);
      }
      return chat_page.ChatHomePage(initialConversationId: args is int ? args : null);
    });

Widget deferredChatBlocks() => DeferredPage(id: 'chat_sheets', load: chat_sheets.loadLibrary, builder: (_) => chat_sheets.ChatBlocksPage());

Widget deferredChatReports() => DeferredPage(id: 'chat_sheets', load: chat_sheets.loadLibrary, builder: (_) => chat_sheets.ChatReportsPage());

/// Opens where a to-do item is done (teacher_todo_actions.dart, in the to-do part); false = nothing to open.
Future<bool> deferredOpenTodoAction(BuildContext context, TodoItem item) async {
  if (!await loadDeferredShown('teacher_todo', teacher_todo.loadLibrary) || !context.mounted) return false;
  return teacher_todo.openTodoAction(context, item);
}

/// The full page of a student / course / teacher / category (`/view/:kind/:id`, D-290).
Widget deferredEntityDetailPage(EntityRef entity, {EntityRef? from}) => DeferredPage(
    id: 'entity_page', load: entity_page.loadLibrary, builder: (_) => entity_page.EntityDetailPage(entity: entity, from: from));

/// The management block of a detail, for viewers the server lets manage it (D-290): only they download it.
Widget deferredAdminEntityManage(EntitySummary summary, {VoidCallback? onChanged, VoidCallback? onRemoved}) => DeferredSlot(
    id: 'admin_entity_manage',
    load: admin_entity_manage.loadLibrary,
    builder: (_) => admin_entity_manage.adminEntityManage(summary, onChanged: onChanged, onRemoved: onRemoved));

Widget deferredCourseForm({TeacherCourse? course, String programKind = 'course'}) => DeferredPage(
    id: 'course_form',
    load: course_form.loadLibrary,
    builder: (_) => course_form.CourseFormScreen(course: course, programKind: programKind));

/// A course's exams: the exams list on that course (exams redesign). [classic] = the older page, where the exams made
/// before the Exam Engine, the live quiz and the Excel exams live (the list links to it); also while `exam.workspace` is
/// off, and for a create sheet that opens at once.
Widget deferredTeacherExamHub({
  required int courseId,
  required String courseTitle,
  int? initialSessionId,
  bool openCreateOnStart = false,
  int? orgId,
  bool classic = false,
}) =>
    examWorkspaceOn() && !classic && !openCreateOnStart && initialSessionId == null
        ? deferredExamsList(courseId: courseId, courseTitle: courseTitle, courseOrgId: orgId)
        : DeferredPage(
        id: 'exam_hub',
        load: exam_hub.loadLibrary,
        builder: (_) => exam_hub.TeacherExamHubScreen(
            courseId: courseId, courseTitle: courseTitle, initialSessionId: initialSessionId, openCreateOnStart: openCreateOnStart, orgId: orgId));

/// Correct bubble sheets for a course (D-340): any sheet, a whole class, the marks where they belong.
Widget deferredBubbleHome({int? courseId, required String courseTitle, int? orgId}) => DeferredPage(
    id: 'bubble_home', load: bubble_home.loadLibrary, builder: (_) => bubble_home.BubbleHomeScreen(courseId: courseId, courseTitle: courseTitle, orgId: orgId));

/// "All exams" (D-300): every exam the person manages, across courses and organizations.
Widget deferredAllExams() => examWorkspaceOn() ? deferredExamsList() : DeferredPage(id: 'exam_all', load: exam_all.loadLibrary, builder: (_) => exam_all.AllExamsScreen());

/// The Exam Hub (D-350). [orgId]: opened from an organization's dashboard, it shows that organization's exams only.
Widget deferredExamHub({int? orgId, String? orgName, int initialTab = 0}) => examWorkspaceOn() ? deferredExamsList(orgId: orgId, orgName: orgName) : DeferredPage(
    id: 'exam_hub_screen',
    load: exam_hub_screen.loadLibrary,
    builder: (_) => exam_hub_screen.ExamHubScreen(orgId: orgId, orgName: orgName, initialTab: initialTab));

/// The exams list of the redesign: the teacher's tab ([asTab]), an organization's exams ([orgId]) or a course's.
Widget deferredExamsList({int? orgId, String? orgName, int? courseId, String? courseTitle, int? courseOrgId, bool asTab = false}) => DeferredPage(
    id: 'exams_list',
    load: exams_list.loadLibrary,
    builder: (_) => exams_list.ExamsListScreen(orgId: orgId, orgName: orgName, courseId: courseId, courseTitle: courseTitle, courseOrgId: courseOrgId, asTab: asTab));

/// One exam's page (`openExamWorkspace` in ws_open.dart is the way in).
Widget deferredExamWorkspace({required int examId, AllExam? row, String? course, WsTab? tab, int? round}) => DeferredPage(
    id: 'exam_workspace',
    load: exam_workspace.loadLibrary,
    builder: (_) => exam_workspace.ExamWorkspacePage(examId: examId, row: row, course: course, tab: tab, round: round));

/// Where "All exams" leads: the hub, or the older page while the hub's kill switch is on.
Widget deferredExamsHome() => !examWorkspaceOn() && AppConfig.disableList.contains('exam.hub') ? deferredAllExams() : deferredExamHub();

Widget deferredDataLab({required int courseId, required String courseTitle}) =>
    DeferredPage(id: 'data_lab', load: data_lab.loadLibrary, builder: (_) => data_lab.DataLabScreen(courseId: courseId, courseTitle: courseTitle));

Widget deferredCertificateDesigns({int? orgId, int? certificateId}) => DeferredPage(
    id: 'cert_designs', load: cert_designs.loadLibrary, builder: (_) => cert_designs.CertificateDesignsScreen(orgId: orgId, certificateId: certificateId));

Widget deferredCertificateRequests() =>
    DeferredPage(id: 'cert_requests', load: cert_requests.loadLibrary, builder: (_) => cert_requests.CertificateRequestsScreen());

// ── Projects showcase (D-2745): the whole module is ONE part; sc_wiring.dart is the eager side ──

Widget deferredScVitrine({required int orgId, String orgName = '', String? logoUrl, bool canSettings = false, bool? showBack}) =>
    DeferredPage(
        id: 'sc_routes',
        load: sc_routes.loadLibrary,
        builder: (_) => sc_routes.scVitrineRoute(orgId: orgId, orgName: orgName, logoUrl: logoUrl, canSettings: canSettings, showBack: showBack));

Widget deferredScProject({required int orgId, required int projectId}) => DeferredPage(
    id: 'sc_routes', load: sc_routes.loadLibrary, builder: (_) => sc_routes.scProjectRoute(orgId: orgId, projectId: projectId));

Widget deferredScMine({required int orgId}) =>
    DeferredPage(id: 'sc_routes', load: sc_routes.loadLibrary, builder: (_) => sc_routes.scMineRoute(orgId: orgId));

Widget deferredScCuration({required int orgId, bool canSettings = false, bool canApprove = true, bool canUpdate = true, bool embedded = false}) => DeferredPage(
    id: 'sc_routes',
    load: sc_routes.loadLibrary,
    builder: (_) => sc_routes.scCurationRoute(orgId: orgId, canSettings: canSettings, canApprove: canApprove, canUpdate: canUpdate, embedded: embedded));

Widget deferredOrgReceivedReports() =>
    DeferredPage(id: 'org_report_page', load: org_report_page.loadLibrary, builder: (_) => org_report_page.OrgReceivedReportsPage());

Widget deferredAppReleases() =>
    DeferredPage(id: 'app_releases_page', load: app_releases_page.loadLibrary, builder: (_) => app_releases_page.AppReleasesPage());

/// The redesign kit's component gallery (`/kit_gallery`, KIT_SPEC 7.1).
Widget deferredKitGallery() =>
    DeferredPage(id: 'kit_gallery', load: kit_gallery.loadLibrary, builder: (_) => kit_gallery.KitGalleryPage());

Widget deferredAppReleaseDetail(int id) =>
    DeferredPage(id: 'app_release_detail', load: app_release_detail.loadLibrary, builder: (_) => app_release_detail.AppReleaseDetailPage(id: id));

/// The organization home block inside the student / teacher home (Organization mode).
Widget deferredOrgMemberHome({bool showPickerInHero = true}) => DeferredPage(
    id: 'org_member_dashboard',
    load: org_member_dashboard.loadLibrary,
    look: DeferredLook.inline,
    builder: (_) => org_member_dashboard.OrgMemberHome(showPickerInHero: showPickerInHero));

/// The live room's "ready to join" page (LiveKit, the room, the whiteboard: one deferred part).
Widget deferredPreJoin({required JoinArgs args, bool startMic = true, bool? startCam}) => DeferredPage(
    id: 'prejoin', load: prejoin.loadLibrary, builder: (_) => prejoin.PreJoinPage(args: args, startMic: startMic, startCam: startCam));

// ─── organization member pages opened from the inbox / the member home ─────────────────────────────────────────────

Widget deferredOrgMemberSpace({required Map<String, dynamic> org, int initialTab = 0}) => DeferredPage(
    id: 'org_member_space', load: org_member_space.loadLibrary, builder: (_) => org_member_space.OrgMemberSpace(org: org, initialTab: initialTab));

Widget deferredOrgFormFill(int formId) =>
    DeferredPage(id: 'org_member_space', load: org_member_space.loadLibrary, builder: (_) => org_member_space.OrgFormFillScreen(formId: formId));

Widget deferredAvailabilityRequest(int requestId) => DeferredPage(
    id: 'org_availability', load: org_availability.loadLibrary, builder: (_) => org_availability.AvailabilityRequestScreen(requestId: requestId));

Widget deferredMyAcademicPath(int orgId) =>
    DeferredPage(id: 'org_academic', load: org_academic.loadLibrary, builder: (_) => org_academic.MyAcademicPathPage(orgId: orgId));

Widget deferredMyExams({int? orgId}) =>
    DeferredPage(id: 'org_my_exams', load: org_my_exams.loadLibrary, builder: (_) => org_my_exams.MyExamsScreen(orgId: orgId));

/// A gov-org request (the inbox's `gov_request` rows).
Widget deferredGoRequest({required int orgId, required int requestId}) => DeferredPage(
    id: 'go_request',
    load: go_requests.loadLibrary,
    builder: (_) => go_requests.GoRequestPage(orgId: orgId, requestId: requestId));

/// The approval sheet of the member home (needs the organization entry): loads the member dashboard part first.
Future<void> openOrgApprovalDeferred(BuildContext context, int orgId, String what) async {
  if (!await loadDeferredShown('org_member_dashboard', org_member_dashboard.loadLibrary) || !context.mounted) return;
  return org_member_dashboard.openOrgApproval(context, orgId, what);
}

/// `/onboard/<CODE>` (D-1200): a member onboarding intake link; the preview needs no account, starting does.
Widget deferredOnboardIntake({required String code}) => DeferredPage(
    id: 'onboard_intake', load: onboarding_applicant.loadLibrary, builder: (_) => onboarding_applicant.OnbIntakeLandingPage(code: code));

/// "My application" on the memberships page; nothing while the part downloads (or if it can't).
Widget deferredOnbApplicantCard() =>
    DeferredSlot(id: 'onboard_intake', load: onboarding_applicant.loadLibrary, builder: (_) => onboarding_applicant.OnbApplicantCard());

/// The applicant's own page of one admission case (a notification tap for the applicant).
Widget deferredOnbApplicantPage({required int caseId, int orgId = 0}) => DeferredPage(
    id: 'onboard_intake', load: onboarding_applicant.loadLibrary, builder: (_) => onboarding_applicant.OnbApplicantPage(caseId: caseId, orgId: orgId));

/// `/org/<o>/onboarding/<caseId>` (D-1200): the staff review page of one case.
Widget deferredOnbCasePage({required int orgId, required int caseId}) => DeferredPage(
    id: 'onboard_review', load: onboarding_review.loadLibrary, builder: (_) => onboarding_review.OnbReviewPage(orgId: orgId, caseId: caseId));

// ─── leaf pages and Learning tabs (2026-12-03) ─────────────────────────────────────────────────────────────────────
// Nobody opens these at start-up, yet naming them in `_router` / AppNavigator / the student home kept each one and
// everything it reaches in main.dart.js. Same pages, same arguments; the part downloads on the first open.

Widget deferredGuestLivePage(String token) =>
    DeferredPage(id: 'guest_live', load: guest_live.loadLibrary, builder: (_) => guest_live.GuestLivePage(token: token));

Widget deferredCertVerifyPage({String? token}) =>
    DeferredPage(id: 'cert_verify', load: cert_verify.loadLibrary, builder: (_) => cert_verify.CertVerifyPage(token: token));

Widget deferredExportLinkOpenPage(String token) => DeferredPage(
    id: 'export_link_open', load: export_link_open.loadLibrary, builder: (_) => export_link_open.ExportLinkOpenPage(token: token));

Widget deferredExportsCenterPage({bool admin = false}) =>
    DeferredPage(id: 'exports_center', load: exports_center.loadLibrary, builder: (_) => exports_center.ExportsCenterPage(admin: admin));

Widget deferredExportLogPage({int? orgId}) =>
    DeferredPage(id: 'export_log', load: export_log.loadLibrary, builder: (_) => export_log.ExportLogPage(orgId: orgId));

Widget deferredExportSchedulesPage() =>
    DeferredPage(id: 'export_schedules', load: export_schedules.loadLibrary, builder: (_) => export_schedules.ExportSchedulesPage());

Widget deferredExportLinksPage() =>
    DeferredPage(id: 'export_links', load: export_links.loadLibrary, builder: (_) => export_links.ExportLinksPage());

/// A guest's public player of a record (`g_` token) or, with [video], of a course video (`v_` token).
Widget deferredGuestRecordPage(String token, {bool video = false, bool? signedIn}) => DeferredPage(
    id: 'record_guest',
    load: record_guest.loadLibrary,
    builder: (_) => record_guest.GuestRecordPage(
        token: token, signedIn: signedIn, kind: video ? record_guest.GuestMediaKind.video : record_guest.GuestMediaKind.record));

Widget deferredRecordsPage({int? highlightId, bool shared = false}) => DeferredPage(
    id: 'records_page', load: records_page.loadLibrary, builder: (_) => records_page.RecordsPage(highlightId: highlightId, shared: shared));

Widget deferredSharedRecordPage(String token) =>
    DeferredPage(id: 'records_share', load: records_share.loadLibrary, builder: (_) => records_share.SharedRecordPage(token: token));

Widget deferredStoreItemPage(int itemId) =>
    DeferredPage(id: 'store_item', load: store_item.loadLibrary, builder: (_) => store_item.StoreItemPage(itemId: itemId));

Widget deferredGamesProgressPage() =>
    DeferredPage(id: 'games_progress', load: games_progress.loadLibrary, builder: (_) => games_progress.GamesProgressPage());

Widget deferredChallengePage(String code) =>
    DeferredPage(id: 'games_challenge', load: games_challenge.loadLibrary, builder: (_) => games_challenge.ChallengePage(code: code));

/// A game by its id alone (a URL / a reload): the page loads the rest itself.
Widget deferredGamePlayPage(int gameId) => DeferredPage(
    id: 'game_play',
    load: game_play.loadLibrary,
    builder: (_) => game_play.GamePlayPage(game: GameSummary(id: gameId, key: '', engine: '', titleAr: '', titleEn: '')));

Widget deferredNahwLessonPage(int lessonId) =>
    DeferredPage(id: 'nahw_lesson', load: nahw_lesson.loadLibrary, builder: (_) => nahw_lesson.NahwLessonPage(lessonId: lessonId));

Widget deferredSelfLearningPage() =>
    DeferredPage(id: 'self_learning', load: self_learning.loadLibrary, builder: (_) => self_learning.SelfLearningPage());

Widget deferredQuranProgressMine() =>
    DeferredPage(id: 'quran_progress', load: quran_progress.loadLibrary, builder: (_) => quran_progress.QuranProgressPage.mine());

Widget deferredQuranTeacherPage(int teacherId) =>
    DeferredPage(id: 'quran_teacher', load: quran_teacher.loadLibrary, builder: (_) => quran_teacher.QuranTeacherPage(teacherId: teacherId));

Widget deferredMeetingLinksPage() =>
    DeferredPage(id: 'meeting_links', load: meeting_links.loadLibrary, builder: (_) => meeting_links.MeetingLinksPage());

Widget deferredMyRewardsPage({int? focusCouponId, String? section}) => DeferredPage(
    id: 'my_rewards', load: my_rewards.loadLibrary, builder: (_) => my_rewards.MyRewardsPage(focusCouponId: focusCouponId, section: section));

Widget deferredPointsWalletPage({bool openPlan = false}) =>
    DeferredPage(id: 'points_wallet', load: points_wallet.loadLibrary, builder: (_) => points_wallet.PointsWalletPage(openPlan: openPlan));

Widget deferredCalendarScreen({int? orgId, int? deptId, int? openMeetingId}) => DeferredPage(
    id: 'calendar_screen',
    load: calendar_screen.loadLibrary,
    builder: (_) => calendar_screen.CalendarScreen(orgId: orgId, deptId: deptId, openMeetingId: openMeetingId));

// the student home's Learning tabs: each tab body is built the first time the tab opens (LazyTabStack, D-077)
Widget deferredStoreTab() => DeferredPage(id: 'store_tab', load: store_tab.loadLibrary, builder: (_) => store_tab.StoreTab());
Widget deferredGamesTab() => DeferredPage(id: 'games_tab', load: games_tab.loadLibrary, builder: (_) => games_tab.GamesTab());
Widget deferredQuranTab() => DeferredPage(id: 'quran_tab', load: quran_tab.loadLibrary, builder: (_) => quran_tab.QuranTab());
Widget deferredNahwTab() => DeferredPage(id: 'nahw_tab', load: nahw_tab.loadLibrary, builder: (_) => nahw_tab.NahwTab());
/// A teacher's one page in the app; [fallback] when they have none here (no approved card).
Widget deferredTeacherPage(int teacherId, {Widget? fallback}) => DeferredPage(
    id: 'teacher_page',
    load: teacher_discovery.loadLibrary,
    builder: (_) => teacher_discovery.TeacherProfilePage(teacherId: teacherId, fallback: fallback));

/// The teacher's own profile: their courses, packages, what students see and the public link.
Widget deferredTeacherHub() =>
    DeferredPage(id: 'teacher_hub', load: teacher_onboarding.loadLibrary, builder: (_) => teacher_onboarding.TeacherHubPage());

Widget deferredTeachersTab() =>
    DeferredPage(id: 'teacher_discovery', load: teacher_discovery.loadLibrary, builder: (_) => teacher_discovery.TeachersTab());
/// My teachers, with my open package bookings on top (D-3125).
/// [asTab]: a tab of the student home (no page under it, so "New teacher" opens the Teachers tab).
Widget deferredMyTeachersPage({bool asTab = false}) =>
    DeferredPage(id: 'teacher_discovery', load: teacher_discovery.loadLibrary, builder: (_) => teacher_discovery.MyTeachersPage(asTab: asTab));
/// A course's package bookings by URL (D-3160): the teacher's page.
Widget deferredPackageBookingsPage(int courseId) => DeferredPage(
    id: 'package_bookings', load: package_bookings.loadLibrary, builder: (_) => package_bookings.PackageBookingsPage(courseId: courseId));
/// The centres a teacher gives classes at (W32).
Widget deferredTeacherCentersPage() =>
    DeferredPage(id: 'teacher_centers', load: teacher_centers.loadLibrary, builder: (_) => teacher_centers.TeacherCentersPage());
/// The admins' queue of teachers asking to join a centre (W32).
Widget deferredCenterLinksAdminPage() =>
    DeferredPage(id: 'center_links_admin', load: center_links_admin.loadLibrary, builder: (_) => center_links_admin.CenterLinksAdminPage());
/// A parent's child's package bookings by URL (D-2965); null = the first child.
Widget deferredParentPackagesPage({int? childId}) =>
    DeferredPage(id: 'pa_packages_page', load: pa_packages.loadLibrary, builder: (_) => pa_packages.PaPackagesPage(childId: childId));
/// A package's page: what the student sees before booking it, and its booking flow (join, hold, pay).
/// [autoJoin]: the booking starts at once (a package card's button, D-2920). [fromCourse]: opened from its course's
/// page, so «افتح الدورة» on a paid seat is one Back away. [autoPay]: opened from the «انقبل طلبك» / «فضى مقعد» notice:
/// the payment starts at once when the booking still waits for it.
Widget deferredPackagePage(int packageId, {bool autoJoin = false, bool fromCourse = false, bool autoPay = false}) => DeferredPage(
    id: 'teacher_discovery',
    load: teacher_discovery.loadLibrary,
    builder: (_) => teacher_discovery.PackagePage(packageId: packageId, autoJoin: autoJoin, fromCourse: fromCourse, autoPay: autoPay));
Widget deferredStudentAnalytics() =>
    DeferredPage(id: 'student_analytics', load: student_analytics.loadLibrary, builder: (_) => student_analytics.StudentAnalyticsScreen());
