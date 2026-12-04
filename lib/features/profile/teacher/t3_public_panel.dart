// lib/features/profile/teacher/t3_public_panel.dart
//
// The teacher's own public page controls on the hero (Tea2Account public): one glass panel with "Public" as a switch,
// the sections as glass chips (the shown ones filled), then Edit profile (the page's one filled button) and Share.
// Under the hero a slim card keeps the link, Documents and Account. Plain values: the screen does the calls.
//
//   T3PublicHeroPanel(isPublic: …, status: …, sections: [(key, label, on)], onPublic: …, onSection: …, onEdit: …)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/profile/teacher/t2b_parts.dart';

/// A section's short name for a hero chip.
String t3SectionChipLabel(String key) => switch (key) {
  'bio' => t('النبذة', 'About'),
  'stats' => t('الأرقام', 'Figures'),
  'courses' => t('الدورات', 'Courses'),
  'growth' => t('النمو', 'Growth'),
  'reviews' => t('التقييمات', 'Ratings'),
  _ => key,
};

class T3PublicHeroPanel extends StatelessWidget {
  const T3PublicHeroPanel({
    super.key,
    required this.isPublic,
    required this.sections,
    required this.onPublic,
    required this.onSection,
    this.status,
    this.busy = false,
    this.onEdit,
    this.onShare,
  });

  final bool isPublic;

  /// Why the page is not reachable right now (private, username not confirmed, …); null = it is.
  final String? status;

  /// Each section the person may show: its key, its chip label and whether it shows.
  final List<(String, String, bool)> sections;
  final bool busy;
  final ValueChanged<bool> onPublic;
  final void Function(String key, bool value) onSection;
  final VoidCallback? onEdit, onShare;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('t3.public.panel'),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final toggles = Wrap(
            spacing: AppSpace.xs,
            runSpacing: AppSpace.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppSwitch(
                    value: isPublic,
                    onChanged: busy ? null : onPublic,
                    semanticLabel: t('ظاهر للعامة', 'Public'),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    t('ظاهر للعامة', 'Public'),
                    style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: AppSpace.xs),
                ],
              ),
              for (final (k, label, on) in sections)
                T2bHeroChip(
                  key: ValueKey('t3.public.section.$k'),
                  label: label,
                  selected: on,
                  onTap: busy ? null : () => onSection(k, !on),
                ),
            ],
          );
          final note = status == null
              ? null
              : Text(status!, style: AppType.meta(context).copyWith(color: c.onHeroMuted));
          final buttons = onEdit == null && onShare == null
              ? null
              : Wrap(
                  spacing: AppSpace.sm,
                  runSpacing: AppSpace.xs,
                  children: [
                    if (onEdit != null)
                      AppButton.primary(
                        key: const ValueKey('t3.public.edit'),
                        label: t('تعديل الملف', 'Edit profile'),
                        icon: Icons.edit_outlined,
                        onPressed: onEdit,
                      ),
                    if (onShare != null)
                      T2bHeroButton(label: t('مشاركة', 'Share'), icon: Icons.qr_code_2_rounded, onTap: onShare!),
                  ],
                );
          // wide: the toggles and the buttons on one line (Tea2Account public); phones: the buttons under them
          if (box.maxWidth >= AppWidth.form.max && buttons != null) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: toggles),
                    const SizedBox(width: AppSpace.md),
                    buttons,
                  ],
                ),
                if (note != null) ...[const SizedBox(height: AppSpace.xs), note],
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              toggles,
              if (note != null) ...[const SizedBox(height: AppSpace.xs), note],
              if (buttons != null) ...[const SizedBox(height: AppSpace.sm), buttons],
            ],
          );
        },
      ),
    );
  }
}

/// The slim card under the hero: the public link, Documents and Account.
class T3PublicLinksCard extends StatelessWidget {
  const T3PublicLinksCard({super.key, this.link, this.onDocuments, this.onAccount});

  final String? link;
  final VoidCallback? onDocuments, onAccount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (link == null && onDocuments == null && onAccount == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.sm),
      child: AppCard(
        key: const ValueKey('t3.public.links'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (link != null)
              Row(
                children: [
                  Icon(Icons.link_rounded, size: AppIconSize.md, color: c.textMedium),
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Text(
                      link!.replaceFirst('https://', ''),
                      textDirection: TextDirection.ltr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: c.primary),
                    ),
                  ),
                ],
              ),
            if (link != null && (onDocuments != null || onAccount != null)) const SizedBox(height: AppSpace.xs),
            if (onDocuments != null || onAccount != null)
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.xxs,
                children: [
                  if (onDocuments != null)
                    AppButton.ghost(
                      label: t('الوثائق والشهادات', 'Documents & credentials'),
                      icon: Icons.badge_rounded,
                      onPressed: onDocuments,
                      size: AppButtonSize.sm,
                    ),
                  if (onAccount != null)
                    AppButton.ghost(
                      label: t('الحساب والإعدادات', 'Account & settings'),
                      icon: Icons.settings_rounded,
                      onPressed: onAccount,
                      size: AppButtonSize.sm,
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
