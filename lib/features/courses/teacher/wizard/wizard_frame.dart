// features/courses/teacher/wizard/wizard_frame.dart — the frame around the course wizard's steps (Tea1Wizard.dc.html):
// the four labelled step pills of the wide hero (the phone keeps the "Step n of 4" band), the cover banner of the first
// step, the side column (how a student sees the course, "Get your course ready"), the home card with its price seal
// (the price step) and the pinned footer (draft, back, the one primary button). All take plain values; the screen owns
// the actions.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/design/assistant_quiet.dart';
import 'package:flutter_education_app/design/app_responsive.dart' show Breakpoints;
import 'package:flutter_education_app/design/stu_home_tokens.dart' show StuHome;
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectIcon;
import 'package:flutter_education_app/features/courses/course_price_seal.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_kit.dart' show WzBand;
import 'package:flutter_education_app/features/courses/teacher/wizard/wizard_steps.dart';
import 'package:flutter_education_app/features/exams/hub/tea_kit.dart' show TeaTag;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

/// Below this width the wizard is a phone page: the band instead of the pills, one column, the short footer.
bool wizardIsPhone(BuildContext context) => MediaQuery.sizeOf(context).width < Breakpoints.mobile;

/// The hero's foot: the four labelled pills on a wide screen, the "Step n of 4" band with its bar on a phone.
class WzHeroSteps extends StatelessWidget {
  const WzHeroSteps({super.key, required this.step, required this.onTap, this.allDone = false});

  final CourseWizardStep step;
  final ValueChanged<CourseWizardStep> onTap;

  /// Editing a course: every other step is already filled (ticked).
  final bool allDone;

  /// The narrowest hero that takes the four pills on one row, and the width of a pill beyond its word (in letters).
  static const double _row = 640;
  static const int _base = 8;

  @override
  Widget build(BuildContext context) {
    if (wizardIsPhone(context)) return WzBand(step: step);
    _Pill pill(CourseWizardStep s) => _Pill(
          key: ValueKey('wizard.step.${s.name}'),
          step: s,
          current: s == step,
          done: s != step && (allDone || s.index < step.index),
          onTap: () => onTap(s),
        );
    return LayoutBuilder(
      key: const ValueKey('wizard.steps'),
      builder: (context, box) {
        // one full row when the four fit, as wide as their words; they wrap below that
        if (box.maxWidth < _row || MediaQuery.textScalerOf(context).scale(1) > 1) {
          return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [for (final s in CourseWizardStep.values) pill(s)]);
        }
        return Row(children: [
          for (final s in CourseWizardStep.values) ...[
            if (s.index > 0) const SizedBox(width: AppSpace.xs),
            Expanded(flex: _base + s.label.length, child: pill(s)),
          ],
        ]);
      },
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({super.key, required this.step, required this.current, required this.done, required this.onTap});

  final CourseWizardStep step;
  final bool current, done;
  final VoidCallback onTap;

  /// The number disc inside the pill.
  static const double _disc = AppIconSize.lg + AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final radius = BorderRadius.circular(AppRadius.tile);
    final discFill = current ? set.a : (done ? c.kit.ok.color : c.heroGlass);
    final disc = Container(
      width: _disc,
      height: _disc,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: discFill, shape: BoxShape.circle),
      child: done
          ? Icon(Icons.check_rounded, size: AppIconSize.sm, color: c.onHero)
          : Text(
              appNumber(step.index + 1),
              style: AppType.overline(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700),
            ),
    );
    return Semantics(
      button: true,
      selected: current,
      label: '${step.index + 1}. ${step.label}',
      excludeSemantics: true,
      child: Material(
        color: current ? c.cardBg : c.heroGlass,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: current ? BorderSide.none : BorderSide(color: c.heroGlassBorder, width: AppBorder.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.xs, AppSpace.md, AppSpace.xs),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                disc,
                const SizedBox(width: AppSpace.xs),
                Flexible(
                  child: Text(
                    step.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.label(context).copyWith(color: current ? c.textDark : c.onHero, fontWeight: FontWeight.w700),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The trail over the hero's title: "My courses › New course". The first word leaves the form.
class WzCrumb extends StatelessWidget {
  const WzCrumb({super.key, required this.here, required this.onCourses});

  final String here;
  final VoidCallback onCourses;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final style = AppType.label(context).copyWith(color: c.onHeroMuted, fontWeight: FontWeight.w600);
    return Row(children: [
      Semantics(
        button: true,
        child: InkWell(
          key: const ValueKey('wizard.crumb'),
          borderRadius: BorderRadius.circular(AppRadius.chip),
          onTap: onCourses,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: AppTouch.min),
            child: Center(widthFactor: 1, child: Text('t1_wz_crumb_courses'.tr, style: style)),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
        child: ExcludeSemantics(child: Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: c.onHeroMuted)),
      ),
      Flexible(child: Text(here, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
    ]);
  }
}

/// A small button on a cover or a hero: the glass fill, the on-hero ink.
class WzGlassButton extends StatelessWidget {
  const WzGlassButton({super.key, required this.label, required this.icon, required this.onTap});

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final radius = BorderRadius.circular(AppRadius.pill);
    return Material(
      color: c.heroGlass,
      shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.heroGlassBorder, width: AppBorder.strong)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppTouch.min - AppSpace.xs),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: AppIconSize.sm, color: c.onHero),
              const SizedBox(width: AppSpace.xs),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A course's cover band: the picture, or the subject's colour with its glyph; [overlay] on top.
class WzCoverBand extends StatelessWidget {
  const WzCoverBand({
    super.key,
    required this.subjectKey,
    this.bytes,
    this.url,
    this.height = WzCoverBand.formHeight,
    this.overlay,
    this.glyphLow = false,
  });

  final String subjectKey;
  final Uint8List? bytes;
  final String? url;
  final double height;
  final Widget? overlay;

  /// The subject's glyph at the foot (the preview, whose chips are at the top).
  final bool glyphLow;

  /// The cover on the form's first step.
  static const double formHeight = 170;

  /// The cover in the side preview.
  static const double previewHeight = 130;

  bool get hasPicture => bytes != null || (url ?? '').isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(subjectKey);
    final icon = courseSubjectIcon(subjectKey);
    Widget art;
    if (bytes != null) {
      art = Image.memory(bytes!, fit: BoxFit.cover);
    } else if ((url ?? '').isNotEmpty) {
      art = AppNetworkImage(url: url!);
    } else {
      art = DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [Color.lerp(s.tone.color, c.onHero, .18)!, s.tone.color, Color.lerp(s.tone.color, s.tone.ink, .25)!],
          ),
        ),
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(child: CustomPaint(painter: _Stripes(c.onHero.withValues(alpha: .07)))),
          PositionedDirectional(
            end: -height * .25,
            top: -height * .35,
            child: Container(
              width: height * 1.1,
              height: height * 1.1,
              decoration: BoxDecoration(shape: BoxShape.circle, color: c.onHero.withValues(alpha: .12)),
            ),
          ),
        ]),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.tile),
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Stack(fit: StackFit.expand, children: [
          ExcludeSemantics(child: art),
          if (hasPicture)
            // a soft shade at the foot, so the title reads on any picture
            const _Shade(),
          if (!hasPicture)
            PositionedDirectional(
              top: glyphLow ? null : AppSpace.md,
              bottom: glyphLow ? AppSpace.md : null,
              start: AppSpace.md,
              child: ExcludeSemantics(child: Icon(icon, size: AppIconSize.xl, color: c.onHero)),
            ),
          ?overlay,
        ]),
      ),
    );
  }
}

/// The fine slanted lines of a cover without a picture.
class _Stripes extends CustomPainter {
  _Stripes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = AppBorder.focus;
    for (double x = -size.height; x < size.width; x += AppSpace.md) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(_Stripes old) => old.color != color;
}

class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, context.colors.heroShade.withValues(alpha: .55)],
          ),
        ),
      );
}

/// The first step's cover: the band with the course's title on it and "Change the cover" / "Remove".
class WzCoverField extends StatelessWidget {
  const WzCoverField({
    super.key,
    required this.subjectKey,
    required this.title,
    required this.onChange,
    this.onRemove,
    this.bytes,
    this.url,
  });

  final String subjectKey, title;
  final Uint8List? bytes;
  final String? url;
  final VoidCallback onChange;

  /// null: nothing to remove.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return WzCoverBand(
      subjectKey: subjectKey,
      bytes: bytes,
      url: url,
      overlay: Padding(
        padding: const EdgeInsets.all(AppSpace.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(
            alignment: AlignmentDirectional.topEnd,
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              WzGlassButton(
                key: const ValueKey('wizard.cover.change'),
                label: 't1_wz_cover_change'.tr,
                icon: Icons.image_outlined,
                onTap: onChange,
              ),
              if (onRemove != null)
                WzGlassButton(
                  key: const ValueKey('wizard.cover.remove'),
                  label: 't1_wz_cover_remove'.tr,
                  icon: Icons.delete_outline_rounded,
                  onTap: onRemove!,
                ),
            ]),
          ),
          if (title.trim().isNotEmpty)
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.section(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A plain-values card head: the title, then [trailing] at the end.
class _CardHead extends StatelessWidget {
  const _CardHead({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Semantics(header: true, child: Text(title, style: AppType.section(context)))),
        if (trailing != null) ...[const SizedBox(width: AppSpace.xs), trailing!],
      ]);
}

/// "How a student sees it": the cover with its chips, the title, the teacher, the price.
class WzPreviewCard extends StatelessWidget {
  const WzPreviewCard({
    super.key,
    required this.subjectKey,
    required this.title,
    required this.live,
    required this.isPrivate,
    this.bytes,
    this.url,
    this.teacher,
    this.price,
    this.oldPrice,
    this.discount,
    this.tag,
    this.noPrice,
  });

  /// The cover's tag in words ("In person", "Live and recorded"); null: "Live" / "Recorded" by [live].
  final String? tag;

  /// What stands in the price's place while there is none (null: "Price in the next step").
  final String? noPrice;

  final String subjectKey, title;
  final bool live, isPrivate;
  final Uint8List? bytes;
  final String? url;

  /// "Mr Majed, Grade 12" (null: not shown).
  final String? teacher;

  /// The price a student pays (null: "Price in the next step").
  final String? price;

  /// The price before the discount and the discount tag ("-15%").
  final String? oldPrice, discount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final name = title.trim().isEmpty ? 't1_wz_untitled'.tr : title;
    return AppCard(
      key: const ValueKey('wizard.preview'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _CardHead(
          title: 't1_wz_preview'.tr,
          trailing: ExcludeSemantics(child: Icon(Icons.visibility_outlined, size: AppIconSize.md, color: c.textMedium)),
        ),
        const SizedBox(height: AppSpace.md),
        WzCoverBand(
          subjectKey: subjectKey,
          bytes: bytes,
          url: url,
          height: WzCoverBand.previewHeight,
          glyphLow: true,
          overlay: Padding(
            padding: const EdgeInsets.all(AppSpace.sm),
            child: Align(
              alignment: AlignmentDirectional.topStart,
              child: Wrap(spacing: AppSpace.xxs, runSpacing: AppSpace.xxs, children: [
                _CoverTag(label: tag ?? (live ? 't1_wz_type_live'.tr : 't1_wz_type_rec'.tr), live: live),
                if (isPrivate) _CoverTag(label: 't1_wz_private_tag'.tr, icon: Icons.lock_outline_rounded),
              ]),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
        if (teacher != null && teacher!.trim().isNotEmpty) ...[
          const SizedBox(height: AppSpace.xs),
          Row(children: [
            _Initial(name: teacher!),
            const SizedBox(width: AppSpace.xs),
            Expanded(child: Text(teacher!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
          ]),
        ],
        const SizedBox(height: AppSpace.sm),
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: AppSpace.xs, runSpacing: AppSpace.xxs, children: [
          Text(
            price ?? noPrice ?? 't1_wz_price_next'.tr,
            style: AppType.section(context).copyWith(color: set.ink),
          ),
          if (price != null && oldPrice != null)
            Text(
              oldPrice!,
              style: AppType.meta(context).copyWith(decoration: TextDecoration.lineThrough),
            ),
          if (price != null && discount != null) TeaTag(discount!, tone: c.kit.error),
        ]),
      ]),
    );
  }
}

/// The course's card as the student home draws it ("Learning courses" / "Study subjects"): the subject's colour head
/// with its two soft rings, the paper sign across its lower edge, the name and who teaches it; with [showSeal] the
/// price seal (CoursePriceSeal) on the head's top-end corner, exactly as the home shows it.
class WzHomeTicketPreview extends StatelessWidget {
  /// The room under the head that the subject's paper sign takes (half of it hangs below the head's edge).
  static const double _below = StuHome.ticketSeal / 2 + AppSpace.xs;

  const WzHomeTicketPreview({
    super.key,
    required this.subjectKey,
    required this.title,
    required this.teacher,
    required this.showSeal,
    required this.amount,
    required this.currency,
    this.original,
  });

  final String subjectKey, title, teacher;
  final bool showSeal;
  final double amount;
  final double? original;
  final AppCurrency currency;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = c.kit.subject(subjectKey);
    final tone = s.tone.color;
    final deep = Color.alphaBlend(c.textDark.withValues(alpha: .24), tone);
    final ink = appInkOnFill(context, tone);
    final name = title.trim().isEmpty ? 't1_wz_untitled'.tr : title.trim();
    const top = StuHome.ticketTop, sign = StuHome.ticketSeal;
    final seal = CoursePriceSeal.diameterOf(compact: true);
    Widget ring(double d, double a) => Container(width: d, height: d, decoration: BoxDecoration(shape: BoxShape.circle, color: ink.withValues(alpha: a)));
    final radius = BorderRadius.circular(AppRadius.card);
    return SizedBox(
      key: const ValueKey('wizard.home_ticket'),
      width: StuHome.ticketW,
      child: Stack(clipBehavior: Clip.none, children: [
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: AppShadow.card(context),
          ),
          child: Material(
            color: c.cardBg,
            shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: c.divider)),
            clipBehavior: Clip.antiAlias,
            child: ExcludeSemantics(
              child: Stack(children: [
                Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    height: top,
                    child: Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: AlignmentDirectional.topStart,
                            end: AlignmentDirectional.bottomEnd,
                            colors: [Color.alphaBlend(c.cardBg.withValues(alpha: .20), tone), tone, deep],
                            stops: const [0, .5, 1],
                          ),
                        ),
                      ),
                      PositionedDirectional(end: -sign * .4, top: -sign * .6, child: ring(sign * 1.7, .12)),
                      PositionedDirectional(end: sign * .9, bottom: -sign * .7, child: ring(sign * 1.2, .09)),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, _below, AppSpace.sm, AppSpace.sm),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.tileTitle(context).copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: AppSpace.xs),
                      Row(children: [
                        Icon(Icons.person_outline_rounded, size: AppIconSize.xs, color: c.textMedium),
                        const SizedBox(width: AppSpace.hair),
                        Expanded(child: Text(teacher, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
                        const SizedBox(width: AppSpace.xs),
                        Container(
                          width: StuHome.posterArrow,
                          height: StuHome.posterArrow,
                          decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
                          child: Icon(Icons.chevron_right_rounded, size: AppIconSize.sm, color: ink),
                        ),
                      ]),
                    ]),
                  ),
                ]),
                // the subject's sign on a paper seal, across the head's lower edge
                PositionedDirectional(
                  top: top - sign / 2,
                  start: AppSpace.sm,
                  child: Container(
                    width: sign,
                    height: sign,
                    padding: const EdgeInsets.all(AppSpace.hair),
                    decoration: BoxDecoration(
                      color: c.cardBg,
                      shape: BoxShape.circle,
                      boxShadow: AppShadow.card(context),
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: s.tone.tint, shape: BoxShape.circle),
                      child: Icon(courseSubjectIcon(subjectKey), size: AppIconSize.md, color: s.tone.ink),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
        // the price seal on the head's top-end corner (it rides over the card's edge like a profile picture's badge)
        PositionedDirectional(
          top: -seal * .25,
          end: -seal * .2,
          child: AnimatedSwitcher(
            duration: AppMotion.of(context).base,
            switchInCurve: Curves.easeOutBack,
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
            child: showSeal
                ? CoursePriceSeal(key: const ValueKey('wizard.home_seal'), amount: amount, original: original, currency: currency, compact: true)
                : SizedBox(key: const ValueKey('wizard.home_seal.off'), width: seal, height: seal),
          ),
        ),
      ]),
    );
  }
}

/// A word on the preview's cover: live on its tint, the rest on a dark veil.
class _CoverTag extends StatelessWidget {
  const _CoverTag({required this.label, this.icon, this.live = false});

  final String label;
  final IconData? icon;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = live ? c.kit.error.ink : c.onHero;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.hair),
      decoration: BoxDecoration(
        color: live ? c.kit.error.tint : c.heroShade.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: AppIconSize.xs, color: ink), const SizedBox(width: AppSpace.xxs)],
        Flexible(
          child: Text(label,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context).copyWith(color: ink, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _Initial extends StatelessWidget {
  const _Initial({required this.name});

  final String name;

  /// The disc beside the teacher's name.
  static const double _size = AppIconSize.lg + AppSpace.xxs;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final set = AppAreaScope.of(context);
    final n = name.withoutTitle;
    return ExcludeSemantics(
      child: Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: set.a),
        child: Text(
          n.isEmpty ? '?' : n.characters.first,
          style: AppType.overline(context).copyWith(color: c.onHero, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

/// "Get your course ready": n of 5, a bar, the five things (done ones ticked and struck through, the others an empty
/// circle) and a note.
class WzReadyCard extends StatelessWidget {
  const WzReadyCard({super.key, required this.items});

  /// (label, done) in order.
  final List<(String, bool)> items;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final n = items.where((e) => e.$2).length;
    final ar = AppConfig.lang == 'ar';
    return AppCard(
      key: const ValueKey('wizard.ready_card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _CardHead(
          title: 't1_wz_get_ready'.tr,
          trailing: AppStatusBadge(label: appDigits(ar ? '$n من ${items.length}' : '$n of ${items.length}'), tone: AppTone.brand, dense: true),
        ),
        const SizedBox(height: AppSpace.sm),
        AppProgressBar(value: n.toDouble(), max: items.length.toDouble(), height: AppSpace.xs),
        const SizedBox(height: AppSpace.sm),
        for (final (label, done) in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Semantics(
              label: '$label${done ? ', ${'t1_wz_done'.tr}' : ''}',
              excludeSemantics: true,
              child: Row(children: [
                Container(
                  width: AppIconSize.lg,
                  height: AppIconSize.lg,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? c.kit.ok.tint : null,
                    border: done ? null : Border.all(color: c.kit.fieldEdge, width: AppBorder.strong),
                  ),
                  child: done ? Icon(Icons.check_rounded, size: AppIconSize.xs, color: c.kit.ok.ink) : null,
                ),
                const SizedBox(width: AppSpace.sm),
                Expanded(
                  child: Text(
                    label,
                    style: AppType.label(context).copyWith(
                      fontWeight: FontWeight.w700,
                      color: done ? c.textLight : c.textDark,
                      decoration: done ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
              ]),
            ),
          ),
        const SizedBox(height: AppSpace.xs),
        Text('t1_wz_ready_note'.tr, style: AppType.meta(context)),
      ]),
    );
  }
}

/// The footer pinned under the scroll. Phone: [save] then the [primary] filling the row. Wide: [save] at the start,
/// then [back], a [hint] and the [primary] at the end.
class WzFoot extends StatelessWidget {
  const WzFoot({super.key, required this.primary, this.save, this.back, this.hint});

  final Widget primary;

  final Widget? save, back;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final phone = wizardIsPhone(context);
    final Widget row;
    if (phone) {
      row = Row(children: [
        if (save != null) ...[save!, const SizedBox(width: AppSpace.sm)],
        Expanded(child: primary),
      ]);
    } else {
      // the end group (back, hint, the primary) sits at the end and gives way before the row overflows
      row = Row(children: [
        if (save != null) ...[save!, const SizedBox(width: AppSpace.sm)],
        Expanded(
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (back != null) ...[back!, const SizedBox(width: AppSpace.sm)],
            if (hint != null && hint!.isNotEmpty) ...[
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppWidth.control / 2),
                  child: Text(hint!, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context)),
                ),
              ),
              const SizedBox(width: AppSpace.sm),
            ],
            Flexible(child: primary),
          ]),
        ),
      ]);
    }
    return AssistantQuiet(
      child: Container(
        padding: EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.md, AppSpace.sm + bottom),
        decoration: BoxDecoration(color: c.cardBg, border: Border(top: BorderSide(color: c.divider, width: AppBorder.hairline))),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: AppWidth.wide.inside(MediaQuery.sizeOf(context).width)),
            child: row,
          ),
        ),
      ),
    );
  }
}

/// The thin dashed rule between the sections of a step's card.
class WzDashedRule extends StatelessWidget {
  const WzDashedRule({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.lg),
        child: SizedBox(
          height: AppBorder.strong,
          width: double.infinity,
          child: CustomPaint(painter: _Dashes(context.colors.kit.line)),
        ),
      );
}

class _Dashes extends CustomPainter {
  _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.height;
    const dash = AppSpace.xs, gap = AppSpace.xxs;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawLine(Offset(x, size.height / 2), Offset((x + dash).clamp(0, size.width), size.height / 2), p);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
