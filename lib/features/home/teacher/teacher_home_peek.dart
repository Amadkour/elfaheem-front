// lib/features/home/teacher/teacher_home_peek.dart — the teacher hero's two count chips and their panels (D-2320).
//
//   TeacherHeroPeekBar      two glass pills on the hero, "Needs your attention" and "Today's schedule", each with
//                           its count (the orange badge, a check at zero; Today wears the Live tag while a class
//                           runs). Side by side, stacked under 300 px. Plain values.
//   showTeacherNeedsPeek    the side panel (a bottom sheet on phones): every to-do as a TodoHomeTile + "See all",
//                           else one row per pending count, else "You're all caught up".
//   showTeacherTodayPeek    the same panel for today: the running class first with Enter the room (long-press: the
//                           guest link), then the rest by the clock; a free day is one line; the foot opens the
//                           schedule.
//   A tap inside a panel closes it first, then runs its callback. The panels draw what the home already holds: no
//   request of their own. Kill switch `teacher_home.hero_chips`: off brings back the round 1 glass panels.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart' show AppConfig, Trans;
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_contrast.dart' show ensureContrast;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppPressScale;
import 'package:flutter_education_app/features/home/student/home_hero_panels.dart' show HeroGlassTag;
import 'package:flutter_education_app/features/home/teacher/t1_home_cards.dart' show T1CountPill, T1TodayCard, T1TodayRow;
import 'package:flutter_education_app/features/home/teacher/teacher_home_shelf.dart' show TeacherNeed;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart' show TodoItem, TodoList, TodoMenu;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_widgets.dart' show TodoHomeTile;
import 'package:flutter_education_app/utils/widget/parent_component.dart';

/// The kill switch of the hero chips: off → the round 1 glass panels.
const kTeacherHeroChipsFeatureKey = 'teacher_home.hero_chips';

bool get teacherHeroChipsOn => !AppConfig.disableList.contains(kTeacherHeroChipsFeatureKey);

/// The hero's two count chips. A chip whose callback is null is not drawn.
class TeacherHeroPeekBar extends StatelessWidget {
  const TeacherHeroPeekBar({
    super.key,
    this.needsCount = 0,
    this.needsUrgent = false,
    this.todayCount = 0,
    this.todayLive = false,
    this.onNeeds,
    this.onToday,
  });

  final int needsCount, todayCount;

  /// Something urgent waits: the needs chip's glyph says so.
  final bool needsUrgent;

  /// A class is running now: the Today chip wears the Live tag.
  final bool todayLive;
  final VoidCallback? onNeeds, onToday;

  /// Under this width the two chips stack.
  static const double stackBelow = 300;

  @override
  Widget build(BuildContext context) {
    final pills = <Widget>[
      if (onNeeds != null)
        _PeekPill(
          key: const ValueKey('teacher_home.peek.needs'),
          icon: needsUrgent ? Icons.priority_high_rounded : Icons.checklist_rounded,
          label: 'th2_needs_title'.tr,
          a11y: 'th2_needs_chip_a11y'.tr.replaceAll('{n}', appDigits('$needsCount')),
          count: needsCount,
          onTap: onNeeds!,
        ),
      if (onToday != null)
        ParentComponent(
          key: const ValueKey('teacher_home_schedule'),
          child: _PeekPill(
            key: const ValueKey('teacher_home.peek.today'),
            icon: Icons.event_note_rounded,
            label: 'th2_today_title'.tr,
            a11y: [
              'th2_today_chip_a11y'.tr.replaceAll('{n}', appDigits('$todayCount')),
              if (todayLive) 'th2_today_live_now'.tr,
            ].join(AppConfig.lang == 'ar' ? '، ' : ', '),
            count: todayCount,
            live: todayLive,
            onTap: onToday!,
          ),
        ),
    ];
    if (pills.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth < stackBelow) {
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, p) in pills.indexed) ...[if (i > 0) const SizedBox(height: AppSpace.xs), p],
        ]);
      }
      return Row(children: [
        for (final (i, p) in pills.indexed) ...[if (i > 0) const SizedBox(width: AppSpace.sm), Expanded(child: p)],
      ]);
    });
  }
}

class _PeekPill extends StatelessWidget {
  const _PeekPill({
    super.key,
    required this.icon,
    required this.label,
    required this.a11y,
    required this.count,
    required this.onTap,
    this.live = false,
  });

  final IconData icon;
  final String label, a11y;
  final int count;
  final bool live;
  final VoidCallback onTap;

  /// The pill's inner width from which the Live tag fits beside the label (below it: a live dot).
  static const double tagFrom = 220;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: a11y,
      excludeSemantics: true,
      child: AppPressScale(
        child: Material(
          color: c.heroGlass,
          shape: StadiumBorder(side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline)),
          child: InkWell(
            onTap: onTap,
            customBorder: const StadiumBorder(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSpace.md, end: AppSpace.xs),
                child: LayoutBuilder(builder: (context, box) {
                  // a narrow pill (two side by side on a phone) carries the live state as a dot, not the tag
                  final roomy = box.maxWidth >= tagFrom;
                  return Row(children: [
                  Icon(icon, size: AppIconSize.md, color: c.onHero),
                  if (live && !roomy) ...[
                    const SizedBox(width: AppSpace.xxs),
                    Container(
                      key: const ValueKey('teacher_home.peek.live_dot'),
                      width: AppSpace.xs,
                      height: AppSpace.xs,
                      decoration: BoxDecoration(color: c.kit.live.color, shape: BoxShape.circle),
                    ),
                  ],
                  const SizedBox(width: AppSpace.xs),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (live && roomy) ...[
                    const SizedBox(width: AppSpace.xxs),
                    Flexible(child: HeroGlassTag(label: 'sa_home_tag_live'.tr, live: true)),
                  ],
                  const SizedBox(width: AppSpace.xs),
                  _PeekBadge(count: count),
                ]);
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The chip's count: the orange accent with readable ink above zero, a check on glass at zero.
class _PeekBadge extends StatelessWidget {
  const _PeekBadge({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (count <= 0) {
      return Container(
        width: AppSpace.lg,
        height: AppSpace.lg,
        decoration: BoxDecoration(color: c.heroGlass, shape: BoxShape.circle, border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline)),
        child: Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero),
      );
    }
    final fill = c.kit.spark?.color ?? c.warning;
    final ink = ensureContrast(c.onHero, [fill]);
    return Container(
      constraints: const BoxConstraints(minWidth: AppSpace.lg, minHeight: AppSpace.lg),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs - AppSpace.hair),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text(
        count > 99 ? '${appDigits('99')}+' : appDigits('$count'),
        maxLines: 1,
        style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// "Needs your attention" as a panel's content (plain values). [dismiss] closes the panel before a callback runs.
class TeacherNeedsPeek extends StatelessWidget {
  const TeacherNeedsPeek({
    super.key,
    this.todo,
    this.needs = const [],
    this.onOpenTodo,
    this.onTodoMenu,
    this.onSeeAll,
    this.caughtUpLine,
    this.dismiss,
  });

  final TodoList? todo;
  final List<TeacherNeed> needs;
  final void Function(TodoItem)? onOpenTodo;
  final void Function(TodoItem, TodoMenu)? onTodoMenu;
  final VoidCallback? onSeeAll;
  final String? caughtUpLine;
  final VoidCallback? dismiss;

  VoidCallback _go(VoidCallback f) => () {
        dismiss?.call();
        f();
      };

  @override
  Widget build(BuildContext context) {
    final items = todo?.items ?? const <TodoItem>[];
    final shown = needs.where((x) => x.count > 0).toList();
    final children = <Widget>[
      if (items.isNotEmpty) ...[
        for (final (i, x) in items.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.sm),
          TodoHomeTile(
            key: ValueKey('teacher_home.peek.todo.${x.key}'),
            item: x,
            onOpen: onOpenTodo == null ? null : _go(() => onOpenTodo!(x)),
            onMenu: onTodoMenu == null
                ? null
                : (m) {
                    dismiss?.call();
                    onTodoMenu!(x, m);
                  },
          ),
        ],
        if (onSeeAll != null) ...[
          const SizedBox(height: AppSpace.md),
          AppButton.secondary(label: 'todo_see_all'.tr, expand: true, onPressed: _go(onSeeAll!)),
        ],
      ] else if (shown.isNotEmpty) ...[
        for (final x in shown) _NeedRow(need: x, onTap: x.onTap == null ? null : _go(x.onTap!)),
        if (onSeeAll != null) ...[
          const SizedBox(height: AppSpace.md),
          AppButton.secondary(label: 'show_all'.tr, expand: true, onPressed: _go(onSeeAll!)),
        ],
      ] else
        AppEmpty(
          key: const ValueKey('teacher_home.peek.caught_up'),
          icon: Icons.check_circle_outline_rounded,
          title: 'home_caught_up'.tr,
          message: caughtUpLine ?? 'home_caught_up_hint'.tr,
        ),
    ];
    return AppSheetContent(title: 'th2_needs_title'.tr, icon: Icons.checklist_rounded, children: children);
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.need, this.onTap});
  final TeacherNeed need;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = appTintOn(context, c.primary);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.cardAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
          child: Row(children: [
            Container(
              width: AppTouch.min - AppSpace.xxs,
              height: AppTouch.min - AppSpace.xxs,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(AppRadius.tile)),
              child: Icon(need.icon, size: AppIconSize.md, color: appInkOn(context, c.primary, tint)),
            ),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(need.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context).copyWith(color: c.textDark)),
            ),
            const SizedBox(width: AppSpace.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppTouch.min * 3),
              child: T1CountPill(text: need.value ?? appNumber(need.count), tone: c.primary),
            ),
          ]),
        ),
      ),
    );
  }
}

/// "Today's schedule" as a panel's content (plain values): the running class first, then the rest in [rows]' order.
class TeacherTodayPeek extends StatelessWidget {
  const TeacherTodayPeek({super.key, required this.rows, this.freeLine, this.onSchedule, this.dismiss});

  final List<T1TodayRow> rows;
  final String? freeLine;
  final VoidCallback? onSchedule;
  final VoidCallback? dismiss;

  VoidCallback? _go(VoidCallback? f) => f == null
      ? null
      : () {
          dismiss?.call();
          f();
        };

  @override
  Widget build(BuildContext context) {
    final ordered = [...rows.where((r) => r.live), ...rows.where((r) => !r.live)];
    final wrapped = [
      for (final r in ordered)
        T1TodayRow(
          start: r.start,
          end: r.end,
          title: r.title,
          subtitle: r.subtitle,
          live: r.live,
          onTap: _go(r.onTap),
          onEnter: _go(r.onEnter),
          onEnterLongPress: _go(r.onEnterLongPress),
        ),
    ];
    return AppSheetContent(
      title: 'th2_today_title'.tr,
      icon: Icons.event_note_rounded,
      footer: onSchedule == null
          ? null
          : AppButton.secondary(
              key: const ValueKey('teacher_home.peek.schedule'),
              label: 'home_schedule_link'.tr,
              expand: true,
              onPressed: _go(onSchedule),
            ),
      children: [T1TodayCard(rows: wrapped, empty: freeLine, bare: true)],
    );
  }
}

/// Opens "Needs your attention": the side panel on a wide window, the bottom sheet on a phone.
Future<void> showTeacherNeedsPeek(
  BuildContext context, {
  TodoList? todo,
  List<TeacherNeed> needs = const [],
  void Function(TodoItem)? onOpenTodo,
  void Function(TodoItem, TodoMenu)? onTodoMenu,
  VoidCallback? onSeeAll,
  String? caughtUpLine,
}) =>
    showAppSheet<void>(
      context,
      (ctx) => TeacherNeedsPeek(
        todo: todo,
        needs: needs,
        onOpenTodo: onOpenTodo,
        onTodoMenu: onTodoMenu,
        onSeeAll: onSeeAll,
        caughtUpLine: caughtUpLine,
        dismiss: () => Navigator.of(ctx).pop(),
      ),
      mode: AppSheetMode.side,
    );

/// Opens "Today's schedule" the same way.
Future<void> showTeacherTodayPeek(
  BuildContext context, {
  required List<T1TodayRow> rows,
  String? freeLine,
  VoidCallback? onSchedule,
}) =>
    showAppSheet<void>(
      context,
      (ctx) => TeacherTodayPeek(rows: rows, freeLine: freeLine, onSchedule: onSchedule, dismiss: () => Navigator.of(ctx).pop()),
      mode: AppSheetMode.side,
    );
