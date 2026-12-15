// stu_bits.dart: the small pieces every student page of the redesign shares.
//
//   StuDashLine    `1px dashed var(--k-line)`: the line between two rows of a card
//   StuLink        `.k-link`: a bold word at a card's head or a row's end, 44 high to the finger
//   stuWhen        a coming moment in words: "today 9:00 PM" · "tomorrow 9:00 PM" · "Thursday" · "12 Dec"
//   stuAgo         a past day in words: "today" · "yesterday" · "3 days ago" · "12 Dec"
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;

/// `.k-side2`: a page's side column.
const double kStuSide = 340;

class StuDashLine extends StatelessWidget {
  const StuDashLine({super.key, this.gap = 0});

  /// The room above and under the line.
  final double gap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: gap),
        child: CustomPaint(size: const Size(double.infinity, AppBorder.hairline), painter: _Dashes(context.colors.kit.line)),
      );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.strong;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset((x + 4).clamp(0, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

class StuLink extends StatelessWidget {
  const StuLink(this.label, {super.key, this.onTap, this.icon, this.ink});

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final color = ink ?? AppAreaScope.of(context).ink;
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: color), const SizedBox(width: AppSpace.xxs)],
              Flexible(
                child: Text(label,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: color, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

int _daysFromNow(DateTime utc) {
  final a = AppTime.toZone(AppTime.now()), b = AppTime.toZone(utc.toUtc());
  return DateTime(b.year, b.month, b.day).difference(DateTime(a.year, a.month, a.day)).inHours ~/ 24;
}

/// [time]: the weekday also carries its clock ("Sunday 10:00 AM").
String stuWhen(DateTime at, {bool time = false}) {
  final utc = at.toUtc();
  final d = _daysFromNow(utc);
  final clock = AppTime.time(utc);
  if (d == 0) return '${t('اليوم', 'today')} $clock';
  if (d == 1) return '${t('غدًا', 'tomorrow')} $clock';
  if (d > 1 && d < 7) {
    final day = AppTime.date(utc, pattern: 'EEEE');
    return time ? '$day $clock' : day;
  }
  final date = AppTime.date(utc, pattern: d.abs() > 300 ? 'd MMMM y' : 'd MMMM');
  return time ? '$date، $clock' : date;
}

String stuAgo(DateTime at) {
  final d = -_daysFromNow(at);
  if (d <= 0) return t('اليوم', 'today');
  if (d == 1) return t('أمس', 'yesterday');
  if (d < 7) return countText(d, ar1: 'أمس', ar2: 'قبل يومين', arFew: 'قبل {n} أيام', arMany: 'قبل {n} يومًا', en1: 'yesterday', en: '{n} days ago');
  if (d < 14) return t('الأسبوع الماضي', 'last week');
  return AppTime.date(at.toUtc(), pattern: d > 300 ? 'd MMMM y' : 'd MMMM');
}

/// `.k-rules`: at most three plain lines, each with its small icon box.
class StuRules extends StatelessWidget {
  const StuRules({super.key, required this.items, this.tone});

  /// The boxes' tone; the page's area by default.
  final KitTone? tone;

  final List<({IconData icon, String text})> items;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        for (final (i, r) in items.indexed) ...[
          if (i > 0) const SizedBox(height: AppSpace.xs),
          Row(children: [
            AppIconBox(icon: r.icon, tone: tone ?? AppAreaScope.of(context).tone, size: 34),
            const SizedBox(width: AppSpace.sm - AppSpace.hair),
            Expanded(child: Text(r.text, style: AppType.label(context).copyWith(fontSize: 14, color: context.colors.textDark, fontWeight: FontWeight.w700))),
          ]),
        ],
      ]);
}

/// `.k-side2`: [main] and a [kStuSide] column at the end on a wide page, one column on a phone.
class StuTwoColumns extends StatelessWidget {
  const StuTwoColumns({super.key, required this.main, required this.side, this.gap = AppSpace.md});

  final List<Widget> main;
  final List<Widget> side;
  final double gap;

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> all) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, w) in all.indexed) ...[if (i > 0) SizedBox(height: gap), w],
        ]);
    return LayoutBuilder(builder: (context, box) {
      if (side.isEmpty || box.maxWidth < kStuTwoFrom) return column([...main, ...side]);
      return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: column(main)),
        const SizedBox(width: AppSpace.lg - AppSpace.xxs),
        SizedBox(width: kStuSide, child: column(side)),
      ]);
    });
  }
}

/// From this room the side column stands beside the main one.
const double kStuTwoFrom = 820;

/// A framed box inside a card (`border: 1.5px solid var(--k-line)`): a book, a package, a choice. Presses in when tappable.
class StuFramed extends StatelessWidget {
  const StuFramed({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(AppSpace.xs), this.color, this.edge});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? color, edge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.tile + AppSpace.hair);
    final box = Material(
      type: MaterialType.transparency,
      child: Ink(
        decoration: BoxDecoration(
            color: color ?? c.cardBg, borderRadius: radius, border: Border.all(color: edge ?? c.kit.line, width: AppBorder.strong)),
        child: InkWell(onTap: onTap, borderRadius: radius, child: Padding(padding: padding, child: child)),
      ),
    );
    return onTap == null ? box : AppJelly(wide: true, child: box);
  }
}
