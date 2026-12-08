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

import '../../courses/teacher/wizard/wizard_kit.dart' show WzDashedBox;
import '../adm_frame.dart' show AdmLink;
import '../admin_common.dart' show t;
import 'sup_parts_e.dart';

/// Where a home-page section's content comes from.
enum SupSiteSource { live, reviews, protection, build }

/// One section of the public home page.
class SupSiteSection {
  const SupSiteSection(this.id, this.titleKey, this.lineKey, this.icon, this.source);

  /// The section's key on the site (`content.sections[].key`).
  final String id;
  final String titleKey, lineKey;
  final IconData icon;
  final SupSiteSource source;
}

/// The sections of the public home page, in the page's order (landing/src/components/Landing.astro).
const kSupSiteSections = [
  SupSiteSection('showcase', 'a2e_site_sec_showcase', 'a2e_site_sec_showcase_m', Icons.view_carousel_outlined, SupSiteSource.live),
  SupSiteSection('persona', 'a2e_site_sec_persona', 'a2e_site_sec_persona_m', Icons.people_outline_rounded, SupSiteSource.build),
  SupSiteSection('finder', 'a2e_site_sec_finder', 'a2e_site_sec_finder_m', Icons.manage_search_rounded, SupSiteSource.live),
  SupSiteSection('numbers', 'a2e_site_sec_numbers', 'a2e_site_sec_numbers_m', Icons.insights_rounded, SupSiteSource.protection),
  SupSiteSection('features', 'a2e_site_sec_features', 'a2e_site_sec_features_m', Icons.auto_awesome_outlined, SupSiteSource.build),
  SupSiteSection('orgs', 'a2e_site_sec_orgs', 'a2e_site_sec_orgs_m', Icons.apartment_rounded, SupSiteSource.build),
  SupSiteSection('how', 'a2e_site_sec_how', 'a2e_site_sec_how_m', Icons.route_outlined, SupSiteSource.build),
  SupSiteSection('subjects', 'a2e_site_sec_subjects', 'a2e_site_sec_subjects_m', Icons.menu_book_outlined, SupSiteSource.live),
  SupSiteSection('reviews', 'a2e_site_sec_reviews', 'a2e_site_sec_reviews_m', Icons.format_quote_rounded, SupSiteSource.reviews),
  SupSiteSection('faq', 'a2e_site_sec_faq', 'a2e_site_sec_faq_m', Icons.help_outline_rounded, SupSiteSource.build),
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

/// The live preview: a browser frame (or a narrow phone one) with the home page's hero in the words being edited and
/// the platform's own figures. [marked]: the edited words wear the reference's dashed outline.
class SupSitePreviewCard extends StatefulWidget {
  const SupSitePreviewCard({
    super.key,
    required this.name,
    required this.tagline,
    required this.host,
    this.title,
    this.line,
    this.button,
    this.figures = const [],
    this.marked = false,
    this.onOpen,
  });

  final String name, tagline, host;

  /// The hero's words; null = the platform's tagline and the site's own line and button.
  final String? title, line, button;

  /// Figure and label, at most four.
  final List<(String, String)> figures;
  final bool marked;
  final VoidCallback? onOpen;

  @override
  State<SupSitePreviewCard> createState() => _SupSitePreviewCardState();
}

class _SupSitePreviewCardState extends State<SupSitePreviewCard> {
  bool _phone = false;

  Widget _mark(Widget child, {double radius = AppRadius.chip}) {
    if (!widget.marked) return child;
    return WzDashedBox(
      color: context.colors.kit.warmOnDark,
      radius: radius,
      child: Padding(padding: const EdgeInsets.all(AppSpace.xxs), child: child),
    );
  }

  Widget _figures() {
    final c = context.colors;
    Widget box((String, String) f) => Container(
          padding: const EdgeInsets.all(AppSpace.xs),
          decoration: BoxDecoration(
            color: c.heroGlass,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(f.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            Text(f.$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ]),
        );
    return LayoutBuilder(
      builder: (context, b) => supGridOf(b.maxWidth, [for (final f in widget.figures.take(4)) box(f)],
          min: AppSpace.xxxl + AppSpace.xs, max: _phone || b.maxWidth < AppWidth.chip * 2 ? 2 : 4, gap: AppSpace.xs),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = c.kit.role(AppRoleAccent.superAdmin);
    final name = widget.name;
    final title = widget.title ?? (widget.tagline.isEmpty ? name : widget.tagline);
    Widget bone(double f) => FractionallySizedBox(
          widthFactor: f,
          alignment: AlignmentDirectional.centerStart,
          child: Container(height: AppSpace.sm, decoration: BoxDecoration(color: c.kit.line, borderRadius: BorderRadius.circular(AppRadius.pill))),
        );
    Widget block(Color color) => Expanded(
          child: Container(height: AppSpace.xxxl, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.control))),
        );
    Widget dot() => Container(width: AppSpace.xs, height: AppSpace.xs, decoration: BoxDecoration(color: c.textLight.withValues(alpha: .4), shape: BoxShape.circle));
    final frame = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.cardBg,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.divider, width: AppBorder.strong),
        boxShadow: AppShadow.card(context),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        // the address bar
        Container(
          color: c.inputBg,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
          child: Row(children: [
            for (var i = 0; i < 3; i++) ...[if (i > 0) const SizedBox(width: AppSpace.xxs), dot()],
            AppSpace.gapSm,
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
                decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Text(widget.host, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: AppType.meta(context)),
              ),
            ),
            AppSpace.gapSm,
          ]),
        ),
        // the hero
        Container(
          padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.lg, AppSpace.lg, AppSpace.xl),
          decoration: BoxDecoration(gradient: AppHeroSurface.gradientOf(context, AppAreaScope.of(context))),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Flexible(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700))),
              AppSpace.gapXs,
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.xxs),
                  decoration: BoxDecoration(color: role.btnA, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text('a2e_site_preview_start'.tr,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: role.btnFg, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
            AppSpace.gapMd,
            SizedBox(
              width: double.infinity,
              child: _mark(Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context).copyWith(color: c.onHero))),
            ),
            const SizedBox(height: AppSpace.xxs),
            SizedBox(
              width: double.infinity,
              child: _mark(Text(widget.line ?? 'a2e_site_preview_line'.tr,
                  maxLines: 4, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted, height: 1.7))),
            ),
            AppSpace.gapXs,
            _mark(
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs + AppSpace.hair),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [role.btnA, role.btnB]),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(widget.button ?? 'a2e_site_preview_cta'.tr, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: AppType.meta(context).copyWith(color: role.btnFg, fontWeight: FontWeight.w700)),
              ),
              radius: AppRadius.tile,
            ),
            if (widget.figures.isNotEmpty) ...[AppSpace.gapSm, _figures()],
          ]),
        ),
        // the sections under it
        Padding(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            bone(.4),
            AppSpace.gapXs,
            Row(children: [
              block(c.kit.accent(AppAccent.sky).tint),
              AppSpace.gapXs,
              block(c.kit.accent(AppAccent.sun).tint),
              AppSpace.gapXs,
              block(c.kit.accent(AppAccent.grape).tint),
            ]),
            AppSpace.gapXs,
            bone(.6),
          ]),
        ),
      ]),
    );
    return SupBox(
      title: 'a2e_site_preview'.tr,
      trailing: _DeviceSwitch(phone: _phone, onChanged: (v) => setState(() => _phone = v)),
      children: [
        ExcludeSemantics(
          child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: _phone ? AppWidth.chip * 1.5 : double.infinity), child: frame)),
        ),
        if (widget.onOpen != null) ...[
          AppSpace.gapSm,
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AdmLink(label: 'a2e_site_open_site'.tr, onTap: widget.onOpen!),
          ),
        ],
      ],
    );
  }
}

/// Desktop | phone, as two icon pills.
class _DeviceSwitch extends StatelessWidget {
  const _DeviceSwitch({required this.phone, required this.onChanged});

  final bool phone;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget pill(bool value, IconData icon, String label) {
      final on = phone == value;
      return Semantics(
        button: true,
        selected: on,
        label: label,
        child: Material(
          color: on ? c.cardBg : c.cardBg.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            onTap: () => onChanged(value),
            child: SizedBox(
              width: AppTouch.min,
              height: AppSpace.xl,
              child: Icon(icon, size: AppIconSize.sm, color: on ? c.textDark : c.textMedium),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpace.hair + AppBorder.hairline),
      decoration: BoxDecoration(color: c.kit.line, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        pill(false, Icons.desktop_windows_outlined, t('معاينة سطح المكتب', 'Desktop preview')),
        pill(true, Icons.smartphone_rounded, t('معاينة الجوال', 'Phone preview')),
      ]),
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
            Expanded(child: Text(p, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, height: 1.7))),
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
    final initial = name.trim().isEmpty ? '?' : name.withoutTitle.characters.first;
    return Opacity(
      opacity: hidden ? .55 : 1,
      child: Material(
        color: c.inputBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.tile),
          side: BorderSide(color: c.divider, width: AppBorder.strong),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.md, AppSpace.sm, AppSpace.md),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox.square(
                  dimension: AppDashSize.avatarSm,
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
