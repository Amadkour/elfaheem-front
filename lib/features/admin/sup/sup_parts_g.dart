// lib/features/admin/sup/sup_parts_g.dart
//
// The pieces of the admin's people pages drawn after the reference (AdmStudents, AdmTeachers):
//
//   AdmUserCounts        the hero's figures: a one-row page of the users list per filter (its `total`), plus the
//                        teacher review queue's pending total; a figure the server cannot answer stays null
//   AdmAvatar            a round initial on the person's accent (the reference's `.k-av`), or the photo
//   AdmPersonCell        the avatar, the name and one line under it (the table's first column, the detail head)
//   AdmNoticeBanner      the reference's tinted `.ad-banner`: a glyph, one sentence and a link at the end
//   AdmFiltersChip       the toolbar's "Filters" pill with the count of the active filters
//   AdmFact / AdmFactGrid  a label over its value in a soft box (`.ad-fact`), two per row where they fit
//   AdmSecHeading        a section's name with a small note or a link at its end (`.ad-sec`)
//   AdmListLine          one line of a detail list (`.ad-li`): a glyph box, a title and a line, something at the end
//   AdmDangerZone        the dashed danger box (`.ad-dz`): a title, one line and the buttons
//   AdmOption            a radio card (`.ad-opt`): a ring, a title and one line
//   AdmSheetHead         a sheet's header: the tinted glyph box, the title and Close
//   AdmSubHero           a student's subscription card on the hero gradient, its facts on glass (`.as-sub`)
//   AdmHeroSolidButton   the solid pill on a hero
//   AdmCourseCover       a course's cover in a pick list (the image, else a block on its accent)
//
// Motion: M9 on the pressable pieces (the kit's own buttons and chips); nothing here loops.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/app_motion_kit.dart' show AppJelly;

import '../adm_frame.dart' show AdmSquare;

/// The hero's figures of a people list ([role] `student` or `teacher`).
class AdmUserCounts extends ChangeNotifier {
  AdmUserCounts(this.role, {ApiClient? api}) : _api = api ?? ApiClient();

  final String role;
  final ApiClient _api;

  int? active, joinedThisMonth, pendingSubscriptions, pendingDeletion, subscribed, verified, pendingReview;
  bool _disposed = false;

  bool get isStudent => role == 'student';

  Future<int?> _total(String path, Map<String, dynamic> query) async {
    try {
      final r = await _api.get(path, queryParams: query);
      if (r is Map && r['total'] is num) return (r['total'] as num).toInt();
    } catch (_) {}
    return null;
  }

  Future<int?> _users(Map<String, dynamic> query) =>
      _total('/api/v1/admin/users', {'role': role, 'page': 1, 'size': 1, ...query});

  Future<void> load() async {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final month = '${now.year}-${two(now.month)}-01';
    final r = await Future.wait([
      _users({'status': 'active'}),
      _users({'created_from': month}),
      _users({'status': 'pending_deletion'}),
      if (isStudent) _users({'subscription_status': 'pending'}) else _users({'verified': true}),
      if (isStudent) _users({'subscribed': true}) else _total('/api/v1/admin/teachers', {'status': 'pending', 'page': 1}),
    ]);
    if (_disposed) return;
    active = r[0];
    joinedThisMonth = r[1];
    pendingDeletion = r[2];
    if (isStudent) {
      pendingSubscriptions = r[3];
      subscribed = r[4];
    } else {
      verified = r[3];
      pendingReview = r[4];
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// A person's round initial on their accent (by [seed]), or [url]'s photo.
class AdmAvatar extends StatelessWidget {
  const AdmAvatar({super.key, required this.name, this.url, this.seed = 0, this.size = AppDashSize.ringSm});

  final String name;
  final String? url;
  final int seed;
  final double size;

  static const _accents = [AppAccent.sun, AppAccent.sky, AppAccent.grape, AppAccent.mint, AppAccent.pink];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(_accents[seed.abs() % _accents.length]);
    final initial = name.trim().isEmpty ? '?' : name.withoutTitle.characters.first;
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [tone.color.withValues(alpha: .7), tone.color],
        ),
      ),
      child: Text(initial, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700)),
    );
    final u = url;
    if (u == null || u.isEmpty) return fallback;
    return ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: Image.network(u, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback),
      ),
    );
  }
}

/// The avatar, the name (bold) and one line under it.
class AdmPersonCell extends StatelessWidget {
  const AdmPersonCell({
    super.key,
    required this.name,
    this.line,
    this.url,
    this.seed = 0,
    this.lineLtr = false,
    this.size = AppDashSize.ringSm,
    this.nameStyle,
  });

  final String name;
  final String? line;
  final String? url;
  final int seed;
  final bool lineLtr;
  final double size;
  final TextStyle? nameStyle;

  @override
  Widget build(BuildContext context) {
    final l = line;
    return Row(children: [
      AdmAvatar(name: name, url: url, seed: seed, size: size),
      AppSpace.gapSm,
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: nameStyle ?? AppType.bodyStrong(context)),
          if (l != null && l.isNotEmpty)
            Text(
              l,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: lineLtr ? TextDirection.ltr : null,
              textAlign: lineLtr && AppConfig.lang == 'ar' ? TextAlign.right : null,
              style: AppType.meta(context),
            ),
        ]),
      ),
    ]);
  }
}

/// A tinted banner: a glyph, one sentence and a link at the end; the whole banner opens [onTap].
class AdmNoticeBanner extends StatelessWidget {
  const AdmNoticeBanner({super.key, required this.icon, required this.text, this.link, this.onTap, this.tone});

  final IconData icon;
  final String text;
  final String? link;
  final VoidCallback? onTap;

  /// The tone (default: the sky accent, the reference's blue banner).
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = tone ?? c.kit.accent(AppAccent.sky);
    final radius = BorderRadius.circular(AppRadius.tile);
    final l = link;
    return Semantics(
      button: onTap != null,
      label: [text, ?l].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: t.tint,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: t.color.withValues(alpha: .3), width: AppBorder.strong),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Row(children: [
                Icon(icon, size: AppIconSize.md, color: t.ink),
                AppSpace.gapSm,
                Expanded(
                  child: Text(text, style: AppType.label(context).copyWith(color: t.ink, fontWeight: FontWeight.w600)),
                ),
                if (l != null) ...[
                  AppSpace.gapSm,
                  Text(l, style: AppType.label(context).copyWith(color: t.ink, fontWeight: FontWeight.w700)),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The "Filters" pill: the funnel, the label and the active count in a small round badge.
class AdmFiltersChip extends StatelessWidget {
  const AdmFiltersChip({super.key, required this.label, required this.count, required this.onTap, this.icon});

  final String label;
  final int count;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    final role = AppAreaScope.of(context);
    return Semantics(
      button: true,
      label: count > 0 ? '$label, $count' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTouch.min),
        child: Center(
          widthFactor: 1,
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.kit.line, width: AppBorder.strong)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon ?? Icons.filter_alt_outlined, size: AppIconSize.sm, color: c.textDark),
                  const SizedBox(width: AppSpace.xxs + AppSpace.xxs / 2),
                  Flexible(
                    child: Text(label,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
                  ),
                  if (count > 0) ...[
                    const SizedBox(width: AppSpace.xs),
                    Container(
                      constraints: const BoxConstraints(minWidth: AppIconSize.md, minHeight: AppIconSize.md),
                      padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: role.ink, borderRadius: BorderRadius.circular(AppRadius.pill)),
                      child: Text(appNumber(count),
                          style: AppType.overline(context).copyWith(color: c.isDark ? c.textDark : c.onHero, fontWeight: FontWeight.w700)),
                    ),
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

/// A label over its value in a soft box.
class AdmFact extends StatelessWidget {
  const AdmFact({super.key, required this.label, required this.value, this.ltr = false, this.plain = false, this.whole = false});

  final String label, value;
  final bool ltr;

  /// On the card colour (inside a tinted block) instead of the soft fill.
  final bool plain;

  /// A sentence (a source, a reason): every line of it, not the first one.
  final bool whole;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
      decoration: BoxDecoration(
        color: plain ? c.cardBg : c.kit.accent(AppAccent.sky).tint.withValues(alpha: .35),
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: c.divider, width: AppBorder.hairline),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
        Text(
          value.isEmpty ? '—' : value,
          maxLines: whole ? null : 1,
          overflow: whole ? null : TextOverflow.ellipsis,
          textDirection: ltr ? TextDirection.ltr : null,
          style: AppType.bodyStrong(context),
        ),
      ]),
    );
  }
}

/// [AdmFact]s two per row (one under 280 px), or [columns] when there is room.
class AdmFactGrid extends StatelessWidget {
  const AdmFactGrid({super.key, required this.facts, this.columns = 2});

  final List<AdmFact> facts;
  final int columns;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final two = box.maxWidth >= AppWidth.chip * 1.75;
        final n = !two ? 1 : (columns > 2 && box.maxWidth >= AppWidth.strip ? columns : 2);
        final w = ((box.maxWidth - AppSpace.xs * (n - 1)) / n).floorToDouble();
        return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
          for (final f in facts) SizedBox(width: w, child: f),
        ]);
      });
}

/// A section's name, with a note or a link at its end.
class AdmSecHeading extends StatelessWidget {
  const AdmSecHeading({super.key, required this.title, this.note, this.trailing});

  final String title;
  final String? note;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final n = note;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpace.xxs),
      child: Row(children: [
        Expanded(flex: 3, child: Text(title, style: AppType.section(context), maxLines: 1, overflow: TextOverflow.ellipsis)),
        if (n != null) ...[
          AppSpace.gapXs,
          Expanded(
            flex: 3,
            child: Text(n, maxLines: 2, textAlign: TextAlign.end, style: AppType.meta(context).copyWith(fontWeight: FontWeight.w600)),
          ),
        ],
        ?trailing,
      ]),
    );
  }
}

/// One line of a detail list: a glyph box, a title and a line under it, something at the end; a dashed rule under
/// it unless [last].
class AdmListLine extends StatelessWidget {
  const AdmListLine({super.key, required this.title, this.line, this.icon, this.leading, this.trailing, this.last = false, this.tone});

  final String title;
  final String? line;
  final IconData? icon;
  final Widget? leading, trailing;
  final bool last;
  final KitTone? tone;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = tone ?? c.kit.accent(AppAccent.sky);
    final l = line;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider, width: AppBorder.hairline)),
      ),
      child: Row(children: [
        if (leading != null) ...[leading!, AppSpace.gapSm],
        if (icon != null) ...[
          Container(
            width: AppIconSize.xl,
            height: AppIconSize.xl,
            decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
            child: Icon(icon, size: AppIconSize.sm, color: t.ink),
          ),
          AppSpace.gapSm,
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyStrong(context)),
            if (l != null && l.isNotEmpty) Text(l, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
          ]),
        ),
        if (trailing != null) ...[AppSpace.gapXs, trailing!],
      ]),
    );
  }
}

/// The dashed danger box: a title, one line, the buttons.
class AdmDangerZone extends StatelessWidget {
  const AdmDangerZone({super.key, required this.title, required this.line, required this.actions});

  final String title, line;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final live = c.kit.live;
    return CustomPaint(
      painter: _DashedRect(color: live.color.withValues(alpha: .45), radius: AppRadius.tile),
      child: Container(
        padding: const EdgeInsets.all(AppSpace.md),
        decoration: BoxDecoration(color: live.tint.withValues(alpha: .45), borderRadius: BorderRadius.circular(AppRadius.tile)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(title, style: AppType.tileTitle(context).copyWith(color: live.ink)),
          const SizedBox(height: AppSpace.xxs),
          Text(line, style: AppType.meta(context)),
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: actions),
        ]),
      ),
    );
  }
}

class _DashedRect extends CustomPainter {
  const _DashedRect({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppBorder.strong;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + AppSpace.xxs + 2), paint);
        d += AppSpace.xs + 1;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRect old) => old.color != color || old.radius != radius;
}

/// A radio card: the ring, a title and one line; the whole card picks it.
class AdmOption extends StatelessWidget {
  const AdmOption({super.key, required this.title, this.line, required this.selected, required this.onTap, this.leading});

  final String title;
  final String? line;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final role = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final l = line;
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      button: true,
      label: [title, ?l].join('. '),
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? role.tint.withValues(alpha: .45) : c.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? role.ink : c.kit.line, width: selected ? AppBorder.focus : AppBorder.strong),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
              child: Row(children: [
                Container(
                  width: AppIconSize.md,
                  height: AppIconSize.md,
                  padding: const EdgeInsets.all(AppBorder.line),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: selected ? role.ink : c.kit.line, width: AppBorder.focus),
                  ),
                  child: selected ? DecoratedBox(decoration: BoxDecoration(color: role.ink, shape: BoxShape.circle)) : null,
                ),
                AppSpace.gapSm,
                if (leading != null) ...[leading!, AppSpace.gapSm],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(title, style: AppType.bodyStrong(context)),
                    if (l != null && l.isNotEmpty) Text(l, style: AppType.meta(context)),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A sheet's header: the tinted glyph box, the title and Close.
class AdmSheetHead extends StatelessWidget {
  const AdmSheetHead({super.key, required this.icon, required this.title, this.tone, this.onClose});

  final IconData icon;
  final String title;
  final KitTone? tone;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = tone ?? c.kit.accent(AppAccent.sky);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.md, AppSpace.md, AppSpace.xs, AppSpace.sm),
      child: Row(children: [
        Container(
          width: AppDashSize.ringSm - AppSpace.xxs,
          height: AppDashSize.ringSm - AppSpace.xxs,
          decoration: BoxDecoration(color: t.tint, borderRadius: BorderRadius.circular(AppRadius.control)),
          child: Icon(icon, size: AppIconSize.md, color: t.ink),
        ),
        AppSpace.gapSm,
        Expanded(child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
        AdmSquare(icon: Icons.close_rounded, label: 'close'.tr, onTap: onClose ?? () => Navigator.of(context).maybePop()),
      ]),
    );
  }
}

/// The subscription card of a student's detail (the reference's `.as-sub`): the hero gradient, the title and the
/// state's badge, the facts on glass two per row, and the actions under them.
class AdmSubHero extends StatelessWidget {
  const AdmSubHero({super.key, required this.title, this.badge, required this.facts, this.empty, this.actions = const []});

  final String title;
  final Widget? badge;

  /// (label, value) pairs; empty with [empty] for a student without a subscription.
  final List<(String, String)> facts;
  final String? empty;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final e = empty;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(gradient: c.heroGradient, borderRadius: BorderRadius.circular(AppRadius.tile)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(child: Text(title, style: AppType.section(context).copyWith(color: c.onHero))),
          ?badge,
        ]),
        const SizedBox(height: AppSpace.sm),
        if (facts.isEmpty && e != null)
          Text(e, style: AppType.body(context).copyWith(color: c.onHeroMuted))
        else
          LayoutBuilder(builder: (context, box) {
            final two = box.maxWidth >= AppWidth.chip * 1.75;
            final w = two ? (box.maxWidth - AppSpace.xs) / 2 : box.maxWidth;
            return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final (label, value) in facts)
                Container(
                  width: w,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                  decoration: BoxDecoration(
                    color: c.heroGlass,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(color: c.heroGlassBorder, width: AppBorder.hairline),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: c.onHeroMuted)),
                    Text(value.isEmpty ? '—' : value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.bodyStrong(context).copyWith(color: c.onHero)),
                  ]),
                ),
            ]);
          }),
        if (actions.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: actions),
        ],
      ]),
    );
  }
}

/// The solid pill on a hero (the reference's white "Grant a subscription").
class AdmHeroSolidButton extends StatelessWidget {
  const AdmHeroSolidButton({super.key, required this.label, required this.onTap, this.icon});

  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = AppAreaScope.of(context).ink;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: AppJelly(
        enabled: onTap != null,
        child: Material(
          color: c.cardBg,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppTouch.min),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[Icon(icon, size: AppIconSize.sm, color: ink), AppSpace.gapXs],
                  Flexible(
                    child: Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.label(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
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

/// A course cover for a pick list: the image when there is one, else a block on the course's accent.
class AdmCourseCover extends StatelessWidget {
  const AdmCourseCover({super.key, this.url, this.seed = 0});

  final String? url;
  final int seed;

  static const _accents = [AppAccent.mint, AppAccent.pink, AppAccent.sky, AppAccent.grape, AppAccent.sun];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tone = c.kit.accent(_accents[seed.abs() % _accents.length]);
    final u = url;
    const size = AppIconSize.xl + AppSpace.sm;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: SizedBox(
        width: size,
        height: size,
        child: u != null && u.isNotEmpty
            ? Image.network(u, fit: BoxFit.cover, errorBuilder: (_, _, _) => ColoredBox(color: tone.color))
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [tone.color.withValues(alpha: .7), tone.color]),
                ),
                child: Icon(Icons.menu_book_rounded, size: AppIconSize.sm, color: c.onHero),
              ),
      ),
    );
  }
}
