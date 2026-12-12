// lib/features/admin/admin_home_body.dart — the admin's and the super admin's home, presentational (plain values,
// no network). The page (admin_overview_page.dart) feeds it ONE payload (AdminHomeData) and the callbacks.
//
// Redesign A1 (the reference's AdmHome overview and SupHome home):
//   hero        the role's gradient band: the greeting as the gold kicker, ONE headline (how many decisions wait),
//               today's date, the search pill (the command palette), "Activity and health" as a glass panel (beside
//               the text on desktop, under the search on phones) and four glass figures with their change line.
//               The super admin's hero carries "View as user" and "Income breakdown".
//   banner      a platform warning the server sends without a count (SMS codes off …) with its Details link
//   body        "What waits for your decision now" (alerts[] + pending transfers / payouts / subscriptions / org
//               approvals / my to-dos, a count the alerts already carry drawn ONCE; one column with Review buttons,
//               two columns for the super admin on desktop) · shortcuts · sign-ups vs enrollments (7 / 14 / 30 days,
//               view state only) · the donuts · organizations · the AI assistant (Track E.7) · recently opened.
// A block the server does not send (older server) is left out; nothing crashes. Colours: context.colors only.
// Motion: M10 on the hero figures, M9 on the buttons, M13 in the chart tabs; nothing loops.
// Layout test: test/ui/admin_home_layout_test.dart.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart' show countText, daysText;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart';
import 'package:flutter_education_app/design/home_kit.dart';

import 'package:flutter_education_app/design/master_detail/entity_specs.dart' show mdAgo;
import 'adm_kit.dart';
import 'admin_common.dart' show t;
import 'admin_global_search.dart';
import 'admin_home_data.dart';
import 'admin_recents.dart';
import 'admin_services_hub.dart' show AdminService, AdminServiceGroup, adminServiceGroups;
import 'sup/sup_home_body.dart';
import 'sup/sup_parts_g.dart' show AdmNoticeBanner;
import 'sup/sup_kit.dart' show SupHeroButton;
import '../auth/auth_provider.dart' show MyAuthProvider;

/// What the home can open. Every callback is optional (null in tests and previews).
class AdminHomeActions {
  const AdminHomeActions({
    this.openStudents,
    this.openCourses,
    this.openTeachers,
    this.openTransfers,
    this.openPayouts,
    this.openSubscriptions,
    this.openOrganizations,
    this.openDataLab,
    this.openAssistant,
    this.openFeatures,
    this.openIncome,
    this.openJobs,
    this.openAlert,
    this.openViewAs,
    this.openAnalytics,
    this.addStudent,
    this.sendMessage,
    this.exportData,
    this.addCourse,
    this.openLedger,
    this.inviteAdmin,
    this.buildRelease,
    this.openInbox,
  });

  final VoidCallback? openStudents, openCourses, openTeachers;
  final VoidCallback? openTransfers, openPayouts, openSubscriptions, openOrganizations;
  final VoidCallback? openDataLab, openAssistant, openFeatures, openIncome, openJobs;
  final void Function(AdminAlert alert)? openAlert;

  /// The super admin's hero buttons and the analytics link.
  final VoidCallback? openViewAs, openAnalytics;

  /// The shortcuts card.
  final VoidCallback? addStudent, sendMessage, exportData, addCourse;

  /// The super admin's home: the full ledger (Income card) and the quick commands.
  final VoidCallback? openLedger, inviteAdmin, buildRelease;

  /// The admin's "All requests" link on the queue card (the approvals inbox).
  final VoidCallback? openInbox;
}

/// Translation key of an alert's title (`alerts[].key`); an unknown key reads as itself.
String adminAlertTitleKey(String key) => switch (key) {
      'jobs_failed_24h' => 'admin_alert_jobs_failed_24h',
      'payouts_overdue' => 'admin_alert_payouts_overdue',
      'teacher_documents_pending' => 'admin_alert_teacher_documents_pending',
      'transfers_pending' => 'admin_pending_transfers',
      'orgs_pending_approval' => 'admin_home_org_approvals',
      'otp_provider_unconfigured' => 'admin_alert_otp_provider_unconfigured',
      'ads_pending' => 'w3_alert_ads',
      'store_refunds_pending' => 'w3_alert_refunds',
      'release_ready' => 'w3_alert_release',
      _ => key,
    };

IconData adminAlertIcon(String key) => switch (key) {
      'jobs_failed_24h' => Icons.error_outline_rounded,
      'payouts_overdue' => Icons.schedule_rounded,
      'teacher_documents_pending' => Icons.fact_check_outlined,
      'transfers_pending' => Icons.pending_actions_rounded,
      'orgs_pending_approval' => Icons.domain_verification_rounded,
      'otp_provider_unconfigured' => Icons.sms_failed_outlined,
      'ads_pending' => Icons.campaign_outlined,
      'store_refunds_pending' => Icons.shopping_bag_outlined,
      'release_ready' => Icons.rocket_launch_outlined,
      _ when key.startsWith('rag.') => Icons.smart_toy_outlined,
      _ => Icons.notification_important_outlined,
    };

/// Translation key of a background job kind (`alerts[].by_kind`).
String adminJobKindKey(String kind) => switch (kind) {
      'schedule_run' => 'admin_job_schedule_run',
      'registration' => 'admin_job_registration',
      'recording' => 'admin_job_recording',
      'outbox' => 'admin_job_outbox',
      _ => kind,
    };

/// The one-line hint under an alert card (null when there is nothing to add).
String? adminAlertHint(AdminAlert a) {
  if (a.hint != null) return a.hint;
  if (a.key == 'otp_provider_unconfigured') return 'admin_alert_otp_hint'.tr;
  if (a.key == 'payouts_overdue' && a.days != null) {
    return 'admin_alert_older_than_days'.tr.replaceAll('{n}', appNumber(a.days!));
  }
  if (a.key == 'jobs_failed_24h' && a.byKind.isNotEmpty) {
    final parts = a.byKind.entries.where((e) => e.value > 0).map((e) => '${adminJobKindKey(e.key).tr} ${appNumber(e.value)}');
    return parts.join(' · ');
  }
  if (a.key == 'release_ready' && a.version != null) {
    return 'w3_alert_release_hint'.tr.replaceAll('{v}', a.version!).replaceAll('{p}', switch (a.platform) {
      'android' => AppConfig.lang == 'ar' ? 'أندرويد' : 'Android',
      'ios' => AppConfig.lang == 'ar' ? 'آيفون' : 'iPhone',
      final p? => p,
      null => '',
    }).trim();
  }
  // since when the oldest one waits, and the money it is about
  final parts = [
    if (a.oldestAt != null) 'w3_alert_oldest'.tr.replaceAll('{ago}', mdAgo(a.oldestAt)),
    if ((a.amount ?? 0) > 0 && a.currency != null) supMoney(a.amount!, a.currency),
  ];
  return parts.isEmpty ? null : parts.join(AppConfig.lang == 'ar' ? '، ' : ', ');
}

class AdminHomeBody extends StatelessWidget {
  const AdminHomeBody({
    super.key,
    required this.data,
    required this.name,
    this.pendingPayouts = 0,
    this.actions = const AdminHomeActions(),
    this.notice,
    this.todoTabKey = AttentionTabs.adminSupport,
    this.assistant,
    this.search,
    this.updatedAt,
  });

  final AdminHomeData data;
  final String name;

  /// The shell's live pending-payouts number (not in the overview payload).
  final int pendingPayouts;
  final AdminHomeActions actions;

  /// A line above the numbers, e.g. "showing the last numbers, refresh failed".
  final String? notice;
  final String todoTabKey;

  /// The RAG monitoring summary (null: an older server, a failed call, or the assistant switched off → no card).
  final AdminAssistantHealth? assistant;

  /// The search pill on the hero; default: [AdminSearchLauncher] in its glass look (opens the global search).
  final Widget? search;

  /// When the overview was loaded: "Updated a minute ago" on the hero.
  final DateTime? updatedAt;

  static final _maxWidth = AppWidth.wide.max;

  /// A platform warning the server sends without a count: drawn as the banner under the hero, not as a queue row.
  static bool isBannerAlert(AdminAlert a) => a.key == 'otp_provider_unconfigured';

  @override
  Widget build(BuildContext context) {
    final role = admRole(context);
    final sup = role == AppRoleAccent.superAdmin;
    // the super admin's home is its own layout (the reference's SupHome); the admin keeps this one
    if (sup) {
      return SupHomeBody(
        data: data,
        name: name,
        pendingPayouts: pendingPayouts,
        actions: actions,
        notice: notice,
        todoTabKey: todoTabKey,
        assistant: assistant,
        updatedAt: updatedAt,
      );
    }
    return AppAreaScope.role(
      role: role,
      budget: false,
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= Breakpoints.desktop;
        final g = AppSpace.gutter(box.maxWidth);
        final showAi = assistant != null && !AppConfig.disableList.contains('rag.assistant');
        final banners = <Widget>[
          if (notice != null) AppBanner(icon: Icons.cloud_off_rounded, text: notice!, color: context.colors.warning),
          // the reference's `.ad-banner` (AdmHome): the warn tint with its edge, the sentence, "Details" at the end
          for (final a in data.alerts.where(isBannerAlert))
            AdmNoticeBanner(
              icon: Icons.warning_amber_rounded,
              text: sup ? 'a1_otp_off_sup'.tr : 'a1_otp_off'.tr,
              tone: context.colors.kit.warn,
              link: actions.openAlert == null ? null : (sup ? 'a1_set_provider'.tr : 'a1_details'.tr),
              onTap: actions.openAlert == null ? null : () => actions.openAlert!(a),
            ),
        ];
        final hero = _HomeHero(
          name: name,
          data: data,
          pendingPayouts: pendingPayouts,
          actions: actions,
          superAdmin: sup,
          updatedAt: updatedAt,
          search: search ?? const AdminSearchLauncher(glass: true),
          banners: banners,
        );
        final needs = _NeedsYou(
          data: data,
          pendingPayouts: pendingPayouts,
          actions: actions,
          todoTabKey: todoTabKey,
          columns: sup && wide ? 2 : 1,
        );
        final shortcuts = _Shortcuts.has(actions) ? _Shortcuts(actions: actions) : null;
        final ai = showAi
            ? AdminAssistantCard(health: assistant!, onOpen: AppConfig.disableList.contains('rag.admin') ? null : actions.openAssistant)
            : null;
        // the reference's admin home draws no money and no organizations: those live in Analytics and the hubs
        final chart = data.hasSeries ? _ActivityChart(data: data, onAnalytics: actions.openAnalytics) : null;

        Widget column(List<Widget?> l) {
          final shown = l.whereType<Widget>().toList();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < shown.length; i++) ...[if (i > 0) AppSpace.gapLg, shown[i]],
          ]);
        }

        final Widget body = wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: column([needs, chart])),
                AppSpace.gapLg,
                Expanded(child: column([shortcuts, const _Recents(), ai])),
              ])
            : column([needs, chart, shortcuts, const _Recents(), ai]);

        return Material(
          type: MaterialType.transparency,
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              AppHeroOverlap(
                hero: hero,
                body: Padding(
                  padding: EdgeInsets.fromLTRB(g, 0, g, AppSpace.xl),
                  child: Center(
                    child: ConstrainedBox(constraints: BoxConstraints(maxWidth: _maxWidth), child: body),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 1. Hero
// ─────────────────────────────────────────────────────────────────────────────

/// The queues the overview does not count: teacher packages and reported questions, a row each. Only these two open by
/// the server's `target`; the rest of the approvals tab is already in the inbox badge.
List<AttentionItem> adminHubQueues() => [
      for (final tab in const [AttentionTabs.adminApprovals, AttentionTabs.adminLearning])
        for (final i in AttentionService.instance.items(tab))
          if (i.count > 0 && attentionTargetLink(i) != null) i,
    ];

int adminHubWaiting() => adminHubQueues().fold(0, (n, i) => n + i.count);

IconData adminHubQueueIcon(AttentionItem i) => i.key == AttentionTabs.packageQueueItem ? Icons.inventory_2_outlined : Icons.visibility_off_outlined;

/// The headline: how many decisions wait (the super admin's says the platform is running first).
String adminHomeHeadline(int waiting, {required bool superAdmin}) {
  if (waiting <= 0) return superAdmin ? 'a1_home_clear_sup'.tr : 'a1_home_clear'.tr;
  return superAdmin
      ? countText(waiting,
          ar1: 'المنصة تعمل بكفاءة، وأمر واحد ينتظر قرارك',
          ar2: 'المنصة تعمل بكفاءة، وأمران ينتظران قرارك',
          arFew: 'المنصة تعمل بكفاءة، و{n} أمور تنتظر قرارك',
          arMany: 'المنصة تعمل بكفاءة، و{n} أمرًا ينتظر قرارك',
          en1: 'The platform is running well, and one thing waits for you',
          en: 'The platform is running well, and {n} things wait for you')
      : countText(waiting,
          ar1: 'لديك طلب واحد ينتظر قرارك',
          ar2: 'لديك طلبان ينتظران قرارك',
          arFew: 'لديك {n} طلبات تنتظر قرارك',
          arMany: 'لديك {n} طلبًا ينتظر قرارك',
          en1: 'One request waits for your decision',
          en: '{n} requests wait for your decision');
}

/// The home's one hero: greeting kicker, the headline, the date, the search pill, "Activity and health" and four
/// glass figures; the super admin's two hero buttons.
class _HomeHero extends StatelessWidget {
  const _HomeHero({
    required this.name,
    required this.data,
    required this.pendingPayouts,
    required this.actions,
    required this.superAdmin,
    required this.search,
    this.updatedAt,
    this.banners = const [],
  });

  final String name;
  final AdminHomeData data;
  final int pendingPayouts;
  final AdminHomeActions actions;
  final bool superAdmin;
  final Widget search;
  final DateTime? updatedAt;

  /// The platform warnings (SMS codes off …), on the hero's foot as in the reference.
  final List<Widget> banners;

  List<AppHeroStat> _stats() {
    final spark = data.hasSeries;
    final main = data.mainCurrency;
    String? pct(double? d) => d == null || d == 0 ? null : appDigits('${d > 0 ? '+' : ''}${appPercent(d.round())}');
    final revenue = spark && main != null
        ? AppHeroStat(
            value: supMoney(data.revenue30ByCurrency[main] ?? 0, main),
            label: 'admin_home_revenue_30d'.tr,
            delta: pct(data.revenueDelta),
            onTap: actions.openIncome,
          )
        : null;
    final students = AppHeroStat(
      value: appNumber(superAdmin ? data.users : data.students),
      label: superAdmin ? 'a1_all_users'.tr : 'admin_students'.tr,
      delta: spark && data.signups30 > 0
          ? (superAdmin ? '+${appNumber(data.signups30)}' : appDigits('a1h_signed_30'.tr.replaceAll('{n}', appNumber(data.signups30))))
          : null,
      onTap: actions.openStudents,
    );
    final docs = data.alert('teacher_documents_pending')?.count ?? 0;
    final teachers = AppHeroStat(
      value: appNumber(data.teachers),
      label: 'a1_teachers'.tr,
      delta: !superAdmin && docs > 0 ? appDigits('a1h_teachers_waiting'.tr.replaceAll('{n}', appNumber(docs))) : null,
      onTap: actions.openTeachers,
    );
    final courses = AppHeroStat(
      value: appNumber(data.courses),
      label: 'a1_courses'.tr,
      delta: !superAdmin && data.publishedCourses > 0 ? appDigits('a1h_published'.tr.replaceAll('{n}', appNumber(data.publishedCourses))) : null,
      onTap: actions.openCourses,
    );
    final subscribers = AppHeroStat(
      value: appNumber(data.activeSubscriptions),
      label: 'admin_active_subscribers'.tr,
      onTap: actions.openSubscriptions,
    );
    return superAdmin
        ? [?revenue, students, teachers, courses, if (revenue == null) subscribers]
        : [students, teachers, courses, subscribers];
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppTime.version, AttentionService.instance]),
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
        final waiting = data.queueTotal(pendingPayouts) + adminHubWaiting();
        final date = AppTime.date(DateTime.now().toUtc(), pattern: 'EEEE d MMMM');
        final at = updatedAt;
        final line = [date, if (at != null) appUpdatedText(at, DateTime.now())].join('، ');
        final health = _HealthPanel.has(data) ? _HealthPanel(data: data, actions: actions) : null;
        final buttons = <Widget>[
          if (superAdmin && actions.openViewAs != null)
            SupHeroButton(label: 'view_as_user'.tr, icon: Icons.visibility_outlined, onTap: actions.openViewAs),
          if (superAdmin && actions.openIncome != null)
            SupHeroButton(label: 'a1_income_breakdown'.tr, icon: Icons.bar_chart_rounded, onTap: actions.openIncome),
        ];
        final stats = _stats();
        final statRow = LayoutBuilder(builder: (context, box) {
          // one row on wide heroes; two per row on a phone
          final per = box.maxWidth >= Breakpoints.mobile ? stats.length : 2;
          final rows = <Widget>[];
          for (var i = 0; i < stats.length; i += per) {
            rows.add(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var j = i; j < i + per; j++) ...[
                if (j > i) AppSpace.gapXs,
                Expanded(child: j < stats.length ? stats[j] : const SizedBox.shrink()),
              ],
            ]));
          }
          return Column(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < rows.length; i++) ...[if (i > 0) AppSpace.gapXs, rows[i]],
          ]);
        });
        return AppHero(
          kicker: HomeHeader.greetingLine(name.trim()),
          title: adminHomeHeadline(waiting, superAdmin: superAdmin),
          subtitle: line,
          wipe: false,
          // the search pill sits under the headline, beside "Activity and health" on wide screens
          actions: [
            wide ? ConstrainedBox(constraints: BoxConstraints(maxWidth: AppWidth.form.max), child: search) : search,
          ],
          trailing: wide && health != null ? health : null,
          bottom: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (buttons.isNotEmpty) ...[
              Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: buttons),
              AppSpace.gapMd,
            ],
            if (!wide && health != null) ...[health, AppSpace.gapMd],
            statRow,
            // a warning on the hero sits on the card colour: its tint and its action are measured against it
            for (final b in banners) ...[
              AppSpace.gapMd,
              b is AdmNoticeBanner
                  ? b
                  : DecoratedBox(decoration: BoxDecoration(color: context.colors.cardBg, borderRadius: AppRadius.cardAll), child: b),
            ],
          ]),
        );
      },
    );
  }
}

/// The platform's pulse on the hero: live events 24 h · failed jobs 24 h · live classes 30 days · complaints 30 days.
class _HealthPanel extends StatelessWidget {
  const _HealthPanel({required this.data, required this.actions});
  final AdminHomeData data;
  final AdminHomeActions actions;

  /// Whether the overview carries anything to show here (an older server sends none of it).
  static bool has(AdminHomeData d) => d.hasRealtime || d.hasAlerts || d.hasSeries;

  @override
  Widget build(BuildContext context) {
    final failed = data.jobsFailed24h;
    return AdmHeroPanel(
      title: 'a1_activity_health'.tr,
      dot: true,
      child: AdmFigureGrid(children: [
        if (data.hasRealtime)
          AdmGlassFigure(
            value: data.eventsLast24h == null ? '—' : appNumber(data.eventsLast24h!),
            label: appDigits('a1_events_24h'.tr),
          ),
        if (data.hasAlerts)
          AdmGlassFigure(
            value: appNumber(failed),
            label: appDigits('a1_jobs_failed_24h'.tr),
            warn: failed > 0,
            onTap: failed > 0 ? actions.openJobs : null,
          ),
        if (data.hasSeries) ...[
          AdmGlassFigure(value: appNumber(data.liveSessions30), label: appDigits('a1_live_classes_30d'.tr)),
          AdmGlassFigure(value: appNumber(data.complaints30), label: appDigits('a1_complaints_30d'.tr)),
        ],
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 2. Shortcuts
// ─────────────────────────────────────────────────────────────────────────────

class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.actions});
  final AdminHomeActions actions;

  static bool has(AdminHomeActions a) =>
      a.addStudent != null || a.sendMessage != null || a.exportData != null || a.addCourse != null;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final tiles = [
      if (actions.addStudent != null)
        _ShortcutTile(icon: Icons.add_rounded, label: 'a1_add_student'.tr, onTap: actions.addStudent!, tone: kit.accent(AppAccent.sky)),
      if (actions.sendMessage != null)
        _ShortcutTile(icon: Icons.send_outlined, label: 'send_message'.tr, onTap: actions.sendMessage!, tone: kit.ok),
      if (actions.exportData != null)
        _ShortcutTile(icon: Icons.download_rounded, label: 'a1_export_data'.tr, onTap: actions.exportData!, tone: kit.warmTone),
      if (actions.addCourse != null)
        _ShortcutTile(icon: Icons.menu_book_outlined, label: 'a1_add_course'.tr, onTap: actions.addCourse!, tone: kit.accent(AppAccent.grape)),
    ];
    return AppSectionCard(
      title: 'a1_shortcuts'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < tiles.length; i += 2) ...[
          if (i > 0) AppSpace.gapSm,
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: tiles[i]),
              AppSpace.gapSm,
              Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox.shrink()),
            ]),
          ),
        ],
      ]),
    );
  }
}

/// A shortcut of the reference (`.k-qa`): a small tinted glyph box at the top start, the label under it.
class _ShortcutTile extends StatelessWidget {
  const _ShortcutTile({required this.icon, required this.label, required this.onTap, required this.tone});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final KitTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.kit.accent(AppAccent.sky).tint.withValues(alpha: .3),
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: AppDashSize.ringSm - AppSpace.xxs,
                height: AppDashSize.ringSm - AppSpace.xxs,
                decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.chip)),
                child: Icon(icon, size: AppIconSize.md, color: tone.ink),
              ),
              AppSpace.gapSm,
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
            ]),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 3. What waits for your decision
// ─────────────────────────────────────────────────────────────────────────────

class _NeedsYou extends StatelessWidget {
  const _NeedsYou({
    required this.data,
    required this.pendingPayouts,
    required this.actions,
    required this.todoTabKey,
    this.columns = 1,
  });
  final AdminHomeData data;
  final int pendingPayouts;
  final AdminHomeActions actions;
  final String todoTabKey;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    KitTone tone(AdminAlert a) => a.isDanger ? kit.live : (a.isWarning ? kit.warn : AppAreaScope.of(context).tone);
    // a kind this app does not know yet (no translation): a plain "New alert", never the raw server key
    String alertTitle(String key) {
      final k = adminAlertTitleKey(key);
      final text = k.tr;
      return text == k ? t('تنبيه جديد', 'New alert') : text;
    }

    // the quiet Review button only where the row has room for it (a one-column list on a wide screen)
    final review = columns == 1 && MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final rows = <Widget>[
      for (final a in data.alerts)
        if (!AdminHomeBody.isBannerAlert(a) && (a.count > 0 || a.isRag))
          AdmQueueRow(
            icon: adminAlertIcon(a.key),
            title: a.title ?? alertTitle(a.key),
            subtitle: adminAlertHint(a),
            count: a.isRag ? null : a.count,
            tone: tone(a),
            tag: a.isDanger ? 'a1_urgent'.tr : null,
            review: review,
            onTap: actions.openAlert == null ? null : () => actions.openAlert!(a),
          ),
      if (!data.transfersInAlerts && data.pendingTransfers > 0)
        AdmQueueRow(
          icon: Icons.receipt_long_rounded,
          title: 'admin_pending_transfers'.tr,
          count: data.pendingTransfers,
          tone: kit.accent(AppAccent.sky),
          review: review,
          onTap: actions.openTransfers,
        ),
      if (pendingPayouts > 0)
        AdmQueueRow(
          icon: Icons.account_balance_wallet_rounded,
          title: 'admin_pending_payouts'.tr,
          count: pendingPayouts,
          tone: kit.warmTone,
          review: review,
          onTap: actions.openPayouts,
        ),
      if (data.pendingSubscriptions > 0)
        AdmQueueRow(
          icon: Icons.hourglass_top_rounded,
          title: 'admin_pending_subscriptions'.tr,
          count: data.pendingSubscriptions,
          tone: kit.accent(AppAccent.grape),
          review: review,
          onTap: actions.openSubscriptions,
        ),
      if (data.hasOrganizations && !data.orgApprovalsInAlerts && data.orgPendingApproval > 0)
        AdmQueueRow(
          icon: Icons.domain_verification_rounded,
          title: 'admin_home_org_approvals'.tr,
          count: data.orgPendingApproval,
          tone: kit.ok,
          review: review,
          onTap: actions.openOrganizations,
        ),
    ];
    final svc = AttentionService.instance;
    return ListenableBuilder(
      listenable: svc,
      builder: (context, _) {
        // the personal to-do list (forms, replies, requirements …) is one more row, only while it holds something
        final todo = svc.count(todoTabKey);
        final all = [
          ...rows,
          for (final i in adminHubQueues())
            AdmQueueRow(
              icon: adminHubQueueIcon(i),
              title: AppConfig.lang == 'ar' ? i.titleAr : i.titleEn,
              count: i.count,
              tone: kit.accent(AppAccent.grape),
              review: review,
              onTap: () => openAttentionItem(context, i),
            ),
          if (todo > 0)
            AdmQueueRow(
              icon: Icons.task_alt_rounded,
              title: 'home_todo'.tr,
              subtitle: 'home_todo_hint'.tr,
              count: todo,
              tone: kit.warn,
              review: review,
              onTap: () => showAttentionItems(context, todoTabKey),
            ),
        ];
        final total = data.queueTotal(pendingPayouts) + adminHubWaiting() + todo;
        final Widget list;
        if (all.isEmpty) {
          list = AppBanner(icon: Icons.check_circle_rounded, text: 'admin_home_all_clear'.tr, color: context.colors.success);
        } else if (columns == 1) {
          list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < all.length; i++) ...[if (i > 0) AppSpace.gapSm, all[i]],
          ]);
        } else {
          list = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < all.length; i += 2) ...[
              if (i > 0) AppSpace.gapSm,
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: all[i]),
                AppSpace.gapSm,
                Expanded(child: i + 1 < all.length ? all[i + 1] : const SizedBox.shrink()),
              ]),
            ],
          ]);
        }
        return AppSectionCard(
          title: 'a1_needs_now'.tr,
          actions: [
            if (actions.openInbox != null)
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppWidth.chip),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TextButton(onPressed: actions.openInbox, child: Text('a1h_all_requests'.tr)),
                ),
              )
            else if (total > 0)
              AppCountBadge(count: total, tone: AppTone.warning),
          ],
          child: list,
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 4. Charts
// ─────────────────────────────────────────────────────────────────────────────

/// Sign-ups vs enrollments per day, in a section card with period tabs (7 / 14 / 30 days of the series the overview
/// already carries; 14 by default). The tab is view state only: no request.
class _ActivityChart extends StatefulWidget {
  const _ActivityChart({required this.data, this.onAnalytics});
  final AdminHomeData data;

  /// The super admin's "Analytics" link (null: none).
  final VoidCallback? onAnalytics;

  @override
  State<_ActivityChart> createState() => _ActivityChartState();
}

class _ActivityChartState extends State<_ActivityChart> {
  static const _windows = [7, 14, 30];
  int _index = 1;

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final days = _windows[_index];
    final recent = data.recent(days);
    final c = context.colors;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.desktop;
    final signups = recent.fold<int>(0, (s, p) => s + p.signups);
    final enrolls = recent.fold<int>(0, (s, p) => s + p.enrollments);
    // the change of the shown window against the same number of days before it (when the series reaches back)
    String? change() {
      final all = data.series;
      if (all.length < days * 2) return null;
      int sum(Iterable<AdminDayPoint> l) => l.fold(0, (s, p) => s + p.signups + p.enrollments);
      final before = sum(all.sublist(all.length - days * 2, all.length - days));
      if (before <= 0) return null;
      final v = ((sum(recent) - before) / before * 100).round();
      return v == 0 ? null : '\u2066${v > 0 ? '+' : '−'}${v.abs()}%\u2069';
    }

    final tabs = data.hasActivity
        ? AppTabs(
            hug: true,
            items: [for (final n in _windows) AppTabItem(daysText(n))],
            index: _index,
            onChanged: (i) => setState(() => _index = i),
          )
        : null;
    final delta = change();
    return AppSectionCard(
      title: t('التسجيلات مقابل الالتحاقات', 'Sign-ups vs enrollments'),
      actions: [
        if (wide && tabs != null) tabs,
        if (widget.onAnalytics != null && !(wide && tabs != null))
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppWidth.chip),
            child: FittedBox(fit: BoxFit.scaleDown, child: TextButton(onPressed: widget.onAnalytics, child: Text('a1_analytics'.tr))),
          ),
      ],
      tabs: wide ? null : tabs,
      child: data.hasActivity
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (delta != null) ...[
                Text(appDigits('a1h_vs_before'.tr.replaceAll('{p}', delta)),
                    style: AppType.meta(context).copyWith(color: appInk(context, c.success), fontWeight: FontWeight.w600)),
                AppSpace.gapXs,
              ],
              AppBarChart(
                title: 'admin_home_activity_title'.tr,
                integerAxis: true,
                labels: [for (final p in recent) appDigits(p.dayLabel)],
                series: [
                  AppChartSeries('${'admin_home_signups'.tr} ${appNumber(signups)}', [for (final p in recent) p.signups.toDouble()]),
                  AppChartSeries('${'admin_home_enrollments'.tr} ${appNumber(enrolls)}', [for (final p in recent) p.enrollments.toDouble()],
                      color: c.kit.warmTone.color),
                ],
              ),
            ])
          : AppEmpty(
              icon: Icons.insights_rounded,
              title: 'admin_home_no_activity'.tr,
              message: 'admin_home_no_activity_hint'.tr,
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 5. The assistant
// ─────────────────────────────────────────────────────────────────────────────

/// The "AI assistant" health card (Track E.7): questions of the window with their daily sparkline, the no-answer
/// rate and the median answer time; [onOpen] opens the console (null hides the link).
class AdminAssistantCard extends StatelessWidget {
  const AdminAssistantCard({super.key, required this.health, this.onOpen});
  final AdminAssistantHealth health;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final h = health;
    Widget figure(String value, String label) => Container(
          padding: const EdgeInsets.all(AppSpace.sm),
          decoration: BoxDecoration(
            color: c.heroGlass,
            borderRadius: BorderRadius.circular(AppRadius.tile),
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(value, maxLines: 1, softWrap: false, textDirection: TextDirection.ltr, style: AppType.figure(context).copyWith(color: c.onHero)),
            ),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ]),
        );
    return AppHeroSurface(
      shapes: false,
      borderRadius: BorderRadius.circular(AppRadius.cardWide),
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Icon(Icons.auto_awesome_rounded, size: AppIconSize.md, color: c.kit.warmOnDark),
            AppSpace.gapXs,
            Expanded(
              child: Semantics(
                header: true,
                child: Text('admin_home_ai_title'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.onHero)),
              ),
            ),
            AppSpace.gapXs,
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Text('a1h_last_days'.tr.replaceAll('{n}', appNumber(h.days)),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.overline(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
          AppSpace.gapMd,
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: figure(appCompact(h.questions), 'a1h_ai_q'.tr)),
            AppSpace.gapXs,
            Expanded(child: figure(appDigits(h.noAnswerText), 'a1h_ai_none'.tr)),
            AppSpace.gapXs,
            // the figures are laid out left to right, so "11.4 s" keeps its order inside Arabic
            Expanded(child: figure(appDigits(h.p50Text), 'a1h_ai_p50'.tr)),
          ]),
          if (onOpen != null) ...[
            AppSpace.gapMd,
            Material(
              color: c.cardBg,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onOpen,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppTouch.min),
                  child: Center(
                    child: Text('admin_home_ai_open'.tr,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// 6. Hubs
// ─────────────────────────────────────────────────────────────────────────────

/// "Recently opened": the admin pages this person opened last on this device (local, no request). Not drawn at all
/// with no history; a kill-switched or role-hidden service never shows (resolved through [adminServiceGroups]).
class _Recents extends StatefulWidget {
  const _Recents();

  @override
  State<_Recents> createState() => _RecentsState();
}

class _RecentsState extends State<_Recents> {
  @override
  void initState() {
    super.initState();
    AdminRecents.instance.addListener(_changed);
    String? uid;
    try {
      uid = context.read<MyAuthProvider>().currentUser?.id.toString();
    } catch (_) {}
    AdminRecents.instance.use(uid);
  }

  @override
  void dispose() {
    AdminRecents.instance.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  List<AdminService> _resolve() {
    final keys = AdminRecents.instance.keys;
    if (keys.isEmpty) return const [];
    List<AdminServiceGroup> groups;
    try {
      groups = adminServiceGroups(context, watch: false);
    } catch (_) {
      return const []; // no providers above (a preview): nothing to resolve against
    }
    final byKey = <String, AdminService>{};
    for (final g in groups) {
      for (final s in g.visibleServices) {
        if (s.featureKey != null && AppConfig.disableList.contains(s.featureKey)) continue;
        byKey.putIfAbsent(s.labelKey, () => s);
      }
    }
    return [for (final k in keys) if (byKey[k] != null) byKey[k]!].take(AdminRecents.shown).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _resolve();
    if (items.isEmpty) return const SizedBox.shrink();
    return AppSectionCard(
      title: t('فُتحت مؤخراً', 'Recently opened'),
      actions: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppWidth.chip),
          child: Text('a1h_on_device'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
        ),
      ],
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) AppSpace.gapXs,
          _RecentTile(
            icon: items[i].icon,
            label: items[i].labelText,
            desc: items[i].descText,
            onTap: () {
              AdminRecents.instance.record(items[i].labelKey);
              items[i].onTap();
            },
          ),
        ],
      ]),
    );
  }
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.icon, required this.label, required this.onTap, this.desc});
  final IconData icon;
  final String label;
  final String? desc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: c.kit.accent(AppAccent.sky).tint.withValues(alpha: .3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.divider, width: AppBorder.hairline),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.card),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.primary),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
              child: Row(children: [
                Container(
                  width: AppTouch.min - AppSpace.sm,
                  height: AppTouch.min - AppSpace.sm,
                  decoration: BoxDecoration(color: c.primaryFill.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.chip)),
                  child: Icon(icon, size: AppIconSize.md, color: c.primary),
                ),
                AppSpace.gapSm,
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
                    if (desc != null && desc!.isNotEmpty)
                      Text(desc!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
