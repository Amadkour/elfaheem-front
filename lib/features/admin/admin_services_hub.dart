// lib/features/admin/admin_services_hub.dart
//
// ONE list of every admin service (icon, colour, label, description, badge,
// target page). It feeds two UIs:
//   • the web / rail sidebar: each group is a sidebar tab → AdminServicesHub
//   • the phone "More" tab:   each group is an AppSettingsGroup of AppSettingsTiles (searchable)
//
// So an icon / label / page is changed in exactly one place.
library;

import 'admin_exam_policy_page.dart';
import 'edu/edu_levels_page.dart';
import 'package:flutter_education_app/features/store/manage/store_manage_api.dart' show kAdminStoreFeatureKey, kStoreManageFeatureKey;
import 'package:flutter_education_app/features/store/manage/store_manage_pages.dart' show StoreAdminHubPage;
import 'admin_study_profile_settings_page.dart' show AdminStudyProfileSettingsPage;
import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:provider/provider.dart';

import 'package:flutter_education_app/features/attendance/admin_data_lab_page.dart';
import 'package:flutter_education_app/features/rag/rag_admin_console.dart' show RagAdminConsole;
import 'models/ai_models_page.dart' show AiModelsPage;
import 'package:flutter_education_app/core/routing/deferred_screens.dart' show deferredExamHub;
import 'package:flutter_education_app/features/exams/paper/templates/omr_template_library.dart' show openOmrTemplateLibrary;
import 'admin_admins_page.dart';
import 'admin_account_approval.dart' show AdminPendingAccountsPage;
import 'package:flutter_education_app/core/attention/attention_service.dart';
import 'admin_auth_settings_page.dart';
import 'admin_username_stats.dart' show AdminUsernameStatsPage, kUsernameStatsFeatureKey;
import 'admin_categories_page.dart';
import 'admin_common.dart';
import 'admin_content_page.dart';
import 'admin_devices_page.dart';
import 'admin_features_page.dart';
import 'admin_feedback_settings.dart' show AdminFeedbackSettingsPage;
import 'admin_platform_settings_page.dart';
import 'admin_finance_page.dart';
import 'admin_mfa_page.dart';
import 'admin_flags_settings_page.dart';
import 'admin_organizations_page.dart';
import 'admin_payment_page.dart';
import 'admin_payouts_page.dart';
import 'admin_premium_widgets.dart';
import 'admin_providers.dart' show AdminPendingPayoutsProvider;
import 'admin_required_documents_page.dart';
import 'admin_send_message_page.dart';
import 'admin_subscriptions_page.dart';
import 'package:flutter_education_app/features/courses/admin/course_students/cs_pages.dart';
import 'package:flutter_education_app/features/courses/admin/course_trash/trash_page.dart';
import 'admin_points_page.dart';
import 'rewards/admin_rewards_api.dart' show kAdminRewardsFeatureKey;
import 'rewards/admin_rewards_page.dart' show AdminRewardsPage;
import 'engagement/admin_engagement_page.dart' show AdminEngagementPage;
import 'package:flutter_education_app/features/engagement/engagement_api.dart' show kAdminEngagementKey;
import 'admin_recs_page.dart';
import 'package:flutter_education_app/features/courses/roadmap/roadmap_api.dart' show kRecsAdminKey;
import 'package:flutter_education_app/features/payments/points/points_api.dart' show kAdminPointsFeatureKey;
import 'admin_theme_page.dart';
import 'admin_app_versions_page.dart';
import 'admin_fees_page.dart';
import 'admin_parents_page.dart' show AdminParentsPage;
import 'admin_parent_linking_page.dart';
import 'admin_parent_requests_page.dart' show AdminParentRequestsPage;
import 'approvals/admin_approvals_inbox.dart' show AdminApprovalsInboxPage;
import 'approvals/admin_device_requests_page.dart';
import 'governance/admin_roles_page.dart' show AdminRolesPage;
import 'governance/audit_log_page.dart' show AdminAuditLogPage;
import 'governance/gov_api.dart' show kAdminRolesKey, kAuditLogKey, kPublishQueueKey;
import 'governance/publish_queue_page.dart' show AdminPublishQueuePage;
import 'governance/cert_queue_page.dart' show AdminCertificateQueuePage;
import 'governance/gov_api.dart' show kCertQueueKey;
import 'help/admin_help_page.dart' show AdminHelpPage;
import 'admin_recents.dart';
import 'admin_users_page.dart' show AdminUsersPage;
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'adm_hub.dart';
import 'adm_kit.dart';
import 'sup/sup_kit.dart';
import 'consoles/admin_booking_page.dart' show AdminBookingPage, kAdminBookingKey;
import 'consoles/admin_demand_page.dart' show AdminTeacherDemandPage, kAdminTeacherDemandKey;
import 'consoles/admin_markets_page.dart' show AdminPaymentMarketsPage, kAdminPaymentMarketsKey;
import 'package:flutter_education_app/core/plural.dart' show countText;
import 'live_settings/live_settings_page.dart' show LiveSettingsPage, kLiveSettingsFeatureKey, liveSettingsTitle;
import 'content/admin_store_review_page.dart' show AdminStoreReviewPage;
import 'data/admin_exports_page.dart' show AdminExportsPage;
import 'support/admin_sessions_page.dart' show AdminSessionsPage;
import 'support/admin_tickets_page.dart' show AdminTicketsPage;
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_screen.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_education_app/features/admin/admin_datacenter_page.dart';
import 'package:flutter_education_app/features/exams/parent_grade_visibility.dart' show kParentVisibilityKey, openParentGradeVisibility;
import 'approvals/packages_right.dart';
import 'content/content_bank_page.dart' show ContentBankPage;
import 'content/content_history_page.dart' show ContentHistoryPage;
import 'content/content_words.dart' show kContentPerm;
import 'content/question_reports_page.dart' show QuestionReportsPage;
import 'package:flutter_education_app/features/games/admin/v4/bank_page.dart' show BankPage;
import 'package:flutter_education_app/features/hubs/admin_content.dart' show contentManagerOff, kContentManagerFeature;
import 'landing/admin_landing_page.dart' show AdminLandingPage, landingTitle;
import 'landing/landing_admin_api.dart' show kLandingAdminFeatureKey;
import 'modules/admin_modules_page.dart' show AdminModulesPage;
import 'modules/module_settings_api.dart' show kAdminModulesFeatureKey;
import 'package:flutter_education_app/features/quran/admin/quran_admin_page.dart' show QuranAdminPage;
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart' show TeacherReviewPage;
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show kTeacherOnboardingFeature, kPackagesFeature;
import 'package:flutter_education_app/features/teachers/package_review_admin.dart' show PackageReviewQueuePage;
import 'package:flutter_education_app/features/teachers/teacher_specialties_admin.dart' show TeacherSpecialtiesPage;
import 'package:flutter_education_app/features/nahw/admin/nahw_admin_page.dart' show NahwAdminPage;
import 'package:flutter_education_app/features/games/admin/games_admin_page.dart' show GamesAdminPage;
import 'package:flutter_education_app/features/games/admin/v4/hub_page.dart' show GamesHubPage;
import 'package:flutter_education_app/features/self_learning/admin/sl_admin_page.dart' show SlAdminPage;

import 'package:flutter_education_app/features/admin/governance/admin_perms.dart' show AdminPerms;

// ── model ────────────────────────────────────────────────────────────────────
class AdminService {
  const AdminService({
    required this.labelKey,
    required this.descKey,
    required this.icon,
    required this.colors,
    required this.onTap,
    this.badge,
    this.featureKey,
    this.visible = true,
    this.label,
    this.desc,
    this.perm,
  });

  final String labelKey;
  final String descKey;

  /// Inline texts (already bilingual, `t(ar, en)`) that replace the translation keys; for services whose strings
  /// are not in translation.json.
  final String? label;
  final String? desc;

  String get labelText => label ?? labelKey.tr;
  String get descText => desc ?? descKey.tr;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;

  /// null → no badge. A number > 0 shows a red counter.
  final int? badge;

  /// Same keys the app already uses with ParentComponent (admin "Features" page).
  final String? featureKey;

  /// false → hidden (e.g. super-admin only items for a plain admin).
  final bool visible;

  /// The admin permission the page's routes need (governance.md §3.4); null = any admin. Only an admin holding a
  /// custom role is limited (AdminPerms).
  final String? perm;
}

class AdminServiceGroup {
  const AdminServiceGroup({
    required this.id,
    required this.titleKey,
    required this.subtitleKey,
    required this.icon,
    required this.colors,
    required this.services,
  });

  final String id;
  final String titleKey;
  final String subtitleKey;
  final IconData icon;
  final List<Color> colors;
  final List<AdminService> services;

  List<AdminService> get visibleServices =>
      services.where((s) => s.visible && AdminPerms.instance.allows(s.perm)).toList();

  /// Sum of the badges inside the group (used for the sidebar tab badge).
  int get badgeTotal => visibleServices.fold(0, (a, s) => a + (s.badge ?? 0));
}

// ── data ─────────────────────────────────────────────────────────────────────
/// Call from a build method (it uses context.select for the live badge counts).
///
/// [watch] false: for a call from an event handler (the global search opens the list on Ctrl+K), where
/// `context.select` is not allowed; the counts are then read once.
List<AdminServiceGroup> adminServiceGroups(BuildContext context, {bool watch = true}) {
  Future<void> push(Widget w) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));

  final isSuper = isSuperNow(context);
  final payouts = watch
      ? context.select<AdminPendingPayoutsProvider, int>((p) => p.count)
      : context.read<AdminPendingPayoutsProvider>().count;
  final transfers =
      watch ? context.select<TeacherTransfersProvider, int>((p) => p.total) : context.read<TeacherTransfersProvider>().total;
  final complaints = watch ? context.select<ComplaintProvider, int>((p) => p.count) : context.read<ComplaintProvider>().count;

  return [
    // ── People ────────────────────────────────────────────────────────────
    AdminServiceGroup(
      id: 'people',
      titleKey: 'admin_group_people',
      subtitleKey: 'svc_group_people_sub',
      icon: Icons.groups_rounded,
      colors: AdminPalette.blue,
      services: [
        AdminService(
          labelKey: 'svc_datacenter',
          perm: 'data.manage',
          descKey: 'svc_datacenter_d',
          icon: Icons.insights_rounded,
          colors: AdminPalette.indigo,
          onTap: () => push(const DataCenterPage()),
        ),
        AdminService(
          labelKey: 'svc_requirements',
          perm: 'accounts.approve',
          descKey: 'svc_requirements_d',
          label: t('إشعارات تتطلب الإقرار', 'Notices to acknowledge'),
          icon: Icons.fact_check_rounded,
          colors: AdminPalette.green,
          onTap: () => push(const AdminRequirementsPage()),
        ),
        AdminService(
          labelKey: 'svc_ads',
          perm: 'ads.manage',
          descKey: 'svc_ads_d',
          icon: Icons.campaign_rounded,
          colors: AdminPalette.orange,
          onTap: () => push(const AdminAdsPage()),
        ),
        AdminService(
          labelKey: 'svc_organizations',
          perm: 'orgs.manage',
          descKey: 'svc_organizations_d',
          icon: Icons.account_balance_rounded,
          colors: AdminPalette.teal,
          onTap: () => push(const AdminOrganizationsPage()),
        ),
        AdminService(
          labelKey: 'send_message',
          perm: 'broadcast.send',
          descKey: 'svc_send_message_d',
          icon: Icons.send_rounded,
          colors: AdminPalette.blue,
          onTap: () => push(const AdminSendMessagePage()),
        ),
        AdminService(
          labelKey: 'admin_admins',
          perm: 'users.manage',
          descKey: 'svc_admins_d',
          icon: Icons.admin_panel_settings_rounded,
          colors: AdminPalette.indigo,
          visible: isSuper,
          onTap: () => push(const AdminAdminsPage()),
        ),
        // admin governance (docs/redesign/api/governance.md): the roles editor (super admin) and the activity log
        AdminService(
          labelKey: 'ow_ro_title',
          descKey: 'ow_svc_roles_d',
          icon: Icons.manage_accounts_rounded,
          colors: AdminPalette.violet,
          featureKey: kAdminRolesKey,
          visible: isSuper,
          onTap: () => push(const AdminRolesPage()),
        ),
        AdminService(
          labelKey: 'ow_al_title',
          perm: 'audit.view',
          descKey: 'ow_svc_audit_d',
          icon: Icons.history_rounded,
          colors: AdminPalette.slate,
          featureKey: kAuditLogKey,
          onTap: () => push(const AdminAuditLogPage()),
        ),
        // the parents directory (redesign AdmPeople 027 / 028), beside the parent linking it shares a permission with
        AdminService(
          labelKey: 'svc_parents',
          perm: 'parents.manage',
          descKey: 'svc_parents_d',
          icon: Icons.family_restroom_rounded,
          colors: AdminPalette.teal,
          onTap: () => push(const AdminParentsPage()),
        ),
        AdminService(
          labelKey: 'admin_parent_linking',
          perm: 'parents.manage',
          descKey: 'svc_pl_requests_d',
          label: t('ربط أولياء الأمور', 'Parent linking'),
          icon: Icons.family_restroom_rounded,
          colors: AdminPalette.green,
          onTap: () => push(const AdminParentLinkingPage()),
        ),
        // the sign-up's study step, the home card, the required fields (D-794, super admin)
        AdminService(
          labelKey: 'svc_study_profile',
          perm: 'students.manage',
          descKey: 'svc_study_profile_d',
          label: t('بيانات الدراسة للطلاب', 'Student study details'),
          desc: t('خطوة المرحلة والصف عند التسجيل، بطاقة «أكمل ملفك الدراسي»، والحقول المطلوبة',
              'The stage and grade step at sign-up, the “Complete your study profile” card, and the required fields'),
          icon: Icons.school_rounded,
          colors: AdminPalette.indigo,
          // never behind profile.study itself (D-801): switching the feature off must not hide its own settings
          visible: isSuper,
          onTap: () => push(const AdminStudyProfileSettingsPage()),
        ),
      ],
    ),

    // ── Requests and approvals (redesign A1): every queue that waits for an admin's decision, oldest first ──────
    AdminServiceGroup(
      id: 'approvals',
      titleKey: 'a1_group_approvals',
      subtitleKey: 'a1_group_approvals_d',
      icon: Icons.fact_check_rounded,
      colors: AdminPalette.orange,
      services: [
        AdminService(
          labelKey: 'a1_inbox',
          descKey: 'a1_inbox_d',
          icon: Icons.inbox_rounded,
          colors: AdminPalette.orange,
          badge: AttentionService.instance.count(AttentionTabs.adminUsers) + transfers +
              AttentionService.instance.count(AttentionTabs.adminApprovals),
          onTap: () => push(const AdminApprovalsInboxPage()),
        ),
        // D-1121: new accounts waiting for approval (the admin.users attention count)
        AdminService(
          labelKey: 'svc_pending_accounts',
          perm: 'accounts.approve',
          descKey: 'svc_pending_accounts_d',
          label: t('حسابات تنتظر الموافقة', 'Accounts waiting for approval'),
          desc: t('وافق على الحسابات الجديدة أو ارفضها', 'Approve or reject new accounts'),
          icon: Icons.how_to_reg_rounded,
          colors: AdminPalette.orange,
          badge: AttentionService.instance.count(AttentionTabs.adminUsers),
          onTap: () => push(const AdminPendingAccountsPage()),
        ),
        // courses teachers sent for publishing while "Review before publishing" is on (governance.md §1)
        AdminService(
          labelKey: 'ow_pq_title',
          perm: 'courses.review',
          descKey: 'ow_svc_pq_d',
          icon: Icons.fact_check_rounded,
          colors: AdminPalette.teal,
          featureKey: kPublishQueueKey,
          badge: _approvalsItem(AttentionTabs.publishQueueItem),
          onTap: () => push(const AdminPublishQueuePage()),
        ),
        AdminService(
          labelKey: 'enrollment_requests',
          perm: 'students.manage',
          descKey: 'svc_enrollment_d',
          icon: Icons.how_to_reg_rounded,
          colors: AdminPalette.green,
          badge: transfers,
          featureKey: 'profile.enrollment_request',
          onTap: () => push(const TeacherTransfersScreen()),
        ),
        AdminService(
          labelKey: 'a1_device_requests',
          perm: 'devices.manage',
          descKey: 'a1_device_requests_d',
          icon: Icons.phonelink_setup_rounded,
          colors: AdminPalette.slate,
          onTap: () => push(const AdminDeviceRequestsPage()),
        ),
        // D-2010: the requests still waiting on their teachers, late ones counted on the badge
        AdminService(
          labelKey: 'a1_cert_requests',
          perm: 'certificates.manage',
          descKey: 'a1_cert_requests_d',
          icon: Icons.workspace_premium_rounded,
          colors: AdminPalette.violet,
          featureKey: kCertQueueKey,
          badge: _approvalsItem(AttentionTabs.certQueueItem),
          onTap: () => push(const AdminCertificateQueuePage()),
        ),
        AdminService(
          labelKey: 'pl_requests_title',
          perm: 'parents.manage',
          descKey: 'svc_pl_requests_d',
          icon: Icons.link_rounded,
          colors: AdminPalette.green,
          onTap: () => push(const AdminParentRequestsPage()),
        ),
      ],
    ),

    // ── Finance ───────────────────────────────────────────────────────────
    AdminServiceGroup(
      id: 'finance',
      titleKey: 'admin_group_finance',
      subtitleKey: 'svc_group_finance_sub',
      icon: Icons.account_balance_wallet_rounded,
      colors: AdminPalette.green,
      services: [
        AdminService(
          labelKey: 'payout',
          perm: 'payouts.manage',
          descKey: 'svc_payout_d',
          icon: Icons.account_balance_wallet_rounded,
          colors: AdminPalette.rose,
          badge: payouts,
          onTap: () async {
            final badge = context.read<AdminPendingPayoutsProvider>();
            await push(const AdminPayoutsPage());
            badge
                .refresh(); // approve / reject / paid happened in there → recount
          },
        ),
        AdminService(
          labelKey: 'subscriptions',
          perm: 'students.manage',
          descKey: 'svc_subscriptions_d',
          icon: Icons.workspace_premium_rounded,
          colors: AdminPalette.orange,
          onTap: () => push(const AdminSubscriptionsPage()),
        ),
        AdminService(
          labelKey: 'admin_course_students',
          perm: 'students.manage',
          descKey: 'admin_course_students_d',
          label: t('الدورات والطلاب', 'Courses & students'),
          desc: t('اشتراك كل طالب في كل دورة، سبب الوصول بالضبط، والتمديد أو المنح أو الإلغاء مع السجل',
              'Every student in every course, the exact reason behind their access, and extend / grant / cancel with a history'),
          icon: Icons.groups_2_rounded,
          colors: AdminPalette.green,
          featureKey: 'admin.course_students',
          visible: isSuper,
          onTap: () => push(const CourseStudentsPage()),
        ),
        AdminService(
          labelKey: 'admin_course_trash',
          perm: 'courses.manage',
          descKey: 'admin_course_trash_d',
          label: t('الكورسات المحذوفة', 'Deleted courses'),
          desc: t('سلة الكورسات المحذوفة: استرجاع الكورس بطلابه أو حذفه نهائياً مع السجل',
              'The trash of deleted courses: restore a course with its students, or delete it permanently, with the history'),
          icon: Icons.delete_sweep_outlined,
          colors: AdminPalette.rose,
          featureKey: 'admin.course_trash',
          visible: isSuper,
          onTap: () => push(const CourseTrashPage()),
        ),
        AdminService(
          labelKey: 'admin_points',
          perm: 'fees.manage',
          descKey: 'admin_points_d',
          label: t('النقاط والمحافظ', 'Points & wallets'),
          desc: t('طلبات شحن النقاط، أرصدة المستخدمين، وإعدادات باقة الاجتماعات المباشرة',
              'Points top-ups, user balances and the live-meeting plan settings'),
          icon: Icons.stars_rounded,
          colors: AdminPalette.indigo,
          featureKey: kAdminPointsFeatureKey,
          onTap: () => push(const AdminPointsPage()),
        ),
        // the champions' and referrers' rewards: rules, winners, coupons, referrals (Games v3 §3.3); super admin only
        AdminService(
          labelKey: 'admin_rewards',
          perm: 'learning.manage',
          descKey: 'admin_rewards_d',
          label: t('المكافآت والقسائم', 'Rewards & coupons'),
          desc: t('قواعد مكافآت الأبطال والدعوات، والقسائم، ومراجعة الدعوات',
              'Reward rules for champions and referrals, the coupons, and the referral review'),
          icon: Icons.card_giftcard_rounded,
          colors: AdminPalette.orange,
          featureKey: kAdminRewardsFeatureKey,
          visible: isSuper,
          onTap: () => push(const AdminRewardsPage()),
        ),
        // V5 E5: come-back reminders, course milestones and their coupon rule, the parents' games summary; super admin
        AdminService(
          labelKey: 'v5_engage_admin_title',
          perm: 'settings.manage',
          descKey: 'v5_engage_admin_desc',
          icon: Icons.campaign_rounded,
          colors: AdminPalette.orange,
          featureKey: kAdminEngagementKey,
          visible: isSuper,
          onTap: () => push(const AdminEngagementPage()),
        ),
        AdminService(
          labelKey: 'apm_title',
          perm: 'payments.review',
          descKey: 'svc_payment_methods_d',
          icon: Icons.credit_card_rounded,
          colors: AdminPalette.blue,
          featureKey: 'profile.payment',
          onTap: () => push(const AdminPaymentsPage()),
        ),
        AdminService(
          labelKey: 'admin_fees',
          perm: 'fees.manage',
          descKey: 'admin_fees_d',
          label: t('الرسوم', 'Fees'),
          desc: t('نسب الرسوم لكل وسيلة دفع والمنصة والضريبة، وسياسة من يتحمل الرسوم',
              'Fee rates per payment method, the platform and VAT, and the policy of who pays them'),
          icon: Icons.percent_rounded,
          colors: AdminPalette.blue,
          onTap: () => push(const AdminFeesPage()),
        ),
        AdminService(
          labelKey: 'admin_payments',
          perm: 'finance.view',
          descKey: 'svc_payments_history_d',
          icon: Icons.receipt_long_rounded,
          colors: AdminPalette.teal,
          featureKey: 'profile.historical_payment',
          onTap: () => push(const AdminFinancePage()),
        ),
        // currency rates, payment methods per country, VAT rules and the tax number (redesign payments package)
        AdminService(
          labelKey: 'a2_svc_markets',
          perm: 'markets.manage',
          descKey: 'a2_svc_markets_d',
          icon: Icons.public_rounded,
          colors: AdminPalette.teal,
          featureKey: kAdminPaymentMarketsKey,
          visible: isSuper,
          onTap: () => push(const AdminPaymentMarketsPage()),
        ),
      ],
    ),

    // ── Learning content (S27, D-1675): what students learn and who teaches it, out of Finance ──────────────────
    AdminServiceGroup(
      id: 'learning',
      titleKey: 'admin_group_learning',
      subtitleKey: 'svc_group_learning_sub',
      icon: Icons.school_rounded,
      colors: AdminPalette.teal,
      services: [
        AdminService(
          labelKey: 'categories',
          perm: 'categories.manage',
          descKey: 'svc_categories_d',
          icon: Icons.category_rounded,
          colors: AdminPalette.teal,
          onTap: () => push(const AdminCategoriesPage()),
        ),
        // the booking package's staff side: prices, in-person centres, groups, time requests (every platform admin)
        AdminService(
          labelKey: 'a2_svc_booking',
          perm: 'booking.manage',
          featureKey: kAdminBookingKey,
          descKey: 'a2_svc_booking_d',
          icon: Icons.event_seat_rounded,
          colors: AdminPalette.orange,
          onTap: () => push(const AdminBookingPage()),
        ),
        AdminService(
          labelKey: 'a2_svc_demand',
          perm: 'demand.view',
          descKey: 'a2_svc_demand_d',
          icon: Icons.how_to_reg_rounded,
          colors: AdminPalette.violet,
          featureKey: kAdminTeacherDemandKey,
          visible: isSuper,
          onTap: () => push(const AdminTeacherDemandPage()),
        ),
        // the digital store (learning hub phase 5, D-1336): every admin manages items; the review queue and the
        // orders are the super admin's only (`/admin/store/*` answers 403 admin_required to admin / developer)
        AdminService(
          labelKey: 'admin_store',
          perm: 'store.manage',
          descKey: 'admin_store_d',
          label: t('المتجر الرقمي', 'Digital store'),
          desc: isSuper
              ? t('الكتب والملخصات، مراجعة ما يرسله المعلمون، وطلبات الشراء', 'Books and summaries, the review of what teachers send, and the purchase orders')
              : t('الكتب والملخصات التي يبيعها المتجر', 'The books and summaries the store sells'),
          icon: Icons.storefront_rounded,
          colors: AdminPalette.green,
          featureKey: isSuper ? kAdminStoreFeatureKey : kStoreManageFeatureKey,
          onTap: () => push(StoreAdminHubPage(superAdmin: isSuper)),
        ),
        AdminService(
          labelKey: 'ad6_st_title',
          perm: 'store.manage',
          descKey: 'ad6_st_d',
          icon: Icons.fact_check_rounded,
          colors: AdminPalette.blue,
          featureKey: kAdminStoreFeatureKey,
          visible: isSuper,
          onTap: () => push(const AdminStoreReviewPage()),
        ),
        AdminService(
          labelKey: 'a1_help_admin',
          perm: 'help.manage',
          descKey: 'a1_help_admin_d',
          icon: Icons.help_center_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'admin.help',
          onTap: () => push(const AdminHelpPage()),
        ),
        // the education levels of every country (learning hub phase 2, D-1304)
        AdminService(
          labelKey: 'admin_edu_levels',
          perm: 'learning.manage',
          descKey: 'admin_edu_levels_d',
          label: t('المراحل الدراسية', 'Education levels'),
          desc: t('المراحل والصفوف والمواد والمناطق لكل دولة', 'Stages, grades, subjects and areas for each country'),
          icon: Icons.school_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'admin.edu_levels',
          visible: isSuper,
          onTap: () => push(const AdminEduLevelsPage()),
        ),
        // module switches (learning hub phase 6, D-1348): store / games / quran rule flags per platform, country or
        // organization, and each country's student tabs; super admin only
        AdminService(
          labelKey: 'admin_modules',
          perm: 'settings.manage',
          descKey: 'admin_modules_d',
          label: t('مفاتيح الوحدات', 'Module switches'),
          desc: t('قواعد المتجر والألعاب والقرآن لكل المنصة أو لدولة أو لمؤسسة، وتبويبات الطلاب لكل دولة',
              'Store, games and Quran rules for the platform, a country or an organization, and each country\'s student tabs'),
          icon: Icons.tune_rounded,
          colors: AdminPalette.indigo,
          featureKey: kAdminModulesFeatureKey,
          visible: isSuper,
          onTap: () => push(const AdminModulesPage()),
        ),
        // Quran teachers: verify and review the cards (6.R #5, D-1347); super admin only, hidden with the Quran tab
        AdminService(
          labelKey: 'admin_quran',
          perm: 'learning.manage',
          descKey: 'admin_quran_d',
          label: t('معلمو القرآن', 'Quran teachers'),
          desc: t('توثيق معلمي القرآن ومراجعة بطاقاتهم قبل النشر', 'Verify Quran teachers and review their cards before they publish'),
          icon: Icons.menu_book_rounded,
          colors: AdminPalette.green,
          featureKey: 'student_tab_quran',
          visible: isSuper,
          onTap: () => push(const QuranAdminPage()),
        ),
        // every subject's teacher profiles: the review queue (Learning Hub v2, D-1623); admins and super admins
        AdminService(
          labelKey: 'admin_teacher_review',
          perm: 'teachers.manage',
          descKey: 'admin_teacher_review_d',
          label: t('مراجعة المعلمين', 'Teacher review'),
          desc: t('ملفات معلمي القرآن والتجويد والفقه والنحو ومستنداتهم: اعتماد أو رفض مع السبب',
              'Quran, tajweed, fiqh and grammar teacher profiles and documents: approve, or reject with a reason'),
          icon: Icons.fact_check_rounded,
          colors: AdminPalette.green,
          featureKey: kTeacherOnboardingFeature,
          onTap: () => push(const TeacherReviewPage()),
        ),
        // V5: teacher packages wait for a decision before students see them: a super admin, or a role with packages.review
        AdminService(
          labelKey: 'admin_package_review',
          perm: kPackagesReviewPerm,
          descKey: 'admin_package_review_d',
          label: t('مراجعة الباقات', 'Package review'),
          desc: t('باقات المعلمين الجديدة وتعديلات الباقات المعتمدة: اعتماد أو رفض مع السبب',
              'New teacher packages and edits of approved ones: approve, or reject with a reason'),
          icon: Icons.inventory_2_rounded,
          colors: AdminPalette.green,
          featureKey: kPackagesFeature,
          visible: canReviewPackages(context),
          badge: _approvalsItem(AttentionTabs.packageQueueItem),
          onTap: () => push(const PackageReviewQueuePage()),
        ),
        // V5: the teaching specialties, their badges and the documents each asks for
        AdminService(
          labelKey: 'admin_teacher_specialties',
          perm: 'teachers.manage',
          descKey: 'admin_teacher_specialties_d',
          label: t('تخصصات المعلمين', 'Teacher specialties'),
          desc: t('التخصصات وشارة «موثّق» لكل تخصص والمستندات المطلوبة له', 'The specialties, the "Verified" badge of each and the documents it asks for'),
          icon: Icons.category_rounded,
          colors: AdminPalette.teal,
          featureKey: kTeacherOnboardingFeature,
          visible: isSuper,
          onTap: () => push(const TeacherSpecialtiesPage()),
        ),
        // the content manager (learning hubs): every admin with learning.manage; the server guards each bank
        AdminService(
          labelKey: 'cm_svc_reports',
          perm: kContentPerm,
          descKey: 'cm_svc_reports_d',
          icon: Icons.visibility_off_outlined,
          colors: AdminPalette.rose,
          featureKey: kContentManagerFeature,
          badge: AttentionService.instance.count(AttentionTabs.adminLearning),
          onTap: () => push(const QuestionReportsPage()),
        ),
        AdminService(
          labelKey: 'cm_svc_reminders',
          perm: kContentPerm,
          descKey: 'cm_svc_reminders_d',
          icon: Icons.notifications_active_outlined,
          colors: AdminPalette.green,
          featureKey: kContentManagerFeature,
          onTap: () => push(const ContentBankPage.reminders()),
        ),
        AdminService(
          labelKey: 'cm_svc_notes',
          perm: kContentPerm,
          descKey: 'cm_svc_notes_d',
          icon: Icons.menu_book_outlined,
          colors: AdminPalette.teal,
          featureKey: kContentManagerFeature,
          onTap: () => push(const ContentBankPage.quranNotes()),
        ),
        AdminService(
          labelKey: 'cm_svc_questions',
          perm: kContentPerm,
          descKey: 'cm_svc_questions_d',
          icon: Icons.quiz_outlined,
          colors: AdminPalette.violet,
          featureKey: 'admin.games_content',
          onTap: () => push(const BankPage()),
        ),
        AdminService(
          labelKey: 'cm_svc_history',
          perm: kContentPerm,
          descKey: 'cm_svc_history_d',
          icon: Icons.history_rounded,
          colors: AdminPalette.blue,
          featureKey: kContentManagerFeature,
          onTap: () => push(const ContentHistoryPage()),
        ),
        // the grammar bank: rules, lessons and exercises (levels: NahwAdminPage); kill switch admin.nahw
        AdminService(
          labelKey: 'cm_svc_nahw',
          perm: kContentPerm,
          descKey: 'cm_svc_nahw_d',
          icon: Icons.spellcheck_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'admin.nahw',
          onTap: () => push(contentManagerOff() ? const NahwAdminPage() : const ContentBankPage.nahw()),
        ),
        // Games v4 hub: templates, subjects, content, review, levels, analytics + the classic editor (T64); kill switch admin.games_content
        AdminService(
          labelKey: 'admin_games_hub',
          perm: 'learning.manage',
          descKey: 'admin_games_hub_d',
          label: t('مركز الألعاب', 'Games hub'),
          desc: t('القوالب والمواد والأسئلة والمراجعة والمستويات والتحليلات', 'Templates, subjects, questions, review, levels and analytics'),
          icon: Icons.sports_esports_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'admin.games_content',
          visible: isSuper,
          onTap: () => push(const GamesHubPage()),
        ),
        // educational games editor (Learning Hub v2 §3, D-1589); super admin only, kill switch admin.games
        AdminService(
          labelKey: 'admin_games',
          perm: 'learning.manage',
          descKey: 'admin_games_d',
          label: t('الألعاب التعليمية', 'Educational games'),
          desc: t('محتوى الألعاب وترتيبها ونشرها، مع معاينة مباشرة', 'The games\' content, order and publishing, with a live preview'),
          icon: Icons.extension_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'admin.games',
          visible: isSuper,
          onTap: () => push(const GamesAdminPage()),
        ),
        // self-learning lessons and review questions (Learning Hub v2 §5, D-1607); super admin only
        AdminService(
          labelKey: 'admin_self_learning',
          perm: 'learning.manage',
          descKey: 'admin_self_learning_d',
          icon: Icons.auto_stories_rounded,
          colors: AdminPalette.teal,
          featureKey: 'admin.self_learning',
          visible: isSuper,
          onTap: () => push(const SlAdminPage()),
        ),
      ],
    ),

    // ── Support & security ────────────────────────────────────────────────
    AdminServiceGroup(
      id: 'support',
      titleKey: 'admin_group_support',
      subtitleKey: 'svc_group_support_sub',
      icon: Icons.support_agent_rounded,
      colors: AdminPalette.indigo,
      services: [
        AdminService(
          labelKey: 'help_center',
          descKey: 'svc_help_center_d',
          icon: Icons.support_agent_rounded,
          colors: AdminPalette.blue,
          badge: complaints,
          onTap: () async {
            final provider = context.read<ComplaintProvider>();
            // .value, NOT create: `create` would DISPOSE the shared provider
            // as soon as the complaints screen is popped.
            await push(
              ChangeNotifierProvider<ComplaintProvider>.value(
                value: provider,
                child: const AdminTicketsPage(),
              ),
            );
            provider
                .refreshCount(); // read / replied / status changed → recount
          },
        ),
        AdminService(
          labelKey: 'ad6_sessions',
          perm: 'devices.manage',
          descKey: 'svc_sessions_d',
          icon: Icons.devices_rounded,
          colors: AdminPalette.blue,
          onTap: () => push(const AdminSessionsPage()),
        ),
        AdminService(
          labelKey: 'admin_devices',
          perm: 'devices.manage',
          descKey: 'svc_devices_d',
          icon: Icons.devices_other_rounded,
          colors: AdminPalette.slate,
          onTap: () => push(const AdminDevicesPage()),
        ),
        AdminService(
          labelKey: 'auth_settings_title',
          perm: 'settings.manage',
          descKey: 'svc_auth_d',
          icon: Icons.verified_user_rounded,
          colors: AdminPalette.indigo,
          onTap: () => push(const AdminAuthSettingsPage()),
        ),
        AdminService(
          labelKey: 'admin_username_stats',
          perm: 'users.manage',
          descKey: 'admin_username_stats_d',
          label: t('أسماء المستخدمين', 'Usernames'),
          desc: t('هل يستخدم الناس اسم المستخدم: من أكّده أو غيّره، وطرق تسجيل الدخول',
              'Is the @username used: who kept or changed it, and how people sign in'),
          icon: Icons.alternate_email_rounded,
          colors: AdminPalette.teal,
          featureKey: kUsernameStatsFeatureKey,
          onTap: () => push(const AdminUsernameStatsPage()),
        ),
        AdminService(
          labelKey: 'mfa',
          descKey: 'mfa',
          label: mfaEntryLabel(),
          desc: t('تطبيق مصادقة يحمي حسابك مع كلمة المرور', 'An authenticator app protects your account on top of the password'),
          icon: Icons.phonelink_lock_rounded,
          colors: AdminPalette.violet,
          onTap: () => push(const AdminMfaPage()),
        ),
        AdminService(
          labelKey: 'required_documents_title',
          perm: 'accounts.approve',
          descKey: 'svc_documents_d',
          icon: Icons.folder_shared_rounded,
          colors: AdminPalette.teal,
          onTap: () => push(const AdminRequiredDocumentsPage()),
        ),
      ],
    ),

    // ── App configuration ─────────────────────────────────────────────────
    AdminServiceGroup(
      id: 'config',
      titleKey: 'admin_group_config',
      subtitleKey: 'svc_group_config_sub',
      icon: Icons.tune_rounded,
      colors: AdminPalette.violet,
      services: [
        AdminService(
          labelKey: 'theme',
          perm: 'settings.manage',
          descKey: 'svc_theme_d',
          icon: Icons.palette_rounded,
          colors: AdminPalette.violet,
          onTap: () => push(const AdminThemePage()),
        ),
        AdminService(
          labelKey: 'svc_platform_settings',
          perm: 'settings.manage',
          descKey: 'svc_platform_settings_d',
          icon: Icons.settings_suggest_rounded,
          colors: AdminPalette.indigo,
          onTap: () => push(const AdminPlatformSettingsPage()),
        ),
        AdminService(
          labelKey: 'admin_live_settings',
          perm: 'settings.manage',
          descKey: 'admin_live_settings_d',
          label: liveSettingsTitle(),
          desc: t('الترميز، ضعف الشبكة، جودة الكاميرات والشاشة، ومكان التسجيل — لكل الأجهزة دون تحديث',
              'Codec, weak networks, camera and screen quality, and where classes are recorded — no app update'),
          icon: Icons.speed_rounded,
          colors: AdminPalette.rose,
          visible: isSuper,
          featureKey: kLiveSettingsFeatureKey,
          onTap: () => push(const LiveSettingsPage()),
        ),
        AdminService(
          labelKey: 'admin_landing',
          perm: 'landing.manage',
          descKey: 'admin_landing_d',
          label: landingTitle(),
          desc: t('حد الطلبات على أرقام الصفحة الرئيسية، واختيار آراء الطلاب الحقيقية التي تظهر للزوار',
              'The request limit on the landing page numbers, and which real student reviews visitors see'),
          icon: Icons.web_rounded,
          colors: AdminPalette.blue,
          visible: isSuper,
          featureKey: kLandingAdminFeatureKey,
          onTap: () => push(const AdminLandingPage()),
        ),
        AdminService(
          labelKey: 'admin_recommendations',
          perm: 'courses.manage',
          descKey: 'admin_recommendations_d',
          label: t('التوصيات', 'Recommendations'),
          desc: t('ما يُقترح على الطلاب: الأرقام حسب السبب، وأوزان المحرّك', 'What students are suggested: numbers per reason and the engine’s weights'),
          icon: Icons.auto_awesome_rounded,
          colors: AdminPalette.violet,
          visible: isSuper,
          featureKey: kRecsAdminKey,
          onTap: () => push(const AdminRecommendationsPage()),
        ),
        AdminService(
          labelKey: 'features',
          perm: 'features.manage',
          descKey: 'svc_features_d',
          icon: Icons.dashboard_customize_rounded,
          colors: AdminPalette.blue,
          onTap: () => push(const AdminFeaturesPage()),
        ),
        AdminService(
          labelKey: 'dl_admin_title',
          perm: 'data.manage',
          descKey: 'dl_admin_sub',
          icon: Icons.science_rounded,
          colors: AdminPalette.teal,
          featureKey: 'data_lab.admin',
          onTap: () => push(const AdminDataLabPage()),
        ),
        // Export Studio (D-130): the export log, scheduled exports and shared links; each section has its own key
        AdminService(
          labelKey: 'exs_center_title',
          perm: 'data.manage',
          descKey: 'exs_center_admin',
          desc: t('سجل التصدير، التصدير المجدول، والروابط المشتركة', 'The export log, scheduled exports and shared links'),
          icon: Icons.ios_share_rounded,
          colors: AdminPalette.teal,
          // the super admin keeps the tabbed page (its own design); an admin has everything on one
          onTap: () => isSuper ? Navigator.pushNamed(context, '/exports', arguments: true) : push(const AdminExportsPage()),
        ),
        AdminService(
          labelKey: 'svc_app_assistant',
          perm: 'ai.manage',
          descKey: 'svc_app_assistant_d',
          label: t('لوحة المساعد الذكي', 'AI assistant console'),
          desc: t('إعدادات النموذج والوكلاء، التحليلات، تجربة الأسئلة مع مسارها، ومستندات التطبيق',
              'Model and agent settings, analytics, a playground with every step traced, and the app documents'),
          icon: Icons.auto_awesome_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'rag.admin',
          onTap: () => push(const RagAdminConsole()),
        ),
        // the model hub (D-152): the models behind the assistant, the exam grader and the paper scanner
        AdminService(
          labelKey: 'svc_ai_models',
          perm: 'ai.manage',
          descKey: 'svc_ai_models_d',
          label: t('نماذج الذكاء الاصطناعي', 'AI Models'),
          desc: t('تنزيل النماذج واختبارها وتفعيلها والرجوع عنها، النموذج الاحتياطي، حدود الموارد، وسجل التغييرات',
              'Download, test, activate and roll back models; fallbacks, resource limits and the change log'),
          icon: Icons.memory_rounded,
          colors: AdminPalette.violet,
          featureKey: 'models.admin',
          visible: isSuper,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              settings: const RouteSettings(name: AiModelsPage.routeName), builder: (_) => const AiModelsPage())),
        ),
        // The Exam Hub (D-350): every exam, its correction and its results in one place
        AdminService(
          labelKey: 'svc_exam_hub',
          perm: 'exams.policy',
          descKey: 'svc_exam_hub_d',
          label: t('الاختبارات', 'Exams'),
          desc: t('إنشاء الاختبارات وتصحيحها ونتائجها من مكان واحد', 'Create exams, correct them and publish results in one place'),
          icon: Icons.fact_check_rounded,
          colors: AdminPalette.indigo,
          featureKey: 'exam.hub',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => deferredExamHub())),
        ),
        // the platform's exam policy and every exam switch (D-1130): ONE place for how exams work
        AdminService(
          labelKey: 'svc_exam_policy',
          perm: 'exams.policy',
          descKey: 'svc_exam_policy_d',
          label: t('إعدادات الاختبارات', 'Exam settings'),
          desc: t('ما يبدأ به كل اختبار جديد، حدود المنصة، وطرق الإنشاء والتصحيح', 'What every new exam starts with, the platform limits, and the ways to create and grade'),
          icon: Icons.tune_rounded,
          colors: AdminPalette.indigo,
          visible: isSuper,
          onTap: () => push(const AdminExamPolicyPage()),
        ),
        // paper exams (D-155): the global library of bubble-sheet types, learned sheets, approvals
        AdminService(
          labelKey: 'svc_omr_templates',
          perm: 'exams.policy',
          descKey: 'svc_omr_templates_d',
          label: t('أنواع أوراق التظليل', 'Bubble sheet types'),
          desc: t('مكتبة أوراق التظليل وإصداراتها، تعليم المنصة ورقة جديدة، واعتماد أوراق المعلمين',
              'The bubble sheet library and its versions, teaching the platform a new sheet, approving the sheets teachers send'),
          icon: Icons.grid_on_rounded,
          colors: AdminPalette.teal,
          featureKey: 'exam.omr',
          visible: isSuper,
          onTap: () => openOmrTemplateLibrary(context),
        ),
        // grades (D-244): whether parents see their child's grades — always / when published / never
        AdminService(
          labelKey: 'svc_parent_grades',
          perm: 'exams.policy',
          descKey: 'svc_parent_grades_d',
          label: t('رؤية أولياء الأمور للدرجات', 'What parents see of grades'),
          desc: t('القاعدة الافتراضية للمنصة: دائماً، عند النشر، أو أبداً', 'The platform default: always, when published, or never'),
          icon: Icons.family_restroom_rounded,
          colors: AdminPalette.teal,
          featureKey: kParentVisibilityKey,
          visible: isSuper,
          onTap: () => openParentGradeVisibility(context),
        ),
        // the grading-corrections store (it was reachable only from inside Platform settings)
        AdminService(
          labelKey: 'admin_feedback_settings',
          perm: 'settings.manage',
          descKey: 'admin_feedback_settings_d',
          label: t('بيانات تصحيح الامتحانات', 'Grading feedback store'),
          desc: t('جمع تصحيحات المعلمين لتحسين التصحيح الآلي: التفعيل، الافتراضي للمؤسسات، مدة الاحتفاظ، والتصدير',
              'Collect teachers’ corrections to improve automatic grading: on/off, organization default, retention and export'),
          icon: Icons.rate_review_rounded,
          colors: AdminPalette.rose,
          visible: isSuper,
          onTap: () => push(const AdminFeedbackSettingsPage()),
        ),
        AdminService(
          labelKey: 'admin_flags_title',
          perm: 'features.manage',
          descKey: 'svc_flags_d',
          label: t('علامات المراجعة والقراءة للطلاب', 'Student review & read flags'),
          icon: Icons.flag_rounded,
          colors: AdminPalette.rose,
          onTap: () => push(const AdminFlagsSettingsPage()),
        ),
        // app versions (D-144, ONE screen since D-309): per platform the latest / minimum version, the update message
        // with a live preview and the link; "Build a version" (Codemagic / runner) is its primary action
        AdminService(
          labelKey: 'svc_app_releases',
          perm: 'releases.manage',
          descKey: 'svc_app_releases_d',
          label: t('إصدارات التطبيق', 'App versions'),
          desc: t('أحدث إصدار وأقل إصدار مسموح لكل منصة، ورسالة التحديث مع معاينتها، وبناء إصدار جديد',
              'Each platform’s latest and minimum version, the update message with its preview, and new builds'),
          icon: Icons.rocket_launch_rounded,
          colors: AdminPalette.indigo,
          onTap: () => push(const AdminAppVersionsPage()),
        ),
        AdminService(
          labelKey: 'terms_and_conditions',
          perm: 'content.manage',
          descKey: 'svc_terms_d',
          label: t('من نحن والشروط', 'About & terms'),
          icon: Icons.gavel_rounded,
          colors: AdminPalette.slate,
          onTap: () => push(const AdminContentPage()),
        ),
      ],
    ),
  ];
}

// ── phone: settings-row version of a service (the description doubles as search text) ──
Widget adminServiceTile(AdminService s) => AppSettingsTile(
      icon: s.icon,
      color: s.colors.last,
      label: s.labelText,
      subtitle: s.descText,
      badge: s.badge,
      featureKey: s.featureKey,
      onTap: () => _openService(s),
    );

/// Opens a service and remembers it for the Overview's "Recently opened" (and the search palette's Recent).
void _openService(AdminService s) {
  AdminRecents.instance.record(s.labelKey);
  s.onTap();
}


// ── wide shells: hub page (one sidebar tab = one group) ──────────────────────
/// No hero (the shell's top bar already names the tab): a search field that filters the group's services by label
/// and description, then a grid of tiles that fills the width up to [maxWidth].
class AdminServicesHub extends StatefulWidget {
  const AdminServicesHub({super.key, required this.groupId, this.onRefresh});

  final String groupId;

  /// Reloads the counts on the cards (the dashboard's badge refresh); null = no pull-to-refresh.
  final Future<void> Function()? onRefresh;

  static const double maxWidth = 1440;

  /// 1 column on a narrow window, then 2 → 3 → 4 → 5.
  static int columnsFor(double width) => width >= 1320 ? 5 : (width >= 960 ? 4 : (width >= 700 ? 3 : (width >= 440 ? 2 : 1)));

  /// The services of [items] whose label or description contains every word of [q].
  static List<AdminService> filter(List<AdminService> items, String q) {
    final words = q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return items;
    return [
      for (final s in items)
        if (words.every('${s.labelText} ${s.descText}'.toLowerCase().contains)) s,
    ];
  }

  @override
  State<AdminServicesHub> createState() => _AdminServicesHubState();
}

class _AdminServicesHubState extends State<AdminServicesHub> {
  AdmHubData? _data;

  @override
  void initState() {
    super.initState();
    if (widget.groupId != 'approvals') _load();
  }

  Future<void> _load() async {
    final d = await AdmHubData.fetch(widget.groupId);
    if (mounted && d != null) setState(() => _data = d);
  }

  Future<void> _refresh() => Future.wait([_load(), ?widget.onRefresh?.call()]);

  @override
  Widget build(BuildContext context) {
    AdminPalette.attach(context);
    context.watch<LangProvider>(); // re-translate when the language changes
    final groups = adminServiceGroups(context);
    final group = groups.firstWhere((g) => g.id == widget.groupId);
    bool on(AdminService s) => s.featureKey == null || !AppConfig.disableList.contains(s.featureKey);
    final own = [for (final s in group.visibleServices) if (on(s)) s];
    final everywhere = {for (final g in groups) for (final s in g.visibleServices) if (on(s)) s.labelKey: s, 'students': _students(context)};
    final first = [for (final k in admHubOrder[group.id] ?? const <String>[]) ?everywhere[k]];
    final all = [...first, for (final s in own) if (!first.any((f) => f.labelKey == s.labelKey)) s];
    // the design's tab is the inbox itself; the queues' own pages stand under it
    if (group.id == 'approvals') {
      return AdminApprovalsInboxPage(
        tab: true,
        onRefresh: widget.onRefresh,
        services: [for (final s in all) if (s.labelKey != 'a1_inbox') s],
      );
    }
    final waiting = own.fold<int>(0, (a, s) => a + (s.badge ?? 0));
    final copy = adminHubCopy(group.id, waiting);
    final open = adminHubPrimary(context, group.id);
    final d = _data;
    final stats = d?.stats() ?? const <AppHeroStat>[];
    final panels = [
      for (final e in (d?.panels ?? const <String, List<AdmHubItem>>{}).entries)
        if (admHubPanels[e.key] case final spec? when e.value.isNotEmpty)
          AdmHubPanel(
            spec: spec,
            items: e.value,
            onOpen: everywhere[spec.service] == null ? null : () => admOpenService(everywhere[spec.service]!),
          ),
    ];
    return SupPage(
      role: admRole(context),
      showBack: false,
      title: group.titleKey.tr,
      kicker: group.titleKey.tr,
      headline: copy.$1,
      line: (d == null ? null : admHubLine(group.id, d)) ?? copy.$2 ?? group.subtitleKey.tr,
      onRefresh: _refresh,
      ride: true,
      actions: [?open],
      stats: stats.isNotEmpty
          ? stats
          : [
              if (waiting > 0) ...[
                AppHeroStat(value: appNumber(waiting), label: 'a1_waiting_decision'.tr),
                AppHeroStat(value: appNumber(all.length), label: 'a1_services'.tr),
              ],
            ],
      body: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: SupPage.bodyPadding(context),
        children: [
          AdmServiceGrid(
            title: 'a1_hub_services'.tr.replaceAll('{x}', group.titleKey.tr),
            services: all,
            searchHint: 'ad6_search_in'.tr.replaceAll('{x}', group.titleKey.tr),
          ),
          if (panels.isNotEmpty) ...[
            const SizedBox(height: AdmSplit.gap),
            LayoutBuilder(
              builder: (context, box) => panels.length < 2
                  ? panels.first
                  : box.maxWidth < AppWidth.strip * 1.5
                      ? Column(children: [panels[0], const SizedBox(height: AdmSplit.gap), panels[1]])
                      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Expanded(child: panels[0]),
                          const SizedBox(width: AdmSplit.gap),
                          Expanded(child: panels[1]),
                        ]),
            ),
          ],
        ],
      ),
    );
  }

  /// The students table is a tab of its own in the shell; the people hub also opens it (the design's eighth tile).
  AdminService _students(BuildContext context) => AdminService(
        labelKey: 'students',
        label: 'ad6_students'.tr,
        descKey: 'ad6_svc_students_d',
        icon: Icons.people_outline_rounded,
        colors: AdminPalette.blue,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminUsersPage(role: 'student'))),
      );
}

/// The hub's headline and line (the reference's AdmPeople / AdmApprovals / AdmContent / AdmSupport heroes).
(String, String?) adminHubCopy(String groupId, int waiting) => switch (groupId) {
      'people' => ('a1_hub_people_head'.tr, null),
      'approvals' => (
          waiting > 0
              ? countText(waiting,
                  ar1: 'طلب واحد ينتظر قرارك',
                  ar2: 'طلبان ينتظران قرارك',
                  arFew: '{n} طلبات تنتظر قرارك',
                  arMany: '{n} طلب ينتظر قرارك',
                  en1: 'One request waits for your decision',
                  en: '{n} requests wait for your decision')
              : 'a1_home_clear'.tr,
          'a1_hub_approvals_line'.tr
        ),
      'learning' => ('a1_hub_learning_head'.tr, 'a1_hub_learning_line'.tr),
      'support' => ('a1_hub_support_head'.tr, null),
      'finance' => ('a1_hub_finance_head'.tr, null),
      'config' => ('a1_hub_config_head'.tr, null),
      _ => ('a1_hub_people_head'.tr, null),
    };

/// The hub's one hero button: a new message on People, the inbox on Requests and approvals.
Widget? adminHubPrimary(BuildContext context, String groupId) {
  Future<void> push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
  return switch (groupId) {
    'people' => SupHeroButton(hot: true, label: 'a1_new_message'.tr, icon: Icons.send_rounded, onTap: () => push(const AdminSendMessagePage())),
    'approvals' => SupHeroButton(hot: true, label: 'a1_open_inbox'.tr, icon: Icons.inbox_rounded, onTap: () => push(const AdminApprovalsInboxPage())),
    _ => null,
  };
}

/// One service tile: a brand-tint icon square, the name, up to two lines of description, and the count (or a
/// chevron). The whole tile is the target (≥ 48 px, focusable, Enter / Space).
class ServiceCard extends StatelessWidget {
  const ServiceCard(this.service, {super.key});

  final AdminService service;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final count = service.badge ?? 0;

    Widget card = Semantics(
      button: true,
      container: true,
      label: '${service.labelText}. ${service.descText}',
      excludeSemantics: true,
      onTap: () => _openService(service),
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.divider, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openService(service),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary + AppSpace.md),
            child: Padding(
              padding: AppSpace.card,
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: AppTouch.min - AppSpace.xs,
                  height: AppTouch.min - AppSpace.xs,
                  decoration: BoxDecoration(color: c.primaryFill.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.chip)),
                  child: Icon(service.icon, size: AppIconSize.lg, color: c.primary),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(service.labelText, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context)),
                    const SizedBox(height: AppSpace.xxs),
                    Text(service.descText, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
                AppSpace.gapSm,
                if (count > 0)
                  AppCountBadge(count: count)
                else
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.xs),
                    child: Icon(Icons.arrow_forward_ios_rounded, size: AppIconSize.xs, color: c.textLight),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );

    if (service.featureKey != null) {
      card = ParentComponent(featureKey: service.featureKey!, child: card);
    }
    return card;
  }
}

/// One queue's count inside the `admin.approvals` tab (an item key of [AttentionTabs]), D-2010.
int _approvalsItem(String key) =>
    AttentionService.instance.items(AttentionTabs.adminApprovals).where((i) => i.key == key).fold(0, (n, i) => n + i.count);
