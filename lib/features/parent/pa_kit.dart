// lib/features/parent/pa_kit.dart — the parent's redesign pieces (Pa2*, phase 4), shared by every parent page.
//
//   PaKids          the children the switcher shows and the one picked (null = all). ONE instance lives in the parent
//                   dashboard and follows the Today overview (no request of its own); a pushed page reads it if it
//                   is there and draws nothing otherwise.
//   PaKidSwitcher   the top bar's child chips (AppChip onHero on phones): "الكل" with the count, one chip per child
//                   with a status dot, a dashed "+" (add a child) at the end.
//   PaKidAvatar     a child's initial on the child's own accent (the same child keeps the same colour everywhere).
//   PaHeroPage      the page frame: the switcher band, then AppHero with the body riding up over it (AppHeroOverlap),
//                   pull to refresh. Every parent tab and pushed page is built on it.
//   paRole          wraps a pushed page in the parent's role scope (a pushed route leaves the shell's scope).
//
// Motion: the parent uses M9 (jelly, inside the kit buttons and chips), M10 (numbers), M13 (tabs) and M14 (sheets)
// only; the kit enforces it (AppAreaScope.role is not playful).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/design/app_fold_head.dart' show AppFieldPaint;
import 'package:provider/provider.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/kit_line_icons.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/features/messaging/notification/notifications_provider.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly, AppOdometer;
import 'package:provider/single_child_widget.dart';

import 'parent_link_providers.dart';
import 'parent_overview.dart';

/// What a chip needs above and below to be a full touch target.
const double _chipTouchGap = (AppTouch.min - AppChip.height) / 2;

/// One chip of the switcher.
@immutable
class PaKid {
  const PaKid({required this.id, required this.name, this.status, this.grade = ''});

  final int id;
  final String name;

  /// `on_track` · `watch` · `needs_you` · `quiet` · null (no pulse): the chip's dot.
  final String? status;

  /// The grade's name, when the server sent one.
  final String grade;

  String get firstName => name.trim().split(RegExp(r'\s+')).first;
}

/// The children of the switcher and the one picked (null = all).
class PaKids extends ChangeNotifier {
  /// "Add a child" for a pushed page's switcher (the dashboard sets it; null = off).
  VoidCallback? onAdd;

  List<PaKid> _kids = const [];
  int? _selected;

  List<PaKid> get kids => _kids;
  int? get selected => _selected;

  PaKid? get current {
    for (final k in _kids) {
      if (k.id == _selected) return k;
    }
    return null;
  }

  void setKids(List<PaKid> kids) {
    _kids = kids;
    if (_selected != null && !kids.any((k) => k.id == _selected)) _selected = null;
    notifyListeners();
  }

  void select(int? id) {
    if (id == _selected) return;
    _selected = id;
    notifyListeners();
  }

  /// The dashboard's instance, or null outside it (a test, a page pushed from elsewhere).
  static PaKids? maybeOf(BuildContext context, {bool listen = true}) {
    try {
      return listen ? context.watch<PaKids>() : context.read<PaKids>();
    } on ProviderNotFoundException {
      return null;
    }
  }
}

bool paIsAr() => AppConfig.lang.toString().toLowerCase().startsWith('ar');

/// [ar] or [en] in the current language.
String paT(String ar, String en) => paIsAr() ? ar : en;

/// A translated key with `{name}` style placeholders filled.
String paFmt(String key, Map<String, Object?> params) {
  var s = key.tr;
  params.forEach((k, v) => s = s.replaceAll('{$k}', '${v ?? ''}'));
  return s;
}

/// [paFmt] of the sentence written for this child: `<key>_m` for a boy, `<key>_f` for a girl, [key] itself (worded
/// for both) when the study profile has no gender.
String paFmtKid(String key, Object? gender, Map<String, Object?> params) =>
    paFmt(gender == 'm' || gender == 'f' ? '${key}_$gender' : key, params);

bool paWide(BuildContext context) => (MediaQuery.maybeSizeOf(context)?.width ?? 0) >= Breakpoints.mobile;

/// The accent a child wears everywhere (by id, so it never moves when the list changes).
KitTone paKidTone(BuildContext context, int id) {
  const order = [AppAccent.grape, AppAccent.mint, AppAccent.sun, AppAccent.lime, AppAccent.pink, AppAccent.sky];
  return context.colors.kit.accent(order[id.abs() % order.length]);
}

/// The status dot's colour, or null (no dot).
Color? paStatusDot(BuildContext context, String? status) {
  final kit = context.colors.kit;
  return switch (status) {
    'on_track' => kit.ok.color,
    'watch' => kit.warn.color,
    'needs_you' => kit.live.color,
    'quiet' => kit.lock,
    _ => null,
  };
}

/// The kit's line drawing of [icon] when there is one (the design's `.k-ic`), else the icon itself.
Widget paIcon(IconData icon, {required double size, required Color color}) => kitIcon(icon, size: size, color: color);

/// [AppIconBox] with the line drawing of [icon] when there is one.
Widget paIconBox(IconData icon, {KitTone? tone, double size = AppDashSize.glyph}) {
  final glyph = kitGlyphOf(icon);
  return glyph == null ? AppIconBox(icon: icon, tone: tone, size: size) : AppIconBox(glyph: glyph, tone: tone, size: size);
}

/// Wraps a pushed page in the parent's accent (the hero, tiles and buttons follow it).
Widget paRole(Widget child) => AppAreaScope.role(role: AppRoleAccent.parent, child: child);

/// The header tools of a pushed parent page (Pa2 `mtools`, the shell's [ShellPhoneTools] for the parent): messages,
/// the bell with its count, the avatar menu.
List<Widget> paBarTools(BuildContext context, {String? helpPageId}) {
  try {
    context.read<MyAuthProvider>();
  } on ProviderNotFoundException {
    return const []; // a host without the app's providers (a layout test)
  }
  var unread = 0;
  try {
    unread = context.select<NotificationsProvider, int>((p) => p.unreadCount);
  } on ProviderNotFoundException {
    // no notifications provider: the bell without a count
  }
  return [ShellPhoneTools(helpPageId: helpPageId, unread: unread)];
}

/// A destructive step as a red, underlined text link (Pa2 `.kd-revoke`, "إلغاء الطلب"): never a button, 48 px tall.
class PaDangerLink extends StatelessWidget {
  const PaDangerLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = context.colors.kit.live.ink;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
            child: Align(
              widthFactor: 1,
              child: Text(label,
                  style: AppType.label(context).copyWith(
                      color: ink, fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: ink)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A card head's text link (Pa2 `.k-ch a`: 13 / 700 in the accent, no pill), 48 px tall to touch.
class PaTextLink extends StatelessWidget {
  const PaTextLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.control),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs, vertical: AppSpace.sm),
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(color: AppAreaScope.of(context).ink, fontWeight: FontWeight.w700)),
          ),
        ),
      );
}

/// A child's initial on the child's accent.
class PaKidAvatar extends StatelessWidget {
  const PaKidAvatar({super.key, required this.id, required this.name, this.size = AppChip.avatar, this.ring = false});

  /// The glass ring around it on a hero.
  final bool ring;

  final int id;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tone = paKidTone(context, id);
    final initial = name.trim().isEmpty ? '' : name.withoutTitle.characters.first;
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: ring ? [BoxShadow(color: context.colors.heroGlassBorder, spreadRadius: AppSpace.xxs)] : null,
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [tone.color, Color.lerp(tone.color, tone.ink, .35)!],
          ),
        ),
        child: Text(
          initial,
          style: appText(size * .42, w: FontWeight.w700, c: context.colors.onHero),
        ),
      ),
    );
  }
}

/// The child chips: "All" (with the count), one per child (status dot), a dashed "+" to add a child.
class PaKidSwitcher extends StatelessWidget {
  const PaKidSwitcher({
    super.key,
    required this.kids,
    required this.selected,
    required this.onSelect,
    this.showAll = true,
    this.onAdd,
    this.onHero = true,
  });

  final List<PaKid> kids;
  final int? selected;
  final ValueChanged<int?> onSelect;

  /// The "All" chip (a page about one child leaves it out).
  final bool showAll;
  final VoidCallback? onAdd;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final chips = <Widget>[
      if (showAll)
        _KidChip(
          key: const ValueKey('pa.kid.all'),
          label: 'pa_all'.tr,
          onHero: onHero,
          selected: selected == null,
          tone: c.kit.role(AppRoleAccent.parent).tone,
          avatar: Container(
            width: AppChip.avatar,
            height: AppChip.avatar,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: c.kit.role(AppRoleAccent.parent).a),
            child: Text(appDigits('${kids.length}'), style: appText(AppIconSize.xs, w: FontWeight.w700, c: c.onHero)),
          ),
          onTap: () => onSelect(null),
        ),
      for (final k in kids)
        _KidChip(
          key: ValueKey('pa.kid.${k.id}'),
          label: k.firstName,
          onHero: onHero,
          selected: selected == k.id,
          tone: paKidTone(context, k.id),
          dot: paStatusDot(context, k.status),
          avatar: PaKidAvatar(id: k.id, name: k.name),
          onTap: () => onSelect(k.id),
        ),
    ];
    final add = onAdd;
    // on the phone's band the "+" scrolls with the chips (the design's strip)
    final inList = add != null && onHero;
    final list = ListView(
      scrollDirection: Axis.horizontal,
      shrinkWrap: add != null && !inList,
      padding: EdgeInsets.zero,
      children: [
        for (final (i, w) in chips.indexed) ...[
          if (i > 0) const SizedBox(width: AppSpace.xs),
          Center(child: w),
        ],
        if (inList) ...[
          const SizedBox(width: AppSpace.xs),
          _AddChip(onTap: add, onHero: true),
        ],
      ],
    );
    if (add == null || inList) return SizedBox(height: AppTouch.min, child: list);
    // a wide row: the add chip stays in view after the chips (they scroll when there are many); with room it carries
    // its label, "+ Add a child" (Pa2 `.pa-kadd`), else the dashed "+"
    return SizedBox(
      height: AppTouch.min,
      child: LayoutBuilder(builder: (context, box) {
        final roomy = box.maxWidth / MediaQuery.textScalerOf(context).scale(1) >= AppTile.narrow * 1.75;
        return Row(children: [
          Flexible(child: list),
          const SizedBox(width: AppSpace.xs),
          _AddChip(onTap: add, onHero: onHero, label: roomy),
        ]);
      }),
    );
  }
}

/// One chip of the switcher (Pa2 `.pa-kid`): the avatar at the start, the first name, the status dot after it. On a
/// phone's green band a glass chip (picked: the card fill); on a wide page a card chip (picked: the child's tint and
/// edge).
class _KidChip extends StatelessWidget {
  const _KidChip({
    super.key,
    required this.label,
    required this.avatar,
    required this.selected,
    required this.onHero,
    required this.tone,
    required this.onTap,
    this.dot,
  });

  final String label;
  final Widget avatar;
  final bool selected, onHero;
  final KitTone tone;
  final Color? dot;
  final VoidCallback onTap;

  static const double _dot = AppSpace.xs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Color fill, edge, ink;
    if (onHero) {
      fill = selected ? c.cardBg : c.heroGlass;
      edge = selected ? c.cardBg : c.heroGlassBorder;
      ink = selected ? c.textDark : c.onHero;
    } else {
      fill = selected ? tone.tint : c.cardBg;
      edge = selected ? tone.color : c.kit.line;
      ink = c.textDark;
    }
    final radius = BorderRadius.circular(AppRadius.pill);
    final d = dot;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: AppJelly(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: AnimatedContainer(
              duration: AppMotion.of(context).base,
              height: AppChip.height,
              padding: const EdgeInsetsDirectional.only(start: AppSpace.xxs, end: AppSpace.sm),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: radius,
                border: Border.all(color: edge, width: AppBorder.strong),
                boxShadow: selected && !onHero ? [BoxShadow(color: tone.color.withValues(alpha: .35), blurRadius: AppSpace.md, offset: const Offset(0, AppSpace.xs), spreadRadius: -AppSpace.xs)] : null,
              ),
              child: ExcludeSemantics(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  avatar,
                  const SizedBox(width: AppSpace.xs),
                  Text(label, maxLines: 1, style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
                  if (d != null) ...[
                    const SizedBox(width: AppSpace.xs),
                    Container(width: _dot, height: _dot, decoration: BoxDecoration(shape: BoxShape.circle, color: d)),
                  ],
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddChip extends StatelessWidget {
  const _AddChip({required this.onTap, required this.onHero, this.label = false});

  final VoidCallback onTap;
  final bool onHero;

  /// "+ Add a child" as a dashed pill instead of the dashed "+".
  final bool label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = onHero ? c.onHero : c.textMedium;
    return Semantics(
      button: true,
      label: 'pa_add_child'.tr,
      child: Tooltip(
        message: 'pa_add_child'.tr,
        child: InkResponse(
          key: const ValueKey('pa.kid.add'),
          onTap: onTap,
          radius: AppTouch.min / 2,
          child: !label
              ? SizedBox.square(
                  dimension: AppTouch.min,
                  child: Center(
                    child: CustomPaint(
                      painter: _DashedCircle(color: onHero ? c.heroGlassBorder : c.kit.line),
                      child: SizedBox.square(
                        dimension: AppChip.height,
                        child: Icon(Icons.add_rounded, size: AppIconSize.md, color: ink),
                      ),
                    ),
                  ),
                )
              // wide (Pa2 `.pa-kadd` with its label): a dashed pill, "+ Add a child" in the accent
              : SizedBox(
                  height: AppTouch.min,
                  child: Center(
                    child: CustomPaint(
                      painter: _DashedCircle(color: c.kit.line),
                      child: Container(
                        height: AppChip.height,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm),
                        child: ExcludeSemantics(
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.add_rounded, size: AppIconSize.sm, color: AppAreaScope.of(context).ink),
                            const SizedBox(width: AppSpace.xxs),
                            Text('pa_add_child'.tr,
                                maxLines: 1,
                                style: AppType.label(context).copyWith(color: AppAreaScope.of(context).ink, fontWeight: FontWeight.w700)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  const _DashedCircle({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    final r = Rect.fromLTWH(0, 0, size.width, size.height).deflate(AppBorder.strong / 2);
    if ((size.width - size.height).abs() > AppBorder.strong) {
      // a pill: dash its outline
      final pill = r.height / 2;
      final path = Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(pill)));
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += AppSpace.xs) {
          canvas.drawPath(m.extractPath(d, d + AppSpace.xs * .55), paint);
        }
      }
      return;
    }
    const dashes = 18;
    const sweep = 3.14159265 * 2 / dashes;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(r, i * sweep, sweep * .55, false, paint);
    }
  }

  @override
  bool shouldRepaint(_DashedCircle old) => old.color != color;
}

/// The band under the phone top bar that carries the switcher (the top bar's colour, so both read as one); on a wide
/// screen a plain row above the hero.
class PaSwitcherBand extends StatelessWidget {
  const PaSwitcherBand({super.key, this.showAll = true, this.onAdd, this.onSelect, this.selectedId, this.kids, this.allSelected = false});

  /// The children to show when the page has its own list (no dashboard [PaKids] above it).
  final List<PaKid>? kids;

  /// "All" drawn picked even though [selectedId] is null for another reason (a page with its own pick).
  final bool allSelected;

  /// The chip shown picked (a page about one child); null = the one in [PaKids].
  final int? selectedId;

  final bool showAll;
  final VoidCallback? onAdd;

  /// Default: picks the child in [PaKids].
  final ValueChanged<int?>? onSelect;

  @override
  Widget build(BuildContext context) {
    final shared = PaKids.maybeOf(context);
    final list = kids ?? shared?.kids ?? const <PaKid>[];
    if (list.isEmpty && onAdd == null) return const SizedBox.shrink();
    final wide = paWide(context);
    final row = PaKidSwitcher(
      kids: list,
      selected: allSelected ? null : (selectedId ?? (kids == null ? shared?.selected : null)),
      showAll: showAll && list.isNotEmpty,
      onAdd: onAdd ?? shared?.onAdd,
      onHero: !wide,
      onSelect: onSelect ?? (id) => shared?.select(id),
    );
    if (wide) {
      return Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.sm),
        child: row,
      );
    }
    return AppFieldPaint(
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, 0, AppSpace.md, AppSpace.xs),
        child: row,
      ),
    );
  }
}

/// A parent page: the switcher band, the hero with the body riding up over it, pull to refresh.
class PaHeroPage extends StatelessWidget {
  const PaHeroPage({
    super.key,
    required this.hero,
    required this.body,
    this.band,
    this.onRefresh,
    this.width = AppWidth.content,
  });

  final Widget hero;

  /// The cards under the hero (a Column of them).
  final Widget body;

  /// The switcher band (null = none).
  final Widget? band;
  final Future<void> Function()? onRefresh;
  final AppWidth width;

  @override
  Widget build(BuildContext context) {
    final wide = paWide(context);
    final gutter = wide ? AppSpace.lg : AppSpace.md;
    final list = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: AppSpace.xl),
      children: [
        ?band,
        AppHeroOverlap(
          hero: hero,
          body: Padding(
            padding: EdgeInsets.symmetric(horizontal: gutter),
            child: Center(
              child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width.max), child: body),
            ),
          ),
        ),
      ],
    );
    return onRefresh == null ? list : AppRefresh(onRefresh: onRefresh!, child: list);
  }
}

/// A column of cards with the kit's gap.
class PaStack extends StatelessWidget {
  const PaStack({super.key, required this.children, this.gap = AppSpace.md});

  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
      ]);
}

/// Two columns from 1000 px ([start] wider), one under the other below.
class PaColumns extends StatelessWidget {
  const PaColumns({super.key, required this.start, required this.end, this.startFlex = 7, this.endFlex = 4});

  final List<Widget> start, end;
  final int startFlex, endFlex;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (box.maxWidth < Breakpoints.desktop || end.isEmpty) return PaStack(children: [...start, ...end]);
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: startFlex, child: PaStack(children: start)),
          const SizedBox(width: AppSpace.lg),
          Expanded(flex: endFlex, child: PaStack(children: end)),
        ]);
      });
}

/// A small numbered step (the empty Today's "how to link").
class PaStep extends StatelessWidget {
  const PaStep({super.key, required this.n, required this.title, required this.text});

  final int n;
  final String title, text;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: c.kit.well,
        borderRadius: BorderRadius.circular(AppRadius.tile),
        border: Border.all(color: c.kit.line, width: AppBorder.strong),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: AppSpace.xl,
          height: AppSpace.xl,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [set.btnA, set.btnB])),
          child: Text(appDigits('$n'), style: appText(AppIconSize.sm, w: FontWeight.w700, c: set.btnFg)),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(title, style: AppType.tileTitle(context)),
        const SizedBox(height: AppSpace.xxs),
        Text(text, style: AppType.meta(context)),
      ]),
    );
  }
}

/// A sheet header row: an icon box, the title (and an optional line under it).
class PaSheetHead extends StatelessWidget {
  const PaSheetHead({super.key, this.icon, this.glyph, required this.title, this.subtitle, this.tone}) : assert(icon != null || glyph != null);

  final IconData? icon;

  /// A kit line icon by name, instead of [icon].
  final String? glyph;
  final String title;
  final String? subtitle;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) => Row(children: [
        glyph != null ? AppIconBox(glyph: glyph!, tone: tone, size: AppDashSize.glyph) : paIconBox(icon!, tone: tone),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: AppType.section(context)),
            if (subtitle != null && subtitle!.isNotEmpty) Text(subtitle!, style: AppType.meta(context)),
          ]),
        ),
      ]);
}

/// Which child a row is about (Pa2Shared `.pa-tag`): the first name in the child's own tone.
class PaKidTag extends StatelessWidget {
  const PaKidTag({super.key, required this.id, required this.name});

  final int id;
  final String name;

  @override
  Widget build(BuildContext context) {
    final tone = paKidTone(context, id);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
      decoration: BoxDecoration(
        color: tone.tint,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: tone.color, width: AppBorder.hairline),
      ),
      child: Text(name.trim().split(RegExp(r'\s+')).first,
          maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700)),
    );
  }
}

/// A soft info line (an icon and a sentence on the well).
class PaNote extends StatelessWidget {
  const PaNote({super.key, required this.text, this.icon = Icons.info_outline_rounded, this.glyph});

  final String text;

  /// A kit line icon by name, instead of [icon].
  final String? glyph;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpace.sm),
      decoration: BoxDecoration(color: c.kit.well, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        glyph != null ? KitLineIcon(glyph!, size: AppIconSize.md, color: set.ink) : paIcon(icon, size: AppIconSize.md, color: set.ink),
        const SizedBox(width: AppSpace.xs),
        Expanded(child: Text(text, style: AppType.meta(context).copyWith(color: c.textMedium))),
      ]),
    );
  }
}

/// Pushes a parent page with the dashboard's providers it reads (the child switcher, the children, the overview, the
/// alerts) carried over, in the parent's accent.
Future<T?> paPush<T>(BuildContext context, Widget page, {RouteSettings? settings}) {
  final carried = paCarry(context, page);
  return Navigator.of(context).push<T>(MaterialPageRoute<T>(settings: settings, builder: (_) => carried));
}

/// [page] with those providers above it, in the parent's accent (what [paPush] pushes).
Widget paCarry(BuildContext context, Widget page) {
  final providers = <SingleChildWidget>[];
  void add<P extends ChangeNotifier>() {
    try {
      providers.add(ChangeNotifierProvider<P>.value(value: context.read<P>()));
    } on ProviderNotFoundException {
      // not under the dashboard: the page loads what it needs itself
    }
  }

  add<PaKids>();
  add<ParentLinkProvider>();
  add<ParentOverviewProvider>();
  add<ParentAlertsProvider>();
  return paRole(providers.isEmpty ? page : MultiProvider(providers: providers, child: page));
}

/// A card head's quiet note at the end of the row (`AppCard.action`).
class PaCardHint extends StatelessWidget {
  const PaCardHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Text(text, textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
      );
}

/// A small outlined chip that opens something (Pa2Kids `.kd-acts .k-chip`: 12.5 / 700, the icon first); a [locked] one
/// carries a small lock at its end. 48 px to touch with its padding.
class PaActionChip extends StatelessWidget {
  const PaActionChip({super.key, required this.label, required this.icon, required this.onTap, this.locked = false});

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: _chipTouchGap),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppChip.height),
            padding: EdgeInsets.symmetric(horizontal: paWide(context) ? AppSpace.sm : AppSpace.xs),
            decoration: BoxDecoration(
              color: c.cardBg,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: c.kit.line, width: AppBorder.strong),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              paIcon(icon, size: AppIconSize.sm, color: c.textDark),
              const SizedBox(width: AppSpace.xxs),
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w700)),
              ),
              if (locked) ...[
                const SizedBox(width: AppSpace.xxs + AppSpace.hair),
                KitLineIcon('lock', size: AppIconSize.xs, color: c.textDark),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// The wide dashed "+ Link another child" under the list (Pa2Kids `.kd-add`).
class PaDashedAdd extends StatelessWidget {
  const PaDashedAdd({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  static const double _height = 64, _radius = 22;

  @override
  Widget build(BuildContext context) {
    final ink = AppAreaScope.of(context).ink;
    return Semantics(
      button: true,
      child: CustomPaint(
        foregroundPainter: _DashedRRect(color: context.colors.kit.fieldEdge, radius: _radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(_radius),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _height),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_rounded, size: AppIconSize.md, color: ink),
                const SizedBox(width: AppSpace.xs),
                Flexible(child: Text(label, style: AppType.tileTitle(context).copyWith(color: ink, fontWeight: FontWeight.w700))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed frame around an optional pick (Pa2More `.cp-att`).
class PaDashedBox extends StatelessWidget {
  const PaDashedBox({super.key, required this.color, required this.child});

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
        foregroundPainter: _DashedRRect(color: color, radius: AppRadius.tile),
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs), child: child),
      );
}

class _DashedRRect extends CustomPainter {
  const _DashedRRect({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.focus;
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(AppBorder.hairline), Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += AppSpace.sm) {
        canvas.drawPath(m.extractPath(d, d + AppSpace.xs - AppBorder.hairline), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color || old.radius != radius;
}

/// One figure on the parent's hero (Pa2Today `.td-stat`): a glass tile, the label on top, the figure (rolled in by
/// AppOdometer, M10) under it and, on a wide page, one line that explains it.
class PaHeroStat extends StatelessWidget {
  const PaHeroStat({
    super.key,
    required this.label,
    required this.value,
    this.note,
    this.noteIcon,
    this.onTap,
    this.dot,
    this.valueFirst = false,
  });

  /// A coloured dot in the tile's top end corner (Alerts' priority).
  final Color? dot;

  /// The figure above its label (Alerts, Payments) instead of under it (Today).
  final bool valueFirst;

  /// A glyph before the note (the trend arrow).
  final IconData? noteIcon;

  final String label, value;

  /// The line under the figure (wide pages only); null = none.
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = paWide(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final n = note;
    final labelText = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
        // `.k-stat small`: 12.5 px, regular, at 75 %
        style: AppType.meta(context).copyWith(color: c.onHero.withValues(alpha: .75), fontWeight: FontWeight.w400));
    final tile = Container(
      // `.k-stat`: 14 px padding (10 on a phone, `.td-stats .k-stat`), a 1 px glass edge
      padding: EdgeInsets.all(wide ? AppSpace.sm + AppSpace.hair : AppSpace.xs + AppSpace.hair),
      decoration: BoxDecoration(
        color: c.heroGlass,
        borderRadius: radius,
        border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        if (!valueFirst) ...[labelText, const SizedBox(height: AppSpace.xxs)],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: AppOdometer(value,
                  memoryKey: 'pa.herostat:$label',
                  style: AppType.statFigure(context, wide: wide).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
            ),
          ),
          if (dot != null)
            Container(
              width: AppSpace.sm,
              height: AppSpace.sm,
              margin: const EdgeInsetsDirectional.only(start: AppSpace.xs, top: AppSpace.xxs),
              decoration: BoxDecoration(shape: BoxShape.circle, color: dot),
            ),
        ]),
        if (valueFirst) ...[const SizedBox(height: AppSpace.xxs), labelText],
        if (wide && n != null && n.isNotEmpty) ...[
          const SizedBox(height: AppSpace.xxs),
          Row(children: [
            if (noteIcon != null) Icon(noteIcon, size: AppIconSize.sm, color: c.onHeroMuted),
            Expanded(
              child: Text(n, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
            ),
          ]),
        ],
      ]),
    );
    final cell = Semantics(
      container: true,
      label: '$label $value${n == null || n.isEmpty ? '' : '. $n'}',
      child: ExcludeSemantics(child: tile),
    );
    if (onTap == null) return cell;
    return Material(type: MaterialType.transparency, child: InkWell(borderRadius: radius, onTap: onTap, child: cell));
  }
}

/// The hero's quiet button (Pa2Today `.td-glass`): a glass pill with the on-hero ink, beside the one filled button.
class PaGlassButton extends StatelessWidget {
  const PaGlassButton({super.key, required this.label, required this.onPressed, this.icon, this.trailingIcon, this.expand = false});

  final String label;
  final IconData? icon, trailingIcon;
  final VoidCallback onPressed;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    final i = icon;
    return Semantics(
      button: true,
      label: label,
      child: AppJelly(
        wide: expand,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onPressed,
            child: Container(
              height: AppTouch.min,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
              decoration: BoxDecoration(
                color: c.heroGlass,
                borderRadius: radius,
                border: Border.all(color: c.heroGlassBorder, width: AppBorder.strong),
              ),
              child: ExcludeSemantics(
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (i != null) ...[paIcon(i, size: AppIconSize.md, color: c.onHero), const SizedBox(width: AppSpace.xs)],
                    Flexible(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
                    ),
                    if (trailingIcon != null) ...[const SizedBox(width: AppSpace.xxs), Icon(trailingIcon, size: AppIconSize.md, color: c.onHero)],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A dashed hairline between rows (Pa2 `.td-ev` border).
class PaDashedRule extends StatelessWidget {
  const PaDashedRule({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: AppBorder.hairline,
        width: double.infinity,
        child: CustomPaint(painter: _DashedLine(color)),
      );
}

class _DashedLine extends CustomPainter {
  const _DashedLine(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.height;
    const dash = AppSpace.xxs, gap = AppBorder.focus * 1.5;
    for (var x = 0.0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, size.height / 2), Offset((x + dash).clamp(0, size.width), size.height / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_DashedLine old) => old.color != color;
}

/// A score bar with a marker (Pa2 `.td-bar`): a 10 px track, the child's figure in [color], the class average as a
/// dark upright line with a card-coloured halo.
class PaMarkerBar extends StatelessWidget {
  const PaMarkerBar({super.key, required this.value, required this.color, this.marker});

  /// 0..100.
  final double value;
  final double? marker;
  final Color color;

  static const double _track = AppSpace.xs + AppBorder.focus;
  static const double _mark = AppSpace.md + AppBorder.focus;
  static const double _markWidth = AppBorder.focus * 1.5;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = (value / 100).clamp(0.0, 1.0);
    final m = marker == null ? null : (marker! / 100).clamp(0.0, 1.0);
    return SizedBox(
      height: _mark,
      child: LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth;
        return Stack(alignment: AlignmentDirectional.centerStart, clipBehavior: Clip.none, children: [
          Container(
            height: _track,
            decoration: BoxDecoration(color: c.kit.line, borderRadius: BorderRadius.circular(AppRadius.pill)),
          ),
          Container(
            width: w * v,
            height: _track,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.pill)),
          ),
          if (m != null)
            PositionedDirectional(
              start: (w * m - _markWidth / 2).clamp(0.0, w - _markWidth),
              top: 0,
              bottom: 0,
              child: Container(
                width: _markWidth,
                decoration: BoxDecoration(
                  color: c.kit.ink,
                  borderRadius: BorderRadius.circular(AppBorder.focus),
                  boxShadow: [BoxShadow(color: c.cardBg, spreadRadius: AppBorder.focus)],
                ),
              ),
            ),
        ]);
      }),
    );
  }
}

/// A round outlined icon button (Pa2 `.k-ib`): the card fill, the kit line, the area ink; 48 px hit area.
class PaRoundIconButton extends StatelessWidget {
  const PaRoundIconButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkResponse(
          onTap: onPressed,
          radius: AppTouch.min / 2,
          child: SizedBox.square(
            dimension: AppTouch.min,
            child: Center(
              child: Container(
                width: AppChip.height + AppBorder.focus * 2,
                height: AppChip.height + AppBorder.focus * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.cardBg,
                  border: Border.all(color: c.kit.line, width: AppBorder.strong),
                ),
                child: paIcon(icon, size: AppIconSize.sm, color: set.ink),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cards in rows of [columns] with the kit's gap; each row as tall as its tallest card.
class PaGrid extends StatelessWidget {
  const PaGrid({super.key, required this.children, required this.columns, this.gap = AppSpace.md, this.stretch = true});

  final List<Widget> children;
  final int columns;
  final double gap;

  /// Each row as tall as its tallest card (IntrinsicHeight: not for cards that hold a LayoutBuilder).
  final bool stretch;

  @override
  Widget build(BuildContext context) {
    if (columns <= 1) return PaStack(gap: gap, children: children);
    final rows = (children.length / columns).ceil();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var r = 0; r < rows; r++) ...[
        if (r > 0) SizedBox(height: gap),
        _row(r),
      ],
    ]);
  }

  Widget _row(int r) {
    final row = Row(crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
      for (var i = 0; i < columns; i++) ...[
        if (i > 0) SizedBox(width: gap),
        Expanded(child: r * columns + i < children.length ? children[r * columns + i] : const SizedBox.shrink()),
      ],
    ]);
    return stretch ? IntrinsicHeight(child: row) : row;
  }
}

/// The parent's hero (Pa2 `.k-hero`): the window's green field without the drifting shapes, the carved S bottom, the
/// body riding up over it (inside [AppHeroOverlap]). [top] above the text (the child's "How is …?" row), the greeting
/// kicker, the title, one sentence; [action] at the end of the text on a wide page (bottom-aligned), under it on a
/// phone; the [stats] in one row (four: two by two on a phone).
class PaHero extends StatelessWidget {
  const PaHero({
    super.key,
    required this.title,
    this.kicker,
    this.subtitle,
    this.top,
    this.action,
    this.actions = const [],
    this.leading,
    this.bottom,
    this.stats = const [],
    this.statsOnPhone = true,
    this.statColumns,
    this.icon,
    this.plainKicker = false,
  });

  /// The wide grid's columns (default: one per figure); more than [stats] leaves the end free (Alerts: 3 of 4).
  final int? statColumns;

  /// The kicker as a small plain line (a child's grade, the child's course) instead of the script one.
  final bool plainKicker;

  final String title;
  final String? kicker, subtitle;
  final Widget? top, action;

  /// At most two buttons (AppHero's `actions`): drawn as [action] in a row.
  final List<Widget> actions;

  /// An avatar before the text (the child's page).
  final Widget? leading;

  /// Under everything, full width, still on the field (a period switch, a notice).
  final Widget? bottom;
  final List<Widget> stats;
  final bool statsOnPhone;

  /// Kept for AppHero callers: the redesign's parent hero draws no glyph.
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wide = paWide(context);
    final set = AppAreaScope.of(context);
    final k = kicker, sub = subtitle;
    final two = actions.take(2).toList();
    final Widget? act = action ??
        (two.isEmpty
            ? null
            : wide
                ? Row(mainAxisSize: MainAxisSize.min, children: [
                    for (var i = 0; i < two.length; i++) ...[if (i > 0) const SizedBox(width: AppSpace.sm), two[i]],
                  ])
                : Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.xs, children: two));
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (k != null && k.isNotEmpty) ...[
        Text(k, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: plainKicker
                ? AppType.meta(context).copyWith(color: c.onHeroMuted)
                : AppType.kicker(context).copyWith(color: AppHero.kickerInk(context, set))),
        const SizedBox(height: AppSpace.xxs),
      ],
      Semantics(
        header: true,
        child: Text(title, maxLines: 3, overflow: TextOverflow.ellipsis,
            style: (wide ? AppType.display(context) : AppType.headline(context)).copyWith(color: c.onHero)),
      ),
      if (sub != null && sub.isNotEmpty) ...[
        const SizedBox(height: AppSpace.xs),
        Text(sub, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.body(context).copyWith(color: c.onHeroMuted)),
      ],
    ]);
    final gap = wide ? AppSpace.md : AppSpace.xs;
    final lead = leading;
    final textBlock = lead == null
        ? text
        : Row(children: [
            SizedBox.square(dimension: AppHero.leadingSize(wide), child: lead),
            SizedBox(width: wide ? AppSpace.md : AppSpace.sm),
            Expanded(child: text),
          ]);
    final statRows = stats.isEmpty || (!wide && !statsOnPhone)
        ? null
        : PaGrid(columns: wide ? (statColumns ?? stats.length) : (stats.length != 4 ? stats.length : 2), gap: gap, children: stats);
    final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      if (top != null) ...[top!, SizedBox(height: wide ? AppSpace.sm : AppSpace.xs)],
      if (wide && act != null)
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: textBlock), const SizedBox(width: AppSpace.lg), act])
      else ...[
        textBlock,
        if (act != null) ...[
          const SizedBox(height: AppSpace.md),
          Align(alignment: AlignmentDirectional.centerStart, child: act),
        ],
      ],
      if (statRows != null) ...[SizedBox(height: wide ? AppSpace.ml : AppSpace.md), statRows],
      if (bottom != null) ...[const SizedBox(height: AppSpace.md), bottom!],
    ]);
    final overlap = AppHeroOverlap.defaultOverlap(context);
    final pad = EdgeInsetsDirectional.fromSTEB(
      wide ? AppSpace.lg : AppSpace.md,
      wide ? AppHeroMetrics.padTopWide : AppHeroMetrics.padTopPhone,
      wide ? AppSpace.lg : AppSpace.md,
      AppHeroMetrics.padBottom(overlap) + AppCarvedHead.roomOf(context),
    );
    final content = Padding(
      padding: pad,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: AppWidth.content.max),
          child: DefaultTextStyle.merge(style: TextStyle(color: c.onHero), child: body),
        ),
      ),
    );
    return AppCarvedHead(child: AppHeroSurface(set: set, shapes: false, child: content));
  }
}

/// A score as a pill in its tone (Pa2 `.pa-pill`): at least 52 px wide, 28 high, the figure bold.
class PaScorePill extends StatelessWidget {
  const PaScorePill({super.key, required this.label, required this.tone});

  final String label;
  final KitTone tone;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: AppTouch.min + AppSpace.xxs, minHeight: AppChip.height - AppSpace.xxs - AppBorder.focus),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs + AppBorder.focus),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tone.tint, borderRadius: BorderRadius.circular(AppRadius.pill)),
        child: Text(label,
            maxLines: 1,
            style: AppType.label(context).copyWith(color: tone.ink, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
      );
}
