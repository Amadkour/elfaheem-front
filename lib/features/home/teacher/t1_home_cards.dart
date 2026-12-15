// lib/features/home/teacher/t1_home_cards.dart — the cards of the teacher's home body (Tea1Home.dc.html, v7), plain
// values only (no provider, no network) so the layout harness and the renders draw them as they are.
//
//   T1CardHead     a card's head: the title, its pills (counts), the link at the end
//   T1TasksCard    "مهامك": the to-do tiles in the card with the brand's two-tone edge, and the line that says how
//                  the list builds itself
//   T1TodayCard    "حصص اليوم": a time column, a coloured bar, the class; the running one is a tinted block with
//                  "Enter the room" under it
//   T1MoneyCard    "فلوسك": the bank-transfer receipts and the payout on its way, each a row that opens its page
//   T1FigureCard   a wide hero figure: its glyph and label, the value, and a small picture under it ([dense]: the
//                  picture beside the value, the slim hero of round 2)
//   TeacherComingUpCard  "Coming up": the next three events after today (a date tile, the title, the time, the kind)
//   T1WeekBars     the week as bars, today in the warm accent (the "Upcoming classes" figure)
//   T1MiniBars     the last days' new students as small bars (the "Students" figure)
//   T1Trend        a change against last month in a green pill (the "Earnings" figure)
//   T1Stars        the rating as five stars
//
// Colours come from `context.colors` and the kit roles; nothing here knows the reference's palette.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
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
      child: Text(appDigits(text), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w600)),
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
        Flexible(child: Align(alignment: AlignmentDirectional.centerEnd, heightFactor: 1, child: TextButton(
          onPressed: onLink,
          style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs)),
          child: Text(link!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: appInk(context, c.primary), fontWeight: FontWeight.w600)),
        ))),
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
        for (var i = 0; i < top.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          TodoHomeTile(item: top[i], wide: wide, onOpen: () => onOpenItem(top[i]), onMenu: (m) => onMenu(top[i], m)),
        ],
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
  const T1TodayRow({required this.start, required this.end, required this.title, this.subtitle, this.tag, this.live = false, this.onTap, this.onEnter, this.onEnterLongPress});
  final String start, end, title;
  final String? subtitle;

  /// The kind ("Session", "Exam", "Meeting") as a small pill beside the line; null = none.
  final String? tag;
  final bool live;
  final VoidCallback? onTap, onEnter, onEnterLongPress;
}

/// "حصص اليوم" (Tea1Home): the head (title, count, "Schedule"), then one line per class — the time column, a coloured
/// bar, the class and its line; the running class is a tinted block with "Live now" and "Enter the room". A free day is
/// one line ([empty]). [bare]: the rows alone, without the card and its head (a panel that has its own title).
class T1TodayCard extends StatelessWidget {
  const T1TodayCard({super.key, required this.rows, this.empty, this.onSchedule, this.bare = false});
  final List<T1TodayRow> rows;
  final String? empty;
  final VoidCallback? onSchedule;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // the class bars (Tea1Home): the role's colour first, then the sky, mint and sun accents
    final bars = [AppAreaScope.of(context).mark, for (final a in const [AppAccent.sky, AppAccent.mint, AppAccent.sun]) c.kit.accent(a).color];
    var k = 0;
    final list = <Widget>[
        if (rows.isEmpty)
          // a free day: one quiet line in a dashed well with the sun glyph (Tea1Home first / calm)
          CustomPaint(
            foregroundPainter: _DashedEdge(c.divider, AppRadius.tile),
            child: Container(
              padding: const EdgeInsets.all(AppSpace.sm + AppSpace.hair),
              decoration: BoxDecoration(color: c.cardBg2, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Row(children: [
                Icon(Icons.wb_sunny_outlined, size: AppIconSize.md, color: c.textMedium),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Text(empty ?? 'home_no_sessions_today'.tr, style: AppType.meta(context).copyWith(color: c.textMedium))),
              ]),
            ),
          )
        else
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            rows[i].live ? _LiveRow(row: rows[i]) : _Row(row: rows[i], bar: bars[k++ % bars.length]),
          ],
    ];
    if (bare) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: list);
    return T1Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(
          title: 't1_hm_today'.tr,
          pills: [T1CountPill(text: appNumber(rows.length))],
          link: onSchedule == null ? null : 'home_schedule_link'.tr,
          onLink: onSchedule,
        ),
        const SizedBox(height: AppSpace.sm),
        ...list,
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
      if ((row.subtitle ?? '').isNotEmpty || row.tag != null)
        Row(children: [
          if ((row.subtitle ?? '').isNotEmpty)
            Flexible(child: Text(row.subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight))),
          if (row.tag != null) ...[
            if ((row.subtitle ?? '').isNotEmpty) const SizedBox(width: AppSpace.xs),
            Flexible(child: T1CountPill(text: row.tag!)),
          ],
        ]),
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
            child: AppButton.live(key: const ValueKey('t1_today.enter_room'), label: 'home_t_enter_room'.tr, expand: true, onPressed: row.onEnter),
          ),
        ],
      ]),
    );
  }
}

/// "دوراتي" before the first course (Tea1Home first): a dashed, tinted area with a closed book carrying a plus, what the
/// card is for, "Add a course" and "What do I need to prepare?".
class T1FirstCourse extends StatelessWidget {
  const T1FirstCourse({super.key, required this.onNew, this.onHelp});
  final VoidCallback onNew;
  final VoidCallback? onHelp;

  static const Size _book = Size(96, 116);

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final book = ExcludeSemantics(
      child: Container(
        width: _book.width,
        height: _book.height,
        decoration: BoxDecoration(
          gradient: set.button,
          borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(AppSpace.xxs + AppBorder.hairline), end: Radius.circular(AppRadius.chip)),
          border: BorderDirectional(end: BorderSide(color: set.tint, width: AppSpace.xxs)),
        ),
        child: Icon(Icons.add_rounded, size: AppIconSize.xl, color: set.btnFg),
      ),
    );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('t1_hm_first_course'.tr, style: AppType.section(context).copyWith(color: c.textDark)),
      const SizedBox(height: AppSpace.xxs),
      Text('t1_hm_first_course_sub'.tr, style: AppType.body(context).copyWith(color: c.textMedium, height: 1.5)),
      const SizedBox(height: AppSpace.sm),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        AppButton.primary(label: 'hs_add_course'.tr, icon: Icons.add_rounded, onPressed: onNew),
        if (onHelp != null)
          AppButton.secondary(label: AppConfig.lang == 'ar' ? 'ماذا أحتاج أن أجهّز؟' : 'What do I need to prepare?', onPressed: onHelp),
      ]),
    ]);
    return CustomPaint(
      foregroundPainter: _DashedEdge(set.mark.withValues(alpha: .35), AppRadius.card),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(color: Color.lerp(c.cardBg, set.tint, .5), borderRadius: BorderRadius.circular(AppRadius.card)),
        child: LayoutBuilder(
          builder: (context, box) => box.maxWidth >= _book.width * 4
              ? Row(children: [book, const SizedBox(width: AppSpace.lg), Expanded(child: text)])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [book, const SizedBox(height: AppSpace.md), text]),
        ),
      ),
    );
  }
}

/// One of my courses on the home (Tea1Home `.th-crs`): the striped cover with how it is taught and the subject's glyph,
/// the title, "subject, price", then the students and the next class.
class T1CourseTile extends StatelessWidget {
  const T1CourseTile({
    super.key,
    required this.title,
    required this.cover,
    required this.tag,
    required this.meta,
    required this.students,
    this.tagTone = AppTone.brand,
    this.next,
    this.isPrivate = false,
    this.onTap,
  });

  final String title, tag, meta, students;
  final AppTone tagTone;

  /// "Today 7:30" · "Live now" · "Draft".
  final String? next;
  final Widget cover;
  final bool isPrivate;
  final VoidCallback? onTap;

  /// `.th-crs .t1-cover`.
  static const double _coverH = 112;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Material(
      color: c.cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.card), side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
      child: InkWell(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: _coverH,
            child: Stack(children: [
              Positioned.fill(child: cover),
              PositionedDirectional(start: AppSpace.sm, bottom: AppSpace.sm, child: AppStatusBadge(label: tag, tone: tagTone)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.sm, AppSpace.sm, 0),
            child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700, height: 1.5)),
          ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.sm, AppSpace.xs, AppSpace.sm, AppSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                if (isPrivate) ...[Icon(Icons.lock_outline_rounded, size: AppIconSize.xs, color: c.textMedium), const SizedBox(width: AppSpace.xxs)],
                Expanded(child: Text(meta, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
              ]),
              const SizedBox(height: AppSpace.xs),
              Row(children: [
                Icon(Icons.people_outline_rounded, size: AppIconSize.sm, color: c.textMedium),
                const SizedBox(width: AppSpace.xxs),
                Expanded(child: Text(students, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                if (next != null) ...[
                  const SizedBox(width: AppSpace.xxs),
                  Flexible(flex: 2, child: Text(next!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: set.ink, fontWeight: FontWeight.w700))),
                ],
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One row of "فلوسك": a tinted glyph, two lines, and the way in.
class T1MoneyRow {
  const T1MoneyRow({required this.icon, required this.tone, required this.title, this.subtitle, this.onTap, this.names = const []});

  /// The people behind the row, as overlapping initials at its end.
  final List<String> names;
  final IconData icon;
  final Color tone;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
}

/// "ملفك كمعلم" (Tea1Home): the team's review of the teacher's own profile, its progress and the way in.
class T1ProfileReviewCard extends StatelessWidget {
  const T1ProfileReviewCard({super.key, required this.rejected, this.progress, this.onOpen});

  final bool rejected;

  /// 0..100; null = no bar.
  final int? progress;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      variant: AppCardVariant.tint,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('w3_tp_title'.tr, style: AppType.section(context))),
          const SizedBox(width: AppSpace.xs),
          Flexible(
              child: AppStatusBadge(
                  label: rejected ? 'w3_tp_rejected'.tr : 'w3_tp_pending'.tr, tone: rejected ? AppTone.danger : AppTone.warning)),
        ]),
        const SizedBox(height: AppSpace.xs),
        Text(rejected ? 'w3_tp_rejected_sub'.tr : 'w3_tp_pending_sub'.tr, style: AppType.body(context)),
        if (!rejected && progress != null) ...[
          const SizedBox(height: AppSpace.sm),
          AppProgressBar(value: progress!.toDouble(), color: c.primary),
        ],
        if (onOpen != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton.link(label: 'w3_tp_open'.tr, onPressed: onOpen),
          ),
      ]),
    );
  }
}

/// "فلوسك" (Tea1Home): the head with "Earnings & payouts", then the money rows (the transfer receipts to confirm, the
/// payout on its way). [bare]: the rows alone, without the card and its head (a panel that has its own title).
class T1MoneyCard extends StatelessWidget {
  const T1MoneyCard({super.key, required this.rows, this.onEarnings, this.bare = false});
  final List<T1MoneyRow> rows;
  final VoidCallback? onEarnings;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final list = <Widget>[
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
                    if (rows[i].names.isNotEmpty) ...[
                      const SizedBox(width: AppSpace.xs),
                      ExcludeSemantics(
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          for (final (k, n) in rows[i].names.take(3).indexed)
                            Align(
                              widthFactor: k == 0 ? 1 : .7,
                              alignment: AlignmentDirectional.centerEnd,
                              child: AppAvatar(name: n, size: AppSpace.lg + AppSpace.xxs),
                            ),
                        ]),
                      ),
                    ],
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
    ];
    if (bare) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: list);
    return T1Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(title: 't1_hm_money'.tr, link: onEarnings == null ? null : 't1_hm_earnings_link'.tr, onLink: onEarnings),
        const SizedBox(height: AppSpace.sm),
        ...list,
      ]),
    );
  }
}

/// A figure on the wide hero (Tea1Home web `.th-stat`): the glyph and the label (13 / 600), the value (26 / 700)
/// with its unit, then a small picture pinned to the tile's foot (bars, stars, a trend, the week). 14 px padding,
/// 6 px between the parts, at least 128 px high.
class T1FigureCard extends StatelessWidget {
  const T1FigureCard({super.key, required this.icon, required this.label, required this.value, this.unit, this.footer, this.onTap, this.dense = false, this.a11y});
  final IconData icon;
  final String label, value;
  final String? unit;
  final Widget? footer;
  final VoidCallback? onTap;

  /// The slim hero (round 2): no minimum height, the picture beside the value (at most [footerShare] of the tile)
  /// instead of under it; a tile too narrow for that stacks as before.
  final bool dense;

  /// What a screen reader says instead of the parts (null = the parts as they read).
  final String? a11y;

  /// `.th-stat` min-height.
  static const double minHeight = AppSpace.xl * 4;

  /// The dense tile's picture takes at most this share of the width.
  static const double footerShare = .45;

  /// Under this picture width the dense tile stacks the picture under the value (five stars need about 84).
  static const double _footerMin = AppTouch.min * 2;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile);
    const gap = AppSpace.xxs + AppSpace.hair;
    final head = Row(children: [
      Icon(icon, size: AppIconSize.sm, color: c.onHero.withValues(alpha: .9)),
      const SizedBox(width: AppSpace.xs),
      Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .85), fontWeight: FontWeight.w600))),
    ]);
    final figure = Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
      Flexible(child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: Text(value, maxLines: 1, style: AppType.figureLarge(context).copyWith(color: c.onHero)))),
      if (unit != null) ...[
        const SizedBox(width: AppSpace.xxs),
        Flexible(
          child: Text(unit!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero.withValues(alpha: .8), fontWeight: FontWeight.w600)),
        ),
      ],
    ]);
    final Widget inside;
    if (dense) {
      inside = LayoutBuilder(builder: (context, box) {
        final room = box.maxWidth * footerShare;
        final side = footer != null && room >= _footerMin;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          head,
          const SizedBox(height: gap),
          if (side)
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: figure),
              const SizedBox(width: AppSpace.xs),
              ConstrainedBox(constraints: BoxConstraints(maxWidth: room), child: footer!),
            ])
          else ...[
            figure,
            if (footer != null) ...[const SizedBox(height: AppSpace.xs), footer!],
          ],
        ]);
      });
    } else {
      // the picture sits on the tile's foot (`margin-top: auto`): the min-height leaves room, spaceBetween pins it
      inside = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [head, const SizedBox(height: gap), figure]),
        if (footer != null) ...[const SizedBox(height: AppSpace.sm), footer!],
      ]);
    }
    final card = Container(
      constraints: BoxConstraints(minHeight: dense ? 0 : minHeight),
      padding: EdgeInsets.all(dense ? AppSpace.sm : AppSpace.sm + AppSpace.hair),
      decoration: BoxDecoration(color: c.heroGlass, borderRadius: radius, border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline)),
      child: inside,
    );
    final Widget tile = onTap == null
        ? card
        : Material(type: MaterialType.transparency, child: InkWell(borderRadius: radius, onTap: onTap, child: card));
    if (a11y != null) return Semantics(container: true, button: onTap != null, label: a11y, excludeSemantics: true, onTap: onTap, child: tile);
    return onTap == null ? Semantics(container: true, child: tile) : tile;
  }
}

/// The light end of the role's second colour on the hero (the teacher's orange, lightened toward the hero ink).
Color _roleLight(BuildContext context) => Color.lerp(AppAreaScope.of(context).b, context.colors.onHero, .55)!;

/// The week as small bars under their day letters (`.th-week`), Sunday first: a day with classes is the role's
/// gradient, today the warm accent, a free day a faint glass line. 6 px bars, 10.5 px letters.
class T1WeekBars extends StatelessWidget {
  const T1WeekBars({super.key, required this.counts, required this.letters, this.today = -1});

  /// Classes per day of the week, Sunday first (seven numbers).
  final List<int> counts;
  final List<String> letters;

  /// Today's index in [counts] (-1: none).
  final int today;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final on = LinearGradient(colors: [AppAreaScope.of(context).b, _roleLight(context)]);
    const bar = AppSpace.xxs + AppSpace.hair;
    return Row(children: [
      for (var i = 0; i < counts.length; i++) ...[
        if (i > 0) const SizedBox(width: AppSpace.xxs + AppSpace.xxs / 4),
        Expanded(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              height: bar,
              decoration: BoxDecoration(
                color: i == today ? c.kit.warmOnDark : (counts[i] == 0 ? c.onHero.withValues(alpha: .18) : null),
                gradient: i != today && counts[i] > 0 ? on : null,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
            const SizedBox(height: AppSpace.xxs),
            Text(i < letters.length ? letters[i] : '', maxLines: 1, style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .75))),
          ]),
        ),
      ],
    ]);
  }
}

/// The last days' new students as small bars (`.th-mb`): 28 px high, 3 px apart, each from the role's light colour
/// fading down, its height the day's share of the busiest day.
class T1MiniBars extends StatelessWidget {
  const T1MiniBars({super.key, required this.values, this.label});
  final List<double> values;
  final String? label;

  static const double height = AppSpace.lg + AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    final light = _roleLight(context);
    final top = values.fold<double>(0, (a, b) => b > a ? b : a);
    final fill = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light, light.withValues(alpha: .35)]);
    const r = Radius.circular(AppSpace.xxs - AppBorder.hairline);
    const foot = Radius.circular(AppBorder.hairline);
    return Semantics(
      label: label == null ? null : '$label: ${values.map(appCompactNumber).join(', ')}',
      container: true,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < values.length; i++) ...[
              if (i > 0) const SizedBox(width: AppSpace.xxs - 1),
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: top <= 0 ? .08 : (values[i] / top).clamp(.08, 1.0),
                  alignment: Alignment.bottomCenter,
                  child: DecoratedBox(
                    decoration: BoxDecoration(gradient: fill, borderRadius: const BorderRadius.only(topLeft: r, topRight: r, bottomLeft: foot, bottomRight: foot)),
                  ),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A change against the last period (`.th-trend`): the percentage in a green pill, then what it is compared with.
/// A fall wears the warning tint instead. A one-line hint without a pill when [pct] is null.
class T1Trend extends StatelessWidget {
  const T1Trend({super.key, this.pct, required this.text});
  final double? pct;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final up = (pct ?? 0) >= 0;
    final tone = up ? c.kit.ok.color : c.kit.live.color;
    final ink = Color.lerp(tone, c.onHero, .45)!;
    final style = AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .85));
    return Row(children: [
      if (pct != null) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.hair),
          decoration: BoxDecoration(color: tone.withValues(alpha: .18), borderRadius: BorderRadius.circular(AppSpace.sm - AppSpace.hair)),
          child: Text('${up ? '+' : '−'}${appPercent(pct!.abs())}', maxLines: 1, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: AppSpace.xxs + AppSpace.hair),
      ],
      Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
    ]);
  }
}

/// The rating as five stars (`.th-stars`): whole and half stars in the sun yellow, 15 px, 2 px apart.
class T1Stars extends StatelessWidget {
  const T1Stars({super.key, required this.rating});
  final double rating;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sun = c.kit.accent(AppAccent.sun).color;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      for (var i = 1; i <= 5; i++) ...[
        if (i > 1) const SizedBox(width: AppSpace.hair),
        Icon(
          rating >= i ? Icons.star_rounded : (rating >= i - .5 ? Icons.star_half_rounded : Icons.star_outline_rounded),
          size: AppIconSize.sm,
          color: sun,
          textDirection: AppConfig.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        ),
      ],
    ]);
  }
}

/// The dashed edge of the free day's well (6 on, 4 off, 1.5 px).
class _DashedEdge extends CustomPainter {
  _DashedEdge(this.color, this.radius);

  final Color color;
  final double radius;

  static const double _dash = AppSpace.xxs + AppSpace.hair, _gap = AppSpace.xxs;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(AppBorder.strong / 2);
    final path = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += _dash + _gap) {
        canvas.drawPath(m.extractPath(d, d + _dash), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedEdge old) => old.color != color || old.radius != radius;
}

/// One event of "Coming up" (plain values): the date tile's day name and number, the title, the time, the kind.
class TeacherComingUpItem {
  const TeacherComingUpItem({required this.dayName, required this.dayNumber, required this.title, required this.time, this.tag, this.onTap});
  final String dayName, dayNumber, title, time;
  final String? tag;
  final VoidCallback? onTap;
}

/// "Coming up" (round 2) under the library: the next three events after today, three across on a wide window and
/// three rows on a phone; "My schedule" in the head. Nothing is drawn without an event.
class TeacherComingUpCard extends StatelessWidget {
  const TeacherComingUpCard({super.key, required this.items, this.onSchedule});
  final List<TeacherComingUpItem> items;
  final VoidCallback? onSchedule;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final shown = items.take(3).toList();
    return T1Card(
      child: Column(key: const ValueKey('teacher_home.coming_up'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        T1CardHead(title: 'r2_coming_up'.tr, link: onSchedule == null ? null : 'my_schedule'.tr, onLink: onSchedule),
        const SizedBox(height: AppSpace.xs),
        LayoutBuilder(builder: (context, box) {
          if (box.maxWidth >= Breakpoints.mobile) {
            return IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var k = 0; k < 3; k++) ...[
                  if (k > 0) const SizedBox(width: AppSpace.sm),
                  Expanded(child: k < shown.length ? _ComingUpTile(item: shown[k]) : const SizedBox.shrink()),
                ],
              ]),
            );
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final (i, x) in shown.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.xxs), _ComingUpTile(item: x)],
          ]);
        }),
      ]),
    );
  }
}

class _ComingUpTile extends StatelessWidget {
  const _ComingUpTile({required this.item});
  final TeacherComingUpItem item;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final date = Container(
      width: AppTouch.min,
      height: AppTouch.min,
      padding: const EdgeInsets.all(AppSpace.xxs),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(item.dayName, maxLines: 1, style: AppType.meta(context).copyWith(color: c.textMedium)),
          Text(item.dayNumber, maxLines: 1, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
    return InkWell(
      onTap: item.onTap,
      borderRadius: AppRadius.cardAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xs),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(child: date),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark, height: 1.3)),
                const SizedBox(height: AppSpace.hair),
                Row(children: [
                  Flexible(child: Text(item.time, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textLight))),
                  if (item.tag != null) ...[const SizedBox(width: AppSpace.xs), Flexible(child: T1CountPill(text: item.tag!))],
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
