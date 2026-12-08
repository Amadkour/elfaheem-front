// lib/features/admin/admin_more_page.dart
//
// The admin shell's phone "More" tab (reference AdmHome more 003, SupAccount more 107): the role's hero edge to edge
// (the admin's avatar, "All services", one line), the search over every service, then every service group as a card
// (its title, "N waiting" when something waits, a row per service) and the account's settings under them.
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
    show AppAreaScope, AppHeroSurface, AppSpace, AppType, AppDashSize;
import 'package:flutter_education_app/design/app_language_switch.dart' show AppLanguageTile;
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
import 'package:flutter_education_app/design/app_names.dart';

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
    final groups = widget.showServices ? adminServiceGroups(context) : const <AdminServiceGroup>[];

    // AppSettingsPage: grouped cards, and a search field once the services push the page past 8 tiles
    final superAdmin = context.read<MyAuthProvider>().currentUser?.role == 'super-admin';
    final page = AppSettingsPage(
      drill: true,
      searchHint: widget.showServices ? (superAdmin ? 'v8_more_search_super'.tr : 'v8_more_search_admin'.tr) : null,
      bleedHeader: widget.showServices ? _MoreHero(name: p.name, imageUrl: p.imageUrl) : null,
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
        ...adminSettingsGroups(context),
      ],
    );
    return AppMoreCategoryHost(groups: () => page.groups, child: page);
  }
}

/// The account's settings, privacy and sign out: one list for the More page and the account page.
List<AppSettingsGroup> adminSettingsGroups(BuildContext context, {bool account = true, bool prefs = true}) {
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

/// The More page's hero, edge to edge on the role's gradient: the admin's avatar, "All services" and one line.
class _MoreHero extends StatelessWidget {
  const _MoreHero({required this.name, required this.imageUrl});

  final String name, imageUrl;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final who = name.trim();
    final initial = who.isEmpty ? '' : who.withoutTitle.characters.first.toUpperCase();
    final g = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    return AppAreaScope.role(
      role: admRole(context),
      budget: false,
      child: AppHeroSurface(
        borderRadius: BorderRadius.zero,
        shapes: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(g, AppSpace.lg, g, AppSpace.lg),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(AppSpace.xxs),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: c.heroGlassBorder, width: AppSpace.xxs),
              ),
              child: CircleAvatar(
                radius: AppDashSize.avatarSm / 2,
                backgroundColor: c.heroGlass,
                backgroundImage: imageUrl.isEmpty ? null : NetworkImage(imageUrl),
                child: imageUrl.isEmpty
                    ? Text(initial, style: AppType.headline(context).copyWith(color: c.onHero))
                    : null,
              ),
            ),
            AppSpace.gapMd,
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('a1_all_services'.tr,
                    style: AppType.headline(context).copyWith(color: c.onHero),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                AppSpace.gapXs,
                Text('a1_all_services_d'.tr,
                    style: AppType.body(context).copyWith(color: c.onHeroMuted),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

