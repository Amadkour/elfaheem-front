// lib/features/calendar/timetable/teacher_timetable_view.dart — «جدولي», the teacher's first tab (W32): the weekly
// timetable with its states, the colours' key under it, and what a tap on a block opens. The data is the page's
// ([TeacherTimetableController]); the table itself is teacher_timetable_grid.dart.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart' show ApiException;
import 'package:flutter_education_app/core/plural.dart' show orgStudentsCountText;
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName;
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_api.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_grid.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_models.dart';
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_open.dart';

class TeacherTimetableView extends StatefulWidget {
  const TeacherTimetableView({super.key, required this.controller, this.today});

  final TeacherTimetableController controller;

  /// Today's weekday on the platform's clock (0 = Monday).
  final int? today;

  @override
  State<TeacherTimetableView> createState() => _TeacherTimetableViewState();
}

class _TeacherTimetableViewState extends State<TeacherTimetableView> {
  /// A package added in another tab shows as soon as this one is back in front (its tickers come on again).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(widget.controller.ensure());
      });
    }
  }

  Future<void> _run(Future<bool> Function() open) async {
    try {
      if (await open()) await widget.controller.reload();
    } catch (e) {
      showAppNotice(ApiException.from(e).message, error: true);
    }
  }

  Future<void> _details(TtbItem i) => showAppSheet<void>(
        context,
        (ctx) => TtbDetailsSheet(
          item: i,
          onOpen: i.packageId == null
              ? null
              : () {
                  Navigator.pop(ctx);
                  unawaited(_run(() => ttbOpenPackage(context, i)));
                },
          onEdit: i.packageId == null
              ? null
              : () {
                  Navigator.pop(ctx);
                  unawaited(_run(() => ttbEditPackage(context, i)));
                },
        ),
      );

  Future<void> _more(List<TtbItem> items) => showAppSheet<void>(
        context,
        (ctx) => TtbMoreSheet(
          items: items,
          onPick: (i) {
            Navigator.pop(ctx);
            unawaited(_details(i));
          },
        ),
      );

  void _add() => unawaited(_run(() => ttbAddPackage(context)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          final d = widget.controller.data, error = widget.controller.error;
          final phone = MediaQuery.sizeOf(context).width < 700;
          if (d == null) {
            return AppCard(
              child: error == null
                  ? const TtbSkeleton()
                  : AppErrorState(message: error, onRetry: () => unawaited(widget.controller.reload())),
            );
          }
          return AppCard(
            padding: EdgeInsets.all(phone ? AppSpace.xs : AppSpace.md),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (error != null) ...[
                AppBanner(
                  icon: Icons.cloud_off_rounded,
                  text: error,
                  color: context.colors.danger,
                  action: IconButton(tooltip: 'refresh'.tr, onPressed: () => unawaited(widget.controller.reload()), icon: const Icon(Icons.refresh_rounded)),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
              if (d.items.isEmpty) ...[TtbEmptyNote(onAdd: _add), const SizedBox(height: AppSpace.md)],
              TeacherTimetableGrid(items: d.items, today: widget.today, onTap: _details, onMore: _more),
              if (d.items.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.xs, AppSpace.md, AppSpace.xs, AppSpace.xs),
                  child: TtbLegend(items: d.items),
                ),
            ]),
          );
        },
      );
}

/// Over the empty table: what fills it, and the way there.
class TtbEmptyNote extends StatelessWidget {
  const TtbEmptyNote({super.key, this.onAdd});

  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final words = Row(children: [
          const AppIconBox(icon: Icons.calendar_view_week_rounded),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ttb_empty'.tr, style: AppType.tileTitle(context)),
              Text('ttb_empty_sub'.tr, style: AppType.meta(context)),
            ]),
          ),
        ]);
        final add = AppButton.secondary(key: const ValueKey('ttb.add'), label: 'ttb_add_pkg'.tr, icon: Icons.add_rounded, onPressed: onAdd);
        return Padding(
          padding: const EdgeInsets.all(AppSpace.xs),
          child: box.maxWidth < 520
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [words, const SizedBox(height: AppSpace.sm), add])
              : Row(children: [Expanded(child: words), const SizedBox(width: AppSpace.md), add]),
        );
      });
}

/// The table's shape while it loads: its day column and rows.
class TtbSkeleton extends StatelessWidget {
  const TtbSkeleton({super.key});

  @override
  Widget build(BuildContext context) => AppShimmer(
        child: Column(children: [
          for (var i = 0; i < kTtbDays.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.xs),
            const Row(children: [
              AppSkeletonBox(width: AppTouch.min, height: AppTouch.primary),
              SizedBox(width: AppSpace.xs),
              Expanded(child: AppSkeletonBox(height: AppTouch.primary)),
            ]),
          ],
        ]),
      );
}

/// The key of the colours: each subject once, then the looks in use (free, draft, paused).
class TtbLegend extends StatelessWidget {
  const TtbLegend({super.key, required this.items});

  final List<TtbItem> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final keys = ttbSubjectKeys(items);
    final names = {for (final i in items) if (i.colorName.isNotEmpty) i.colorName};
    const size = AppSpace.sm + AppSpace.hair;
    final corner = BorderRadius.circular(AppSpace.xxs);
    Widget entry(Widget swatch, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(dimension: size, child: swatch),
          const SizedBox(width: AppSpace.xs - AppSpace.hair),
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.textDark))),
        ]);
    Widget dashed({Color? fill}) => CustomPaint(painter: AppDashedPainter(color: c.textMedium, fill: fill, radius: corner, dash: 3, gap: AppSpace.hair));
    return Wrap(spacing: AppSpace.md, runSpacing: AppSpace.xs, children: [
      for (final n in names) entry(DecoratedBox(decoration: BoxDecoration(color: c.kit.subject(keys[n]).tone.color, borderRadius: corner)), n),
      if (items.any((i) => i.free)) entry(dashed(), 'ttb_free'.tr),
      if (items.any((i) => i.draft)) entry(dashed(fill: c.kit.track), 'ttb_draft'.tr),
      if (items.any((i) => i.paused))
        entry(DecoratedBox(decoration: BoxDecoration(color: c.kit.track, borderRadius: corner)), 'ttb_paused'.tr),
    ]);
  }
}

AppStatusBadge? _state(TtbItem i) => i.draft
    ? AppStatusBadge(label: 'ttb_draft'.tr)
    : i.paused
        ? AppStatusBadge(label: 'ttb_paused'.tr, tone: AppTone.warning)
        : i.free
            ? AppStatusBadge(label: 'ttb_free'.tr, tone: AppTone.success)
            : null;

String _when(TtbItem i) => '${recurrenceDayName(i.day)} · ${ttbTimeText(i.start, i.end)}';

/// What a block stands for, and its two ways on.
class TtbDetailsSheet extends StatelessWidget {
  const TtbDetailsSheet({super.key, required this.item, this.onOpen, this.onEdit});

  final TtbItem item;
  final VoidCallback? onOpen, onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = item;
    final place = ttbPlaceText(i);
    final state = _state(i);
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.xs - AppSpace.hair),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: AppIconSize.md, color: c.textMedium),
            const SizedBox(width: AppSpace.sm),
            Expanded(child: Text(text, style: AppType.body(context).copyWith(color: c.textDark))),
          ]),
        );
    final course = {?i.courseName, ?i.subject}.where((x) => x != i.packageTitle).join(' · ');
    return AppSheetContent(
      title: i.packageTitle ?? i.shortName,
      icon: Icons.calendar_view_week_rounded,
      footer: onOpen == null && onEdit == null
          ? null
          : AppButtonRow(
              primary: AppButton.primary(key: const ValueKey('ttb.edit'), label: 'ttb_edit_times'.tr, icon: Icons.schedule_rounded, onPressed: onEdit),
              secondary: [AppButton.secondary(key: const ValueKey('ttb.open'), label: 'ttb_open_pkg'.tr, onPressed: onOpen)],
            ),
      children: [
        if (state != null) Align(alignment: AlignmentDirectional.centerStart, child: state),
        line(Icons.event_repeat_rounded, _when(i)),
        if (course.isNotEmpty) line(Icons.menu_book_outlined, course),
        line(i.individual ? Icons.person_outline_rounded : Icons.groups_outlined, ttbTypeText(i)),
        if (place.isNotEmpty) line(i.mode == 'live' ? Icons.videocam_outlined : Icons.place_outlined, place),
        if (i.studentName != null)
          line(Icons.school_outlined, i.studentName!)
        else if ((i.students ?? 0) > 0)
          line(Icons.school_outlined, appDigits(orgStudentsCountText(i.students!))),
      ],
    );
  }
}

/// The classes behind a "+N".
class TtbMoreSheet extends StatelessWidget {
  const TtbMoreSheet({super.key, required this.items, required this.onPick});

  final List<TtbItem> items;
  final ValueChanged<TtbItem> onPick;

  @override
  Widget build(BuildContext context) => AppSheetContent(
        title: 'ttb_same_time'.tr,
        subtitle: recurrenceDayName(items.first.day),
        icon: Icons.calendar_view_week_rounded,
        children: [
          for (final (n, i) in items.indexed) ...[
            if (n > 0) const SizedBox(height: AppSpace.xs),
            AppCard(
              key: ValueKey('ttb.more.item.$n'),
              variant: AppCardVariant.flat,
              onTap: () => onPick(i),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.packageTitle ?? i.shortName, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context)),
                    Text('${ttbTimeText(i.start, i.end)} · ${ttbTypeText(i)}', style: AppType.meta(context)),
                  ]),
                ),
                if (_state(i) case final badge?) ...[const SizedBox(width: AppSpace.sm), badge],
              ]),
            ),
          ],
        ],
      );
}
