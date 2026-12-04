// lib/features/home/teacher/t1_home_cards.dart — the cards of the teacher's home body (Tea1Home.dc.html, v7), plain
// values only (no provider, no network) so the layout harness and the renders draw them as they are.
//
//   T1CardHead     a card's head: the title, its pills (counts), the link at the end
//   T1TasksCard    "مهامك": the to-do tiles in the card with the brand's two-tone edge, and the line that says how
//                  the list builds itself
//   T1TodayCard    "حصص اليوم": a time column, a coloured bar, the class; the running one is a tinted block with
//                  "Enter the room" under it
//   T1MoneyCard    "فلوسك": the bank-transfer receipts and the payout on its way, each a row that opens its page
//   T1FigureCard   a wide hero figure: its glyph and label, the value, and a small picture under it
//   T1WeekBars     the next seven days as bars (the "Upcoming classes" figure)
//   T1Stars        the rating as five stars
//
// Colours come from `context.colors` and the kit roles; nothing here knows the reference's palette.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart';
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_widgets.dart';

/// A small count pill in a card's head ("2 urgent" in the danger tint, "9 in all" quiet).
class T1CountPill extends StatelessWidget {
  const T1CountPill({super.key, required this.text, this.tone});
  final String text;

  /// null = the quiet neutral pill.
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fill = tone == null ? c.inputBg : appTintOn(context, tone!);
    final ink = tone == null ? c.textMedium : appInkOn(context, tone!, fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(appDigits(text), maxLines: 1, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
    );
  }
}

/// A card's head: [title], its [pills], and [link] at the end (null = none).
class T1CardHead extends StatelessWidget {
  const T1CardHead({super.key, required this.title, this.pills = const [], this.link, this.onLink});
  final String title;
  final List<Widget> pills;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(children: [
      Expanded(
        child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Semantics(
            header: true,
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
          ),
          ...pills,
        ]),
      ),
      if (link != null && onLink != null)
        Flexible(child: TextButton(
          onPressed: onLink,
          style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs)),
          child: Text(link!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: appInk(context, c.primary), fontWeight: FontWeight.w600)),
        )),
    ]);
  }
}

/// A white body card of the home (the kit's raised card, the home's padding).
class T1Card extends StatelessWidget {
  const T1Card({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(padding: const EdgeInsets.all(AppSpace.md), child: child);
}

/// "مهامك" (Tea1Home): the head (the title, "n urgent", "n in all", "See all"), the top to-dos as tiles, and the note
/// on how the list builds itself. The card wears the brand's two-tone edge: it is the home's one main card.
class T1TasksCard extends StatelessWidget {
  const T1TasksCard({
    super.key,
    required this.list,
    required this.onOpenItem,
    required this.onMenu,
    required this.onSeeAll,
    this.wide = false,
    this.max = 4,
  });

  final TodoList list;
  final void Function(TodoItem) onOpenItem;
  final void Function(TodoItem, TodoMenu) onMenu;
  final VoidCallback? onSeeAll;
  final bool wide;
  final int max;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = list.items.take(max).toList();
    final high = list.highCount;
    return T1EdgeCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(
          title: 'home_tasks'.tr,
          pills: [
            if (high > 0) T1CountPill(text: 't1_hm_urgent_n'.tr.replaceAll('{n}', '$high'), tone: c.danger),
            T1CountPill(text: 't1_hm_all_n'.tr.replaceAll('{n}', '${list.totalCount}')),
          ],
          link: 'todo_see_all'.tr,
          onLink: onSeeAll,
        ),
        const SizedBox(height: AppSpace.sm),
        LayoutBuilder(builder: (context, box) {
          final roomy = wide || box.maxWidth >= kT1TileRoomy;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < top.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpace.sm),
              TodoHomeTile(item: top[i], wide: roomy, onOpen: () => onOpenItem(top[i]), onMenu: (m) => onMenu(top[i], m)),
            ],
          ]);
        }),
        const SizedBox(height: AppSpace.sm),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.bolt_rounded, size: AppIconSize.sm, color: c.textLight),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text('t1_hm_tasks_note'.tr, style: AppType.meta(context).copyWith(color: c.textLight, height: 1.5))),
        ]),
      ]),
    );
  }
}

/// From this width a to-do tile puts its action beside the text (the wide card).
const double kT1TileRoomy = AppWidth.control;

/// The home's main card: the card surface inside a thin edge that runs from the primary to the accent.
class T1EdgeCard extends StatelessWidget {
  const T1EdgeCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final outer = BorderRadius.circular(AppRadius.cardWide);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: outer,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [c.primary.withValues(alpha: .55), c.accent.withValues(alpha: .75)],
        ),
        boxShadow: AppShadow.card(context),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppBorder.strong),
        child: Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.cardWide - AppBorder.strong)),
          child: child,
        ),
      ),
    );
  }
}

/// One class of today on the home.
class T1TodayRow {
  const T1TodayRow({required this.start, required this.end, required this.title, this.subtitle, this.live = false, this.onTap, this.onEnter, this.onEnterLongPress});
  final String start, end, title;
  final String? subtitle;
  final bool live;
  final VoidCallback? onTap, onEnter, onEnterLongPress;
}

/// "حصص اليوم" (Tea1Home): the head (title, count, "Schedule"), then one line per class — the time column, a coloured
/// bar, the class and its line; the running class is a tinted block with "Live now" and "Enter the room". A free day is
/// one line ([empty]).
class T1TodayCard extends StatelessWidget {
  const T1TodayCard({super.key, required this.rows, this.empty, this.onSchedule});
  final List<T1TodayRow> rows;
  final String? empty;
  final VoidCallback? onSchedule;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bars = [c.primary, c.accent2, c.accent, c.success];
    var k = 0;
    return T1Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(
          title: 't1_hm_today'.tr,
          pills: [if (rows.isNotEmpty) T1CountPill(text: '${rows.length}')],
          link: onSchedule == null ? null : 'home_schedule_link'.tr,
          onLink: onSchedule,
        ),
        const SizedBox(height: AppSpace.sm),
        if (rows.isEmpty)
          Text(empty ?? 'home_no_sessions_today'.tr, style: AppType.body(context).copyWith(color: c.textMedium))
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            rows[i].live ? _LiveRow(row: rows[i]) : _Row(row: rows[i], bar: bars[k++ % bars.length]),
          ],
      ]),
    );
  }
}

class _Times extends StatelessWidget {
  const _Times({required this.row});
  final T1TodayRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(row.start, maxLines: 1, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
      Text(row.end, maxLines: 1, style: AppType.meta(context).copyWith(color: c.textLight)),
    ]);
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.row});
  final T1TodayRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      Text(row.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark, height: 1.3)),
      if ((row.subtitle ?? '').isNotEmpty)
        Text(row.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight)),
    ]);
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row, required this.bar});
  final T1TodayRow row;
  final Color bar;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: row.onTap,
        borderRadius: AppRadius.cardAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.sm),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _Times(row: row),
                const SizedBox(width: AppSpace.sm),
                Container(width: AppSpace.xxs, decoration: BoxDecoration(color: bar, borderRadius: BorderRadius.circular(AppRadius.pill))),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: _Lines(row: row))),
              ]),
            ),
          ),
        ),
      );
}

class _LiveRow extends StatelessWidget {
  const _LiveRow({required this.row});
  final T1TodayRow row;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = c.liveBase;
    final tint = appTintOn(context, live);
    final ink = appInkOn(context, live, tint);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: AppRadius.cardAll,
        border: Border.all(color: live.withValues(alpha: .3), width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: row.onTap,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _Times(row: row),
              const SizedBox(width: AppSpace.sm),
              Container(width: AppSpace.xxs, decoration: BoxDecoration(color: live, borderRadius: BorderRadius.circular(AppRadius.pill))),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Row(children: [
                    Container(
                      width: AppSpace.sm,
                      height: AppSpace.sm,
                      decoration: BoxDecoration(color: live, shape: BoxShape.circle, border: Border.all(color: c.cardBg, width: AppBorder.strong)),
                    ),
                    const SizedBox(width: AppSpace.xxs),
                    Flexible(child: Text('t1_hm_live_short'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
                  ]),
                  const SizedBox(height: AppSpace.xxs),
                  _Lines(row: row),
                ]),
              ),
            ]),
          ),
        ),
        if (row.onEnter != null) ...[
          const SizedBox(height: AppSpace.sm),
          GestureDetector(
            onLongPress: row.onEnterLongPress,
            child: AppButton.live(label: 'home_t_enter_room'.tr, expand: true, onPressed: row.onEnter),
          ),
        ],
      ]),
    );
  }
}

/// One row of "فلوسك": a tinted glyph, two lines, and the way in.
class T1MoneyRow {
  const T1MoneyRow({required this.icon, required this.tone, required this.title, this.subtitle, this.onTap});
  final IconData icon;
  final Color tone;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
}

/// "فلوسك" (Tea1Home): the head with "Earnings & payouts", then the money rows (the transfer receipts to confirm, the
/// payout on its way).
class T1MoneyCard extends StatelessWidget {
  const T1MoneyCard({super.key, required this.rows, this.onEarnings});
  final List<T1MoneyRow> rows;
  final VoidCallback? onEarnings;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return T1Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(title: 't1_hm_money'.tr, link: onEarnings == null ? null : 't1_hm_earnings_link'.tr, onLink: onEarnings),
        const SizedBox(height: AppSpace.sm),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          Material(
            color: c.cardBg2,
            shape: RoundedRectangleBorder(borderRadius: AppRadius.cardAll, side: BorderSide(color: c.divider, width: AppBorder.hairline)),
            child: InkWell(
              onTap: rows[i].onTap,
              customBorder: RoundedRectangleBorder(borderRadius: AppRadius.cardAll),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppTouch.min),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.sm),
                  child: Row(children: [
                    Builder(builder: (context) {
                      final tint = appTintOn(context, rows[i].tone);
                      return Container(
                        width: AppDashSize.glyph,
                        height: AppDashSize.glyph,
                        decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
                        child: Icon(rows[i].icon, size: AppIconSize.md, color: appInkOn(context, rows[i].tone, tint)),
                      );
                    }),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(rows[i].title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
                        if ((rows[i].subtitle ?? '').isNotEmpty)
                          Text(rows[i].subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textMedium)),
                      ]),
                    ),
                    if (rows[i].onTap != null) ...[
                      const SizedBox(width: AppSpace.xs),
                      Icon(Icons.chevron_right_rounded, size: AppIconSize.md, color: c.textMedium),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// A figure on the wide hero (Tea1Home web): the glyph and the label, the value (and its unit), a small picture under it.
class T1FigureCard extends StatelessWidget {
  const T1FigureCard({super.key, required this.icon, required this.label, required this.value, this.unit, this.footer, this.onTap});
  final IconData icon;
  final String label, value;
  final String? unit;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    final card = Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: radius, border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Icon(icon, size: AppIconSize.sm, color: c.onHeroMuted),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted, fontWeight: FontWeight.w600))),
        ]),
        const SizedBox(height: AppSpace.xs),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, maxLines: 1, style: AppType.figureLarge(context).copyWith(color: c.onHero)))),
          if (unit != null) ...[
            const SizedBox(width: AppSpace.xs),
            Text(unit!, maxLines: 1, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ],
        ]),
        const SizedBox(height: AppSpace.sm),
        ConstrainedBox(constraints: const BoxConstraints(minHeight: AppSpace.lg), child: footer ?? const SizedBox.shrink()),
      ]),
    );
    if (onTap == null) return Semantics(container: true, child: card);
    return Material(type: MaterialType.transparency, child: InkWell(borderRadius: radius, onTap: onTap, child: card));
  }
}

/// The next seven days as small bars under their day letters (today first): a day with classes is a taller bar in
/// the hero ink, the busiest in the accent.
class T1WeekBars extends StatelessWidget {
  const T1WeekBars({super.key, required this.counts, required this.letters});

  /// Classes per day, today first (seven numbers).
  final List<int> counts;
  final List<String> letters;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = counts.fold<int>(0, (a, b) => b > a ? b : a);
    return Row(children: [
      for (var i = 0; i < counts.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpace.xxs),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              height: AppSpace.xxs,
              decoration: BoxDecoration(
                color: counts[i] == 0 ? c.heroGlassBorder : (counts[i] == top ? c.accent : c.onHeroMuted),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(i < letters.length ? letters[i] : '', maxLines: 1, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
          ]),
        ),
      ],
    ]);
  }
}

/// The rating as five stars (whole and half stars in the accent).
class T1Stars extends StatelessWidget {
  const T1Stars({super.key, required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Align(
      alignment: AlignmentDirectional.bottomEnd,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            rating >= i ? Icons.star_rounded : (rating >= i - .5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
            size: AppIconSize.sm,
            color: c.accent,
            textDirection: AppConfig.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          ),
      ]),
    );
  }
}
