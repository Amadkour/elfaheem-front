// lib/core/app_navigator.dart
//
// One place that knows how to open a "module" from a notification tap, a push, a dialog button
// or a shared link. Everything goes through navigatorKey (main.dart) — and, while a role shell is on screen, into
// its visible tab's navigator (D-081: the page keeps the tab bar; [_nav]). Org dashboards, sign-in and other role
// homes still land on the root navigator (AppTabNavigator hands them up).
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/core/routing/app_routes.dart';
import 'package:flutter_education_app/features/hubs/open_learning.dart';
import 'dart:async' show Completer, unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../core/api_client.dart';
import '../../core/app_mode.dart';
import '../../core/notif_link.dart';
// UX v3 phase 5: both pages are opened only from a link: deferred parts, not the first download
import '../../design/action_banner.dart' deferred as action_banner;
import '../../features/org/needs_my_action_page.dart' deferred as needs_action;
import '../../core/offline/downloads_availability.dart' show linkAvailableHere;
import '../../core/attention/attention_service.dart' show AttentionService, OrgTabRequest;
import 'package:flutter_education_app/features/courses/course_profile/course_profile_hub.dart' show CoursePageLoader, kCpTabProjects;
import 'package:flutter_education_app/features/messaging/inbox/inbox_page.dart' show inboxTabFromName, InboxTab;
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart' show ComplaintProvider;
import 'package:flutter_education_app/features/profile/compalints/complaints_screen.dart' show ComplaintDetailScreen, ComplaintsScreen;
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_page.dart' show openComplaintsHub;
import 'package:flutter_education_app/features/courses/student/details/course_link_loader.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart' show PublicProfileScreen;
import '../../main.dart';
import '../top_route_observer.dart' show topRouteObserver;
import 'view_as_state.dart';
import '../../design/app_shell_nav.dart' show AppShellNav;
import '../../design/context_switcher.dart' show closeOrgPages;
import '../../features/org/org_providers.dart' show OrgSession;
import '../../features/org/org_invitation_prompt.dart' show OrgInvitationPrompt;
import '../../features/org/org_invitations.dart' show invitationsFeatureKey;
import '../../features/org/org_messages_models.dart' show orgMessagesFeatureKey;
import '../../features/org/org_must_ack.dart' show OrgMyMessagesPage;
import '../../features/org/governance/gov_wiring.dart' deferred as gov_wiring;
import '../../features/org/advising/adv_wiring.dart' deferred as adv_wiring;
import '../../features/org/students/students_wiring.dart' deferred as students_wiring;
import '../../features/org/showcase/sc_wiring.dart' deferred as sc_wiring;
import '../../features/org/org_inst_notify.dart' deferred as org_notify;
import '../../features/org/org_institution_health.dart' deferred as org_health;
import 'package:flutter_education_app/features/live/companion/companion_incoming.dart' show CompanionIncoming;
import 'package:flutter_education_app/features/exams/grade_cam/link/gc_link_phone.dart' show GcLinkRouteEntry, gcLinkSwitchedOff;
import 'package:flutter_education_app/features/live/live_room.dart' show LiveRoomRef, kLiveLobbyFeatureKey;
import 'package:flutter_education_app/features/live/live_lobby_sheets.dart' show showLobbySheet;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show kPointsFeatureKey, pointsModuleFor;
import 'package:flutter_education_app/features/records/records_api.dart' show kRecordsFeatureKey;
import 'package:flutter_education_app/features/self_learning/sl_api.dart' show slOff;
import 'package:flutter_education_app/features/records/records_share_api.dart' show kRecordsShareFeatureKey;
import 'package:flutter_education_app/features/rag/rag_admin_links.dart' deferred as rag_admin_links;
import 'package:flutter_education_app/features/exams/identity/identity_request_gate.dart' show openIdentityRequestsFromLink;
import 'package:flutter_education_app/features/exams/paper/exam_setup_wizard.dart' deferred as exam_setup_wizard;
import 'package:flutter_education_app/features/exams/exam_notice.dart' deferred as exam_notice;
import 'package:flutter_education_app/features/exams/hub/result/parent_grades_link.dart' deferred as parent_grades_link;
import 'package:flutter_education_app/features/teachers/teachers_links.dart' deferred as teachers_links;
import 'package:flutter_education_app/features/parent/pay/pa_packages_page.dart' deferred as pa_packages_page;
import 'package:flutter_education_app/features/courses/packages_desk/package_bookings_page.dart' deferred as package_bookings;
import 'package:flutter_education_app/features/hubs/hub_links.dart' deferred as hub_links;
import 'package:flutter_education_app/features/hubs/games_hub.dart' show requestedGameHub;
import '../../features/admin/app_releases/app_releases_page.dart' show AppReleasesPage, kAppReleasesFeatureKey;
import 'package:flutter_education_app/core/home/me_home.dart' show MeHomeService;
import 'package:flutter_education_app/features/games/champions/champions_models.dart' show ChampionScope, HomeChampion, championsOff;
import 'package:flutter_education_app/features/games/champions/champions_page.dart' show HallOfChampionsPage;
import 'package:flutter_education_app/features/games/learner/challenges.dart' show gamesChallengesOff;
import 'package:flutter_education_app/features/games/champions/winner_sheet.dart' show WinnerSeen, showWinnerSheet;
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show rewardsOff;

class AppNavigator {
  AppNavigator._();

  /// AppShell listens to this: set it to a ShellPage.id (e.g. 'profile') to switch tab.
  static final ValueNotifier<String?> requestedTab = ValueNotifier<String?>(null);

  /// The More page of the open role listens to this (AppMoreCategoryHost): set it to a category id ('learning',
  /// 'prefs', …) and the page opens that category, then clears it. An id the page does not list is dropped.
  static final ValueNotifier<String?> requestedMoreCategory = ValueNotifier<String?>(null);

  /// Opens More's category [id] of the role home on screen (re-fires when the same id is asked twice).
  static void openMoreCategory(String id) {
    requestedMoreCategory.value = null;
    requestedMoreCategory.value = id;
  }

  /// `/more/<id>` (a reload, a shared link, the address bar) → the category id; null for any other route name.
  static String? moreCategoryOf(String? routeName) {
    if (routeName == null) return null;
    final segs = (Uri.tryParse(routeName)?.pathSegments ?? const <String>[]).where((s) => s.isNotEmpty).toList();
    if (segs.length != 2 || segs[0] != 'more') return null;
    return segs[1];
  }

  /// The tab that holds More for [role] (its page lists the categories).
  static String moreTabFor(String? role) => switch (role) {
        'parent' => 'pl_tab_more',
        'admin' || 'super-admin' || 'developer' => 'admin_more',
        'org-admin' || 'org-staff' => 'ws_profile',
        _ => 'profile',
      };

  /// Teachers have their own course screen. Set this once (e.g. in main()) to build it:
  ///   AppNavigator.teacherCourseBuilder = (course) => TeacherCourseScreen(course: course);
  /// Left null → teachers also get the shared CourseDetailScreen.
  static Widget Function(Map<String, dynamic> courseJson)? teacherCourseBuilder;

  /// Where a deep link pushes: the visible tab of the role shell on screen, else the root navigator.
  static NavigatorState? get _nav => AppShellNav.pushTarget() ?? navigatorKey.currentState;

  /// The org dashboard is the root navigator's top (its own tab pages included).
  static bool get _onOrgDashboard => topRouteObserver.rootRoute?.settings.name == '/org_dashboard';

  /// Runs [run] once the deferred part [id] is loaded (web: downloaded on the first deep link into it). D-1936: the
  /// download shows a progress bar on top of the app, and a second tap while it runs is ignored: its future never
  /// completes, so the caller's chain simply stops, as if the tap had not been made.
  static Future<T> _deferred<T>(String id, Future<void> Function() load, Future<T> Function() run) async {
    if (!await loadDeferredShown(id, load)) return Completer<T>().future;
    return run();
  }

  /// `exam:<id>` → the engine exam id (a copy of exam_setup.dart's `examIdFromRef`, which sits in a deferred part).
  static int? _examIdFromRef(Object? ref) {
    final m = RegExp(r'^exam:(\d+)$').firstMatch('${ref ?? ''}');
    return m == null ? null : int.tryParse(m.group(1)!);
  }

  static Future<void> openCourse(int courseId, {int? ref}) async {
    await _nav?.push(MaterialPageRoute(
      settings: const RouteSettings(name: '/course-by-id'),
      builder: (_) => CourseLinkLoader(courseId: courseId, ref: ref),
    ));
  }

  /// A public profile by @username (profile links `https://alfheemacademy.com/@name`, D-074).
  static Future<void> openProfile(String username) async {
    await _nav?.push(MaterialPageRoute(
      settings: RouteSettings(name: '/@$username'),
      builder: (_) => PublicProfileScreen(username: username),
    ));
  }

  /// A server "action" `{module, target_id?, route?}` (the organization journey's steps and help entries, D-994): a
  /// named [route] when it names one, else [openModule] like a notification tap.
  static Future<void> openAction({String? module, int? targetId, String? route, int? orgId}) async {
    if ((route ?? '').isNotEmpty) {
      final ctx = navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted || !ctx.read<MyAuthProvider>().isAuthenticated || ViewAsState.active) return;
      await _nav?.pushNamed(route!);
      return;
    }
    await openModule(module, targetId: targetId, orgId: orgId);
  }

  /// module: profile | course | course_profile | notifications (the inbox page on its Notifications tab) | inbox ([kind]
  /// names the tab: todo · notifications · announcements / news / offers · done; To do by default) | support (the help
  /// center) | my_courses | subscription | org_exams | calendar |
  /// org_reports | org_timetable (needs [orgId]: the organization's Timetable section, on that draft) |
  /// live_lobby ([kind] `session` | `meeting` + [targetId]: that room's admission lobby, live-rooms-spec §4) |
  /// points (top-up approved / rejected → the wallet) | live_plan (plan bought / free time over → the wallet with
  /// the live-meeting plan sheet open, live-rooms-spec §8 – §9; also live_plan_expiring · live_plan_renewed ·
  /// live_plan_renew_failed, Part 3 §15) | rag_learning · rag_alerts (platform admins only: the assistant's Learning
  /// page / the console's Alerts tab, `rag_admin_links.dart`; anyone else the notifications list) | app_release ·
  /// app_releases (super admins only, D-143: [targetId] = the release → its page, else App versions)
  ///
  /// games_champions (Games v3; [targetId] = the champion id, `scope_kind` / `scope_key` / `period_kind` in [data]) →
/// the Hall of Champions on that board, plus the winner sheet when the win is mine and not shown yet. rewards
/// ([targetId] = a coupon id → My rewards on it; `section: invite` → its invite card).
///
/// org_invitations (a push / notification for a phone invitation; no org_id, I am not a member yet) → My organizations with the invitations card.
  ///
  /// parent_grades (D-350, a parent's notice that a child's result is out): the child's report with its grades; the
  /// notice does not say which child, so a parent of several picks one (a `student_id` in [data] is used if a server sends it).
  ///
  /// parent_child (D-873, a teacher's nudge about a parent's child): that child's report; `student_id` (or [targetId])
  /// names the child, and only a linked child opens (the server's target checks the link too).
  ///
  /// exam_notice (D-247; also exam_appeal · exam_result): [data] is the push / notification target (`exam_id`, `attempt_id`,
  /// `kind` …), else [targetId] is the exam.
  ///
  /// [link] (UX v3 phase 2) rides along to the screen it opens (org_work · org_council · org_delegation ·
  /// org_form_assignment: the ActionBanner, the focused part); action_inbox → Needs my action.
  static Future<void> openModule(String? module, {int? targetId, int? orgId, String? kind, Map<String, dynamic> data = const {}, NotifLink? link}) async {
    final root = navigatorKey.currentState;
    final ctx = navigatorKey.currentContext;
    final nav = _nav;
    if (root == null || nav == null || ctx == null || !ctx.mounted) return;
    // Not logged in (or an admin is only LOOKING at a user's app): never navigate on that user's behalf.
    if (!ctx.read<MyAuthProvider>().isAuthenticated || ViewAsState.active) return;
    // The assistant's notices to platform admins (rag_learning · rag_alerts): their own pages, else the list.
    if (await _deferred('rag_admin_links', rag_admin_links.loadLibrary, () => rag_admin_links.openRagAdminModule(nav, module, role: ctx.read<MyAuthProvider>().currentUser?.role))) return;
    if (!ctx.mounted) return;
    // the Downloads page lives in the phone / desktop app only: on the web such a link stays where it is
    if (!linkAvailableHere(module)) return;
    // an exam invitation (D-2463, type exam_invite): the exam itself, opened as from the student's list
    final inviteExam = int.tryParse('${data['exam_id'] ?? ''}') ?? targetId;
    if (module == 'exam' && (data['type'] == 'exam_invite' || kind == 'exam_invite') && inviteExam != null) {
      await nav.pushNamed('/exams/$inviteExam');
      return;
    }
    // the student tabs (games, Quran, grammar) have no tab in a teacher's shell: the same screens open as pages
    final section = ctx.read<MyAuthProvider>().currentUser?.role == 'teacher' ? learningSectionOfTab(module) : null;
    if (section != null) {
      if (!learningSectionOff(section)) await nav.push<void>(learningSectionPageRoute(section));
      return;
    }
    switch (module) {
      case 'live_companion': // the phone's push: show whatever is pending now (D-520)
        await CompanionIncoming.instance.check();
        return;
      case 'grade_cam_link': // Grade Cam (D-2866): a computer of mine asks this phone for its camera → that session's camera
      case 'grade_cam':
        final cid = '${data['client_id'] ?? (data['data'] is Map ? (data['data'] as Map)['client_id'] : null) ?? ''}';
        if (cid.isEmpty || gcLinkSwitchedOff) return;
        await nav.push<void>(MaterialPageRoute<void>(
            settings: RouteSettings(name: '/grade-cam/link/${Uri.encodeComponent(cid)}'), builder: (_) => GcLinkRouteEntry(clientId: cid)));
        return;
      case 'course':
        if (targetId != null) {
          await openCourse(targetId);
        } else {
          await nav.pushNamed('/notifications'); // "course" button without a course id: do not do nothing
        }
        return;
      case 'course_profile': // announcement · "attendance is open" · archive decision → the course profile
        if (targetId != null) {
          await nav.push(MaterialPageRoute(
              settings: RouteSettings(name: '/course-profile', arguments: targetId),
              builder: (_) => CoursePageLoader(courseId: targetId))); // the one course page, at the smart tab (D-111)
        } else {
          await nav.pushNamed('/notifications');
        }
        return;
      case 'course_project': // course projects (D-2760): a to-do / a notification {course_id, project_id?} → the course on its Projects tab
        final cid = targetId ?? int.tryParse('${data['course_id'] ?? ''}');
        if (cid == null) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(
            settings: RouteSettings(name: '/course-profile', arguments: cid),
            builder: (_) => CoursePageLoader(courseId: cid, tab: kCpTabProjects)));
        return;
      case 'support': // "Contact support" from the assistant (Track F) → the help center (complaints)
        if (targetId != null) { // a complaint notification / @mention (D-075) → that complaint
          await nav.push(MaterialPageRoute(
              settings: const RouteSettings(name: '/complaint'),
              builder: (_) => ChangeNotifierProvider<ComplaintProvider>(
                  create: (_) => ComplaintProvider(), child: ComplaintDetailScreen(complaintId: targetId))));
          return;
        }
        // the platform's admin console for the roles on the admin dashboard; everyone else the profile's
        // Complaints page (New complaint · My complaints · To resolve, D-086)
        if (const ['admin', 'super-admin', 'developer'].contains(ctx.read<MyAuthProvider>().currentUser?.role)) {
          await nav.push(MaterialPageRoute(
              settings: const RouteSettings(name: '/help-center'),
              builder: (_) => ChangeNotifierProvider<ComplaintProvider>(create: (_) => ComplaintProvider(), child: const ComplaintsScreen())));
        } else {
          await openComplaintsHub(nav);
        }
        return;
      case 'app_release': // App versions (D-143): a build finished / failed → that release; super admins only
      case 'app_releases':
        if (ctx.read<MyAuthProvider>().currentUser?.role != 'super-admin' || AppConfig.disableList.contains(kAppReleasesFeatureKey)) {
          await nav.pushNamed('/notifications');
        } else if (targetId != null) {
          await nav.push(MaterialPageRoute(
              settings: RouteSettings(name: '${AppReleasesPage.routeName}/$targetId'), builder: (_) => deferredAppReleaseDetail(targetId)));
        } else {
          await nav.push(MaterialPageRoute(settings: const RouteSettings(name: AppReleasesPage.routeName), builder: (_) => deferredAppReleases()));
        }
        return;
      case 'notifications':
        await nav.pushNamed('/notifications');
        return;
      case 'inbox': // a to-do / an announcement / an offer → the inbox page on that tab
        await nav.pushNamed('/inbox', arguments: inboxTabFromName(kind) ?? InboxTab.todo);
        return;
      case 'subscription':
        await nav.pushNamed('/subscription');
        return;
      case 'identity_requests': // a teacher needs an exam identifier → the student's dialog (D-150)
        return openIdentityRequestsFromLink(root);
      case 'exam':
      case 'exam_notice': // an appeal / results published / batch or session done (D-247): the screen it points at
      case 'omr_batch': // scan batch done (data.module)
      case 'mark_session': // grade-review session done
      case 'exam_proctor': // the exam hall locked a sitting (PROCTOR_PLAN BZ)
      case 'exam_appeal':
      case 'exam_result':
      case 'exam_results':
        if (!await _deferred('exam_notice', exam_notice.loadLibrary, () => exam_notice.openExamNotice(nav, exam_notice.ExamNotice.parse({...data, if (data['kind'] == null && kind != null) 'kind': kind, if (data['exam_id'] == null && data['data'] == null) 'exam_id': targetId, if (data['org_id'] == null) 'org_id': orgId}, module: module),
            teacher: const ['teacher', 'org-admin', 'org-staff', 'admin', 'super-admin'].contains(ctx.read<MyAuthProvider>().currentUser?.role)))) {
          await nav.pushNamed('/notifications');
        }
        return;
      case 'parent_grades': // "a new result for your child" (D-350): that child's grades, for a parent only
      case 'parent_child': // a teacher nudged my child (D-873): that child's report (progress), the server names the child
        if (ctx.read<MyAuthProvider>().currentUser?.role != 'parent' ||
            !await _deferred('parent_grades_link', parent_grades_link.loadLibrary, () => parent_grades_link.openParentGradesLink(
                nav, ctx, {...data, if (data['student_id'] == null && targetId != null) 'student_id': targetId}))) {
          await nav.pushNamed('/notifications');
        }
        return;
      case 'exam_identifiers': // a duplicate identifier → the exam's setup on its students step
        return _deferred('exam_setup_wizard', exam_setup_wizard.loadLibrary, () => exam_setup_wizard.openExamIdentifiersFromLink(nav, targetId));
      case 'chat': // a new message (push tap) or the Messages badge → that chat, or the list (D-330)
        await (topRouteObserver.currentRouteName == '/chat' ? _nav?.pushReplacementNamed('/chat', arguments: targetId) : _nav?.pushNamed('/chat', arguments: targetId)); // never two chat pages on top of each other
        return;
      case 'chat_reports': // an admin: the chat reports to review (D-330)
        await _nav?.pushNamed('/chat/reports');
        return;
      case 'teacher_todo': // the attention badge's "urgent items on your to-do list" (D-303) → the whole list
        await nav.push(MaterialPageRoute(settings: const RouteSettings(name: '/teacher-todo'), builder: (_) => deferredTeacherTodoPage()));
        return;
      case 'calendar': // meeting invitation / answer → the calendar on that meeting
        await nav.pushNamed('/calendar', arguments: targetId);
        return;
      case 'org_exams': // "exam timetable published" → My exams (the organization is already open)
        await nav.push(MaterialPageRoute(builder: (_) => deferredMyExams()));
        return;
      case 'org_invitation': // an organization invited an existing account (C7): the accept / reject dialog for it
        if (AppConfig.orgsEnabled && !AppConfig.disableList.contains(invitationsFeatureKey)) {
          await OrgInvitationPrompt.instance.showFor(targetId);
          return;
        }
        await nav.pushNamed(AppRoutes.location(AppRoutes.orgMemberships.id));
        return;
      case 'org_invitations': // an invitation to join an organization (phone invites, push + notification tap) → My organizations, which shows the invitations card
        await nav.pushNamed(AppRoutes.location(AppRoutes.orgMemberships.id));
        return;
      case 'org_student': // student lifecycle (D-1400): a status notice for staff → the unified student file;
        // focus `asks` (a student answered an ask) → the Student requests inbox, where it is decided
        if (orgId != null && (link?.focus ?? data['focus']) == 'asks' &&
            await _deferred('students_wiring', students_wiring.loadLibrary, () => students_wiring.openStudentRequestsFromLink(nav, orgId: orgId))) {
          return;
        }
        if (orgId != null && targetId != null &&
            await _deferred('students_wiring', students_wiring.loadLibrary, () => students_wiring.openStudentFromLink(nav, orgId: orgId, uid: targetId))) {
          return;
        }
        await nav.pushNamed('/notifications');
        return;
      case 'student_ask': // student lifecycle (D-1400): the organization asks me something → my ask page (id = the ask)
        if (targetId != null &&
            await _deferred('students_wiring', students_wiring.loadLibrary, () => students_wiring.openStudentAskFromLink(nav, targetId))) {
          return;
        }
        await nav.pushNamed('/notifications');
        return;
      case 'org_onboarding': // member onboarding (D-1200): staff open the case review page, the applicant their own page
        if (targetId == null || AppConfig.disableList.contains('org.onboarding')) {
          await nav.pushNamed('/notifications');
          return;
        }
        final staffSide = orgId != null && AppModeController.instance.opensDashboardFor(orgId) == true;
        if (staffSide) {
          await nav.pushNamed(AppRoutes.location(AppRoutes.orgOnboardingCase.id, {'orgId': orgId, 'caseId': targetId}));
        } else {
          await nav.push(MaterialPageRoute(builder: (_) => deferredOnbApplicantPage(caseId: targetId, orgId: orgId ?? 0)));
        }
        return;
      case 'onboard_intake': // an intake link tapped inside the app: /onboard/<code>
        final code = '${data['code'] ?? ''}';
        if (code.isNotEmpty) await nav.pushNamed(AppRoutes.location(AppRoutes.onboardIntakeLink.id, {'code': code}));
        return;
      case 'org_reports': // a report sent to me → Received reports
        await nav.push(MaterialPageRoute(builder: (_) => deferredOrgReceivedReports()));
        return;
      case 'org_timetable': // a draft timetable is ready / failed → the org dashboard's Timetable section on it
        if (orgId == null) {
          await nav.pushNamed('/notifications');
          return;
        }
        AttentionService.instance.orgTabRequest.value = OrgTabRequest(orgId, 'timetable', targetId != null ? 'open:$targetId' : 'generate');
        if (_onOrgDashboard) {
          WidgetsBinding.instance.addPostFrameCallback((_) => AppShellNav.popVisibleToRoot()); // the section, not a page above it
        } else {
          await root.pushNamed('/org_dashboard');
        }
        return;
      // academic advising requests / referrals / plans / accommodations (D-289 Phase 7): push `kind` request · plan ·
      // accommodation, or the app links org_adv_request · org_adv_plan → the request / the Support section, by audience
      case 'org_adv_request':
      case 'org_adv_plan':
      case 'advising' when const {'request', 'plan', 'accommodation'}.contains('${data['kind'] ?? (data['data'] is Map ? (data['data'] as Map)['kind'] : null) ?? kind}'):
        if (orgId != null && !AppConfig.disableList.contains('org.advising') &&
            await _deferred('adv_wiring', adv_wiring.loadLibrary, () => adv_wiring.advOpenSupportLink(nav, orgId: orgId, data: data, module: module, kind: kind))) {
          return;
        }
        await nav.pushNamed('/notifications');
        return;
      // academic advising (D-289): an urgent flag · an escalation · a review due names the student → their 360
      case 'advising':
      case 'org_adv_appointment': // Phase 5 (push data `kind`): an appointment · a conversation · a survey
      case 'org_adv_thread':
      case 'org_adv_survey':
        final inner = data['data'];
        // Phase 8: a group message (student → the message, sender → its tracking) · the daily data check
        if (orgId != null && !AppConfig.disableList.contains('org.advising') &&
            await _deferred('adv_wiring', adv_wiring.loadLibrary, () => adv_wiring.advOpenAnalyticsLink(nav, orgId: orgId, data: {...data, if (inner is Map) ...inner.cast<String, dynamic>()}))) {
          return;
        }
        final advKind = '${data['kind'] ?? (inner is Map ? inner['kind'] : null) ?? (module == 'advising' ? kind : module) ?? ''}';
        if (orgId != null && advKind.startsWith('org_adv_') && !AppConfig.disableList.contains('org.advising') &&
            await _deferred('adv_wiring', adv_wiring.loadLibrary, () => adv_wiring.advOpenCommLink(nav, orgId: orgId, data: {...data, 'kind': advKind}))) {
          return;
        }
        final member = int.tryParse('${data['member_id'] ?? (inner is Map ? inner['member_id'] : null) ?? ''}');
        // Phase 6 early warning: a notice naming a screen (alerts · workspace · advisor) or "propose a meeting"
        final flat = <String, dynamic>{...data, if (inner is Map) for (final e in inner.entries) '${e.key}': e.value};
        if (orgId != null && !AppConfig.disableList.contains('org.advising') && (flat['screen'] != null || flat['action'] == 'propose_meeting')) {
          if (await _deferred('adv_wiring', adv_wiring.loadLibrary, () => adv_wiring.advOpenScreenLink(nav, orgId: orgId, data: flat))) return;
        }
        if (member != null && orgId != null && !AppConfig.disableList.contains('org.advising')) {
          await _deferred('adv_wiring', adv_wiring.loadLibrary, () => adv_wiring.advOpenStudentLink(nav, orgId: orgId, memberId: member));
        } else {
          await nav.pushNamed('/notifications');
        }
        return;
      // governance (D-057): an item · a council session · a delegation · a form I must answer
      case 'action_inbox': // UX v3 phase 2: a grouped summary / a badge with several items → Needs my action
        await _deferred('needs_my_action', needs_action.loadLibrary,
            () => nav.push(MaterialPageRoute(settings: const RouteSettings(name: '/needs-my-action'), builder: (_) => needs_action.NeedsMyActionPage())));
        return;
      // projects showcase (D-2745): a push / notification (`module: showcase`, `project_id`), an inbox to-do
      // (`focus: consent | endorse`) or an org task row (`org_showcase` + id) → the project, «مشاريعي» or the board
      case 'showcase':
      case 'org_showcase':
        final pid = targetId ?? int.tryParse('${data['project_id'] ?? ''}');
        final scOrg = orgId ?? int.tryParse('${data['org_id'] ?? ''}');
        if (scOrg != null &&
            await _deferred('sc_wiring', sc_wiring.loadLibrary,
                () => sc_wiring.scOpenLink(nav, ctx, orgId: scOrg, projectId: pid, focus: '${data['focus'] ?? ''}'))) {
          return;
        }
        await nav.pushNamed('/notifications');
        return;
      case 'org_work':
        // student lifecycle (D-1400): a lifecycle request keeps `org_work` + id and adds lifecycle_request_id / role
        final lifecycleId = int.tryParse('${data['lifecycle_request_id'] ?? ''}');
        if (orgId != null && lifecycleId != null &&
            await _deferred('students_wiring', students_wiring.loadLibrary,
                () => students_wiring.openLifecycleRequestFromLink(nav, orgId: orgId, id: lifecycleId, role: data['role']?.toString()))) {
          return;
        }
        if (targetId != null) await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenItemLink(nav, ctx, targetId, orgId: orgId, link: link));
        return;
      case 'org_department': // Institutions v2 phase 2: e.g. "you are now the acting head" → that department's dashboard (staff)
        final link = await _deferred('org_inst_notify', org_notify.loadLibrary, () async => org_notify.orgDeptLinkTarget(
            deptId: targetId, orgId: orgId, orgsEnabled: AppConfig.orgsEnabled, disabled: AppConfig.disableList, manages: org_notify.orgManages(ctx, orgId)).name);
        if (!ctx.mounted) return;
        switch (link) {
          case 'dashboard':
            await org_notify.openOrgDepartmentLink(nav, ctx, targetId!);
          case 'departments': // no department id: the dashboard's Departments list
            AttentionService.instance.orgTabRequest.value = OrgTabRequest(orgId!, 'people', 'departments');
            if (_onOrgDashboard) {
              WidgetsBinding.instance.addPostFrameCallback((_) => AppShellNav.popVisibleToRoot());
            } else {
              await root.pushNamed('/org_dashboard');
            }
          default:
            await nav.pushNamed('/notifications');
        }
        return;
      case 'org_institution_health': // Institutions v2 phase 6: the hourly health job found something → Institution health (managers)
        final opened = await _deferred('org_institution_health', org_health.loadLibrary, () => org_health.openInstitutionHealthLink(nav, ctx, orgId));
        if (!opened && ctx.mounted) await nav.pushNamed('/notifications');
        return;
      case 'org_council':
        if (targetId != null) await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenSessionLink(nav, ctx, targetId, orgId: orgId, link: link));
        return;
      case 'org_message': // an organization's message to me (D-975) → my organization messages, on that message
        if (AppConfig.disableList.contains(orgMessagesFeatureKey)) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(
          settings: const RouteSettings(name: '/org_messages'),
          builder: (_) => OrgMyMessagesPage(orgId: orgId, openId: targetId,
              onOpenItem: (_, r) => r.workItemId != null ? openModule('org_work', targetId: r.workItemId, orgId: r.orgId ?? orgId) : null),
        ));
        return;
      case 'org_delegation': // UX v3 phase 2: id = the delegation → that one
        if (targetId != null) {
          await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenDelegationById(nav, targetId, orgId: orgId, link: link));
          return;
        }
        await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenDelegationLink(nav, ctx, null, orgId: orgId));
        return;
      case 'org_form_assignment': // id = the assignment → its fill screen while pending
        if (targetId != null) {
          await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenAssignmentById(nav, targetId, link: link));
          return;
        }
        await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenAssignmentsLink(nav));
        return;
      case 'org_delegations':
        await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenDelegationLink(nav, ctx, null, orgId: orgId));
        return;
      case 'org_assignments':
        await _deferred('gov_wiring', gov_wiring.loadLibrary, () => gov_wiring.govOpenAssignmentsLink(nav));
        return;
      case 'records': // a meeting recording / a Records edit is ready or failed → Records on that item (D-311)
        if (AppConfig.disableList.contains(kRecordsFeatureKey)) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(
            settings: const RouteSettings(name: '/records'), builder: (_) => deferredRecordsPage(highlightId: targetId)));
        return;
      case 'records_shared': // someone shared a recording with me (D-312) → its player, or Shared with me without a token
        final token = '${data['token'] ?? ''}'.trim();
        if (AppConfig.disableList.contains(kRecordsFeatureKey) || AppConfig.disableList.contains(kRecordsShareFeatureKey)) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(
            settings: const RouteSettings(name: '/records/shared'),
            builder: (_) => token.isEmpty || token == 'null' ? deferredRecordsPage(shared: true) : deferredSharedRecordPage(token)));
        return;
      case 'self_learning': // a daily lesson or a review question was delivered (Learning Hub v2 §5, D-1610) → My daily learning
      case 'sl_lesson':
      case 'sl_review':
        if (slOff()) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(settings: const RouteSettings(name: '/learn/daily'), builder: (_) => deferredSelfLearningPage()));
        return;
      case 'games_challenge': // Games v4 T76: a friends challenge (`code` in the data) → its page
        final chCode = '${data['code'] ?? (data['data'] is Map ? (data['data'] as Map)['code'] : null) ?? ''}';
        if (chCode.isEmpty || chCode == 'null' || gamesChallengesOff()) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(
            settings: RouteSettings(name: '/games/c/$chCode'), builder: (_) => deferredChallengePage(chCode)));
        return;
      case 'games_champions': // Games v3 (CONTRACT §1): a champions period was computed → the Hall on that board;
        // my own win (the push names its champion id) → the winner sheet on top, once per win
        if (championsOff()) {
          await nav.pushNamed('/notifications');
          return;
        }
        final inner = data['data'] is Map ? Map<String, dynamic>.from(data['data'] as Map) : const <String, dynamic>{};
        Object? field(String k) => data[k] ?? inner[k];
        final scopeKind = '${field('scope_kind') ?? 'platform'}';
        final scopeKey = field('scope_key');
        final scope = ChampionScope(scope: scopeKind, key: scopeKey == null || '$scopeKey'.isEmpty || '$scopeKey' == 'null' ? null : '$scopeKey');
        final period = '${field('period_kind') ?? kind ?? 'daily'}';
        unawaited(nav.push(MaterialPageRoute(
            settings: const RouteSettings(name: '/games/champions'),
            builder: (_) => HallOfChampionsPage(scope: scope, tab: period == 'weekly' ? 1 : 0))));
        final win = targetId == null ? null : MeHomeService.instance.home?.raw['champion'];
        final w = HomeChampion.maybe(win);
        if (w != null && w.championId == targetId && !await WinnerSeen.has(w.championId)) {
          final c2 = navigatorKey.currentContext;
          if (c2 != null && c2.mounted) {
            await showWinnerSheet(c2, w,
                onUse: () => openModule('rewards', targetId: w.couponId));
          }
        }
        return;
      case 'rewards': // Games v3: a coupon was issued / is about to expire → My rewards on it; a friend qualified → the invite card
        if (rewardsOff()) {
          await nav.pushNamed('/notifications');
          return;
        }
        final section = '${data['section'] ?? (data['data'] is Map ? (data['data'] as Map)['section'] : null) ?? kind ?? ''}';
        await nav.push(MaterialPageRoute(
            settings: const RouteSettings(name: '/rewards'),
            builder: (_) => deferredMyRewardsPage(focusCouponId: targetId, section: section == 'invite' ? 'invite' : null)));
        return;
      case 'live_lobby': // someone waits at the door of a room I host → the meeting / session with its lobby sheet
        await openLiveLobby(LiveRoomRef.parse(kind, targetId));
        return;
      case 'points':
      case 'live_plan':
      case 'live_plan_expiring': // Part 3 §15: the plan ends within 3 days · renewed · could not renew → the plan
      case 'live_plan_renewed':
      case 'live_plan_renew_failed':
        if (AppConfig.disableList.contains(kPointsFeatureKey)) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push(MaterialPageRoute(
            settings: const RouteSettings(name: '/points'),
            builder: (_) => deferredPointsWalletPage(openPlan: pointsModuleFor(module) == 'live_plan')));
        return;
      case 'parent_packages': // D-2968: my child's booking with a teacher's package (accepted, declined, pay, paid) → «حجوزات المعلمين»
        if (ctx.read<MyAuthProvider>().currentUser?.role != 'parent') {
          await nav.pushNamed('/notifications');
          return;
        }
        final child = parentChildOf(data);
        await _deferred('pa_packages_page', pa_packages_page.loadLibrary, () => nav.push(MaterialPageRoute<void>(
            settings: RouteSettings(name: child == null ? '/parent/packages' : '/parent/children/$child/packages'),
            builder: (_) => pa_packages_page.PaPackagesPage(childId: child))));
        return;
      case 'my_bookings': // D-3125: the «حجز ينتظر دفعك» item → a student's own bookings, a parent's child's ([targetId])
        final who = ctx.read<MyAuthProvider>().currentUser?.role;
        if (who == 'parent') return openModule('parent_packages', data: {'child_id': ?targetId});
        if (who != 'student' || AppConfig.disableList.contains('packages')) {
          await nav.pushNamed('/notifications');
          return;
        }
        await nav.push<void>(MaterialPageRoute(settings: const RouteSettings(name: '/me/teachers'), builder: (_) => deferredMyTeachersPage()));
        return;
      case 'package': // a booking notice of a course package (type package / package_request_updated, D-2962)
      case 'course_packages': // the «طلبات حجز» attention item {module: course_packages, course_id} / its target
      case 'package_requests':
        if (AppConfig.disableList.contains('packages')) {
          await nav.pushNamed('/notifications');
          return;
        }
        final role = ctx.read<MyAuthProvider>().currentUser?.role;
        if (role == 'parent') return openModule('parent_packages', targetId: targetId, data: data);
        final (:packageId, :courseId) = packageLinkIds(module!, targetId, data);
        if (role == 'student') {
          // the student's package page (status, times, the address once allowed, pay / cancel)
          if (packageId != null) {
            // «انقبل طلبك، ادفع» / «فضى لك مقعد»: the notice's tap is the Pay tap too (the page starts the payment
            // only when the booking still waits for it)
            final pay = const {'approved', 'offered'}.contains('${data['status'] ?? ''}');
            await nav.push<void>(MaterialPageRoute(
                settings: RouteSettings(name: '/packages/$packageId'), builder: (_) => deferredPackagePage(packageId, autoPay: pay)));
          } else if (courseId != null) {
            await openCourse(courseId);
          } else {
            await nav.pushNamed('/notifications');
          }
          return;
        }
        // the teacher (or an admin): the course's bookings, on the waiting requests when that is what it is about
        await _deferred('package_bookings', package_bookings.loadLibrary,
            () => package_bookings.openPackageBookingsLink(nav, courseId: courseId, packageId: packageId, status: packageBookingsFilterOf(data)));
        return;
      case 'teacher_profile': // V5: my teacher card changed state → my teacher profile and packages
      case 'teacher_review': // V5: a teacher card waits for review (admins) → the review queue
      case 'package_review': // V5: super admin → the package queue on it; the package's teacher → that package
      case 'teacher_center': // W32: a teacher asks to join a centre (admins) → the queue; the answer (the teacher) → my centres
        await _deferred('teachers_links', teachers_links.loadLibrary,
            () => teachers_links.openTeachersModule(nav, module, targetId: targetId, role: ctx.read<MyAuthProvider>().currentUser?.role));
        return;
      case 'question_report': // hubs R1: many students hid a question (admins) → the content manager on that report
        await _deferred('hub_links', hub_links.loadLibrary,
            () => hub_links.openQuestionReport(nav, targetId, role: ctx.read<MyAuthProvider>().currentUser?.role));
        return;
      case 'games_hub': // a game hub of the Games tab: kind culture | nahw | quran
        final hub = kind ?? '${data['hub'] ?? ''}';
        requestedGameHub.value = const {'culture', 'nahw', 'quran'}.contains(hub) ? hub : null;
        return openModule('games');
      case 'profile': // the account tab (N10: '/profile' used to open the edit-account form)
      case 'my_courses':
      case 'games': // V5 E4d: a come-back nudge (link {module: games}) → the student's Games tab
      case 'store': // "tell me when" (core/notify_me.dart): buying is open again / a Quran teacher is available
      case 'quran': // and the daily reminder (type quran_reminder)
      case 'nahw':
      // These are tabs inside the dashboards: pop to the root and ask the AppShell to switch (the shell then shows
      // that tab's root page, D-081).
        root.popUntil((r) => r.isFirst);
        requestedTab.value = null; // re-fire even if the same id is requested twice
        requestedTab.value = module;
        AppShellNav.popVisibleToRootAfterSwitch();
        return;
      default:
      // A module this app version does not know (server added a new one) → the notifications list
      // is the safest place to land instead of silently ignoring the tap.
        await nav.pushNamed('/${module??''}');
    }
  }

  /// Opens what a link points at (UX v3 phase 2: notification target, push, action inbox row, attention badge):
  /// stale → [StaleLinkPage]; else its organization first, then [openModule] with the link riding along.
  static Future<void> openLink(NotifLink l) async {
    if (ViewAsState.active) return;
    if (l.stale) return _openStale(l);
    if (l.orgId != null) await _openOrgFirst(l.orgId!, false);
    await openModule(l.module, targetId: l.id, orgId: l.orgId, link: l);
  }

  /// "This item was already handled" with a button to where it lives now (the server's `fallback.module`).
  static Future<void> _openStale(NotifLink l) async {
    final nav = _nav;
    if (nav == null) return;
    final fb = l.fallbackModule;
    await _deferred('action_banner', action_banner.loadLibrary, () => nav.push(MaterialPageRoute(
        settings: const RouteSettings(name: '/notification-stale'),
        builder: (ctx) => action_banner.StaleLinkPage(
              reason: l.staleReason,
              fallbackLabel: fb == null || fb == 'notifications' ? (AppConfig.lang == 'ar' ? 'إلى الإشعارات' : 'Go to notifications') : null,
              onFallback: () {
                Navigator.of(ctx).pop();
                openModule(fb ?? 'notifications', orgId: l.orgId);
              },
            ))));
  }

  /// The teachers / packages notification types (V5) are their own modules: the server's target names none for them.
  static String? _teachersModule(Object? type) {
    final t = '${type ?? ''}'.toLowerCase();
    return const {'teacher_profile', 'teacher_review', 'package_review', 'teacher_center'}.contains(t) ? t : null;
  }

  /// A package notification (type `package`, or the event's name): a PARENT's is the child's «حجوزات المعلمين»
  /// (D-2968), anyone else's the `package` module (the teacher's bookings page, the student's package page, D-2962).
  static String? _parentPackagesModule(Object? type) {
    final t = '${type ?? ''}'.toLowerCase();
    if (t != 'package' && t != 'package_request_updated') return null;
    final ctx = navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return null;
    try {
      return ctx.read<MyAuthProvider>().currentUser?.role == 'parent' ? 'parent_packages' : 'package';
    } on ProviderNotFoundException {
      return 'package';
    }
  }

  /// The package and the course a package link names. `package`: the push's {type: package, id} / the event's
  /// {package_id, course_id} / a list tap's related id ([targetId] when no course is named); `course_packages` /
  /// `package_requests`: [targetId] or `course_id` is the course.
  @visibleForTesting
  static ({int? packageId, int? courseId}) packageLinkIds(String module, int? targetId, Map<String, dynamic> data) {
    int? n(Object? v) => int.tryParse('${v ?? ''}');
    final course = n(data['course_id']) ?? (module == 'package' ? null : targetId);
    if (module != 'package') return (packageId: n(data['package_id']), courseId: course);
    final t = '${data['type'] ?? ''}';
    final pkg = n(data['package_id']) ?? (t == 'package' || t == 'package_request_updated' ? n(data['id']) : null) ?? (course == null ? targetId : null);
    return (packageId: pkg, courseId: course);
  }

  /// The fields of a link: its own keys, then those of a nested `data` / `target` / `action` map (a push's payload,
  /// the target answer's action) for the keys the top level does not carry.
  static Object? _linkField(Map<String, dynamic> data, String key) {
    final v = data[key];
    if (v != null && '$v'.isNotEmpty) return v;
    for (final k in const ['data', 'target', 'action']) {
      final m = data[k];
      if (m is Map && m[key] != null && '${m[key]}'.isNotEmpty) return m[key];
    }
    return null;
  }

  /// The linked child a parent's package link names, as the server sent it: `child_id`, else `student_id`
  /// (B3 #3; null = every child's bookings).
  @visibleForTesting
  static int? parentChildOf(Map<String, dynamic> data) {
    final id = int.tryParse('${_linkField(data, 'child_id') ?? _linkField(data, 'student_id') ?? ''}');
    return id != null && id > 0 ? id : null;
  }

  /// The filter the teacher's course bookings open on (F15): the waiting requests when the link is about a request
  /// (`status: requested`) or names no status (the «طلبات حجز» item, a plain notification); every open booking when it
  /// is about a payment, a cancellation, an expiry … (`status` anything else).
  @visibleForTesting
  static String packageBookingsFilterOf(Map<String, dynamic> data) {
    final status = '${_linkField(data, 'status') ?? ''}'.trim();
    return status.isEmpty || status == 'requested' ? 'requested' : 'open';
  }

  /// The hubs' notification types when the server names no module for them.
  static String? _hubsModule(Object? type) => switch ('${type ?? ''}'.toLowerCase()) {
        'quran_reminder' => 'quran',
        'question_report' => 'question_report',
        _ => null,
      };

  /// Notification list tap / push tap. Asks the server where the notification points (the answer also marks it
  /// read). Returns false when the server could not be asked (a push then routes by its own data). [type] and
  /// [relatedId] (the list row's `related_type` / `related_id`) route what the server answers no module for.
  static Future<bool> openNotification(String notificationId, {String? type, int? relatedId}) async {
    try {
      final r = await ApiClient().get('/api/v1/notifications/$notificationId/target');
      if (r is! Map) return false;
      final link = NotifLink.fromTarget(r);
      if (link != null && link.stale) {
        await _openStale(link);
        return true;
      }
      // the wallet / plan notifications (points_topup, live_plan*) when the server names no module
      final module = _parentPackagesModule(r['type'] ?? r['related_type'] ?? type) ??
          r['module']?.toString() ??
          link?.module ??
          pointsModuleFor((r['type'] ?? r['related_type'])?.toString()) ??
          _teachersModule(r['type'] ?? r['related_type'] ?? type) ??
          _hubsModule(r['type'] ?? r['related_type'] ?? type);
      final courseId = int.tryParse('${r['course_id'] ?? ''}');
      final orgId = int.tryParse('${r['org_id'] ?? ''}') ?? link?.orgId;
      if (orgId != null && await _openOrgFirst(orgId, module == null && courseId == null)) return true;
      await openModule(module,
          targetId: courseId ?? int.tryParse('${r['target_id'] ?? ''}') ?? link?.id ?? (_teachersModule(type) != null || module == 'question_report' || module == 'package' ? relatedId : null),
          orgId: orgId,
          kind: (r['kind'] ?? r['related_type'])?.toString(),
          data: Map<String, dynamic>.from(r),
          link: link);
      return true;
    } catch (_) {
      return false; // tapping must never crash
    }
  }

  /// The `live_lobby` deep link: a meeting opens the calendar on that meeting, a course session stays where the
  /// host is; the lobby sheet (waiting list, Admit / Reject) opens on top either way.
  static Future<void> openLiveLobby(LiveRoomRef? ref) async {
    final nav = _nav;
    if (nav == null) return;
    if (ref == null || AppConfig.disableList.contains(kLiveLobbyFeatureKey)) {
      await nav.pushNamed('/notifications');
      return;
    }
    if (ref.isMeeting && topRouteObserver.currentRoute?.settings.name != '/calendar') {
      unawaited(nav.pushNamed('/calendar', arguments: ref.id));
      await Future<void>.delayed(const Duration(milliseconds: 350)); // let the calendar settle under the sheet
    }
    final ctx = navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await showLobbySheet(ctx, ref);
  }

  /// The "Generate now" button of a "term without a timetable" push (data: org_id, term_id, action: generate):
  /// runs the one-tap generation (POST …/schedules/auto) and opens the Timetable section on the draft — or, when
  /// the server still refuses, on the term card with the reasons. Returns a text to show, null when nothing to say.
  static Future<String?> generateTermFromPush(Map<String, dynamic> data) async {
    final orgId = int.tryParse('${data['org_id'] ?? ''}');
    final termId = int.tryParse('${data['term_id'] ?? ''}');
    if (orgId == null || termId == null || ViewAsState.active) {
      await openFromPush(data);
      return null;
    }
    int? sid;
    String? text;
    try {
      final r = await ApiClient().post('/api/v1/org/orgs/$orgId/schedules/auto', body: {'term_id': termId});
      sid = r is Map ? int.tryParse('${(r['schedule'] as Map?)?['id'] ?? ''}') : null;
    } catch (e) {
      final err = ApiException.from(e);
      final run = (ApiException.asMap(err.body)?['detail'] as Map?)?['run'];
      sid = run is Map ? int.tryParse('${run['schedule_id'] ?? ''}') : null;   // already running: follow it
      if (err.code != 'generation_running') text = err.message;
    }
    await _openOrgFirst(orgId, false);
    await openModule('org_timetable', targetId: sid, orgId: orgId);
    return text;
  }

  /// FCM payload (tap or foreground). Uses explicit fields when present, else course_id.
  static Future<void> openFromPush(Map<String, dynamic> data) async {
    if (ViewAsState.active) return;
    // UX v3 phase 2: the push names its notification → it is marked read (PUT …/read) and the target answer routes
    // it; the push's own data is the fallback when the server cannot be asked
    final link = NotifLink.fromPush(data);
    final nid = link?.notificationId;
    if (nid != null) {
      unawaited(ApiClient().put('/api/v1/notifications/$nid/read').then((_) {}, onError: (_) {}));
      if (await openNotification(nid, type: data['type']?.toString(),
          relatedId: int.tryParse('${data['id'] ?? data['teacher_id'] ?? data['related_id'] ?? ''}'))) {
        return;
      }
    }
    // a join request for a room I host: {type: live_lobby, kind, id} (live-rooms-spec §4)
    if (data['type'] == 'live_lobby') {
      return openModule('live_lobby', targetId: int.tryParse('${data['id'] ?? data['target_id'] ?? ''}'), kind: '${data['kind'] ?? ''}');
    }
    // course-profile notifications carry {type: course_profile, id: <course id>} (services/organization notify_users)
    final profile = data['type'] == 'course_profile';
    final timetable = data['type'] == 'org_timetable';        // a draft timetable is ready (schedule_auto / autopilot)
    // the wallet and the plan push {type: points | live_plan | live_plan_expiring | live_plan_renewed | …} (spec §9, §15)
    final module = _parentPackagesModule(data['type']) ??
        data['module']?.toString() ??
        (data['type'] == 'engagement_nudge' ? 'games' : null) ?? // V5 E4d: a nudge push without its module
        _teachersModule(data['type']) ??
        _hubsModule(data['type']) ??
        (profile ? 'course_profile' : (timetable ? 'org_timetable' : (data['type'] == 'exam_notice' ? 'exam_notice' : data['type'] == 'org_invitation' ? 'org_invitation' : data['type'] == 'org_onboarding' ? 'org_onboarding' : pointsModuleFor(data['type']?.toString()))));
    final govPush = (module ?? '').startsWith('org_');        // governance pushes carry {module, id}
    final rewardsPush = module == 'games_champions' || module == 'rewards'; // Games v3 pushes carry {module, id}
    final target = int.tryParse('${data['target_id'] ?? data['course_id'] ?? (module == 'org_onboarding' ? data['case_id'] ?? data['related_id'] : null) ?? (profile || timetable || govPush || rewardsPush ? data['id'] : null) ?? (module == 'org_invitation' ? data['related_id'] : null) ?? (module == 'package_review' || module == 'question_report' ? data['id'] : null) ?? (module == 'teacher_review' ? data['teacher_id'] : null) ?? ''}') ?? _examIdFromRef(data['exam_ref']);
    final orgId = int.tryParse('${data['org_id'] ?? ''}');
    if (orgId != null && await _openOrgFirst(orgId, module == null && target == null)) return;
    if (module != null) {
      return openModule(module,
          targetId: target, orgId: orgId, kind: module == 'inbox' ? '${data['tab'] ?? data['segment'] ?? data['kind'] ?? ''}' : null, data: data, link: link);
    }
    if (target != null) return openCourse(target);
    await _nav?.pushNamed('/notifications');
  }

  /// Organization notification (push data / tap target carry `org_id`): open that organization BEFORE routing, so the
  /// screen it leads to shows that organization (its timezone and feature offs too). The organization is selected in
  /// BOTH [AppModeController] and [OrgSession] (before, only the mode followed, so a push for org B opened B's page
  /// under A's dashboard), and when it is a different organization from the one open, A's org pages close first.
  /// An organization where I am staff opens its dashboard ([AppModeController.opensDashboard]); one where I study,
  /// the member home. Returns true when it already navigated (nothing more specific to open: back to the home root /
  /// the dashboard, now in that organization). Never throws: tapping must never crash.
  static Future<bool> _openOrgFirst(int orgId, bool homeOnly) async {
    if (!AppConfig.orgsEnabled) return false;
    final ctl = AppModeController.instance;
    OrgSession? session;
    try {
      session = navigatorKey.currentContext?.read<OrgSession>();
    } catch (_) {/* no provider in scope */}
    bool? staff;
    try {
      // cold start: the memberships are not known yet - wait for them (bounded) before deciding staff or student
      if (!ctl.loaded) await ctl.ready();
      await ctl.openOrg(orgId);
      staff = ctl.opensDashboardFor(orgId);
      // the overview does not list it (it failed / is slow): the dashboard's own list decides
      if (staff == null && session != null) {
        if (!session.loaded) await session.load().timeout(const Duration(seconds: 6), onTimeout: () {});
        if (session.loaded && !session.loadFailed) staff = session.items.any((o) => o['id'] == orgId);
      }
      final other = session != null && session.currentId != null && session.currentId != orgId;
      // an organization where I only study is never selected in the dashboard's session
      if (staff != false) session?.open(orgId);
      if (other) {
        // org A -> org B: A's pages go, B is selected (OrgSession.select clears A's context)
        final root = navigatorKey.currentState;
        if (root != null) closeOrgPages(root);
      }
    } catch (_) {/* never block the tap */}
    if (!homeOnly) return false;
    final root = navigatorKey.currentState;
    if (staff == true) {
      // the staff dashboard of that organization: reuse the one on screen, else open it
      if (_onOrgDashboard) {
        if (root != null) closeOrgPages(root);
      } else {
        root?.popUntil((r) => r.isFirst);
        if (topRouteObserver.rootRoute?.settings.name != '/org_dashboard') unawaited(root?.pushNamed('/org_dashboard'));
      }
      return true;
    }
    root?.popUntil((r) => r.isFirst);
    AppShellNav.popVisibleToRoot(); // and the tab on screen back to its own first page
    return true;
  }

  static String get homeRoute {
    final ctx = navigatorKey.currentContext;
    return ctx == null ? '/login' : ctx.read<MyAuthProvider>().homeRoute;
  }
}