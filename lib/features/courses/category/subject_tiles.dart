// lib/features/courses/category/subject_tiles.dart — the redesign's subject tiles (Stu1Discover?screen=explore).
//
//   SubjectTile(name:, onTap:)          one subject: its colour (the same on every screen), a glass glyph box, the
//                                       name and an optional count; a large faint glyph on the bottom-start corner
//   SubjectsCard(categories:, onOpen:)  "Subjects" in one card: a grid of tiles (2 on a phone, 4 wide) and
//                                       "All subjects" at the head
//
// Plain values only. The subject's colour comes from the server name through courseSubjectKeyOf.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/theme/kit_palette.dart' show KitTone;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_subject_colors.dart' show kSubjectKeys;
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppDeal, AppJelly;
import 'package:flutter_education_app/features/courses/category/categories_provider.dart' show CategoryModel;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon, courseSubjectKeyOf;
import 'package:flutter_education_app/features/courses/course_filters.dart' show courseCountText;

/// The glyph of a subject by its own name: a tile whose colour was only borrowed (History on the chemistry tone) must
/// not borrow the flask with it.
IconData subjectNameIcon(String name) {
  final n = name.toLowerCase();
  bool has(List<String> xs) => xs.any(n.contains);
  if (has(['تاريخ', 'history'])) return Icons.history_edu_rounded;
  if (has(['جغراف', 'geograph', 'اجتماعي', 'social'])) return Icons.public_rounded;
  if (n.trim() == 'العلوم' || n.trim() == 'علوم' || n.trim() == 'science') return Icons.science_rounded;
  return courseSubjectIcon(courseSubjectKeyOf(name));
}

class SubjectTile extends StatelessWidget {
  const SubjectTile({super.key, required this.name, this.count, this.onTap, this.index = 0, this.toneKey, this.tinted = false});

  /// The subject key whose colour the tile wears (default: read from [name]); [subjectToneKeys] cycles the kit's set
  /// over names no subject is found for.
  final String? toneKey;

  /// The guest home's form (Stu1Public): the subject's soft tint, a solid 40 px icon box centred over the name.
  final bool tinted;

  final String name;

  /// "24 courses" when the server sends a count.
  final String? count;
  final VoidCallback? onTap;

  /// The tile's place in its grid (the deal's stagger).
  final int index;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final key = toneKey ?? courseSubjectKeyOf(name);
    final s = c.kit.subject(key);
    final icon = subjectNameIcon(name);
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    if (tinted) return _tinted(context, s, icon, radius);
    return AppDeal(
      index: index,
      group: 'subjects',
      child: Semantics(
        button: onTap != null,
        label: count == null ? name : '$name, $count',
        excludeSemantics: true,
        child: AppJelly(
          wide: true,
          child: Material(
            color: s.tone.color,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Ink(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.topEnd,
                    end: AlignmentDirectional.bottomStart,
                    colors: [Color.lerp(s.tone.color, c.onHero, .18)!, s.tone.color],
                  ),
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: AppDashSize.courseTile / 2 + AppSpace.lg),
                  child: Stack(children: [
                    PositionedDirectional(
                      end: -AppSpace.md,
                      bottom: -AppSpace.lg,
                      child: Transform.rotate(
                        angle: -.2,
                        child: Icon(icon, size: AppDashSize.ring + AppSpace.lg, color: s.fg.withValues(alpha: .16)),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Container(
                          width: AppDashSize.glyph,
                          height: AppDashSize.glyph,
                          decoration: BoxDecoration(
                            color: s.fg.withValues(alpha: .2),
                            borderRadius: BorderRadius.circular(AppRadius.glyph),
                          ),
                          child: Icon(icon, size: AppIconSize.md, color: s.fg),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: s.fg)),
                        if (count != null) ...[
                          const SizedBox(height: AppSpace.xxs),
                          Text(count!, style: AppType.meta(context).copyWith(color: s.fg.withValues(alpha: .85))),
                        ],
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tinted(BuildContext context, ({KitTone tone, Color fg}) s, IconData icon, BorderRadius radius) {
    return AppDeal(
      index: index,
      group: 'subjects',
      child: Semantics(
        button: onTap != null,
        label: count == null ? name : '$name, $count',
        excludeSemantics: true,
        child: AppJelly(
          wide: true,
          child: Material(
            color: s.tone.tint,
            shape: RoundedRectangleBorder(borderRadius: radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppDashSize.courseTile / 2 + AppSpace.lg),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.md),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: AppTouch.min,
                      height: AppTouch.min,
                      decoration: BoxDecoration(color: s.tone.color, borderRadius: BorderRadius.circular(AppRadius.glyph)),
                      child: Icon(icon, size: AppIconSize.md, color: s.fg),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(name,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: s.tone.ink, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The subject key of each name: its own colour when a subject is found, else the next key of the kit's set that no
/// name of the list wears yet (cycling when the set runs out), so a list of unknown subjects is never one grey.
List<String> subjectToneKeys(List<String> names) {
  final known = [for (final n in names) courseSubjectKeyOf(n)];
  final pool = [for (final k in kSubjectKeys) if (k != 'other' && !known.contains(k)) k];
  final all = [for (final k in kSubjectKeys) if (k != 'other') k];
  var next = 0;
  return [
    for (final k in known)
      if (k != 'other') k else (pool.isNotEmpty ? pool[next++ % pool.length] : all[next++ % all.length]),
  ];
}

/// "Subjects": up to [max] subject tiles in a grid, "All subjects" at the head.
class SubjectsCard extends StatelessWidget {
  const SubjectsCard({super.key, required this.categories, required this.onOpen, this.onAll, this.max = 8, this.tinted = false});

  /// The guest home's form: soft tint tiles, three to a row on every width.
  final bool tinted;

  final List<CategoryModel> categories;
  final ValueChanged<CategoryModel> onOpen;
  final VoidCallback? onAll;
  final int max;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final ar = AppConfig.lang == 'ar';
    final shown = categories.take(max).toList();
    final keys = subjectToneKeys([for (final x in shown) ar ? (x.nameAr.isNotEmpty ? x.nameAr : x.nameEn) : (x.nameEn.isNotEmpty ? x.nameEn : x.nameAr)]);
    final ink = AppAreaScope.of(context).ink;
    final link = onAll == null
        ? null
        : TextButton(
            onPressed: onAll,
            style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), foregroundColor: ink),
            child: Text('sa_explore_all_subjects'.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: ink)),
          );
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        // five subjects stand in one row on a wide card, never four and one alone
        final cols = tinted ? 3 : (box.maxWidth >= 900 ? (shown.length == 5 ? 5 : 4) : (box.maxWidth >= 560 ? 3 : 2));
        final w = (box.maxWidth - AppSpace.sm * (cols - 1)) / cols;
        final grid = Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
          for (var i = 0; i < shown.length; i++)
            SizedBox(
              // an odd last tile of a two-column grid takes the row
              width: cols == 2 && i == shown.length - 1 && shown.length.isOdd ? box.maxWidth : w,
              child: SubjectTile(
                index: i,
                tinted: tinted,
                toneKey: keys[i],
                name: ar ? (shown[i].nameAr.isNotEmpty ? shown[i].nameAr : shown[i].nameEn) : (shown[i].nameEn.isNotEmpty ? shown[i].nameEn : shown[i].nameAr),
                count: shown[i].coursesCount == null || shown[i].coursesCount! <= 0 ? null : courseCountText(shown[i].coursesCount!),
                onTap: () => onOpen(shown[i]),
              ),
            ),
        ]);
        // the head: "Subjects" and "All subjects" (the link gives way first on a narrow card)
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text('sa_explore_subjects'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
            // the link keeps its own width at the end (a Flexible would split the row with the title)
            if (link != null) ...[
              const SizedBox(width: AppSpace.xs),
              ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth / 2), child: link),
            ],
          ]),
          const SizedBox(height: AppSpace.sm),
          grid,
        ]);
      }),
    );
  }
}
