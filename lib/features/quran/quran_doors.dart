// lib/features/quran/quran_doors.dart — "Start from here" on the Quran home: the suggested next step and the six doors,
// and the card that switches the section on.
//
//   QuranNextStep     the suggested step (today's memorisation of an active plan, or continue reading where the person
//                     stopped): drawn first, across the whole row, with the screen's one highlighted edge
//   QuranDoors        Read · Memorise · Review · Learn · Play · Teachers as large cards (a big icon in a soft seal of the
//                     door's tone, the name, one line); a door without an opener is not drawn. Two across on a phone,
//                     three or four on a wide window
//   quranPlaceLine    "Page 12, Ayah 3": where the person stopped, with surah names only when the index is already here
//   QuranHubOffCard   the student's own switch while it is off (hub.enabled == false, or a 403 `quran_hub_off`). The
//                     state is the server's: it is never kept on the device and never shown to anyone else
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart';
import 'package:flutter_education_app/features/hubs/quran_hub.dart' show QuranSurahIndex;
import 'package:flutter_education_app/features/quran/reader/quran_place.dart';

/// The suggested first card. [id] names its key (`quran.next.<id>`): `today` | `read`.
@immutable
class QuranNextStep {
  const QuranNextStep({required this.id, required this.icon, required this.title, required this.sub, required this.onTap});

  final String id, title, sub;
  final IconData icon;
  final VoidCallback onTap;
}

/// Where the person stopped, as one line. Surah names come from [index] (the one this run already loaded); without
/// it a surah is named by its number, so the home never asks for the index.
String quranPlaceLine(QuranPlace p, QuranSurahIndex? index) {
  if (index != null) return quranStoppedText(p, index);
  return quranJoin([
    p.by == QuranReadBy.surah
        ? 'hub_q_tab_surah_no'.tr.replaceAll('{n}', appDigits('${p.number}'))
        : quranPlaceTitle(p, null),
    if (p.ayah != null) 'hub_q_ayah_n'.tr.replaceAll('{n}', appDigits('${p.ayah}')),
  ]);
}

class QuranDoors extends StatelessWidget {
  const QuranDoors({
    super.key,
    this.onRead,
    this.onMemorize,
    this.onReview,
    this.onLearn,
    this.onGames,
    this.onTeachers,
    this.due = 0,
    this.next,
  });

  final VoidCallback? onRead, onMemorize, onReview, onLearn, onGames, onTeachers;

  /// The ayat due for review (the Review door's line).
  final int due;

  /// The suggested step, drawn first (null: none).
  final QuranNextStep? next;

  /// How many doors share a row in a box [width] wide: two on a phone, three on a tablet, up to five on a wide
  /// window (six stay three and three, seven and more go four to a row).
  static int columnsFor(double width, int n) {
    if (width < Breakpoints.mobile) return 2;
    if (n <= 3) return n < 2 ? 2 : n;
    if (width < Breakpoints.desktop) return 3;
    // one row up to five; six stay three and three, seven and more go four to a row
    return n <= 5 ? n : (n == 6 ? 3 : 4);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final doors = [
      if (onRead != null) _Door('read', Icons.menu_book_rounded, AppAccent.mint, 'hub_q_read_sub'.tr, onRead!),
      if (onMemorize != null) _Door('memo', Icons.event_available_rounded, AppAccent.sky, 'hub_q_memo_sub'.tr, onMemorize!),
      if (onReview != null)
        _Door('review', Icons.event_repeat_rounded, AppAccent.sun,
            due > 0 ? 's7q_due'.tr.replaceAll('{n}', appNumber(due)) : 'hub_q_review_sub'.tr, onReview!,
            hot: due > 0),
      if (onLearn != null) _Door('learn', Icons.lightbulb_outline_rounded, AppAccent.grape, 'hub_q_learn_sub'.tr, onLearn!),
      if (onGames != null) _Door('games', Icons.sports_esports_outlined, AppAccent.pink, 'hub_q_games_sub'.tr, onGames!),
      if (onTeachers != null) _Door('teachers', Icons.school_outlined, AppAccent.lime, 'hub_q_teachers_sub'.tr, onTeachers!),
    ];
    final step = next;
    return Column(
      key: const ValueKey('quran.doors'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            'hub_q_doors'.tr,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: StuHomeType.cardTitle(context).copyWith(color: c.textDark),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(
          builder: (context, box) {
            final phone = box.maxWidth < Breakpoints.mobile;
            // the suggested step: a full row on a phone, the first cell of the grid on a wider window
            final cells = <Widget>[if (step != null && !phone) _NextCard(step: step, upright: true), ...doors];
            final cols = columnsFor(box.maxWidth, cells.length);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (step != null && phone) ...[_NextCard(step: step), const SizedBox(height: AppSpace.sm)],
                for (var i = 0; i < cells.length; i += cols) ...[
                  if (i > 0) const SizedBox(height: AppSpace.sm),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = i; j < i + cols; j++) ...[
                          if (j > i && (j < cells.length || !phone)) const SizedBox(width: AppSpace.sm),
                          // on a phone a last door alone on its row takes the whole of it
                          if (j < cells.length)
                            Expanded(child: cells[j])
                          else if (!phone)
                            const Expanded(child: SizedBox.shrink()),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

/// The big friendly icon in a soft seal of [tone].
class _Seal extends StatelessWidget {
  const _Seal({required this.icon, required this.tone, this.solid = false});

  final IconData icon;
  final KitTone tone;
  final bool solid;

  @override
  Widget build(BuildContext context) => Container(
        width: AppDashSize.disc,
        height: AppDashSize.disc,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: solid ? tone.color : tone.tint, shape: BoxShape.circle),
        child: Icon(icon, size: AppIconSize.xl, color: solid ? context.colors.onHero : tone.ink),
      );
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
    final hotInk = appInkOn(context, c.kit.hotTone.ink, c.cardBg);
    return Semantics(
      button: true,
      label: '$title، $sub',
      onTap: onTap,
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('quran.door.$id'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.primary * 2),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _Seal(icon: icon, tone: c.kit.accent(accent)),
              const SizedBox(height: AppSpace.sm),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: StuHomeType.cardTitle(context).copyWith(color: c.textDark),
              ),
              const SizedBox(height: AppSpace.xxs),
              Text(
                sub,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: StuHomeType.meta(context).copyWith(
                  color: hot ? hotInk : c.textMedium,
                  fontWeight: hot ? FontWeight.w700 : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The suggested step: the seal filled with the area's colour, "Suggested", the title, the line and the way forward.
/// [upright]: a cell of the grid (the doors' shape); otherwise a full row.
class _NextCard extends StatelessWidget {
  const _NextCard({required this.step, this.upright = false});

  final QuranNextStep step;
  final bool upright;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final area = AppAreaScope.of(context);
    final seal = _Seal(icon: step.icon, tone: area.tone, solid: true);
    // arrow_forward turns with the reading direction by itself
    final arrow = Icon(Icons.arrow_forward_rounded, size: AppIconSize.lg, color: appInkOn(context, area.ink, c.cardBg));
    final words = <Widget>[
      AppStatusBadge(label: 'hub_q_tab_next'.tr, tone: AppTone.success, icon: Icons.auto_awesome_rounded, dense: true),
      const SizedBox(height: AppSpace.xxs),
      Text(
        step.title,
        maxLines: upright ? 1 : 2,
        overflow: TextOverflow.ellipsis,
        style: StuHomeType.cardTitle(context).copyWith(color: c.textDark),
      ),
      Text(
        step.sub,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: StuHomeType.meta(context).copyWith(color: c.textMedium),
      ),
    ];
    return Semantics(
      button: true,
      label: '${'hub_q_tab_next'.tr}: ${step.title}، ${step.sub}',
      onTap: step.onTap,
      excludeSemantics: true,
      child: AppCard(
        key: ValueKey('quran.next.${step.id}'),
        highlight: true,
        onTap: step.onTap,
        child: upright
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(children: [seal, const Spacer(), arrow]),
                  const SizedBox(height: AppSpace.sm),
                  ...words,
                ],
              )
            : Row(
                children: [
                  seal,
                  const SizedBox(width: AppSpace.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: words),
                  ),
                  const SizedBox(width: AppSpace.xs),
                  arrow,
                ],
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
