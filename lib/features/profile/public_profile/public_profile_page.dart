// lib/features/profile/public_profile/public_profile_page.dart
//
// The ONE profile page per person (D-074, D-850 – D-855). Everyone sees the same body (PublicProfileView); only
// who looks changes what is around it:
//
//   PublicProfileScreen(username:, fallback:)   a visitor: GET /api/v1/public/u/{username} (no token, ever). A guest
//                                      gets it straight from the link, with no sign-in and no authenticated call,
//                                      plus the soft "join Alfaheem" card; a course opens its public preview
//                                      (`/c/<id>`). Signed in as that very person → MyProfileScreen instead.
//                                      [fallback] replaces "not found" (a course's instructor without a public page)
//   MyProfileScreen                    the owner: GET /api/v1/me/public-profile — the page exactly as visitors see it
//                                      (even while private) under the owner panel: public on / off, which sections
//                                      show, Edit profile, Share, Account & settings, the teacher's documents
//   ProfileOwnerPanel                  that panel, plain values (test/ui/public_profile_stats_test.dart)
//   openPersonProfile(context, …)      a course's instructor → their one page when they have a username, else the
//                                      instructor screen (course_instractor_profile.dart, kept for documents)
//   shareProfileLink(context, …)       the app's one share sheet (D-307): the link, Copy, the system share sheet, QR
//   ShareMyProfileTile / MyProfileTile the Account page's rows (kill switches `auth.username` + `profile.public_link`,
//                                      `profile.my_profile`)
// Routing: main.dart `_router` (`/@name`: guests get this page directly, D-854), DeepLinkService, AppNavigator.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/utils/widget/app_bar.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart';
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:flutter_education_app/utils/widget/deep_link_service.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/auth/username.dart' show kUsernameFeatureKey, UsernameRules;
import 'package:flutter_education_app/features/home/student/models.dart' show TeacherProfileData;
import 'package:flutter_education_app/features/home/teacher/teacher_home_provider.dart';
import 'package:flutter_education_app/design/app_share_sheet.dart' show showAppShareSheet, appLinkKindLabel, AppLinkKind;
import 'package:flutter_education_app/features/profile/course_instractor_profile.dart' show InstructorProfileScreen;
import 'package:flutter_education_app/features/profile/update_account_widget.dart' show EditAccountScreen;
import 'package:flutter_education_app/features/profile/public_profile/public_profile.dart';
import 'package:flutter_education_app/features/profile/public_profile/profile_audience.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_view.dart';
import 'package:flutter_education_app/design/app_header.dart' show AppHeader;
import 'package:flutter_education_app/features/profile/teacher/t2_frame.dart' show T2HeroScroll, T2Scope;
import 'package:flutter_education_app/features/profile/teacher/t3_public_panel.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredTeacherHub, deferredTeacherPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teacherOnboardingOff;

/// True when the signed-in person is [username] (a confirmed name): their link opens the owner's page.
bool _isMe(BuildContext context, String username) {
  final u = context.read<MyAuthProvider>();
  final me = u.isAuthenticated ? u.currentUser : null;
  final mine = me?.username;
  return me != null && mine != null && me.usernameConfirmed && UsernameRules.normalize(mine) == UsernameRules.normalize(username);
}

class PublicProfileScreen extends StatefulWidget {
  const PublicProfileScreen({super.key, required this.username, this.fallback});

  /// With or without "@", any case.
  final String username;

  /// Shown instead of "not found" (e.g. a course's instructor whose page is private): the older instructor screen.
  final Widget? fallback;

  @override
  State<PublicProfileScreen> createState() => _PublicProfileScreenState();
}

class _PublicProfileScreenState extends State<PublicProfileScreen> {
  PublicProfileResult? _result;
  late final bool _me = _isMe(context, widget.username);

  @override
  void initState() {
    super.initState();
    if (!_me) _load();
  }

  Future<void> _load() async {
    if (_result != null) setState(() => _result = null);
    final r = await PublicProfileApi.load(widget.username); // auth: false — a guest's page never sends a token
    if (mounted) setState(() => _result = r);
  }

  bool get _signedIn => context.read<MyAuthProvider>().isAuthenticated;

  void _openCourse(int id) {
    if (_signedIn) {
      AppNavigator.openCourse(id);
    } else {
      Navigator.of(context).pushNamed('/c/$id'); // the course's public preview + Sign in (D-307)
    }
  }

  void _signIn({required bool register}) {
    // back to this page right after the sign-in / sign-up (DeepLinkService.consumePending in the home's guard)
    DeepLinkService.instance.setPendingProfile(ProfileLink(UsernameRules.normalize(widget.username)));
    Navigator.of(context).pushNamed(register ? '/register' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    if (_me) return const MyProfileScreen();
    final r = _result;
    final fb = widget.fallback;
    if (fb != null && r != null && r.status != PublicProfileStatus.found) return fb;
    final p = r?.profile;
    final guest = !_signedIn;
    // one page per teacher in the app: the shared link opens the same page the Teachers list does
    if (!guest && p != null && p.isTeacher && p.hasTeacherCard && !teacherOnboardingOff()) return deferredTeacherPage(p.id);
    return SdArea(area: AppArea.me, child: BasePage(
      key: const ValueKey(kPublicLinkFeatureKey),
      enableFooterWidget: false,
      appBar: ScreenAppBar(
        title: p == null ? t('الملف الشخصي', 'Profile') : p.name, onRefresh: _load,
        actions: [
          if (p != null)
            IconButton(
              tooltip: t('مشاركة الرابط', 'Share link'),
              icon: Icon(Icons.ios_share_rounded, color: context.colors.textDark),
              onPressed: () => shareProfileLink(context, username: p.username, name: p.name, teacher: p.isTeacher),
            ),
        ],
      ),
      child: PublicProfileView(
        result: _result,
        onRetry: _load,
        onBack: Navigator.of(context).canPop() ? () => Navigator.of(context).maybePop() : null,
        onOpenCourse: (c) {
          final id = int.tryParse(c.id);
          if (id != null) _openCourse(id);
        },
        onOpenCourseId: _openCourse,
        joinCard: guest && p != null
            ? ProfileJoinCard(
                name: p.name,
                teacher: p.isTeacher,
                onJoin: () => _signIn(register: true),
                onSignIn: () => _signIn(register: false),
              )
            : null,
      ),
    ));
  }
}

/// The owner's view of the one profile page (D-850): the page as visitors see it under the owner panel.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  MyPublicProfile? _mine;
  String? _error;
  bool _busy = false;

  /// A teacher has ONE profile page, the hub; this screen's teacher layout stays for when the hub is switched off.
  late final bool _hub = context.read<MyAuthProvider>().isTeacher && !teacherOnboardingOff();

  @override
  void initState() {
    super.initState();
    if (!_hub) _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final m = await PublicProfileApi.mine();
      if (mounted) setState(() => _mine = m);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _save({bool? isPublic, Map<String, bool>? fields, bool? landingCard}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final m = await PublicProfileApi.save(isPublic: isPublic, fields: fields, landingCard: landingCard);
      if (mounted && m != null) setState(() => _mine = m);
    } catch (e) {
      // 403 personal_off (UX v3 phase 3): the fix turns the personal account on, then publishes again
      if (mounted) showAppError(context, e, text: ApiException.from(e).message, onRetry: () => _save(isPublic: isPublic, fields: fields, landingCard: landingCard));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit() async {
    final teacher = context.read<MyAuthProvider>().isTeacher;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EditAccountScreen(isTeacher: teacher)));
    if (mounted) _load();
  }

  /// The teacher's documents and credentials (the older instructor screen, owner view) — null when not loaded.
  VoidCallback? _documents() {
    if (!context.read<MyAuthProvider>().isTeacher) return null;
    final home = context.read<TeacherHomeProvider>();
    final TeacherProfileData? me = home.stats.teacher;
    if (me == null) return null;
    return () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => InstructorProfileScreen(teacher: me, studentView: false, stats: home.stats),
        ));
  }

  @override
  Widget build(BuildContext context) {
    if (_hub) return deferredTeacherHub();
    final m = _mine;
    final p = m?.profile;
    final share = m != null && m.live && m.username != null && p != null
        ? () => shareProfileLink(context, username: m.username!, name: p.name, teacher: p.isTeacher)
        : null;
    final PublicProfileResult? result = m == null
        ? (_error == null ? null : PublicProfileResult(PublicProfileStatus.failed, message: _error))
        : (p == null
            ? const PublicProfileResult(PublicProfileStatus.notFound)
            : PublicProfileResult(PublicProfileStatus.found, profile: p));
    final view = PublicProfileView(
      result: result,
      onRetry: _load,
      onOpenCourse: (c) {
        final id = int.tryParse(c.id);
        if (id != null) AppNavigator.openCourse(id);
      },
      onOpenCourseId: (id) => AppNavigator.openCourse(id),
      ownerPanel: m == null
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              ProfileOwnerPanel(
                mine: m,
                busy: _busy,
                onPublic: (v) => _save(isPublic: v),
                onField: (k, v) => _save(fields: {k: v}),
                onEdit: _edit,
                onShare: share,
                onAccount: _edit,
                onDocuments: _documents(),
              ),
              // a student's own who-sees-what (S4): teachers and classmates, saved on change
              if (context.read<MyAuthProvider>().isStudent) ...[
                AppSpace.gapMd,
                const ProfileAudienceCard(),
              ],
            ]),
    );
    // a teacher's own page (redesign T2b, Tea2Account public): the teacher hero says what this page is, with Edit
    // profile and Share on it; the page as visitors see it scrolls under it
    if (context.read<MyAuthProvider>().isTeacher) {
      final teacherView = PublicProfileView(
        embedded: true,
        result: result,
        onRetry: _load,
        onOpenCourse: (c) {
          final id = int.tryParse(c.id);
          if (id != null) AppNavigator.openCourse(id);
        },
        onOpenCourseId: (id) => AppNavigator.openCourse(id),
        ownerPanel: m == null
            ? null
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                if (m.landingCard != null) ...[
                  ProfileLandingCard(value: m.landingCard!, onChanged: _busy ? null : (v) => _save(landingCard: v)),
                  AppSpace.gapMd,
                ],
                T3PublicLinksCard(
                  link: m.link != null && m.live ? m.link : null,
                  onDocuments: _documents(),
                  onAccount: _edit,
                ),
              ]),
      );
      return T2Scope(
        child: BasePage(
          key: const ValueKey(kMyProfileFeatureKey),
          enableFooterWidget: false,
          appBar: AppHeader(title: 't2_pub_title'.tr, onRefresh: _load),
          child: T2HeroScroll(
            hero: AppHero(
                  wipe: false,
                  title: 't2_pub_headline'.tr,
                  subtitle: 't2_pub_sub'.tr,
                  // Public, the sections, Edit and Share on one glass panel (Tea2Account public)
                  bottom: m == null
                      ? Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: AppButton.primary(label: t('تعديل الملف', 'Edit profile'), glyph: 'edit', onPressed: _edit),
                        )
                      : T3PublicHeroPanel(
                          isPublic: m.isPublic,
                          status: m.live ? null : profilePublicStatus(m),
                          busy: _busy,
                          sections: [
                            for (final k in m.available)
                              if (k != 'stats' || !AppConfig.disableList.contains(kPublicStatsFeatureKey))
                                (k, t3SectionChipLabel(k), m.fields[k] ?? false),
                          ],
                          onPublic: (v) => _save(isPublic: v),
                          onSection: (k, v) => _save(fields: {k: v}),
                          onEdit: _edit,
                          onShare: share,
                        ),
                ),
            children: [teacherView],
          ),
        ),
      );
    }
    // a student's own page (Stu2Profile screen=public): the hero says what this page is ("how people with your link
    // see it"), with Edit profile and Share on it; the page as visitors see it, then the who-sees-what panel
    return StudentMyProfileFrame(onEdit: _edit, onShare: share, view: view);
  }
}

/// «ظهور ملفي» on the teacher's profile hub: public or not, the link to share, and (folded) which sections show. Reads
/// and writes GET / PUT /me/public-profile by itself, so the hub's own page never waits for it.
class TeacherVisibilityCard extends StatefulWidget {
  const TeacherVisibilityCard({super.key});

  @override
  State<TeacherVisibilityCard> createState() => _TeacherVisibilityCardState();
}

class _TeacherVisibilityCardState extends State<TeacherVisibilityCard> {
  MyPublicProfile? _mine;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final m = await PublicProfileApi.mine();
      if (mounted) setState(() => _mine = m);
    } catch (e) {
      if (mounted) setState(() => _error = ApiException.from(e).message);
    }
  }

  Future<void> _save({bool? isPublic, Map<String, bool>? fields, bool? landingCard}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final m = await PublicProfileApi.save(isPublic: isPublic, fields: fields, landingCard: landingCard);
      if (mounted && m != null) setState(() => _mine = m);
    } catch (e) {
      if (mounted) {
        showAppError(context, e, text: ApiException.from(e).message, onRetry: () => _save(isPublic: isPublic, fields: fields, landingCard: landingCard));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _account() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EditAccountScreen(isTeacher: true)));
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final m = _mine;
    if (m == null) {
      return AppCard(child: _error == null ? const AppListSkeleton(items: 1, withAvatar: false, padding: EdgeInsets.zero) : AppErrorState(message: _error, onRetry: _load));
    }
    final name = m.profile?.name ?? '';
    return TeacherVisibilityView(
      mine: m,
      busy: _busy,
      onPublic: (v) => _save(isPublic: v),
      onField: (k, v) => _save(fields: {k: v}),
      onLandingCard: (v) => _save(landingCard: v),
      onShare: m.live && m.username != null ? () => shareProfileLink(context, username: m.username!, name: name) : null,
      onAccount: _account,
    );
  }
}

/// [TeacherVisibilityCard] with plain values.
class TeacherVisibilityView extends StatefulWidget {
  const TeacherVisibilityView({super.key, required this.mine, required this.onPublic, required this.onField, this.onLandingCard, this.onShare, this.onAccount, this.busy = false});

  final MyPublicProfile mine;
  final bool busy;
  final ValueChanged<bool> onPublic;
  final void Function(String key, bool value) onField;
  final ValueChanged<bool>? onLandingCard;
  final VoidCallback? onShare, onAccount;

  @override
  State<TeacherVisibilityView> createState() => _TeacherVisibilityViewState();
}

class _TeacherVisibilityViewState extends State<TeacherVisibilityView> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = widget.mine;
    final busy = widget.busy;
    return AppCard(
      key: const ValueKey('teacher.visibility'),
      title: t('ظهور ملفي ومشاركته', 'Who sees my profile'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSwitchTile(
          key: const ValueKey('teacher.visibility.public'),
          icon: m.live ? Icons.public_rounded : Icons.lock_rounded,
          title: t('رابط عام لملفي', 'A public link to my profile'),
          subtitle: m.isPublic || m.blocked != null ? profilePublicStatus(m) : t('رابطك ما يفتح لأحد الحين.', 'Your link opens for nobody right now.'),
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
          value: m.isPublic,
          onChanged: busy ? null : widget.onPublic,
        ),
        if (m.live && m.link != null)
          Text(m.link!.replaceFirst('https://', ''),
              textDirection: TextDirection.ltr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.primary)),
        AppSpace.gapSm,
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          if (widget.onShare != null)
            AppButton.secondary(key: const ValueKey('teacher.visibility.share'), label: t('مشاركة الرابط', 'Share the link'), icon: Icons.ios_share_rounded, size: AppButtonSize.sm, onPressed: widget.onShare),
          AppButton.ghost(
            key: const ValueKey('teacher.visibility.sections'),
            label: t('وش يظهر في ملفي', 'What my profile shows'),
            icon: _open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
            size: AppButtonSize.sm,
            onPressed: () => setState(() => _open = !_open),
          ),
          if (widget.onAccount != null)
            AppButton.ghost(label: t('الصورة واسم المستخدم', 'Photo and username'), icon: Icons.manage_accounts_rounded, size: AppButtonSize.sm, onPressed: widget.onAccount),
        ]),
        if (_open) ...[
          for (final k in m.available)
            if (k != 'stats' || !AppConfig.disableList.contains(kPublicStatsFeatureKey))
              AppSwitchTile(
                dense: true,
                padding: EdgeInsets.zero,
                title: profileSectionLabel(k),
                value: m.fields[k] ?? false,
                onChanged: busy ? null : (v) => widget.onField(k, v),
              ),
          if (m.landingCard != null)
            AppSwitchTile(
              dense: true,
              padding: EdgeInsets.zero,
              title: t('بطاقتي في الصفحة الرئيسية للموقع', 'My card on the website\'s home page'),
              value: m.landingCard!,
              onChanged: busy ? null : widget.onLandingCard,
            ),
        ],
      ]),
    );
  }
}

/// A teacher's own choice to stand on the website's home page: a small card with the first name, the subject, the
/// years of experience and the photo. Off until they turn it on ([MyPublicProfile.landingCard]).
class ProfileLandingCard extends StatelessWidget {
  const ProfileLandingCard({super.key, required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => AppCard(
        child: AppSwitchTile(
          key: const ValueKey('profile.landing_card'),
          icon: Icons.web_rounded,
          title: t('أظهر بطاقتي في الصفحة الرئيسية للموقع', 'Show my card on the home page of the website'),
          subtitle: t('يظهر للزوار اسمك الأول ومادتك وسنوات خبرتك وصورتك فقط، وذلك بعد توثيق حسابك.',
              'Visitors see only your first name, subject, years of experience and photo, once your account is verified.'),
          value: value,
          onChanged: onChanged,
        ),
      );
}

/// The student's "My public profile" around the page as visitors see it ([view]): the header, then the hero with Edit
/// profile and Share (Stu2Profile screen=public). Plain values (test/visual/redesign/sa/stu_public_profile_golden_test).
class StudentMyProfileFrame extends StatelessWidget {
  const StudentMyProfileFrame({super.key, required this.view, this.onEdit, this.onShare});

  final Widget view;
  final VoidCallback? onEdit, onShare;

  @override
  Widget build(BuildContext context) {
    return SdArea(area: AppArea.me, child: BasePage(
      key: const ValueKey(kMyProfileFeatureKey),
      enableFooterWidget: false,
      appBar: AppHeader(title: t('ملفي العام', 'My public profile')),
      child: NestedScrollView(
        headerSliverBuilder: (context, _) => [
          SliverToBoxAdapter(
            child: AppHero(
              overlap: false,
              wipe: false,
              title: t('ملفي العام', 'My public profile'),
              subtitle: t('هكذا يراه من لديه رابطك', 'This is how people with your link see it'),
              actions: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: [
                    if (onEdit != null)
                      AppButton.hot(
                        key: const ValueKey('profile.my.edit'),
                        label: t('عدّل ملفك', 'Edit profile'),
                        glyph: 'edit',
                        onPressed: onEdit,
                      ),
                    if (onShare != null)
                      AppButton.secondary(
                        key: const ValueKey('profile.my.share'),
                        label: t('شارك الرابط', 'Share link'),
                        icon: Icons.ios_share_rounded,
                        onPressed: onShare,
                      ),
                  ]),
                ),
              ],
            ),
          ),
        ],
        body: view,
      ),
    ));
  }
}

/// The section names a person may show, in their words.
String profileSectionLabel(String key) => switch (key) {
      'bio' => t('النبذة', 'About'),
      'stats' => t('الأرقام (الطلاب، الساعات، التقييم…)', 'Figures (students, hours, rating…)'),
      'courses' => t('الدورات والأكثر انضماماً', 'Courses and most joined'),
      'growth' => t('نمو الطلاب على 12 شهراً', 'Student growth over 12 months'),
      'reviews' => t('التقييمات', 'Ratings'),
      'learning' => t('ملخص التعلّم (المواظبة، المكتمل، الشهادات)', 'Learning summary (streak, completed, certificates)'),
      'completed_courses' => t('الدورات التي أكملتها', 'Courses I completed'),
      _ => key,
    };

/// What the public switch means right now (D-850): why the page cannot be reached, or who sees it.
String profilePublicStatus(MyPublicProfile m) {
    switch (m.blocked) {
      case 'username_unconfirmed':
        return t('أكّد اسم المستخدم من «تعديل الملف» ليصبح لك رابط عام.',
            'Confirm your username in Edit profile to get a public link.');
      case 'links_disabled':
        return t('روابط الملفات العامة متوقفة حالياً على المنصة.', 'Public profile links are switched off on the platform right now.');
      case 'account_incomplete':
        return t('أكمل تسجيل حسابك ليصبح ملفك عاماً.', 'Finish setting up your account to make your profile public.');
    }
    if (!m.isPublic) return t('ملفك خاص: لا يراه أحد غيرك.', 'Your profile is private: only you can see it.');
    return t('يراه أي شخص معه الرابط، حتى دون حساب.', 'Anyone with the link can see it, even without an account.');
}

/// The owner panel under the hero (D-850): public on / off with what it means right now, the sections, and the
/// owner's actions. Plain values: the screen does the calls.
class ProfileOwnerPanel extends StatelessWidget {
  const ProfileOwnerPanel({
    super.key,
    required this.mine,
    required this.onPublic,
    required this.onField,
    this.busy = false,
    this.onEdit,
    this.onShare,
    this.onAccount,
    this.onDocuments,
  });

  final MyPublicProfile mine;
  final bool busy;
  final ValueChanged<bool> onPublic;
  final void Function(String key, bool value) onField;
  final VoidCallback? onEdit, onShare, onAccount, onDocuments;

  String _status() => profilePublicStatus(mine);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = mine;
    final link = m.link;
    final student = m.available.contains('learning');
    return AppSection(
      title: t('من يرى ماذا', 'Who sees what'),
      subtitle: student
          ? t('ملفك خاص افتراضياً، وأنت تختار ما يظهر. لا يظهر أبداً بريدك أو هاتفك أو مدرستك أو صفك أو درجاتك.',
              'Your profile is private by default and you choose what shows. Your e-mail, phone, school, grade and marks never show.')
          : t('هذه صفحتك كما يراها الزوار. لا يظهر أبداً بريدك أو هاتفك، ولا أسماء طلابك.',
              'This is your page as visitors see it. Your e-mail, phone and your students\' names never show.'),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppSwitchTile(
            icon: m.live ? Icons.public_rounded : Icons.lock_rounded,
            title: t('ملف عام', 'Public profile'),
            subtitle: _status(),
            value: m.isPublic,
            onChanged: busy ? null : onPublic,
          ),
          if (link != null && m.live) ...[
            const SizedBox(height: AppSpace.xs),
            Text(link.replaceFirst('https://', ''),
                textDirection: TextDirection.ltr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: c.primary)),
          ],
          if (m.available.isNotEmpty) ...[
            const SizedBox(height: AppSpace.sm),
            Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: c.divider),
            const SizedBox(height: AppSpace.xs),
            Text(t('الأقسام الظاهرة', 'Sections shown'), style: AppType.label(context).copyWith(color: c.textMedium)),
            for (final k in m.available)
              if (k != 'stats' || !AppConfig.disableList.contains(kPublicStatsFeatureKey))
                AppSwitchTile(
                  dense: true,
                  title: profileSectionLabel(k),
                  value: m.fields[k] ?? false,
                  onChanged: busy ? null : (v) => onField(k, v),
                ),
          ],
          const SizedBox(height: AppSpace.md),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            if (onEdit != null)
              AppButton.primary(label: t('تعديل الملف', 'Edit profile'), glyph: 'edit', onPressed: onEdit, size: AppButtonSize.sm),
            if (onShare != null)
              AppButton.secondary(label: t('مشاركة', 'Share'), icon: Icons.ios_share_rounded, onPressed: onShare, size: AppButtonSize.sm),
            if (onDocuments != null)
              AppButton.ghost(label: t('الوثائق والشهادات', 'Documents & credentials'), icon: Icons.badge_rounded, onPressed: onDocuments, size: AppButtonSize.sm),
            if (onAccount != null)
              AppButton.ghost(label: t('تعديل الحساب', 'Edit account'), icon: Icons.manage_accounts_rounded, onPressed: onAccount, size: AppButtonSize.sm),
          ]),
        ]),
      ),
    );
  }
}

/// A course's instructor: their one profile page when they have a public username (D-853), the instructor screen
/// (documents, ratings) when they have none or keep it private.
Future<void> openPersonProfile(BuildContext context, TeacherProfileData teacher) {
  final name = teacher.username;
  final older = InstructorProfileScreen(teacher: teacher);
  final off = AppConfig.disableList.contains(kUsernameFeatureKey) || AppConfig.disableList.contains(kPublicLinkFeatureKey);
  final direct = name == null || off;
  final Widget page = direct ? older : PublicProfileScreen(username: name, fallback: older);
  // signed in: the same page the Teachers list opens (courses, packages, booking); a guest gets the public one
  final inApp = teacher.id > 0 && !teacherOnboardingOff() && context.read<MyAuthProvider>().isAuthenticated;
  return Navigator.of(context).push(MaterialPageRoute(
    settings: inApp ? RouteSettings(name: '/teachers/${teacher.id}') : (direct ? null : RouteSettings(name: '/@$name')),
    builder: (_) => inApp ? deferredTeacherPage(teacher.id, fallback: page) : page,
  ));
}

/// Shares `https://alfheemacademy.com/@username`: the app's one share sheet (D-307): the link, Copy, the system share
/// sheet (apps) and a QR code.
Future<void> shareProfileLink(BuildContext context, {required String username, required String name, bool teacher = true}) async {
  final (kind, icon) = appLinkKindLabel(AppLinkKind.teacher);
  await showAppShareSheet(context,
      url: profileUrl(username),
      title: name,
      subtitle: '@$username',
      kind: teacher ? kind : t('ملف شخصي', 'Profile'),
      icon: teacher ? icon : Icons.person_rounded);
}

/// The signed-in user's @username when their profile has a public page to share (a teacher with a confirmed
/// username, `auth.username` and the public link switched on); null otherwise. Watches the signed-in user.
/// A student shares from My profile once they made it public (the server knows; this row stays teacher-only).
String? myShareableUsername(BuildContext context) {
  final u = context.watch<MyAuthProvider>().currentUser;
  final name = u?.username;
  if (u == null || u.role != 'teacher' || name == null || name.isEmpty || !u.usernameConfirmed) return null;
  if (AppConfig.disableList.contains(kUsernameFeatureKey) || AppConfig.disableList.contains(kPublicLinkFeatureKey)) {
    return null;
  }
  return name;
}

/// "Share my profile link" in the teacher's Profile (D-074). Nothing for other roles, without a username, or while
/// the username is still the auto-filled, unconfirmed one (it has no public page).
class ShareMyProfileTile extends StatelessWidget {
  const ShareMyProfileTile({super.key});

  @override
  Widget build(BuildContext context) {
    final name = myShareableUsername(context);
    final u = context.read<MyAuthProvider>().currentUser;
    if (u == null || name == null) return const SizedBox.shrink();
    return ParentComponent(
      featureKey: kPublicLinkFeatureKey,
      child: AppSettingsTile(
        icon: Icons.ios_share_rounded,
        color: context.colors.primary,
        label: t('مشاركة رابط ملفي', 'Share my profile link'),
        subtitle: 'alfheemacademy.com/@$name',
        keywords: 'share profile link username مشاركة رابط ملف',
        onTap: () => shareProfileLink(context, username: name, name: u.name),
      ),
    );
  }
}

/// "My profile" on the Account page (D-850): the one profile page, owner view — teachers and students.
class MyProfileTile extends StatelessWidget {
  const MyProfileTile({super.key});

  @override
  Widget build(BuildContext context) {
    final role = context.watch<MyAuthProvider>().currentUser?.role;
    if (role != 'teacher' && role != 'student') return const SizedBox.shrink();
    return AppSettingsTile(
      featureKey: kMyProfileFeatureKey,
      icon: Icons.account_circle_rounded,
      color: context.colors.primary,
      label: t('ملفي الشخصي', 'My profile'),
      subtitle: role == 'teacher'
          ? t('صفحتك العامة وأرقامك ومن يرى ماذا', 'Your public page, your figures, who sees what')
          : t('صفحتك، وأنت تختار ما يظهر', 'Your page, and you choose what shows'),
      keywords: 'my profile public page stats ملفي الشخصي صفحة عامة إحصاءات',
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyProfileScreen())),
    );
  }
}
