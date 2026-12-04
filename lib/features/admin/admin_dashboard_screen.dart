// lib/features/admin/admin_dashboard_screen.dart
//
// The admin shell.
//
//  • Web / wide (sidebar or rail) → 10 tabs:
//      Overview · Students · Courses · Teachers ·
//      People · Requests & approvals · Finance · Learning · Support & security · Configuration · My account
//    The last five are "service hubs" (see admin_services_hub.dart); the
//    Finance tab carries the pending payouts + enrollment requests badge, the
//    Support tab carries the complaints badge.
//
//  • Phone → 5 tabs: Overview · Students · Courses · Teachers · More
//    "More" lists the same services as searchable AppSettingsTiles (app_settings.dart).
//
// Tabs 0-3 are identical in both layouts, so AdminOverviewPage.onOpenTab keeps
// working whichever layout is showing.
//
// Register the route in main.dart:  case '/admin_dashboard': → AdminDashboardScreen()
library;

import 'help/admin_help_page.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/profile/legal/legal_links.dart' show legalSettingsGroup;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart' show AttentionTabs;
import 'package:flutter_education_app/core/attention/decision_refresh.dart';
import 'package:flutter_education_app/core/entities/entity_ref.dart' show EntityKind, EntityRef;
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart' show EntityNavigator;
import 'package:flutter_education_app/design/app_shell.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/design/app_settings.dart';
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/features/courses/student/details/components/app_responsive.dart';
import 'package:flutter_education_app/design/app_kit.dart' show AppPageHeader, AppHeroSurface, AppAreaScope, AppRadius, AppSpace, AppTouch, AppType;
import 'package:flutter_education_app/core/entities/entity_ref.dart';
import 'package:flutter_education_app/design/master_detail/entity_navigator.dart';
import 'package:flutter_education_app/design/app_keyboard.dart' show AppCommandPaletteScope;
import 'package:flutter_education_app/utils/widget/base_page.dart';
import 'package:provider/provider.dart';

import '../../config/app_config.dart';
import '../../design/app_switch.dart';
import '../../design/calendar_entry.dart';
import '../../utils/helpers.dart';
import '../../design/app_language_switch.dart' show AppLanguageTile;
import 'package:flutter_education_app/features/profile/display/display_settings_page.dart' show DisplaySettingsTile;
import 'package:flutter_education_app/features/get_app/get_app_banner.dart' show GetAppTile;
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistantOpenTile, AppAssistantBubbleTile;
import 'package:flutter_education_app/features/profile/compalints/complaint_provider.dart';
import 'admin_common.dart';
import 'adm_kit.dart' show admRole;
import 'admin_courses_page.dart';
import 'admin_finance_page.dart' show AdminFinancePage;
import 'admin_global_search.dart';
import 'admin_organizations_page.dart' show AdminOrganizationsPage;
import 'package:flutter_education_app/core/app_mode.dart' show AppModeController;
import 'package:flutter_education_app/design/context_switcher.dart' show contextSwitchVisible, kContextSwitchFeature, showContextSwitcherSheet;
import 'admin_page.dart' show AdminRefreshScope, AdminRefreshSlot;
import 'admin_overview_page.dart';
import 'admin_view_as_page.dart' show AdminViewAsPage;
import 'approvals/admin_approvals_inbox.dart' show AdminApprovalsInboxPage;
import 'admin_premium_widgets.dart';
import 'admin_profile_page.dart';
import 'admin_providers.dart' show AdminPendingPayoutsProvider;
import 'admin_services_hub.dart';
import 'governance/admin_perms.dart' show AdminPerms;
import 'admin_users_page.dart';
import 'package:flutter_education_app/features/payments/enrollment_request/teacher_transfers_provider.dart';
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/utils/live_events.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart' show CertVerifyEntryTile;

/// Current tab of the admin shell (the teacher uses TeacherDashboardProvider).
class AdminDashboardProvider extends ChangeNotifier {
  int currentTab = 0;

  void onChangeTab(int newTab) {
    if (newTab == currentTab) return;
    currentTab = newTab;
    notifyListeners();
  }
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _tabs = AdminDashboardProvider();
  final _payouts = AdminPendingPayoutsProvider();

  // Owned here (like _payouts) and shared with the service pages + the complaints
  // screens, so the badge and the list always read the same instance.
  final _complaints = ComplaintProvider();

  late final List<DashboardItem> _mobileItems;
  late final List<DashboardItem> _wideItems;

  // Custom admin roles (governance.md §3.4): the permissions a head tab needs (any one), and the group a hub tab
  // shows (hidden when none of its services is allowed). [_head] keeps the logical indices 0-3 that the overview's
  // shortcuts and the search use; [_shown] is the list the shell draws now.
  late final List<DashboardItem> _head;
  final Map<DashboardItem, List<String>> _needs = {};
  final Map<DashboardItem, String> _hubGroup = {};
  List<DashboardItem> _shown = const [];

  void _openLogical(int i) {
    if (i < 0 || i >= _head.length) return;
    final at = _shown.indexOf(_head[i]);
    if (at >= 0) _tabs.onChangeTab(at);
  }

  List<DashboardItem> _visible(BuildContext context, List<DashboardItem> all) {
    if (!AdminPerms.instance.limited) return all;
    final groups = {for (final g in adminServiceGroups(context, watch: false)) g.id: g};
    return [
      for (final it in all)
        if (AdminPerms.instance.allowsAny(_needs[it] ?? const []) &&
            (_hubGroup[it] == null || (groups[_hubGroup[it]]?.visibleServices.isNotEmpty ?? false)))
          it,
    ];
  }

  // One counter per data tab (0-3). Refreshing bumps it, which re-creates that
  // tab's page (so it reloads its data) without touching the admin pages, UNLESS the page registered its own reload
  // in the tab's AdminRefreshScope slot (then Refresh calls that: filters, search text and scroll stay).
  final _epochs = List.generate(4, (_) => ValueNotifier<int>(0));
  final _slots = List.generate(4, (_) => AdminRefreshSlot());

  // Labels double as translation keys (the shells translate them).
  static const _moreLabel = 'admin_more';
  static const _financeLabel = 'admin_group_finance';
  static const _supportLabel = 'admin_group_support';

  // Returns immediately: RefreshButton hides itself while the returned Future
  // is pending, so we must not await any network call here.
  Future<void> _refreshTab(int i) async {
    final reload = _slots[i].reload;
    if (reload != null) {
      reload(); // fire-and-forget (see above)
    } else {
      _epochs[i].value++;
    }
    _refreshBadges();
  }

  Future<void> _refreshBadges() async {
    if (!_isAdmin) return;
    context.read<TeacherTransfersProvider>().ensureLoaded();
    _payouts.refresh(); // fire-and-forget: updates the badges
    _complaints.refreshCount();
  }

  bool get _isAdmin => [
    'admin',
    'super-admin',
    'developer',
  ].contains(context.read<MyAuthProvider>().currentUser?.role ?? '');

  // The help-center tile's count (ComplaintProvider) follows the complaints another reviewer handled or opened
  // (`complaints_updated`, `attention_changed` related_type complaint); it was loaded once and kept counting them.
  StreamSubscription<LiveEvent>? _live;

  void _onPerms() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    AdminPerms.instance.addListener(_onPerms);
    // the shell's top-bar buttons that open admin pages (the inbox for an admin, View as for the super admin)
    ShellAdminTools.openInbox = () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminApprovalsInboxPage()));
    ShellAdminTools.openViewAs = () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AdminViewAsPage()));
    _live = LiveEvents.instance.listen({LiveEvents.complaints, LiveEvents.attentionChanged}, (e) {
      if (!mounted || !_isAdmin) return;
      // a decision on this device (DecisionRefresh) may have been a complaint status / reply
      if (e.type == LiveEvents.complaints || e.relatedType == 'complaint' || DecisionRefresh.isLocal(e)) {
        _complaints.refreshCount();
      }
    });

    // ── tabs 0-3: same in every layout ─────────────────────────────────
    final overview = _AdminTab(
      slot: _slots[0],
      titleKey: 'admin_dashboard',
      epoch: _epochs[0],
      onRefresh: () => _refreshTab(0),
      child: AdminOverviewPage(onOpenTab: _openLogical),
    );
    final students = _AdminTab(
      slot: _slots[1],
      titleKey: 'admin_students',
      epoch: _epochs[1],
      onRefresh: () => _refreshTab(1),
      child: AdminUsersPage(role: 'student', embedded: true),
    );
    final courses = _AdminTab(
      slot: _slots[2],
      titleKey: 'courses',
      epoch: _epochs[2],
      onRefresh: () => _refreshTab(2),
      child: AdminCoursesPage(embedded: true),
    );
    final teachers = _AdminTab(
      slot: _slots[3],
      titleKey: 'teachers',
      epoch: _epochs[3],
      onRefresh: () => _refreshTab(3),
      child: AdminUsersPage(role: 'teacher', embedded: true),
    );

    // Badges (GET /me/attention, drawn at the leaf): Overview = my to-dos, Finance = transfers to review,
    // Support = complaints with news; pending payouts are not in the feed and stay a provider count (badge).
    DashboardItem data(
      IconData o,
      IconData a,
      String label,
      int i,
      Widget page,
    ) => DashboardItem(o, a, label, () => _refreshTab(i), page,
        attentionKeys: i == 0 ? const [AttentionTabs.home] : const [],
        // the sidebar's headings (AdmHome): the day-to-day lists, then the hubs, then the account
        section: i == 0 ? null : 'shell_section_daily');

    final head = [
      data(
        Icons.space_dashboard_outlined,
        Icons.space_dashboard_rounded,
        'admin_overview_2',
        0,
        overview,
      ),
      data(
        Icons.school_outlined,
        Icons.school_rounded,
        'admin_students',
        1,
        students,
      ),
      data(
        Icons.auto_stories_outlined,
        Icons.auto_stories_rounded,
        'courses',
        2,
        courses,
      ),
      data(
        Icons.co_present_outlined,
        Icons.co_present_rounded,
        'teachers',
        3,
        teachers,
      ),
    ];

    _head = head;
    _needs[head[1]] = const ['users.manage', 'students.manage'];
    _needs[head[2]] = const ['courses.manage'];
    _needs[head[3]] = const ['users.manage', 'teachers.manage'];

    // ── phone: 5 tabs ──────────────────────────────────────────────────
    _mobileItems = [
      ...head,
      DashboardItem(
        Icons.grid_view_outlined,
        Icons.grid_view_rounded,
        _moreLabel,
        null, // the "More" page has no refresh button
        const _AdminTab(
          titleKey: _moreLabel,
          child: _MorePage(showServices: true),
        ),
        attentionKeys: const [AttentionTabs.adminFinance, AttentionTabs.adminSupport, AttentionTabs.adminUsers],
      ),
    ];

    // ── web / rail: 9 tabs ─────────────────────────────────────────────
    DashboardItem hub(IconData o, IconData a, String label, String groupId) {
      final item = DashboardItem(
          o,
          a,
          label,
          _refreshBadges,
          _AdminTab(
            titleKey: label,
            onRefresh: _refreshBadges,
            child: AdminServicesHub(groupId: groupId, onRefresh: _refreshBadges),
          ),
          section: 'shell_section_hubs',
          attentionKeys: switch (groupId) {
            'finance' => const [AttentionTabs.adminFinance],
            'people' => const [AttentionTabs.adminUsers],
            'approvals' => const [AttentionTabs.adminUsers, AttentionTabs.adminFinance],
            'support' => const [AttentionTabs.adminSupport],
            _ => const [],
          },
        );
      _hubGroup[item] = groupId;
      return item;
    }

    _wideItems = [
      ...head,
      hub(
        Icons.groups_outlined,
        Icons.groups_rounded,
        'admin_group_people',
        'people',
      ),
      hub(
        Icons.fact_check_outlined,
        Icons.fact_check_rounded,
        'a1_group_approvals',
        'approvals',
      ),
      hub(
        Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet_rounded,
        _financeLabel,
        'finance',
      ),
      hub(
        Icons.school_outlined,
        Icons.school_rounded,
        'admin_group_learning',
        'learning',
      ),
      hub(
        Icons.support_agent_outlined,
        Icons.support_agent_rounded,
        _supportLabel,
        'support',
      ),
      hub(
        Icons.settings_suggest_outlined,
        Icons.settings_suggest_rounded,
        'admin_group_config',
        'config',
      ),
      DashboardItem(
        Icons.person_outline_rounded,
        Icons.person_rounded,
        'admin_my_account',
        null,
        const _AdminTab(
          titleKey: 'admin_my_account',
          child: _MorePage(showServices: false),
        ),
        section: 'shell_section_account',
      ),
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _isAdmin) {
        // custom admin roles: once per admin home (governance.md §3.4); a super admin has no limit by definition, so
        // the home skips the call (the perf budget, test/perf/home_requests_harness.dart)
        if (context.read<MyAuthProvider>().currentUser?.role != 'super-admin') unawaited(AdminPerms.instance.load());
        _payouts.refresh();
        _complaints.refreshCount();
        context.read<TeacherTransfersProvider>().ensureLoaded();
      }
    });
  }

  /// The "Pages" of the global search: the shell's tabs and every service the admin may open (no call).
  List<AdminSearchPage> _searchPages(BuildContext context, List<DashboardItem> items) {
    final groups = adminServiceGroups(context, watch: false);
    return [
      for (var i = 0; i < _head.length; i++)
        if (items.contains(_head[i]))
          AdminSearchPage(
            label: _head[i].label.tr,
            icon: _head[i].selectedIcon,
            onOpen: () => _openLogical(i),
          ),
      for (final g in groups)
        for (final s in g.visibleServices)
          if (s.featureKey == null || !AppConfig.disableList.contains(s.featureKey))
            AdminSearchPage(label: s.labelText, desc: s.descText, group: g.titleKey.tr, icon: s.icon, onOpen: s.onTap),
    ];
  }

  /// A server hit: a person -> their detail, a teacher or category -> their connected detail (D-290), a course -> the
  /// Courses tab, an organization -> its page, a payment -> the payments page.
  void _openHit(BuildContext context, AdminSearchHit h) {
    Future<void> push(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
    switch (h.kind) {
      case 'teachers':
        EntityNavigator.openFullPage(context, EntityRef(EntityKind.teacher, h.id, label: h.label));
      case 'categories':
        EntityNavigator.openFullPage(context, EntityRef(EntityKind.category, h.id, label: h.label));
      case 'students':
        EntityNavigator.openFullPage(context, EntityRef(EntityKind.student, h.id, label: h.label));
      case 'admins':
        showAdminUserDetail(context, userId: h.id, role: 'admin');
      case 'courses':
        _openLogical(2);
      case 'organizations':
        push(const AdminOrganizationsPage());
      case 'payments':
        push(const AdminFinancePage());
    }
  }

  @override
  void dispose() {
    _live?.cancel();
    ShellAdminTools.openInbox = null;
    ShellAdminTools.openViewAs = null;
    AdminPerms.instance.removeListener(_onPerms);
    _tabs.dispose();
    _payouts.dispose();
    _complaints.dispose();
    for (final e in _epochs) {
      e.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AdminPalette.attach(context); // icon / hero colours follow YOUR theme
    // Defence in depth: the server enforces roles on every call anyway.
    if (!_isAdmin) {
      return BasePage(
        child: EmptyState('admin_admins_only'.tr, icon: Icons.lock_rounded),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AdminDashboardProvider>.value(value: _tabs),
        ChangeNotifierProvider<AdminPendingPayoutsProvider>.value(
          value: _payouts,
        ),
        ChangeNotifierProvider<ComplaintProvider>.value(value: _complaints),
      ],
      builder: (context, _) {
        // Rebuild (and so re-translate the sidebar labels) when the language changes.
        context.watch<LangProvider>();
        final tabs = context.watch<AdminDashboardProvider>();

        return KeyedSubtree(
          // Back is the shell's alone (AppShell: the tab's pages, then the home tab, then out — D-081). A second
          // PopScope here also jumped to the first tab on the same press: Back from a tab's page skipped its tab (D-170).
          child: Directionality(
            textDirection: pageDirection,
            child: LayoutBuilder(
              builder: (context, constraints) {
                // select: rebuild only when the NUMBER changes (the attention counts are drawn at the leaf).
                final payouts = context
                    .select<AdminPendingPayoutsProvider, int>((p) => p.count);
                for (final item in _mobileItems) {
                  item.badge = item.label == _moreLabel ? payouts : 0;
                }
                for (final item in _wideItems) {
                  item.badge = item.label == _financeLabel ? payouts : 0;
                }

                final w = constraints.maxWidth;
                final items = _shown = _visible(context, w >= Breakpoints.mobile ? _wideItems : _mobileItems);

                // The two layouts have different tab counts → never point past the end.
                final current = tabs.currentTab.clamp(0, items.length - 1);

                void onTap(int i) {
                  if (mounted) tabs.onChangeTab(i);
                }

                final pages = _searchPages(context, items);
                return AppCommandPaletteScope(
                  onOpen: () => showAdminGlobalSearch(context, pages: pages, onOpenHit: (h) => _openHit(context, h)),
                  // a custom role's set arriving re-creates the shell once (its hubs read the set while building)
                  child: AppShell(
                    key: ValueKey(AdminPerms.instance.revision),
                    width: w,
                    currentIndex: current,
                    onTap: onTap,
                    items: items,
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// Gives each tab its page frame.
///
/// - The title appears ONCE. Wide / rail layouts draw it (and Refresh) in the shell's top bar, so the tab adds no
///   header there. The phone layout has no top bar, so the tab starts with an AppPageHeader (title + Refresh).
/// - [slot] is the page's registered reload (AdminRefreshScope); without one, [epoch] changing re-creates the page
///   so it reloads its data.
class _AdminTab extends StatelessWidget {
  const _AdminTab({
    required this.titleKey,
    required this.child,
    this.epoch,
    this.slot,
    this.onRefresh,
  });

  final String titleKey;
  final Widget child;
  final ValueNotifier<int>? epoch;
  final AdminRefreshSlot? slot;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    // Mirrors the shell choice in _AdminDashboardScreenState.build.
    final isMobileShell = w < Breakpoints.mobile;

    Widget content = epoch == null
        ? child
        : ValueListenableBuilder<int>(
            valueListenable: epoch!,
            builder: (_, e, _) => KeyedSubtree(key: ValueKey(e), child: child),
          );
    if (slot != null) content = AdminRefreshScope(slot: slot!, child: content);

    return BasePage(
      child: isMobileShell
          ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SafeArea(
                bottom: false,
                child: AppPageHeader(
                  title: titleKey.tr,
                  onRefresh: onRefresh == null ? null : () => onRefresh!(),
                ),
              ),
              Expanded(child: content),
            ])
          : content,
    );
  }
}

// ── "More" tab (phone) / "My account" tab (web) ──────────────────────────────
class _MorePage extends StatefulWidget {
  const _MorePage({required this.showServices});

  /// true  → phone "More": profile header + every service group + account
  /// false → web "My account": profile header + account groups only
  ///         (the services already have their own sidebar tabs)
  final bool showServices;

  @override
  State<_MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<_MorePage> {
  Future<void> _push(Widget screen) async => await Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => screen));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileProvider>().initData(
        context.read<MyAuthProvider>().currentUser,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>();
    final c = context.colors;
    final p = context.watch<ProfileProvider>();
    final groups = widget.showServices
        ? adminServiceGroups(context)
        : const <AdminServiceGroup>[];

    // AppSettingsPage: grouped cards, and a search field once the services push the page past 8 tiles.
    return AppSettingsPage(
      // the phone's More (redesign A1, AdmHome more): "All services" on the role's hero; the web's My account keeps
      // the profile header
      header: widget.showServices
          ? _MoreHero(name: p.name, imageUrl: p.imageUrl)
          : AppSettingsHeader(
              name: p.name,
              role: p.role,
              email: p.email,
              username: p.username,
              imageUrl: p.imageUrl,
              heroTag: 'profile-user-${p.id}',
            ),
      groups: [
        // ── Service groups (phone only) ──────────────────────────────────
        for (final g in groups)
          AppSettingsGroup(
            title: g.titleKey.tr,
            subtitle: g.badgeTotal > 0 ? 'a1_n_waiting'.tr.replaceAll('{n}', '${g.badgeTotal}') : g.subtitleKey.tr,
            icon: g.icon,
            children: [for (final s in g.visibleServices) adminServiceTile(s)],
          ),

        // ── Settings ─────────────────────────────────────────────────────
        AppSettingsGroup(
          title: 'settings'.tr,
          icon: Icons.settings_rounded,
          children: [
            // organizations I belong to / manage: the one shared switcher (Personal <-> organization)
            if (contextSwitchVisible(AppModeController.instance))
              AppSettingsTile(
                key: const ValueKey('admin.ctx.switch'),
                featureKey: kContextSwitchFeature,
                icon: Icons.swap_horiz_rounded,
                color: AdminPalette.indigo.last,
                label: 'ctx_switch_title'.tr,
                onTap: () => showContextSwitcherSheet(context, allowPersonal: false),
              ),
            const CalendarEntryTile(),
            const ChatEntryTile(),
            const CertVerifyEntryTile(),
            AppSettingsTile(
              icon: Icons.manage_accounts_rounded,
              color: AdminPalette.indigo.last,
              label: 'admin_my_account'.tr,
              onTap: () => _push(const AdminProfilePage()),
            ),
            AppLanguageTile(color: AdminPalette.violet.last),
            const DisplaySettingsTile(),
            if (GetAppTile.available) const GetAppTile(), // web: the store / installer for this device
            const AppAssistantOpenTile(),
            const AppAssistantBubbleTile(),
            AppSettingsTile(
              featureKey: 'admin.help',
              icon: Icons.help_outline_rounded,
              color: AdminPalette.indigo.last,
              label: t('إدارة المساعدة', 'Help management'),
              onTap: () => _push(const AdminHelpPage()),
            ),
            AppSettingsTile(
              icon: Icons.dark_mode_rounded,
              color: c.textDark,
              label: 'dark_mode'.tr,
              trailing: AppSwitch(
                value: p.darkMode,
                onChanged: (b) async {
                  await p.changeMode(b);
                },
                semanticLabel: 'dark_mode'.tr,
              ),
            ),
          ],
        ),

        // ── Privacy & terms (D-308) ──────────────────────────────────────
        legalSettingsGroup(context),

        // ── Logout ───────────────────────────────────────────────────────
        AppSettingsGroup(
          title: 'exit'.tr,
          icon: DirIcons.exitToApp,
          danger: true,
          children: [
            AppSettingsTile(
              key: const ValueKey('profile.logout'),
              featureKey: 'profile.logout',
              icon: DirIcons.logout,
              color: c.danger,
              label: 'logout'.tr,
              onTap: () async {
                final ok = await Helpers.confirmDialog(context);
                if (ok == true && context.mounted) {
                  await context.read<ProfileProvider>().logout(context);
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// The phone More page's hero: the admin's initial, "All services" and one line, on the role's gradient.
class _MoreHero extends StatelessWidget {
  const _MoreHero({required this.name, required this.imageUrl});

  final String name, imageUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final who = name.trim();
    final initial = who.isEmpty ? '' : who.characters.first.toUpperCase();
    return AppAreaScope.role(
      role: admRole(context),
      budget: false,
      child: AppHeroSurface(
        borderRadius: BorderRadius.circular(AppRadius.card),
        shapes: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(children: [
            CircleAvatar(
              radius: AppTouch.min / 2 + AppSpace.xs,
              backgroundColor: c.heroGlass,
              backgroundImage: imageUrl.isEmpty ? null : NetworkImage(imageUrl),
              child: imageUrl.isEmpty
                  ? Text(initial, style: AppType.headline(context).copyWith(color: c.onHero))
                  : null,
            ),
            AppSpace.gapMd,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('a1_all_services'.tr,
                    style: AppType.headline(context).copyWith(color: c.onHero), maxLines: 1, overflow: TextOverflow.ellipsis),
                AppSpace.gapXs,
                Text('a1_all_services_d'.tr, style: AppType.body(context).copyWith(color: c.onHeroMuted), maxLines: 2, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
