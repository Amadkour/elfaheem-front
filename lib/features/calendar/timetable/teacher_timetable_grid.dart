// lib/features/calendar/timetable/teacher_timetable_grid.dart — the teacher's week drawn as a school timetable (W32,
// plain values): one row a day from Saturday to Friday, one column an hour, a visible cell where they meet.
//
//   • the day column stands still while the hours scroll sideways (AppHScroll: finger, mouse drag, shift + wheel), and
//     follows the reading direction: in Arabic the hours run from the right;
//   • the hour header stays on top while the page scrolls past the table (it is moved at paint time, no layout);
//   • a block sits by the minute in its subject's colour: its name, its time, its type; everything else is one tap away;
//   • classes at the same time stand under each other and the row grows; past three the last one reads "+N";
//   • the hours stretch to fill a wide page, and widen for short classes so their words stay readable.
//
// Layout and colours of the data: teacher_timetable_models.dart.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/design/app_dashed.dart';
import 'package:flutter_education_app/design/app_hscroll.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName;
import 'package:flutter_education_app/features/calendar/timetable/teacher_timetable_models.dart';

/// "4:00 – 5:30 PM" of a block.
String ttbTimeText(int start, int end) => AppTime.clockRange(_hhmm(start), _hhmm(end));

String _hhmm(int m) => '${(m ~/ 60 % 24).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

/// Group / one-to-one.
String ttbTypeText(TtbItem i) => (i.individual ? 'pko_type_individual' : 'pko_type_group').tr;

/// Where: the centre's name, the kind of place, or "Live" for a remote class ('' when unknown).
String ttbPlaceText(TtbItem i) {
  if (i.mode == 'live') return 'cf_type_live'.tr;
  if (i.centerName != null) return i.centerName!;
  return switch (i.place) {
    'center' => 'pko_place_center'.tr,
    'home' => 'pko_place_home'.tr,
    'agreed' => 'pko_place_agreed_short'.tr,
    _ => i.mode == 'in_person' ? 'pkp_mode_in_person'.tr : '',
  };
}

/// The sizes of the grid at the current text size.
class _Sizes {
  _Sizes(BuildContext context, {required this.wide}) : scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);

  final bool wide;
  final TextScaler scaler;

  /// One when every name fits on one line (a wide page), so the rows are no taller than their words.
  int nameLines = 2;

  /// A line's height as a multiple of its font size, set on every text so a block's height is known.
  static const double line = 1.3;
  static const double _pad = AppSpace.xxs + AppSpace.hair;
  static const double accent = AppSpace.xxs;

  /// The room a block's edges take from its words.
  static const double _sides = accent + AppSpace.xxs + AppSpace.hair + AppSpace.xxs;

  double get name => wide ? 13 : 12;
  double get small => wide ? 12 : 11;

  /// The name, its time and its type.
  double get lane => scaler.scale(name) * line * nameLines + scaler.scale(small) * line * 2 + _pad * 2 + AppSpace.hair;
  double get gap => wide ? AppSpace.xs - AppSpace.hair : AppSpace.xxs;
  double get day => scaler.scale(wide ? 84 : 56);
  double get head => scaler.scale(small) * line * 2 + AppSpace.sm;
  double get hour => scaler.scale(76);
  double row(int lanes) => lanes * lane + (lanes + 1) * gap;
}

class TeacherTimetableGrid extends StatelessWidget {
  const TeacherTimetableGrid({super.key, required this.items, this.today, this.onTap, this.onMore});

  final List<TtbItem> items;

  /// The weekday whose row is lit (0 = Monday); null = none.
  final int? today;
  final ValueChanged<TtbItem>? onTap;

  /// "+N" was tapped: the classes it stands for.
  final ValueChanged<List<TtbItem>>? onMore;

  /// An hour is never wider than this just because a class is short.
  static const double _hourMax = 1.35;

  /// Every name fits its block on one line.
  bool _oneLine(BuildContext context, _Sizes s, double hourW) {
    if (items.isEmpty) return s.wide;
    final painter = TextPainter(textDirection: Directionality.of(context), textScaler: s.scaler, maxLines: 1);
    final style = _nameStyle(context, s);
    try {
      return items.every((i) {
        painter
          ..text = TextSpan(text: i.shortName, style: style)
          ..layout();
        return painter.width <= i.minutes / 60 * hourW - AppSpace.xxs - _Sizes._sides;
      });
    } finally {
      painter.dispose();
    }
  }

  static TextStyle _nameStyle(BuildContext context, _Sizes s) =>
      AppType.label(context).copyWith(fontSize: s.name, height: _Sizes.line, fontWeight: FontWeight.w700);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final c = context.colors;
        final kit = c.kit;
        final s = _Sizes(context, wide: box.maxWidth >= 700);
        final room = box.maxWidth - s.day - AppBorder.strong * 2;
        // a half-hour class still has room for its name
        final shortest = items.fold<int>(60, (m, i) => math.min(m, i.minutes));
        final least = s.hour * (60 / math.max(shortest, 1)).clamp(1.0, _hourMax);
        var (from, to) = ttbAxis(items);
        if ((to - from) / 60 * least > room) (from, to) = ttbAxis(items, padded: false);
        final hours = (to - from) ~/ 60;
        final hourW = math.max(least, room / hours);
        final scrolls = hourW * hours > room + .5;
        s.nameLines = _oneLine(context, s, hourW) ? 1 : 2;
        final keys = ttbSubjectKeys(items);
        final days = [
          for (final d in kTtbDays) ttbDay([for (final i in items) if (i.day == d) i]),
        ];
        final tops = <double>[s.head];
        for (final d in days) {
          tops.add(tops.last + s.row(d.lanes));
        }
        final height = tops.last;
        final set = AppAreaScope.of(context);
        final lit = Color.alphaBlend(set.tint.withValues(alpha: c.isDark ? .55 : .5), c.cardBg);
        final head = Color.alphaBlend(kit.well, c.cardBg);
        final line = BorderSide(color: kit.line, width: AppBorder.hairline);

        Widget dayCell(int row) {
          final on = kTtbDays[row] == today;
          return PositionedDirectional(
            top: tops[row],
            start: 0,
            end: 0,
            height: tops[row + 1] - tops[row],
            child: Container(
              key: ValueKey('ttb.day.${kTtbDays[row]}'),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
              decoration: BoxDecoration(
                color: on ? set.btnA : head,
                border: Border(bottom: row == kTtbDays.length - 1 ? BorderSide.none : line),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  recurrenceDayName(kTtbDays[row]),
                  maxLines: 1,
                  textScaler: s.scaler,
                  style: AppType.label(context).copyWith(color: on ? set.btnFg : c.textDark, fontWeight: FontWeight.w700, fontSize: s.name),
                ),
              ),
            ),
          );
        }

        // "4 – 5" over "PM"; the 24-hour clock needs no second line
        Widget hourCell(int i) {
          final h = from ~/ 60 + i;
          String n(int h) => AppTime.use24h ? '${h % 24}' : '${h % 12 == 0 ? 12 : h % 12}';
          final period = AppTime.use24h ? '' : AppTime.clockMinutes(h * 60).split(AppTime.nbsp).last;
          return Container(
            width: hourW,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.hair),
            decoration: BoxDecoration(border: BorderDirectional(end: i == hours - 1 ? BorderSide.none : line)),
            child: Semantics(
              label: ttbTimeText(h * 60, h * 60 + 60),
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(appDigits('${n(h)} – ${n(h + 1)}'),
                      textScaler: s.scaler,
                      style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700, fontSize: s.name, height: _Sizes.line)),
                  if (period.isNotEmpty)
                    Text(period, textScaler: s.scaler, style: AppType.meta(context).copyWith(fontSize: s.small, height: _Sizes.line - .15)),
                ]),
              ),
            ),
          );
        }

        final header = Container(
          key: const ValueKey('ttb.head'),
          decoration: BoxDecoration(color: head, border: Border(bottom: BorderSide(color: kit.line, width: AppBorder.strong))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (var i = 0; i < hours; i++) hourCell(i)]),
        );
        final corner = Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(color: head, border: Border(bottom: BorderSide(color: kit.line, width: AppBorder.strong))),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('ttb_day'.tr, textScaler: s.scaler, style: AppType.meta(context).copyWith(fontSize: s.small)),
          ),
        );

        double at(int minute) => (minute - from) / 60 * hourW;
        // it opens on today's first class, so an early class on another day never leaves today's row looking empty
        final now = [for (final i in items) if (i.day == today) i.start];
        final opensAt = scrolls && now.isNotEmpty ? math.max(0.0, at(now.reduce(math.min) ~/ 60 * 60)) : 0.0;
        Widget block(int row, TtbPlaced p) {
          final w = math.max(at(p.end) - at(p.start) - AppSpace.hair * 2, AppSpace.lg);
          return PositionedDirectional(
            start: at(p.start) + AppSpace.hair,
            top: tops[row] + s.gap + p.lane * (s.lane + s.gap),
            width: w,
            height: s.lane,
            child: p.more.isEmpty
                ? _Block(item: p.item, tone: c.kit.subject(keys[p.item.colorName]).tone, sizes: s, width: w, onTap: onTap)
                : _More(items: p.more, sizes: s, onTap: onMore),
          );
        }

        final table = SizedBox(
          width: hourW * hours,
          height: height,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _CellsPainter(
                  tops: tops,
                  hours: hours,
                  hourW: hourW,
                  today: today == null ? -1 : kTtbDays.indexOf(today!),
                  lit: lit,
                  band: Color.alphaBlend(kit.well.withValues(alpha: .45), c.cardBg),
                  line: kit.line,
                  rtl: Directionality.of(context) == TextDirection.rtl,
                ),
              ),
            ),
            for (final (row, d) in days.indexed)
              for (final p in d.blocks) block(row, p),
            _Sticky(height: s.head, table: height, child: header),
          ]),
        );
        final radius = BorderRadius.circular(AppRadius.tile);
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: c.cardBg, borderRadius: radius),
          foregroundDecoration: BoxDecoration(borderRadius: radius, border: Border.all(color: kit.line, width: AppBorder.strong)),
          padding: const EdgeInsets.symmetric(horizontal: AppBorder.strong),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: s.day,
              height: height,
              foregroundDecoration: BoxDecoration(border: BorderDirectional(end: BorderSide(color: kit.line, width: AppBorder.strong))),
              child: Stack(clipBehavior: Clip.none, children: [
                for (var i = 0; i < kTtbDays.length; i++) dayCell(i),
                _Sticky(height: s.head, table: height, child: corner),
              ]),
            ),
            Expanded(
              child: _OpensAt(
                offset: opensAt,
                builder: (controller) => AppHScroll(
                  key: const ValueKey('ttb.scroll'),
                  controller: controller,
                  thumbVisibility: scrolls,
                  padding: scrolls ? null : EdgeInsets.zero,
                  child: table,
                ),
              ),
            ),
          ]),
        );
      });
}

/// The cells: a lit row for today, every other row a shade off, the hour and day lines.
class _CellsPainter extends CustomPainter {
  const _CellsPainter({
    required this.tops,
    required this.hours,
    required this.hourW,
    required this.today,
    required this.lit,
    required this.band,
    required this.line,
    required this.rtl,
  });

  final List<double> tops;
  final int hours, today;
  final double hourW;
  final Color lit, band, line;
  final bool rtl;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    for (var r = 0; r + 1 < tops.length; r++) {
      if (r != today && r.isEven) continue;
      canvas.drawRect(Rect.fromLTRB(0, tops[r], size.width, tops[r + 1]), fill..color = r == today ? lit : band);
    }
    final p = Paint()
      ..color = line
      ..strokeWidth = AppBorder.hairline;
    for (var h = 1; h < hours; h++) {
      final x = rtl ? size.width - h * hourW : h * hourW;
      canvas.drawLine(Offset(x, tops.first), Offset(x, tops.last), p);
    }
    for (var r = 1; r + 1 < tops.length; r++) {
      canvas.drawLine(Offset(0, tops[r]), Offset(size.width, tops[r]), p);
    }
  }

  @override
  bool shouldRepaint(_CellsPainter o) =>
      o.hours != hours || o.hourW != hourW || o.today != today || o.lit != lit || o.band != band || o.line != line || o.rtl != rtl || !_same(o.tops);

  bool _same(List<double> o) {
    if (o.length != tops.length) return false;
    for (var i = 0; i < o.length; i++) {
      if (o[i] != tops[i]) return false;
    }
    return true;
  }
}

/// A sideways scroller that starts at [offset]; where the reader moves it afterwards is kept.
class _OpensAt extends StatefulWidget {
  const _OpensAt({required this.offset, required this.builder});

  final double offset;
  final Widget Function(ScrollController) builder;

  @override
  State<_OpensAt> createState() => _OpensAtState();
}

class _OpensAtState extends State<_OpensAt> {
  late final ScrollController _controller = ScrollController(initialScrollOffset: widget.offset);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_controller);
}

/// The head of the table: at its top, and at the top of the page's scroll view while the table runs under it.
class _Sticky extends StatelessWidget {
  const _Sticky({required this.height, required this.table, required this.child});

  final double height, table;
  final Widget child;

  @override
  Widget build(BuildContext context) => PositionedDirectional(
        top: 0,
        start: 0,
        end: 0,
        height: height,
        child: Builder(
          builder: (context) => Flow(
            clipBehavior: Clip.none,
            delegate: _StickyDelegate(at: context, page: Scrollable.maybeOf(context, axis: Axis.vertical), travel: math.max(0, table - height * 2)),
            children: [child],
          ),
        ),
      );
}

class _StickyDelegate extends FlowDelegate {
  _StickyDelegate({required this.at, required this.page, required this.travel}) : super(repaint: page?.position);

  final BuildContext at;
  final ScrollableState? page;
  final double travel;

  @override
  void paintChildren(FlowPaintingContext context) {
    var dy = 0.0;
    final me = at.findRenderObject(), view = page?.context.findRenderObject();
    if (me is RenderBox && view is RenderBox && me.attached && view.attached) {
      dy = (-me.localToGlobal(Offset.zero, ancestor: view).dy).clamp(0.0, travel);
    }
    context.paintChild(0, transform: Matrix4.translationValues(0, dy, 0));
  }

  @override
  bool shouldRepaint(_StickyDelegate old) => old.page != page || old.travel != travel;
}

/// One class (or a free time) in its cell.
class _Block extends StatelessWidget {
  const _Block({required this.item, required this.tone, required this.sizes, required this.width, this.onTap});

  final TtbItem item;
  final KitTone tone;
  final _Sizes sizes;
  final double width;
  final ValueChanged<TtbItem>? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final i = item;
    final radius = BorderRadius.circular(AppRadius.chip);
    final dashed = i.free || i.draft;
    // a free time is an empty cell waiting; a real class carries the subject's tint, a little deeper than a badge's
    final fill = i.free ? c.cardBg : Color.lerp(tone.tint, tone.color, c.isDark ? .06 : .10)!;
    final ink = tone.ink;
    final time = width >= sizes.scaler.scale(108) ? ttbTimeText(i.start, i.end) : AppTime.clockMinutes(i.start);
    final place = ttbPlaceText(i);
    final roomy = width >= sizes.scaler.scale(128);
    final type = i.free
        ? 'ttb_free'.tr
        : i.draft
            ? 'ttb_draft'.tr
            : i.paused
                ? 'ttb_paused'.tr
                : [ttbTypeText(i), if (roomy && place.isNotEmpty) place].join(' · ');
    final small = AppType.meta(context).copyWith(fontSize: sizes.small, height: _Sizes.line, color: Color.lerp(ink, c.textDark, .35), fontWeight: FontWeight.w500);
    Widget text(String v, TextStyle style, {int lines = 1}) =>
        Text(v, maxLines: lines, overflow: TextOverflow.ellipsis, textScaler: sizes.scaler, style: style);

    final body = Padding(
      padding: EdgeInsetsDirectional.fromSTEB(dashed ? AppSpace.xs : _Sizes.accent + AppSpace.xxs + AppSpace.hair, _Sizes._pad, AppSpace.xxs, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        text(i.shortName, TeacherTimetableGrid._nameStyle(context, sizes).copyWith(color: ink), lines: sizes.nameLines),
        text(time, small.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        text(type, small),
      ]),
    );
    return Semantics(
      button: onTap != null,
      label: [
        i.packageTitle ?? i.shortName,
        '${recurrenceDayName(i.day)} ${ttbTimeText(i.start, i.end)}',
        ttbTypeText(i),
        if (place.isNotEmpty) place,
        if (i.free) 'ttb_free'.tr,
        if (i.draft) 'ttb_draft'.tr,
        if (i.paused) 'ttb_paused'.tr,
      ].join('، '),
      excludeSemantics: true,
      onTap: onTap == null ? null : () => onTap!(i),
      child: Opacity(
        opacity: i.paused ? .62 : 1,
        child: CustomPaint(
          painter: dashed ? AppDashedPainter(color: tone.color, fill: fill, radius: radius, dash: AppSpace.xxs, gap: AppSpace.xxs - 1) : null,
          child: Material(
            color: dashed ? fill.withValues(alpha: 0) : fill,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('ttb.block.${i.day}.${i.start}.${i.packageId}'),
              onTap: onTap == null ? null : () => onTap!(i),
              hoverColor: tone.color.withValues(alpha: .12),
              child: Stack(children: [
                if (!dashed)
                  PositionedDirectional(start: 0, top: 0, bottom: 0, width: _Sizes.accent, child: ColoredBox(color: tone.color)),
                Positioned.fill(child: ClipRect(child: OverflowBox(alignment: AlignmentDirectional.topStart, maxHeight: double.infinity, child: body))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// "+3": the classes that did not fit in the row, opened as a list.
class _More extends StatelessWidget {
  const _More({required this.items, required this.sizes, this.onTap});

  final List<TtbItem> items;
  final _Sizes sizes;
  final ValueChanged<List<TtbItem>>? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.chip);
    return Material(
      color: c.kit.track,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('ttb.more.${items.first.day}.${items.first.start}'),
        onTap: onTap == null ? null : () => onTap!(items),
        child: Center(
          child: Text(
            appDigits('ttb_more'.tr.replaceAll('{n}', '${items.length}')),
            textDirection: TextDirection.ltr,
            semanticsLabel: '${appDigits('${items.length}')} ${'ttb_same_time'.tr}',
            textScaler: sizes.scaler,
            style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
