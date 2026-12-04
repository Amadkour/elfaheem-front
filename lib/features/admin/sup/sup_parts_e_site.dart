// lib/features/admin/sup/sup_parts_e_site.dart
//
// The pieces of the reference's SupSite pages (the website's home page and About & terms) drawn with the kit:
//
//   SupSiteSection / SupSiteSectionsCard   the sections of the public home page, each with where its content comes
//                                          from (live platform data, a tab of this page, or the site's build)
//   SupSitePreviewCard                     the live preview: a browser frame with the home page's hero, the
//                                          platform's own name and tagline (AppIdentity), and "Open the site"
//   SupBullets                             "At a glance" points
//   SupPersonTile                          a team member: the photo or initial, the name, the role
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';

import 'sup_parts_e.dart';

/// Where a home-page section's content comes from.
enum SupSiteSource { live, reviews, protection, build }

/// One section of the public home page.
class SupSiteSection {
  const SupSiteSection(this.titleKey, this.lineKey, this.icon, this.source);

  final String titleKey, lineKey;
  final IconData icon;
  final SupSiteSource source;
}

/// The sections of the public home page, in the page's order (landing/src/components/Landing.astro).
const kSupSiteSections = [
  SupSiteSection('a2e_site_sec_showcase', 'a2e_site_sec_showcase_m', Icons.view_carousel_outlined, SupSiteSource.live),
  SupSiteSection('a2e_site_sec_persona', 'a2e_site_sec_persona_m', Icons.people_outline_rounded, SupSiteSource.build),
  SupSiteSection('a2e_site_sec_finder', 'a2e_site_sec_finder_m', Icons.manage_search_rounded, SupSiteSource.live),
  SupSiteSection('a2e_site_sec_numbers', 'a2e_site_sec_numbers_m', Icons.insights_rounded, SupSiteSource.protection),
  SupSiteSection('a2e_site_sec_features', 'a2e_site_sec_features_m', Icons.auto_awesome_outlined, SupSiteSource.build),
  SupSiteSection('a2e_site_sec_orgs', 'a2e_site_sec_orgs_m', Icons.apartment_rounded, SupSiteSource.build),
  SupSiteSection('a2e_site_sec_how', 'a2e_site_sec_how_m', Icons.route_outlined, SupSiteSource.build),
  SupSiteSection('a2e_site_sec_subjects', 'a2e_site_sec_subjects_m', Icons.menu_book_outlined, SupSiteSource.live),
  SupSiteSection('a2e_site_sec_reviews', 'a2e_site_sec_reviews_m', Icons.format_quote_rounded, SupSiteSource.reviews),
  SupSiteSection('a2e_site_sec_faq', 'a2e_site_sec_faq_m', Icons.help_outline_rounded, SupSiteSource.build),
];

/// The home page's sections: each row says where its content comes from; a row edited on this page opens its tab.
class SupSiteSectionsCard extends StatelessWidget {
  const SupSiteSectionsCard({super.key, required this.reviews, required this.onOpen});

  /// How many reviews are featured: the reviews section is hidden on the site while it is 0.
  final int reviews;

  /// Opens the tab that edits a section (reviews, protection).
  final ValueChanged<SupSiteSource> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SupBox(
      title: 'a2e_site_sections'.tr,
      trailing: Text('a2e_site_sections_order'.tr, style: AppType.meta(context)),
      children: [
        for (var i = 0; i < kSupSiteSections.length; i++)
          Builder(builder: (context) {
            final s = kSupSiteSections[i];
            final hidden = s.source == SupSiteSource.reviews && reviews == 0;
            final (label, tone) = switch (s.source) {
              SupSiteSource.live => ('a2e_site_src_live'.tr, AppTone.success),
              SupSiteSource.reviews => (hidden ? 'a2e_site_src_hidden'.tr : 'a2e_site_src_here'.tr, hidden ? AppTone.neutral : AppTone.info),
              SupSiteSource.protection => ('a2e_site_src_here'.tr, AppTone.info),
              SupSiteSource.build => ('a2e_site_src_build'.tr, AppTone.neutral),
            };
            final editable = s.source == SupSiteSource.reviews || s.source == SupSiteSource.protection;
            return SupRow(
              last: i == kSupSiteSections.length - 1,
              onTap: editable ? () => onOpen(s.source) : null,
              children: [
                Opacity(opacity: hidden ? .5 : 1, child: SupGlyph(s.icon, tone: AppTone.neutral)),
                Expanded(
                  child: Opacity(
                    opacity: hidden ? .55 : 1,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(s.titleKey.tr, style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                      Text(s.lineKey.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                    ]),
                  ),
                ),
                Flexible(child: AppStatusBadge(label: label, tone: tone, dense: true)),
                if (editable) Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textLight),
              ],
            );
          }),
      ],
    );
  }
}

/// The live preview: a browser frame with the home page's hero in the platform's own name and tagline.
class SupSitePreviewCard extends StatelessWidget {
  const SupSitePreviewCard({super.key, required this.name, required this.tagline, required this.host, this.onOpen});

  final String name, tagline, host;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(AppRoleAccent.superAdmin);
    Widget bone(double f, {double h = AppSpace.xs}) => FractionallySizedBox(
          widthFactor: f,
          alignment: AlignmentDirectional.centerStart,
          child: Container(height: h, decoration: BoxDecoration(color: c.divider, borderRadius: BorderRadius.circular(AppRadius.pill))),
        );
    Widget block(Color color) => Expanded(
          child: Container(height: AppSpace.xxxl, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.card))),
        );
    return SupBox(
      title: 'a2e_site_preview'.tr,
      children: [
        ExcludeSemantics(
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.tile),
              border: Border.all(color: c.divider, width: AppBorder.hairline),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              // the address bar
              Container(
                color: c.inputBg,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                      decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
                      child: Text(host, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: AppType.meta(context)),
                    ),
                  ),
                  AppSpace.gapSm,
                  for (var i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(width: AppSpace.xxs),
                    Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: c.divider, shape: BoxShape.circle)),
                  ],
                ]),
              ),
              // the hero
              Container(
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topStart,
                    end: AlignmentDirectional.bottomEnd,
                    colors: [role.heroA, role.heroEnd],
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                    ),
                    Flexible(child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                      decoration: BoxDecoration(color: role.btnA, borderRadius: BorderRadius.circular(AppRadius.pill)),
                      child: Text('a2e_site_preview_start'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: role.btnFg, fontWeight: FontWeight.w700)),
                    )),
                  ]),
                  AppSpace.gapSm,
                  Text(tagline.isEmpty ? name : tagline,
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: AppType.section(context).copyWith(color: c.onHero)),
                  AppSpace.gapXs,
                  Text('a2e_site_preview_line'.tr, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                  AppSpace.gapSm,
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [role.btnA, role.btnB]),
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Text('a2e_site_preview_cta'.tr, style: AppType.meta(context).copyWith(color: role.btnFg, fontWeight: FontWeight.w700)),
                  ),
                ]),
              ),
              // the sections under it
              Padding(
                padding: const EdgeInsets.all(AppSpace.sm),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  bone(.4),
                  AppSpace.gapSm,
                  Row(children: [
                    block(c.kit.accent(AppAccent.sky).tint),
                    AppSpace.gapXs,
                    block(c.kit.accent(AppAccent.sun).tint),
                    AppSpace.gapXs,
                    block(c.kit.accent(AppAccent.grape).tint),
                  ]),
                  AppSpace.gapSm,
                  bone(.6),
                ]),
              ),
            ]),
          ),
        ),
        if (onOpen != null) ...[
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.ghost(label: 'a2e_site_open_site'.tr, icon: Icons.open_in_new_rounded, size: AppButtonSize.sm, onPressed: onOpen),
          ),
        ],
      ],
    );
  }
}

/// "At a glance" points: a small heading, then one bullet per point.
class SupBullets extends StatelessWidget {
  const SupBullets({super.key, required this.points, this.title});

  final List<String> points;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (title != null) ...[Text(title!, style: AppType.meta(context)), AppSpace.gapXs],
      for (final p in points)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xxs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.xs),
              child: Container(width: AppSpace.xxs, height: AppSpace.xxs, decoration: BoxDecoration(color: c.textDark, shape: BoxShape.circle)),
            ),
            AppSpace.gapSm,
            Expanded(child: Text(p, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.textDark))),
          ]),
        ),
    ]);
  }
}

/// A team member: the photo (or the initial on the role tint), the name, the role; [menu] at the top end.
class SupPersonTile extends StatelessWidget {
  const SupPersonTile({super.key, required this.name, required this.role, this.photo, this.menu, this.onTap, this.hidden = false});

  final String name, role;
  final Widget? photo;
  final Widget? menu;
  final VoidCallback? onTap;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final k = c.kit.role(AppRoleAccent.superAdmin);
    final initial = name.trim().isEmpty ? '?' : name.trim().characters.first;
    return Opacity(
      opacity: hidden ? .55 : 1,
      child: Material(
        color: c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: c.divider, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.md, AppSpace.sm, AppSpace.md),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(
                  dimension: AppDashSize.ringSm,
                  child: photo ??
                      DecoratedBox(
                        decoration: BoxDecoration(gradient: LinearGradient(colors: [k.btnA, k.btnB]), shape: BoxShape.circle),
                        child: Center(
                          child: Text(initial, style: AppType.section(context).copyWith(color: k.btnFg)),
                        ),
                      ),
                ),
                AppSpace.gapXs,
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                    style: AppType.row(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                Text(role, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: AppType.meta(context)),
              ]),
            ),
            if (menu != null) PositionedDirectional(top: 0, end: 0, child: menu!),
          ]),
        ),
      ),
    );
  }
}
