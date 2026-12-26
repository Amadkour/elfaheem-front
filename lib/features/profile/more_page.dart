// lib/features/profile/more_page.dart
//
// The "المزيد" body of the teacher and of the student (and every other personal role that lands on the Account page),
// PK task 2: one wide primary card, then sections drawn openly one after another, no category boxes.
//
//   teacher   عملي (tiles: what a teacher opens every week) · تعلّم والعب (tiles) · خيارات أكثر (tiles: the rarely
//             used tools — my ads, the grade camera, device-switch requests while none waits) · الإعدادات ·
//             الحساب والأمان · المساعدة (rows)
//   student   دراستي (tiles) · المدفوعات والمكافآت (tiles) · [between: shelf + recommendations] · الإعدادات ·
//             الحساب والأمان · المساعدة (rows), and Sign out as the last box
//
// Every entry is one tap; a rarely used setting is one level in («المظهر واللغة»). Each entry keeps its own kill
// switch, badge and ValueKey; a section whose entries are all hidden draws nothing. `/more/<id>` links: `prefs` opens
// the appearance page, an old category id scrolls to the section that holds it ([MoreSectionsBody.sectionOfOldId]).
// The old page (kill switch `more.tiles` off) is still drawn by ProfileScreen, unchanged.
library;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/offline/offline_strings.dart';
import 'package:flutter_education_app/core/personal_access.dart' show PersonalAccess;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_language_switch.dart' show AppLanguageTile;
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/design/app_shell_nav.dart' show AppShellNav;
import 'package:flutter_education_app/design/calendar_entry.dart' show calendarEntryFeatureKey, chatEntryFeatureKey, openMyCalendar;
import 'package:flutter_education_app/design/kit_line_icons.dart' show kitIcon;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart' show CertVerifyEntryTile;
import 'package:flutter_education_app/features/downloads/downloads_screen.dart';
import 'package:flutter_education_app/features/engagement/nudges_tile.dart';
import 'package:flutter_education_app/features/exams/hub/hub_entry.dart';
import 'package:flutter_education_app/features/exams/grade_cam/grade_cam_entry.dart';
import 'package:flutter_education_app/features/exams/workspace/ws_strings.dart' show examWorkspaceOn;
import 'package:flutter_education_app/features/get_app/get_app_banner.dart' show GetAppTile;
import 'package:flutter_education_app/features/guest/guest_state.dart' show GuestState;
import 'package:flutter_education_app/features/home/student/record/student_record_pages.dart';
import 'package:flutter_education_app/features/home/student/schedule/study_hours_tile.dart';
import 'package:flutter_education_app/features/hubs/open_learning.dart';
import 'package:flutter_education_app/features/payments/points/points_api.dart' show kPointsFeatureKey;
import 'package:flutter_education_app/features/payments/points/points_wallet_page.dart' show PointsWalletPage;
import 'package:flutter_education_app/features/profile/about/about_and_terms_screen.dart';
import 'package:flutter_education_app/features/profile/about/about_terms_provider.dart';
import 'package:flutter_education_app/features/profile/change_password_widget.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_page.dart';
import 'package:flutter_education_app/features/profile/display/display_settings_page.dart' show DisplaySettingsTile;
import 'package:flutter_education_app/features/profile/personal_account_tile.dart' show PersonalAccountTile;
import 'package:flutter_education_app/features/profile/privacy_export.dart' show DataExportPage, dataExportEntryLabel;
import 'package:flutter_education_app/features/profile/private/quran_settings_page.dart' show QuranSettingsTile;
import 'package:flutter_education_app/features/profile/private/religion_field.dart' show ReligionWithdrawTile;
import 'package:flutter_education_app/features/profile/profile_provider.dart' show ProfileProvider;
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart' show MyProfileScreen;
import 'package:flutter_education_app/features/profile/student_favorite_screen.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_pages.dart' show StudyProfilePage;
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart' show kStudyProfileFeatureKey;
import 'package:flutter_education_app/features/profile/switch_account_tile.dart' show SwitchAccountTile;
import 'package:flutter_education_app/features/profile/teacher/payout/teacher_payouts_screen.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_provider.dart';
import 'package:flutter_education_app/features/profile/teacher/switch_device_requests/teacher_device_requests_screen.dart';
import 'package:flutter_education_app/features/quran/quran_api.dart' show kQuranTabKey;
import 'package:flutter_education_app/features/quran/quran_teacher_hub.dart' show QuranTeacherHubPage;
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistant, AppAssistantBubbleTile, appAssistantFeatureKey;
import 'package:flutter_education_app/features/rag/rag_chat_screen.dart' show RagChatScreen;
import 'package:flutter_education_app/features/records/records_api.dart' show kRecordsFeatureKey;
import 'package:flutter_education_app/features/records/records_page.dart' show RecordsPage;
import 'package:flutter_education_app/features/rewards/my_rewards_page.dart' show MyRewardsPage;
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show rewardsOff;
import 'package:flutter_education_app/features/store/manage/store_manage_api.dart' show kStoreManageFeatureKey;
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart' show StoreManagePage;
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart' show TeacherHubPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kTeacherOnboardingFeature, packagesOff, teacherOnboardingOff;
import 'package:flutter_education_app/features/ads/ads_pages.dart' show TeacherAdsPage;
import 'package:flutter_education_app/features/courses/seats/seat_policy_page.dart' show SeatPolicyTile;
import 'package:flutter_education_app/features/parent/student_link_code_screen.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';
import 'package:flutter_education_app/utils/widget/app_navigator.dart' show AppNavigator;
import 'package:flutter_education_app/utils/widget/view_as_state.dart';
import 'package:flutter_education_app/core/app_mode.dart';
import 'package:provider/provider.dart';

/// The one wide card under the hero: where this person's main work lives.
class MorePrimaryCard extends StatelessWidget {
  const MorePrimaryCard({super.key, required this.icon, required this.title, this.meta, required this.onTap});

  final IconData icon;
  final String title;
  final String? meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = meta;
    return Semantics(
      button: true,
      label: [title, ?m].join(AppConfig.lang == 'ar' ? '، ' : ', '),
      excludeSemantics: true,
      child: AppCard(
        highlight: true,
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Row(children: [
            Container(
              width: AppDashSize.glyph,
              height: AppDashSize.glyph,
              decoration: BoxDecoration(
                color: Color.alphaBlend(c.primary.withValues(alpha: .10), c.cardBg),
                borderRadius: BorderRadius.circular(AppRadius.glyph),
              ),
              child: kitIcon(icon, size: AppIconSize.md, color: c.primary),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.tileTitle(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                if (m != null && m.isNotEmpty)
                  Text(m, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
          ]),
        ),
      ),
    );
  }
}

/// A titled card of rows (the settings, account and help parts). Draws nothing when none of its rows is visible.
class MoreRowsSection extends StatelessWidget {
  const MoreRowsSection({super.key, required this.title, required this.rows});

  final String title;
  final List<Widget> rows;

  /// Whether any row of [rows] draws something while [off] is in force.
  static bool anyVisible(List<Widget> rows, Set<String> off) => rows.any((w) => settingsRowVisible(w, off));

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        AppSectionTitle(title),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Column(children: [
            for (final (i, w) in rows.indexed) i == 0 ? w : AppSettingsRule(child: w),
          ]),
        ),
      ]);
}

/// The merged assistant row: the pop-up while its switch is on, else the full-page chat; one row while either is on.
class _AssistantRow extends StatelessWidget implements AppSettingsVisibility {
  const _AssistantRow({required this.push});

  final Future<void> Function(Widget) push;

  static bool get _popupOff => AppConfig.disableList.contains(appAssistantFeatureKey);
  static bool get _pageOff => AppConfig.disableList.contains('profile.app_assistant');

  @override
  bool get visibleNow => !(_popupOff && _pageOff);

  @override
  Widget build(BuildContext context) => AppSettingsTile(
        key: const ValueKey('profile.app_assistant'),
        icon: Icons.auto_awesome_rounded,
        label: t('اسأل عن التطبيق', 'Ask about the app'),
        subtitle: 'assistant_entry_sub'.tr,
        keywords: 'assistant help chat bot ai app مساعد مساعدة سؤال ذكاء',
        onTap: _popupOff ? () => push(const RagChatScreen(app: true)) : AppAssistant.openPanel,
      );
}

/// Terms and privacy as ONE row (the page switches between the two documents).
class _LegalRow extends StatelessWidget implements AppSettingsVisibility {
  const _LegalRow({required this.push});

  final Future<void> Function(Widget) push;

  static bool get _termsOff => AppConfig.disableList.contains('profile.terms');
  static bool get _privacyOff => AppConfig.disableList.contains('profile.privacy');

  @override
  bool get visibleNow => !(_termsOff && _privacyOff);

  @override
  Widget build(BuildContext context) => AppSettingsTile(
        key: const ValueKey('profile.terms'),
        icon: Icons.gavel_rounded,
        label: t('الشروط والخصوصية', 'Terms and privacy'),
        keywords: 'terms privacy conditions rules refund data الشروط الأحكام الخصوصية البيانات الاسترداد',
        onTap: () => push(TermsScreen(privacy: _termsOff)),
      );
}

/// The More page's sections for one person (see the file header). Plain callbacks in, no layout of its own beyond
/// the section order; the hero, the primary slot and the footer belong to the caller's page.
class MoreSectionsBody extends StatefulWidget {
  const MoreSectionsBody({
    super.key,
    required this.teacher,
    required this.role,
    required this.push,
    this.logoutBox,
    this.profileBox,
    this.leadBoxes = const [],
    this.firstOnHero = false,
    this.deleteRow,
    this.between,
    this.wrap,
  });

  /// The teacher's layout; false = the student's (also org roles on their personal account).
  final bool teacher;
  final String? role;

  /// Opens a page on top of the More page.
  final Future<void> Function(Widget page) push;
  /// Sign out: the last box of the last section (red).
  final AppMoreBox? logoutBox;

  /// The personal profile as the first box of the first section (the teacher's; the student's is in [_studyBoxes]).
  final AppMoreBox? profileBox;

  /// Boxes right after the student's profile box (grades and certificates, the organization): boxes like the
  /// others, not wide cards (owner 2026-12-23).
  final List<AppMoreBox> leadBoxes;

  /// The first section rides over the caller's hero (the teacher's page): its title is drawn in the on-hero ink.
  final bool firstOnHero;
  final Widget? deleteRow;

  /// Drawn after the second tile section (the student's book shelf and recommendations).
  final Widget? between;

  /// Puts a pushed category page inside the caller's area (the student's petrol scope).
  final Widget Function(Widget page)? wrap;

  /// The section that now holds what an old category id (`/more/<id>`) used to show; null = unknown.
  static String? sectionOfOldId(String id, {required bool teacher}) => switch (id) {
        'work' => teacher ? 'work' : 'study',
        'learning' || 'study' => 'study',
        'talk' => teacher ? 'work' : 'study',
        'money' => teacher ? 'work' : 'pay',
        'security' || 'account' => 'account',
        'help' => 'help',
        'learn' => teacher ? 'learn' : null,
        'pay' => teacher ? null : 'pay',
        'settings' => 'settings',
        _ => null,
      };

  @override
  State<MoreSectionsBody> createState() => _MoreSectionsBodyState();
}

class _MoreSectionsBodyState extends State<MoreSectionsBody> {
  final Map<String, GlobalKey> _keys = {};
  AppSettingsGroup? _prefs;

  GlobalKey _key(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  bool get _student => widget.role == 'student';

  @override
  void initState() {
    super.initState();
    AppNavigator.requestedMoreCategory.addListener(_check);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    AppNavigator.requestedMoreCategory.removeListener(_check);
    super.dispose();
  }

  /// A `/more/<id>` link: `prefs` opens the appearance page, another id scrolls to its section.
  void _check() {
    final id = AppNavigator.requestedMoreCategory.value;
    if (id == null || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    AppNavigator.requestedMoreCategory.value = null;
    final g = _prefs;
    if (id == 'prefs' && g != null && settingsVisibleCount(g, AppConfig.disableList.toSet()) > 0) {
      openSettingsCategory(context, g, wrap: widget.wrap);
      return;
    }
    final sec = MoreSectionsBody.sectionOfOldId(id, teacher: widget.teacher);
    final at = sec == null ? null : _keys[sec]?.currentContext;
    if (at != null) Scrollable.ensureVisible(at, duration: AppMotion.of(context).base, curve: AppMotion.curve, alignment: .05);
  }

  Future<void> _push(Widget page) => widget.push(page);

  AppMoreBox _box(
    String id,
    IconData icon,
    String title,
    VoidCallback onTap, {
    List<String> keys = const [],
    int badge = 0,
    String? badgeTab,
    Key? key,
  }) =>
      AppMoreBox(id: id, key: key, icon: icon, title: title, onTap: onTap, featureKeys: keys, badge: badge, badgeTab: badgeTab);

  AppMoreBox _learnBox(LearningSection s, String id, IconData icon, String title) =>
      _box(id, icon, title, () => openLearningSection(context, s), keys: [learningSectionKey(s)]);

  AppMoreBox _chatBox({List<String> extra = const []}) => _box(
        'chat',
        Icons.forum_rounded,
        'chat_title'.tr,
        () => AppShellNav.navigatorFor(context).pushNamed('/chat'),
        keys: [chatEntryFeatureKey, ...extra],
        badgeTab: AttentionTabs.chat,
      );

  AppMoreBox? _recordsBox({List<String> extra = const []}) => GuestState.active || ViewAsState.active
      ? null
      : _box('records', Icons.video_library_rounded, t('التسجيلات', 'Records'), () => _push(const RecordsPage()),
          keys: [kRecordsFeatureKey, ...extra], key: const ValueKey('records.entry'));

  AppMoreBox? _rewardsBox({List<String> extra = const []}) => GuestState.active || ViewAsState.active || rewardsOff()
      ? null
      : _box('rewards', Icons.card_giftcard_rounded, t('مكافآتي', 'My rewards'), () => _push(const MyRewardsPage()),
          keys: extra, badgeTab: AttentionTabs.rewards, key: const ValueKey('rewards.entry'));

  List<AppMoreBox> _gradeCamBoxes(String? role) => [
        if (gradeCamAllowedFor(role))
          for (final m in GcEntryMode.values)
            _box('gradecam.${m.name}', gradeCamEntryIcon(m), gradeCamEntryTitle(m), () => _push(GradeCamEntryScreen(mode: m)),
                keys: [kGradeCamFeatureKey]),
      ];

  // ── the teacher's tiles ────────────────────────────────────────────────────────────────────────
  List<AppMoreBox> _teacherWork(Set<String> off) {
    const acc = 'profile.account';
    // the certificates tile opens the designs, which link to the requests; with the designs switched off it opens the requests
    final designsOff = off.contains('profile.certificate_designs');
    final pending = context.select<TeacherDeviceRequestsProvider, int>((p) => p.pendingCount);
    return [
      _chatBox(extra: const [acc]),
      _box('payouts', Icons.payments_outlined, 'admin_earnings_payouts'.tr, () => _push(const TeacherPayoutsScreen()),
          keys: const ['profile.payout', acc]),
      _box('certificates', Icons.workspace_premium_outlined, t('الشهادات', 'Certificates'),
          () => _push(designsOff ? deferredCertificateRequests() : deferredCertificateDesigns()),
          keys: [designsOff ? 'profile.certificate_requests' : 'profile.certificate_designs', acc]),
      // a student waiting to switch device is work to do now: the tile sits here while one waits, else under More options
      if (pending > 0) _deviceRequestsBox(pending),
      ?_recordsBox(extra: const [acc]),
      _box('store', Icons.storefront_rounded, t('متجر الكتب', 'Book store'), () => _push(const StoreManagePage()),
          keys: const [kStoreManageFeatureKey, acc]),
      // the profile hub is where the Quran teacher card lives; with the hub off it is a tile
      if (teacherOnboardingOff())
        _box('quran_teaching', Icons.menu_book_rounded, t('تعليم القرآن', 'My Quran teaching'),
            () => _push(const QuranTeacherHubPage()),
            keys: const [kQuranTabKey, acc]),
      // the exams and calendar tabs: a row here only while that tab is switched off
      if (off.contains('teacher_tab_exams') || !examWorkspaceOn())
        _box('exams', Icons.fact_check_outlined, t('الاختبارات', 'Exams'), () => _push(deferredExamHub()),
            keys: const [kExamHubFeatureKey, acc]),
      if (off.contains('teacher_tab_my_schedule'))
        _box('calendar', Icons.event_rounded, 'my_calendar'.tr, () => openMyCalendar(context),
            keys: const [calendarEntryFeatureKey, acc]),
    ];
  }

  AppMoreBox _deviceRequestsBox(int pending) => _box('device_requests', Icons.phonelink_lock_rounded, 'device_switch_requests'.tr,
      () => _push(const TeacherDeviceRequestsScreen()),
      keys: const ['profile.device_requests', 'profile.account'], badge: pending);

  /// «خيارات أكثر»: the tools a teacher opens rarely (fx1228 t-home), so «عملي» stays short.
  List<AppMoreBox> _teacherMore() {
    const acc = 'profile.account';
    final pending = context.select<TeacherDeviceRequestsProvider, int>((p) => p.pendingCount);
    return [
      _box('my_ads', Icons.campaign_rounded, 'my_ads'.tr, () => _push(const TeacherAdsPage()), keys: const ['profile.my_ads', acc]),
      ..._gradeCamBoxes(widget.role).map((b) => _withKeys(b, const [acc])),
      if (pending <= 0) _deviceRequestsBox(0),
    ];
  }

  AppMoreBox _withKeys(AppMoreBox b, List<String> more) => AppMoreBox(
        id: b.id,
        icon: b.icon,
        title: b.title,
        onTap: b.onTap,
        featureKeys: [...b.featureKeys, ...more],
        badge: b.badge,
        badgeTab: b.badgeTab,
        key: b.key,
      );

  List<AppMoreBox> _teacherLearn() => [
        _learnBox(LearningSection.games, 'games', Icons.sports_esports_rounded, t('الألعاب', 'Games')),
        _learnBox(LearningSection.daily, 'daily', Icons.today_rounded, t('تعلّمي اليومي', 'My daily learning')),
        _learnBox(LearningSection.quran, 'quran', Icons.auto_stories_rounded, t('القرآن الكريم', 'The Quran')),
        _learnBox(LearningSection.nahw, 'nahw', Icons.spellcheck_rounded, t('النحو', 'Arabic grammar')),
        ?_rewardsBox(extra: const ['profile.account']),
      ];

  // ── the student's tiles ────────────────────────────────────────────────────────────────────────
  List<AppMoreBox> _studyBoxes(Set<String> off) {
    final teachesInOrg = examHubTeachesInAnyOrg(AppModeController.instance.liveEntries);
    return [
      // the personal profile is the first box (owner, 2026-12-23)
      if (PersonalAccess.enabled && _student)
        _box('my_profile', Icons.account_circle_rounded, t('ملفي الشخصي', 'My profile'),
            () => _push(const MyProfileScreen()),
            keys: const ['profile.my_profile']),
      _chatBox(),
      if (!kIsWeb)
        _box('downloads', Icons.download_for_offline_rounded, offlineT('downloads'), () => _push(const DownloadsScreen()),
            keys: const ['profile.downloads']),
      ?_recordsBox(),
      _box('favourites', Icons.favorite_border_rounded, 'my_favorite'.tr, () => _push(const FavouriteCoursesScreen()),
          keys: const ['profile.my_favorite', 'profile.account']),
      if (_student)
        _box('study', Icons.school_rounded, t('بيانات الدراسة', 'Study details'), () => _push(const StudyProfilePage()),
            keys: const [kStudyProfileFeatureKey]),
      // a non-student who teaches inside an organization, or any non-student role, keeps the exam entries
      if (!_student && teachesInOrg)
        _box('exams', Icons.fact_check_rounded, t('الاختبارات', 'Exams'), () => _push(deferredExamHub()),
            keys: const [kExamHubFeatureKey]),
      ..._gradeCamBoxes(widget.role),
    ];
  }

  List<AppMoreBox> _payBoxes() => [
        _box('wallet', Icons.account_balance_wallet_outlined, 'sd_wallet_title'.tr, () => _push(const PointsWalletPage()),
            keys: const [kPointsFeatureKey, 'profile.account']),
        _box('payments', Icons.receipt_long_outlined, 'sd_profile_payments'.tr, () => _push(const StudentMoneyPage()),
            keys: const ['profile.my_payments', 'profile.account']),
        ?_rewardsBox(),
      ];

  // ── the rows ───────────────────────────────────────────────────────────────────────────────────
  /// The appearance page: what is changed rarely.
  AppSettingsGroup _prefsGroup() {
    List<Widget> rows(BuildContext cx) {
      final p = cx.watch<ProfileProvider>();
      return [
        const AppLanguageTile(),
        AppSettingsTile(
          featureKey: 'profile.dark_mode',
          icon: Icons.dark_mode_rounded,
          label: 'dark_mode'.tr,
          trailing: AppSwitch(value: p.darkMode, onChanged: (b) async => p.changeMode(b), semanticLabel: 'dark_mode'.tr),
        ),
        const DisplaySettingsTile(),
        const AppAssistantBubbleTile(),
        if (!widget.teacher) ...[
          StudyHoursTile(userKey: '${cx.read<MyAuthProvider>().currentUser?.id ?? 0}'),
          const EngagementNudgesTile(),
          const QuranSettingsTile(),
        ],
      ];
    }

    return AppSettingsGroup(
      id: 'prefs',
      featureKey: 'profile.settings',
      title: t('المظهر واللغة', 'Appearance and language'),
      subtitle: t('اللغة والوضع الداكن وحجم الخط', 'Language, dark mode and text size'),
      icon: Icons.tune_rounded,
      accent: context.colors.primary,
      childrenBuilder: rows,
      children: rows(context),
    );
  }

  List<Widget> _settingsRows(Set<String> off) {
    final p = context.watch<ProfileProvider>();
    final prefs = _prefsGroup();
    _prefs = prefs;
    return [
      AppSettingsTile(
        featureKey: 'profile.notifications',
        icon: Icons.notifications_active_rounded,
        label: 'notifications'.tr,
        subtitle: widget.teacher ? null : 'sd_profile_notifications_sub'.tr,
        trailing: AppSwitch(value: p.notificationsEnabled, onChanged: p.toggleNotifications, semanticLabel: 'notifications'.tr),
      ),
      // how each way of teaching accepts a student's booking request (D-2910)
      if (widget.teacher) const SeatPolicyTile(),
      if (settingsVisibleCount(prefs, off) > 0)
        AppSettingsTile(
          key: const ValueKey('more.cat.prefs'),
          icon: Icons.tune_rounded,
          label: prefs.title,
          subtitle: prefs.subtitle,
          onTap: () => openSettingsCategory(context, prefs, wrap: widget.wrap),
        ),
    ];
  }

  List<Widget> _accountRows() => [
        AppSettingsTile(
          featureKey: 'profile.change_password',
          icon: Icons.lock_reset_rounded,
          label: 'sd_h_security'.tr,
          subtitle: t('كلمة المرور والأجهزة', 'Password and devices'),
          keywords: 'password security two step fingerprint devices كلمة المرور أمان بصمة أجهزة',
          onTap: () => _push(const ChangePasswordScreen()),
        ),
        const PersonalAccountTile(),
        const SwitchAccountTile(),
        if (_student)
          AppSettingsTile(
            featureKey: 'profile.parent_link',
            icon: Icons.family_restroom_rounded,
            label: 'sd_profile_parent_link'.tr,
            onTap: () => _push(const StudentLinkCodeScreen()),
          ),
        AppSettingsTile(
          featureKey: 'profile.data_export',
          icon: Icons.inventory_2_rounded,
          label: dataExportEntryLabel(),
          onTap: () => _push(const DataExportPage()),
        ),
        ?widget.deleteRow,
        if (_student) const ReligionWithdrawTile(), // last: it draws nothing until a choice is saved
      ];

  List<Widget> _helpRows() => [
        _AssistantRow(push: _push),
        AppSettingsTile(
          featureKey: 'profile.help_center',
          badge: context.select<ComplaintProvider?, int>((p) => p?.count ?? 0),
          onTap: () async {
            final shared = Provider.of<ComplaintProvider?>(context, listen: false);
            await _push(const ComplaintsHubPage());
            shared?.refreshCount();
          },
          icon: Icons.support_agent_rounded,
          label: 'complaints_and_support'.tr,
          keywords: 'help center support complaints مساعدة دعم شكاوى',
        ),
        const CertVerifyEntryTile(),
        _LegalRow(push: _push),
        if (GetAppTile.available) const GetAppTile(),
        AppSettingsTile(
          featureKey: 'profile.about',
          icon: Icons.info_rounded,
          label: t('عن التطبيق', 'About the app'),
          onTap: () => _push(ChangeNotifierProvider(create: (_) => AboutTermsProvider(), child: AboutScreen())),
        ),
      ];

  @override
  Widget build(BuildContext context) {
    final off = AppConfig.disableList.toSet();
    final teacher = widget.teacher;
    // each part is one section of boxes (or, with `more.tiles` off, a card of rows); Sign out rides in the last one
    final parts = <(String, Object)>[];

    void tiles(String id, String title, List<AppMoreBox> boxes, {String? gate}) {
      final shown = [for (final b in boxes) if (!b.featureKeys.any(off.contains)) b];
      if (shown.isEmpty || (gate != null && off.contains(gate))) return;
      parts.add((id, AppMoreSection(title: title, boxes: shown, tone: parts.length, titleOnHero: widget.firstOnHero && parts.isEmpty)));
    }

    void rowsOf(String id, String title, List<Widget> rows, {String? gate}) {
      if (!MoreRowsSection.anyVisible(rows, off) || (gate != null && off.contains(gate))) return;
      // D-2863: the settings, account and help parts are boxes too, each group in its own calm tone; the search and
      // the old page (`more.tiles` off) keep the card of rows
      parts.add((
        id,
        moreTilesOn ? AppMoreSection.tiles(title: title, children: rows, tone: parts.length) : MoreRowsSection(title: title, rows: rows)
      ));
    }

    final profile = widget.profileBox;
    if (teacher) {
      tiles('work', t('عملي', 'My work'), [?profile, ..._teacherWork(off)]);
      tiles('learn', t('تعلّم والعب', 'Learn and play'), _teacherLearn());
      tiles('tools', 'more_sec_more_options'.tr, _teacherMore());
    } else {
      final study = _studyBoxes(off);
      final at = study.isEmpty ? 0 : 1;
      tiles('study', widget.role == 'student' ? t('دراستي', 'My study') : t('عملي', 'My work'),
          [...study.take(at), ...widget.leadBoxes, ...study.skip(at)]);
      tiles('pay', t('المدفوعات والمكافآت', 'Payments and rewards'), _payBoxes());
    }
    final settings = _settingsRows(off);
    rowsOf('settings', t('الإعدادات', 'Settings'), settings, gate: 'profile.settings');
    rowsOf('account', t('الحساب والأمان', 'Account and security'), _accountRows(), gate: teacher ? 'profile.account' : null);
    rowsOf('help', t('المساعدة', 'Help'), _helpRows(), gate: 'profile.help_group');

    final exit = widget.logoutBox;
    // Sign out is the last box of the last section of boxes; when the last part is a card of rows it follows it
    final exitAt = parts.lastIndexWhere((p) => p.$2 is AppMoreSection);
    final exitInside = exit != null && exitAt == parts.length - 1 && exitAt >= 0;
    final out = <Widget>[];
    var betweenDone = widget.between == null;
    for (final (i, (id, part)) in parts.indexed) {
      if (!betweenDone && (id == 'settings' || id == 'account' || id == 'help')) {
        out..add(widget.between!)..add(const SizedBox(height: AppSpace.xs));
        betweenDone = true;
      }
      final w = part is AppMoreSection
          ? AppMoreGrid(sections: [part], exit: exitInside && i == exitAt ? exit : null)
          : part as Widget;
      out
        ..add(KeyedSubtree(key: _key(id), child: w))
        ..add(const SizedBox(height: AppSpace.xs));
    }
    if (!betweenDone) out.add(widget.between!);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      ...out,
      if (exit != null && !exitInside) AppMoreGrid(exit: exit),
    ]);
  }
}

/// The primary card of the teacher: the profile hub (courses, packages, the public page) or, with the hub switched
/// off, the public page itself. Null when neither is available.
MorePrimaryCard? teacherPrimaryCard(BuildContext context, {required Future<void> Function(Widget) push}) {
  final off = AppConfig.disableList;
  if (off.contains('profile.account')) return null;
  if (!off.contains(kTeacherOnboardingFeature)) {
    return MorePrimaryCard(
      icon: Icons.account_circle_rounded,
      title: t('الملف الشخصي', 'Profile'),
      meta: t('دوراتي وباقاتي', 'My courses and packages'),
      onTap: () => push(const TeacherHubPage()),
    );
  }
  if (!PersonalAccess.enabled || off.contains('profile.teacher_profile')) return null;
  return MorePrimaryCard(
    icon: Icons.account_circle_rounded,
    title: t('الملف الشخصي', 'Profile'),
    meta: t('صفحتي كما يراها الطلاب', 'My page as students see it'),
    onTap: () => push(const MyProfileScreen()),
  );
}

/// The teacher's personal profile as the first box of «عملي» (owner, 2026-12-23: the profile is one of the boxes):
/// the profile hub (courses, packages, the public page) or, with the hub switched off, the public page itself. Null
/// when neither is available.
AppMoreBox? teacherProfileBox(BuildContext context, {required Future<void> Function(Widget) push}) {
  final card = teacherPrimaryCard(context, push: push);
  if (card == null) return null;
  return AppMoreBox(
    id: 'profile',
    icon: card.icon,
    title: card.title,
    meta: card.meta,
    featureKeys: const ['profile.account'],
    onTap: card.onTap,
  );
}

/// «حجوزاتي» as a box of the first section: my package bookings, with the count that waits for my payment.
AppMoreBox? studentBookingsBox(BuildContext context) => packagesOff()
    ? null
    : AppMoreBox(
        id: 'bookings',
        icon: Icons.event_available_outlined,
        title: 'mbk_title'.tr,
        meta: 'learn_hint_my_bookings'.tr,
        badgeTab: AttentionTabs.packagesToPay,
        // its own URL (AppRoutes `teachers.mine`): a reload reopens it
        onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(settings: const RouteSettings(name: '/me/teachers'), builder: (_) => deferredMyTeachersPage())),
      );

/// The student's grades and certificates as a box of the first section; null when switched off.
AppMoreBox? studentGradesBox(BuildContext context, {required Future<void> Function(Widget) push}) {
  final card = studentPrimaryCard(context, push: push);
  if (card == null) return null;
  return AppMoreBox(id: 'grades', icon: card.icon, title: card.title, meta: card.meta, onTap: card.onTap);
}

/// The student's primary card: grades and certificates.
MorePrimaryCard? studentPrimaryCard(BuildContext context, {required Future<void> Function(Widget) push}) {
  final off = AppConfig.disableList;
  if (off.contains('profile.my_certificates') || off.contains('profile.account')) return null;
  return MorePrimaryCard(
    icon: Icons.workspace_premium_outlined,
    title: 'md_p7_grades_certificates'.tr,
    meta: 'sd_profile_grades_meta'.tr,
    onTap: () => push(const StudentGradesPage()),
  );
}
