// lib/features/admin/admin_more_page.dart
//
// The admin shell's phone "More" tab (R2-E, reference AdmHome more 003, SupAccount more 107), three titled parts:
// the role's hero edge to edge (the admin's avatar, name and role) with the search over every service riding on its
// foot; «الخدمات» as boxes (two-line meta, «{n} بانتظارك», the groups that wait on someone first); «الحساب
// والإعدادات» as rows in one card; then Sign out, the page's only danger element.
//
//   const AdminMorePage(showServices: true)    the phone's More
//   const AdminMorePage(showServices: false)   the settings only (the web's "My account" tab keeps them under the
//                                              account page, see AdminProfilePage(asTab: true))
//
// [adminSettingsGroups] is the one list of the account's settings (the context switch, calendar, messages,
// certificate check, my account, language, display, the assistant, help management, dark mode, privacy, sign out),
// shared by this page and the account page.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_mode.dart' show AppModeController;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart'
    show AppAreaScope, AppHero;
import 'package:flutter_education_app/design/app_language_switch.dart' show AppLanguageTile;
import 'package:flutter_education_app/design/app_more_grid.dart' show AppMoreBox, moreTilesOn;
import 'package:flutter_education_app/design/app_settings.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/design/calendar_entry.dart';
import 'package:flutter_education_app/design/context_switcher.dart'
    show contextSwitchVisible, kContextSwitchFeature, showContextSwitcherSheet;
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart' show CertVerifyEntryTile;
import 'package:flutter_education_app/features/get_app/get_app_banner.dart' show GetAppTile;
import 'package:flutter_education_app/features/profile/display/display_settings_page.dart' show DisplaySettingsTile;
import 'package:flutter_education_app/features/profile/legal/legal_links.dart' show legalSettingsGroup;
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistantOpenTile, AppAssistantBubbleTile;
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:provider/provider.dart';

import 'adm_kit.dart' show admRole;
import 'admin_common.dart';
import 'admin_premium_widgets.dart' show AdminPalette;
import 'admin_profile_page.dart';
import 'admin_services_hub.dart';
import 'help/admin_help_page.dart';

/// The phone's More tab (see the file header).
class AdminMorePage extends StatefulWidget {
  const AdminMorePage({super.key, this.showServices = true});

  /// True: the hero, every service group and the settings; false: the settings only.
  final bool showServices;

  @override
  State<AdminMorePage> createState() => _AdminMorePageState();
}

class _AdminMorePageState extends State<AdminMorePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileProvider>().initData(context.read<MyAuthProvider>().currentUser);
    });
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangProvider>();
    final p = context.watch<ProfileProvider>();
    final all = widget.showServices ? adminServiceGroups(context) : const <AdminServiceGroup>[];
    // the groups with something waiting come first, each part keeps its own order
    final groups = [for (final g in all) if (g.badgeTotal > 0) g, for (final g in all) if (g.badgeTotal <= 0) g];

    // AppSettingsPage: grouped cards, and a search field once the services push the page past 8 tiles
    final superAdmin = context.read<MyAuthProvider>().currentUser?.role == 'super-admin';
    final page = AppSettingsPage(
      drill: true,
      exitBox: moreTilesOn ? adminLogoutBox(context) : null,
      searchHint: widget.showServices ? (superAdmin ? 'v8_more_search_super'.tr : 'v8_more_search_admin'.tr) : null,
      searchOnHero: widget.showServices,
      bleedHeader: widget.showServices ? _MoreHero(name: p.name, role: p.role, imageUrl: p.imageUrl) : null,
      moreSections: widget.showServices
          ? {
              0: AppMoreCategorySection(
                title: 'r2_more_services'.tr,
                countLabel: (n) => 'r2_more_waiting'.tr.replaceAll('{n}', '$n'),
              ),
              1: AppMoreCategorySection(title: 'r2_more_account_settings'.tr, rows: true),
            }
          : null,
      header: widget.showServices
          ? null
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
            id: g.id,
            title: g.titleKey.tr,
            subtitle: g.subtitleKey.tr,
            badge: g.badgeTotal,
            icon: g.icon,
            children: [for (final s in g.visibleServices) adminServiceTile(s)],
          ),
        ...adminSettingsGroups(context, exit: !moreTilesOn),
      ],
    );
    return AppMoreCategoryHost(groups: () => page.groups, child: page);
  }
}

/// The account's settings, privacy and sign out: one list for the More page and the account page.
List<AppSettingsGroup> adminSettingsGroups(BuildContext context, {bool account = true, bool prefs = true, bool exit = true}) {
  final c = context.colors;
  List<Widget> prefsRows(BuildContext cx) {
    final p = cx.watch<ProfileProvider>();
    return [
      if (prefs) AppLanguageTile(color: AdminPalette.violet.last),
      const DisplaySettingsTile(),
      if (GetAppTile.available) const GetAppTile(), // web: the store / installer for this device
      const AppAssistantOpenTile(),
      const AppAssistantBubbleTile(),
      if (prefs)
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
    ];
  }

  Future<void> push(Widget screen) async =>
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  return [
    AppSettingsGroup(
      id: 'account',
      section: 1,
      title: 'account'.tr,
      subtitle: 'more_cat_account_sub'.tr,
      icon: Icons.account_circle_rounded,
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
        if (account)
          AppSettingsTile(
            icon: Icons.manage_accounts_rounded,
            color: AdminPalette.indigo.last,
            label: 'admin_my_account'.tr,
            onTap: () => push(const AdminProfilePage()),
          ),
        AppSettingsTile(
          featureKey: 'admin.help',
          icon: Icons.help_outline_rounded,
          color: AdminPalette.indigo.last,
          label: t('إدارة المساعدة', 'Help management'),
          onTap: () => push(const AdminHelpPage()),
        ),
      ],
    ),
    AppSettingsGroup(
      id: 'prefs',
      section: 1,
      title: 'settings'.tr,
      subtitle: 'more_cat_prefs_sub'.tr,
      icon: Icons.settings_rounded,
      // read on the category's own page, so the dark-mode switch follows its provider there
      childrenBuilder: prefsRows,
      children: prefsRows(context),
    ),

    // ── Privacy & terms (D-308) ──────────────────────────────────────
    legalSettingsGroup(context).copyWith(id: 'legal', section: 1, subtitle: 'more_cat_legal_sub'.tr),

    // ── Logout ───────────────────────────────────────────────────────
    if (exit)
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
  ];
}

/// D-2326: Sign out as the grid's last box (the key the inline row had stays on it).
AppMoreBox adminLogoutBox(BuildContext context) => AppMoreBox(
      id: 'logout',
      key: const ValueKey('profile.logout'),
      icon: DirIcons.logout,
      title: 'logout'.tr,
      meta: 'more_box_logout_meta'.tr,
      danger: true,
      featureKeys: const ['profile.logout'],
      onTap: () async {
        final ok = await Helpers.confirmDialog(context);
        if (ok == true && context.mounted) await context.read<ProfileProvider>().logout(context);
      },
    );

/// The More page's hero, edge to edge on the role's gradient: the admin's avatar, name and role.
class _MoreHero extends StatelessWidget {
  const _MoreHero({required this.name, required this.role, required this.imageUrl});

  final String name, role, imageUrl;

  @override
  Widget build(BuildContext context) => AppAreaScope.role(
        role: admRole(context),
        budget: false,
        child: AppHero(
          leading: AdminHeroAvatar(name: name.trim(), url: imageUrl),
          title: name.trim().isEmpty ? 'a1_all_services'.tr : name.trim(),
          subtitle: role.isEmpty ? 'a1_all_services_d'.tr : appRoleLabel(role),
        ),
      );
}
