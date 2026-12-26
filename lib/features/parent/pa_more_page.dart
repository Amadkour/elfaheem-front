// lib/features/parent/pa_more_page.dart — the parent's "More" tab (Pa2More `screen=more`, phase 4).
//
//   hero      the parent: avatar · name · "Parent" · e-mail · phone (LTR) · Edit account
//   tiles     Link a child (pending requests) · Book for your child · Payments and invoices
//   my kids   the linked children with their consent state; a row opens the child's page
//   settings  every setting the old More page had, in the kit's settings groups (account, calendar and messages,
//             language, display, the app, the assistant, dark mode, complaints and support, legal, sign out, delete)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/core/attention/attention_service.dart' show AttentionTabs;
import 'package:flutter_education_app/design/app_icons.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_language_switch.dart' show AppLanguageTile;
import 'package:flutter_education_app/design/app_switch.dart';
import 'package:flutter_education_app/design/calendar_entry.dart';
import 'package:flutter_education_app/design/app_settings_drill.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/calendar/calendar_meeting.dart' show startQuickMeeting;
import 'package:flutter_education_app/utils/widget/parent_component.dart';
import 'package:flutter_education_app/features/auth/reauth_sheet.dart';
import 'package:flutter_education_app/features/certificates/issue/cert_verify_page.dart' show CertVerifyEntryTile;
import 'package:flutter_education_app/features/get_app/get_app_banner.dart' show GetAppTile;
import 'package:flutter_education_app/features/profile/change_password_widget.dart';
import 'package:flutter_education_app/features/profile/compalints/complaints_hub_page.dart';
import 'package:flutter_education_app/features/profile/display/display_settings_page.dart' show DisplaySettingsTile;
import 'package:flutter_education_app/features/profile/legal/legal_links.dart' show legalSettingsGroup;
import 'package:flutter_education_app/features/profile/profile_provider.dart';
import 'package:flutter_education_app/features/profile/update_account_widget.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show packagesOff;
import 'package:flutter_education_app/features/rag/app_assistant.dart' show AppAssistantOpenTile, AppAssistantBubbleTile;
import 'package:flutter_education_app/utils/helpers.dart';

import 'pa_child_pages.dart';
import 'pa_kit.dart';
import 'pay/pa_packages_page.dart' show PaPackagesPage;
import 'parent_link_providers.dart';

class ParentMorePage extends StatefulWidget {
  const ParentMorePage({super.key, required this.onOpenLink, this.onBook, this.onPayments});

  final VoidCallback onOpenLink;

  /// "Book for your child"; null = not offered (booking switched off).
  final VoidCallback? onBook;

  /// "Payments and invoices"; null = not offered.
  final VoidCallback? onPayments;

  @override
  State<ParentMorePage> createState() => _ParentMorePageState();
}

class _ParentMorePageState extends State<ParentMorePage> {
  Future<void> _push(Widget s) async => await Navigator.of(context).push(MaterialPageRoute(builder: (_) => s));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProfileProvider>().initData(context.read<MyAuthProvider>().currentUser);
    });
  }

  Future<void> _edit() async {
    await _push(const EditAccountScreen(isTeacher: false));
    if (mounted) context.read<ProfileProvider>().initData(context.read<MyAuthProvider>().currentUser);
  }

  /// The edge-to-edge hero with the three shortcut cards riding up over its bottom (Pa2More `.me` + `.qa`).
  Widget _bleed(BuildContext context, ProfileProvider p) {
    final c = context.colors;
    ParentLinkProvider? link;
    try {
      link = context.watch<ParentLinkProvider>();
    } on ProviderNotFoundException {
      link = null;
    }
    final pending = link?.pendingCount ?? 0;
    final wide = paWide(context);
    final tiles = moreTilesOn;
    final ride = tiles ? 0.0 : AppHeroOverlap.defaultOverlap(context);
    final gutter = AppSpace.gutter(MediaQuery.sizeOf(context).width);
    final name = p.name.trim();
    final contact = [if (p.email.isNotEmpty) p.email, if (p.phone.isNotEmpty) p.phone];
    final edit = PaGlassButton(key: const ValueKey('pa.more.edit'), label: 'update_account'.tr, icon: Icons.edit_outlined, onPressed: _edit);
    // Pa2More `.me`: avatar · name with the role · email and phone, Edit the account at the end (under it on a phone)
    final hero = AppHeroSurface(
      set: AppAreaScope.of(context),
      shapes: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(gutter, wide ? AppSpace.lg : AppSpace.md, gutter, AppHeroMetrics.padBottom(ride)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: c.heroGlassBorder, spreadRadius: AppSpace.xxs)]),
              child: AppAvatar(name: name, url: p.imageUrl.isEmpty ? null : p.imageUrl, size: AppHero.leadingSize(wide)),
            ),
            const SizedBox(width: AppSpace.md),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Text(name, style: AppType.headline(context).copyWith(color: c.onHero)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                    decoration: BoxDecoration(color: c.heroGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
                    child: Text('role_parent'.tr, style: AppType.meta(context).copyWith(color: c.onHero)),
                  ),
                ]),
                if (contact.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xxs),
                  Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xxs, children: [
                    for (final x in contact)
                      Text(x, textDirection: TextDirection.ltr, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
                  ]),
                ],
              ]),
            ),
            if (wide) ...[const SizedBox(width: AppSpace.md), edit],
          ]),
          if (!wide) ...[const SizedBox(height: AppSpace.sm), Align(alignment: AlignmentDirectional.centerStart, child: edit)],
        ]),
      ),
    );
    if (tiles) return hero; // D-2326: the three shortcuts are the grid's filled boxes (see [_leadBoxes])
    final grape = c.kit.accent(AppAccent.grape), sky = c.kit.accent(AppAccent.sky), sun = c.kit.accent(AppAccent.sun);
    final shortcuts = <Widget>[
      _MoreShortcut(
        key: const ValueKey('pa.more.link'),
        icon: Icons.link_rounded,
        tone: grape,
        title: 'pa_link_child'.tr,
        subtitle: pending > 0
            ? countText(pending,
                ar1: 'طلب واحد تحت المراجعة', ar2: 'طلبين تحت المراجعة', arFew: '{n} طلبات تحت المراجعة', arMany: '{n} طلب تحت المراجعة', en1: '1 request in review', en: '{n} requests in review')
            : 'pa_link_sub'.tr,
        count: pending,
        onTap: widget.onOpenLink,
      ),
      if (widget.onBook != null)
        _MoreShortcut(
          key: const ValueKey('pa.more.book'),
          icon: Icons.edit_calendar_outlined,
          tone: sky,
          title: 'pa_book_for_child'.tr,
          subtitle: 'pa_book_for_child_sub'.tr,
          onTap: widget.onBook,
        ),
      if (!packagesOff())
        _MoreShortcut(
          key: const ValueKey('pa.more.bookings'),
          icon: Icons.event_available_outlined,
          tone: sky,
          title: 'pkp_title'.tr,
          subtitle: 'pa_bookings_sub'.tr,
          onTap: _openBookings,
        ),
      if (widget.onPayments != null)
        _MoreShortcut(
          key: const ValueKey('pa.more.pay'),
          icon: Icons.receipt_long_outlined,
          tone: sun,
          title: 'pa_payments'.tr,
          subtitle: 'pa_payments_sub'.tr,
          onTap: widget.onPayments,
        ),
    ];
    return AppHeroOverlap(
      hero: hero,
      body: Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.content.max),
            // Pa2More: link · book · payments as three cards in a row on a wide screen, one under another on a phone
            child: LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth >= Breakpoints.mobile ? shortcuts.length : 1;
              return PaGrid(columns: cols, children: shortcuts);
            }),
          ),
        ),
      ),
    );
  }

  void _openBookings() => paPush<void>(context, const PaPackagesPage(), settings: const RouteSettings(name: '/parent/packages'));

  /// D-2326: link a child · book · bookings · payments as the grid's filled boxes (the old keys stay on them).
  List<AppMoreBox> _leadBoxes(BuildContext context) {
    ParentLinkProvider? link;
    try {
      link = context.watch<ParentLinkProvider>();
    } on ProviderNotFoundException {
      link = null;
    }
    final pending = link?.pendingCount ?? 0;
    return [
      AppMoreBox(
        id: 'link',
        key: const ValueKey('pa.more.link'),
        icon: Icons.link_rounded,
        accent: AppAccent.sky,
        title: 'pa_link_child'.tr,
        meta: pending > 0
            ? countText(pending,
                ar1: 'طلب واحد تحت المراجعة', ar2: 'طلبين تحت المراجعة', arFew: '{n} طلبات تحت المراجعة', arMany: '{n} طلب تحت المراجعة', en1: '1 request in review', en: '{n} requests in review')
            : 'pa_link_sub'.tr,
        badge: pending,
        filled: true,
        onTap: widget.onOpenLink,
      ),
      if (widget.onBook != null)
        AppMoreBox(
          id: 'book',
          key: const ValueKey('pa.more.book'),
          icon: Icons.edit_calendar_outlined,
          accent: AppAccent.mint,
          title: 'pa_book_for_child'.tr,
          meta: 'pa_book_for_child_sub'.tr,
          filled: true,
          onTap: widget.onBook!,
        ),
      if (!packagesOff())
        AppMoreBox(
          id: 'bookings',
          key: const ValueKey('pa.more.bookings'),
          icon: Icons.event_available_outlined,
          accent: AppAccent.sky,
          title: 'pkp_title'.tr,
          meta: 'pa_bookings_sub'.tr,
          badgeTab: AttentionTabs.packagesToPay,
          filled: true,
          onTap: _openBookings,
        ),
      if (widget.onPayments != null)
        AppMoreBox(
          id: 'pay',
          key: const ValueKey('pa.more.pay'),
          icon: Icons.receipt_long_outlined,
          accent: AppAccent.sun,
          title: 'pa_payments'.tr,
          meta: 'pa_payments_sub'.tr,
          filled: true,
          onTap: widget.onPayments!,
        ),
    ];
  }

  Future<void> _logout() async {
    final ok = await Helpers.confirmDialog(context);
    if (ok == true && mounted) await context.read<ProfileProvider>().logout(context);
  }

  Future<void> _deleteAccount() async {
    final ok = await Helpers.confirmDialog(context, title: 'are_you_sure_to_delete_account'.tr, confirm: 'delete'.tr);
    if (ok != true || !mounted) return;
    final re = await askReauth(context); // current password (+ two-step code), S9
    if (re == null || !mounted) return;
    final p = context.read<ProfileProvider>();
    final after = await p.deleteAccount(context, password: re.password, mfaCode: re.mfaCode);
    if (after == null) {
      Helpers.showMessage(p.errorMessage ?? 'generic_error'.tr, isError: true);
      return;
    }
    Helpers.showMessage('your_account_will_deleted_successfully_through_14_days'.tr);
  }

  /// The linked children with their consent state, under the hero (null = none linked).
  Widget? _kids(BuildContext context) {
    ParentLinkProvider? link;
    try {
      link = context.watch<ParentLinkProvider>();
    } on ProviderNotFoundException {
      link = null;
    }
    final kids = [for (final ch in link?.children ?? const <Map<String, dynamic>>[]) if (ch['id'] is num) ch];
    return kids.isEmpty
        ? null
        : AppCard(
            title: 'pa_my_linked_kids'.tr,
            action: Flexible(flex: 0, child: PaTextLink(label: 'pa_link_child'.tr, onTap: widget.onOpenLink)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, ch) in kids.indexed) ...[
                if (i > 0) Divider(height: AppBorder.hairline, thickness: AppBorder.hairline, color: context.colors.kit.line),
                _KidRow(child: ch, onTap: () => paPush<void>(context, ParentChildPage(childId: (ch['id'] as num).toInt()))),
              ],
            ]),
          );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = context.watch<ProfileProvider>();
    // the settings rows are rebuilt on their own page, so the dark-mode switch follows its provider there
    List<Widget> settingsRows(BuildContext cx) {
      final p = cx.watch<ProfileProvider>();
      return [
            const AppLanguageTile(),
            const DisplaySettingsTile(),
            if (GetAppTile.available) const GetAppTile(), // web: the store / installer for this device
            const AppAssistantOpenTile(),
            const AppAssistantBubbleTile(),
            AppSettingsTile(
              icon: Icons.dark_mode_rounded,
              color: c.textDark,
              label: 'dark_mode'.tr,
              trailing: AppSwitch(value: p.darkMode, onChanged: (b) async => await p.changeMode(b), semanticLabel: 'dark_mode'.tr),
            ),
            AppSettingsTile(
              icon: Icons.support_agent_rounded,
              color: c.primary,
              label: 'complaints_and_support'.tr,
              onTap: () => _push(const ComplaintsHubPage()), // D-086: New complaint + My complaints
            ),
          ];
    }

    final tiles = moreTilesOn;
    final page = AppSettingsPage(
      searchHint: 'v8_more_search_parent'.tr,
      drill: true,
      leadBoxes: tiles ? _leadBoxes(context) : const [],
      exitBox: tiles
          ? AppMoreBox(
              id: 'logout',
              key: const ValueKey('profile.logout'),
              icon: DirIcons.logout,
              title: 'logout'.tr,
              meta: 'more_box_logout_meta'.tr,
              danger: true,
              featureKeys: const ['profile.logout', 'profile.exit_group'],
              onTap: _logout,
            )
          : null,
      bleedHeader: _bleed(context, p),
      header: _kids(context),
      groups: [
        AppSettingsGroup(
          id: 'account',
          title: 'account'.tr,
          subtitle: 'more_cat_account_sub'.tr,
          icon: Icons.account_circle_rounded,
          children: [
            const CertVerifyEntryTile(),
            AppSettingsTile(icon: Icons.manage_accounts_rounded, color: c.primary, label: 'update_account'.tr, onTap: _edit),
            AppSettingsTile(
              icon: Icons.lock_reset_rounded,
              color: c.accent2,
              label: 'change_password'.tr,
              onTap: () => _push(const ChangePasswordScreen()),
            ),
            const CalendarEntryTile(),
            const ChatEntryTile(),
            // "Meet now" left the phone top bar (Pa2 draws only messages and the bell there): it lives here now
            ParentComponent(
              featureKey: 'live.quick_meeting',
              child: AppSettingsTile(
                key: const ValueKey('pa.more.meet'),
                icon: Icons.video_call_rounded,
                color: c.primary,
                label: 'course_meet_now'.tr,
                onTap: () => startQuickMeeting(context),
              ),
            ),
            if (tiles)
              AppSettingsTile(
                key: const ValueKey('profile.delete_account'),
                featureKey: 'profile.delete_account',
                icon: Icons.delete_forever_rounded,
                color: c.danger,
                label: 'delete_account_title'.tr,
                danger: true,
                onTap: _deleteAccount,
              ),
          ],
        ),
        AppSettingsGroup(
          id: 'settings',
          section: 1,
          title: 'settings'.tr,
          subtitle: 'more_cat_settings_sub'.tr,
          icon: Icons.settings_rounded,
          childrenBuilder: settingsRows,
          children: settingsRows(context),
        ),
        legalSettingsGroup(context).copyWith(id: 'legal', section: 1, subtitle: 'more_cat_legal_sub'.tr), // privacy policy · terms of service (D-308)
        if (!tiles)
          AppSettingsGroup(
            title: 'exit'.tr,
            icon: DirIcons.exitToApp,
            danger: true,
            children: [
              AppSettingsTile(icon: DirIcons.logout, color: c.danger, label: 'logout'.tr, onTap: _logout),
              AppSettingsTile(icon: Icons.delete_forever_rounded, color: c.danger, label: 'delete_account_title'.tr, onTap: _deleteAccount),
            ],
          ),
      ],
    );
    return AppMoreCategoryHost(groups: () => page.groups, child: page);
  }
}

/// A linked child (Pa2More `.set-row`): the avatar, the name over the grade, the consent in words, a chevron.
class _KidRow extends StatelessWidget {
  const _KidRow({required this.child, required this.onTap});

  final Map<String, dynamic> child;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kit = context.colors.kit;
    final waiting = child['needs_consent'] == true;
    final grade = '${child['grade_name'] ?? ''}';
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
        child: Row(children: [
          PaKidAvatar(id: (child['id'] as num).toInt(), name: '${child['name']}', size: AppTouch.min - AppSpace.xs),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${child['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.row(context).copyWith(fontWeight: FontWeight.w700)),
              if (grade.isNotEmpty) Text(grade, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
            ]),
          ),
          const SizedBox(width: AppSpace.xs),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .34),
            child: Text(
              waiting ? 'pa_waiting_consent'.tr : 'pa_consent_done'.tr,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppType.label(context).copyWith(color: waiting ? kit.warn.ink : kit.ok.ink, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: AppSpace.xs),
          Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: context.colors.textMedium),
        ]),
      ),
    );
  }
}

/// One shortcut card on the More page (Pa2More `.qa`): the icon in its tone, the name, one line, a count or a chevron.
class _MoreShortcut extends StatelessWidget {
  const _MoreShortcut({super.key, required this.icon, required this.tone, required this.title, required this.subtitle, required this.onTap, this.count = 0});

  final IconData icon;
  final KitTone tone;
  final String title, subtitle;
  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpace.md),
      child: Semantics(
        button: true,
        label: count > 0 ? '$title ${appDigits('$count')}' : title,
        child: ExcludeSemantics(
          child: Row(children: [
            paIconBox(icon, tone: tone),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
              ]),
            ),
            const SizedBox(width: AppSpace.xs),
            count > 0 ? AppCountBadge(count: count) : const Icon(Icons.chevron_right_rounded, size: AppIconSize.md),
          ]),
        ),
      ),
    );
  }
}
