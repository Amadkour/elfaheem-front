// lib/features/quran/quran_doors.dart — the Quran home's six doors and the card that switches the section on.
//
//   QuranDoors        Read · Memorise · Review · Learn · Play · Teachers; a door without an opener is not drawn
//   QuranHubOffCard   the student's own switch while it is off (hub.enabled == false, or a 403 `quran_hub_off`). The
//                     state is the server's: it is never kept on the device and never shown to anyone else
// Look: the tiles of "Your daily lessons" (Stu2Quran `screen=quran`).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;

class QuranDoors extends StatelessWidget {
  const QuranDoors({super.key, this.onRead, this.onMemorize, this.onReview, this.onLearn, this.onGames, this.onTeachers, this.due = 0});

  final VoidCallback? onRead, onMemorize, onReview, onLearn, onGames, onTeachers;

  /// The ayat due for review (the Review door's line).
  final int due;

  @override
  Widget build(BuildContext context) {
    final doors = [
      if (onRead != null) _Door('read', Icons.menu_book_rounded, AppAccent.mint, 'hub_q_read_sub'.tr, onRead!),
      if (onMemorize != null) _Door('memo', Icons.event_available_rounded, AppAccent.sky, 'hub_q_memo_sub'.tr, onMemorize!),
      if (onReview != null)
        _Door('review', Icons.event_repeat_rounded, AppAccent.sun, due > 0 ? 's7q_due'.tr.replaceAll('{n}', appNumber(due)) : 'hub_q_review_sub'.tr, onReview!,
            hot: due > 0),
      if (onLearn != null) _Door('learn', Icons.lightbulb_outline_rounded, AppAccent.grape, 'hub_q_learn_sub'.tr, onLearn!),
      if (onGames != null) _Door('games', Icons.sports_esports_outlined, AppAccent.pink, 'hub_q_games_sub'.tr, onGames!),
      if (onTeachers != null) _Door('teachers', Icons.school_outlined, AppAccent.lime, 'hub_q_teachers_sub'.tr, onTeachers!),
    ];
    return AppCard(
      key: const ValueKey('quran.doors'),
      title: 'hub_q_doors'.tr,
      child: LayoutBuilder(builder: (context, box) {
        // three in a row where they fit (four doors: one row of four), two on a phone
        final wide = box.maxWidth >= Breakpoints.mobile;
        final cols = !wide ? 2 : (doors.length == 4 || doors.length == 2 ? doors.length : 3);
        return Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < doors.length; i += cols) ...[
            if (i > 0) const SizedBox(height: AppSpace.sm),
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var j = i; j < i + cols; j++) ...[
                  if (j > i) const SizedBox(width: AppSpace.sm),
                  // a last door alone on its row takes the whole of it
                  if (j < doors.length) Expanded(child: doors[j]) else if (wide) const Expanded(child: SizedBox.shrink()),
                ],
              ]),
            ),
          ],
        ]);
      }),
    );
  }
}

class _Door extends StatelessWidget {
  const _Door(this.id, this.icon, this.accent, this.sub, this.onTap, {this.hot = false});

  final String id, sub;
  final IconData icon;
  final AppAccent accent;
  final VoidCallback onTap;

  /// The line asks for something today.
  final bool hot;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = 'hub_q_$id'.tr;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.mobile;
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(color: c.textDark)),
      Text(sub,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(
              color: hot ? appInkOn(context, c.kit.hotTone.ink, c.kit.well) : c.textMedium, fontWeight: hot ? FontWeight.w700 : null)),
    ]);
    final box = AppIconBox(icon: icon, tone: c.kit.accent(accent));
    return Semantics(
      button: true,
      label: '$title، $sub',
      excludeSemantics: true,
      child: Material(
        color: c.kit.well,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.tile), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('quran.door.$id'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: wide
                ? Row(children: [box, const SizedBox(width: AppSpace.sm), Expanded(child: text)])
                : Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    box,
                    const SizedBox(height: AppSpace.xs),
                    text,
                  ]),
          ),
        ),
      ),
    );
  }
}

/// The section is off for this student: what it holds, and its switch.
class QuranHubOffCard extends StatelessWidget {
  const QuranHubOffCard({super.key, required this.onTurnOn, this.busy = false});

  final VoidCallback onTurnOn;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      key: const ValueKey('quran.hub.off'),
      title: 'hub_q_off_title'.tr,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text('hub_q_off_sub'.tr, style: AppType.body(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.sm),
        AppSwitchTile(
          key: const ValueKey('quran.hub.switch'),
          icon: Icons.menu_book_rounded,
          title: 'hub_q_off_switch'.tr,
          value: busy,
          onChanged: busy ? null : (v) => v ? onTurnOn() : null,
        ),
        const SizedBox(height: AppSpace.xs),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.lock_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('hub_q_off_private'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
        ]),
      ]),
    );
  }
}
