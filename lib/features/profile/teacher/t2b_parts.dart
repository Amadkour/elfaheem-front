// lib/features/profile/teacher/t2b_parts.dart
//
// The hero pieces of the teacher's T2b pages (redesign: schedule, account, complaints, messages), as drawn in
// Tea2Schedule / Tea2Account / Tea2Chat: glass pills that switch the page's view on the hero's lower edge, and a
// glass hero button beside the page's one filled button. Teacher motion only: M9 presses, M13 on the selected pill.
//
//   T2bHeroPills(items: [T2bPill('Calendar', icon: …), T2bPill('Scheduled', count: 2)], index: i, onChanged: …)
//   T2bHeroButton(label: 'Share', icon: Icons.share_outlined, onTap: …)
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appDigits, appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly;

/// One pill of [T2bHeroPills].
class T2bPill {
  const T2bPill(this.label, {this.icon, this.count, this.key});

  final String label;
  final IconData? icon;

  /// A small red count after the label (unread, waiting for you); nothing when null or 0.
  final int? count;
  final String? key;
}

/// The hero's view switch: a row of glass pills, the chosen one in the card colour with the text ink. It scrolls
/// sideways when the pills do not fit (a phone with five filters).
class T2bHeroPills extends StatefulWidget {
  const T2bHeroPills({super.key, required this.items, required this.index, required this.onChanged});

  final List<T2bPill> items;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  State<T2bHeroPills> createState() => _T2bHeroPillsState();
}

class _T2bHeroPillsState extends State<T2bHeroPills> {
  final _selected = GlobalKey();

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(T2bHeroPills old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _reveal();
  }

  /// On a phone the row is wider than the screen: the selected pill is scrolled into view (only this row moves, never
  /// the page around it).
  void _reveal() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _selected.currentContext;
        if (!mounted || ctx == null) return;
        Scrollable.of(ctx).position.ensureVisible(ctx.findRenderObject()!, alignment: .5);
      });

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        child: Row(children: [
          for (final (i, item) in widget.items.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.xs),
            KeyedSubtree(
              key: i == widget.index ? _selected : null,
              child: _HeroPill(item: item, selected: i == widget.index, onTap: () => widget.onChanged(i)),
            ),
          ],
        ]),
      );
}

/// One glass chip that toggles on its own (a section shown or hidden), drawn like a hero pill; null [onTap] = busy.
class T2bHeroChip extends StatelessWidget {
  const T2bHeroChip({super.key, required this.label, required this.selected, this.onTap});

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => _HeroPill(item: T2bPill(label), selected: selected, onTap: onTap ?? () {});
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.item, required this.selected, required this.onTap});

  final T2bPill item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = selected ? c.textDark : c.onHero;
    final radius = BorderRadius.circular(AppRadius.pill);
    final n = item.count ?? 0;
    return Semantics(
      key: item.key == null ? null : ValueKey<String>(item.key!),
      button: true,
      selected: selected,
      label: n > 0 ? '${item.label}, $n' : item.label,
      excludeSemantics: true,
      child: AppJelly(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            // 48 to touch, 40 to see (`.hero-tabs button`)
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.xxs),
              child: AnimatedContainer(
                duration: AppMotion.of(context).base,
                curve: AppMotion.curve,
                constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
                decoration: BoxDecoration(
                  color: selected ? c.cardBg : c.heroGlass,
                  borderRadius: radius,
                  border: Border.all(color: selected ? c.cardBg : c.heroGlassBorder, width: AppBorder.hairline),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (item.icon != null) ...[
                      kitIcon(item.icon!, size: AppIconSize.md, color: ink),
                      const SizedBox(width: AppSpace.xs),
                    ],
                    Text(item.label,
                        maxLines: 1,
                        style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                    if (n > 0) ...[
                      const SizedBox(width: AppSpace.xs),
                      Container(
                        constraints: const BoxConstraints(minWidth: AppSpace.lg),
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                        height: AppSpace.lg,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: c.danger, borderRadius: radius),
                        child: Text(appNumber(n),
                            style: AppType.overline(context).copyWith(color: appInkOnFill(context, c.danger))),
                      ),
                    ],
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

/// The hero's figures (up to four glass tiles): one row from 560 px or for three, else two rows of two (a phone keeps the
/// labels whole).
class T2bHeroFigures extends StatelessWidget {
  const T2bHeroFigures({super.key, required this.stats, this.columns});

  /// Wide: the row's columns (default one per figure); more than [stats] leaves the end free.
  final int? columns;

  final List<AppHeroStat> stats;

  static const double _oneRowFrom = AppWidth.phoneMax / 2; // the reference: one row of four from a 320 px phone up
  static const double _wideFrom = 560;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        Widget row(List<AppHeroStat> s) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < s.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.xs), Expanded(child: s[i])],
            ]);
        if (box.maxWidth >= _wideFrom) {
          final free = (columns ?? 0) - stats.length;
          if (free <= 0) return row(stats);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final s in stats) ...[Expanded(child: s), const SizedBox(width: AppSpace.xs)],
            Spacer(flex: free),
          ]);
        }
        if (box.maxWidth >= _oneRowFrom) {
          // a phone: four small glass tiles in one row, the label free to take two lines (the reference)
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < stats.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpace.xs),
                Expanded(child: _SmallFigure(value: stats[i].value, label: stats[i].label)),
              ],
            ]),
          );
        }
        final half = (stats.length / 2).ceil();
        return Column(mainAxisSize: MainAxisSize.min, children: [
          row(stats.sublist(0, half)),
          const SizedBox(height: AppSpace.xs),
          row(stats.sublist(half)),
        ]);
      });
}

/// One figure of the phone row: the value, the label under it on up to two lines, on the hero glass.
class _SmallFigure extends StatelessWidget {
  const _SmallFigure({required this.value, required this.label});

  final String value, label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: '$label: $value',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.sm),
        decoration: BoxDecoration(
          color: c.heroGlass,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(appDigits(value), maxLines: 1, style: AppType.statFigure(context, wide: false).copyWith(color: c.onHero)),
          ),
          const SizedBox(height: AppSpace.xxs),
          Text(label,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: AppType.overline(context).copyWith(color: c.onHeroMuted)),
        ]),
      ),
    );
  }
}

/// A button on the hero: glass with the on-hero ink (the reference's light button), jelly press (M9).
class T2bHeroButton extends StatelessWidget {
  const T2bHeroButton({super.key, required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: AppJelly(
        enabled: onTap != null,
        child: Material(
          color: c.heroGlass,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[
                    kitIcon(icon!, size: AppIconSize.md, color: c.onHero),
                    const SizedBox(width: AppSpace.xs),
                  ],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed drop zone (Tea2 `.dropz`): the icon, what to do, the accepted files.
class T2bDropZone extends StatelessWidget {
  const T2bDropZone({super.key, required this.icon, required this.label, required this.onTap, this.line});

  final IconData icon;
  final String label;
  final String? line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: CustomPaint(
        foregroundPainter: _DashEdge(c.textLight.withValues(alpha: .6)),
        child: Material(
          color: c.kit.well,
          borderRadius: BorderRadius.circular(AppRadius.tile),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs, vertical: AppSpace.md),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                kitIcon(icon, size: AppIconSize.md, color: c.textDark),
                const SizedBox(height: AppSpace.xxs),
                Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                if (line != null) Text(line!, textAlign: TextAlign.center, style: AppType.meta(context)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DashEdge extends CustomPainter {
  _DashEdge(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.tile)));
    for (final m in path.computeMetrics()) {
      for (double at = 0; at < m.length; at += AppSpace.xs + AppSpace.xxs) {
        canvas.drawPath(m.extractPath(at, at + AppSpace.xs), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_DashEdge old) => old.color != color;
}
