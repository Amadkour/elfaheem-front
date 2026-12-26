// The price seal (D-2311): a round paper medallion with a warm ring, like a profile picture, set on the top-end corner
// of a course's first container (the course hero's cover, a student home card). It carries ONE price: the amount in
// `coursePriceLabel`, "مجاني" / "Free" at zero, and the old price struck above it when the course is discounted.
//
// Plain values only (no provider), so the layout harness can test it. The caller places it (PositionedDirectional);
// the seal never decides where it sits.
library;

import 'package:flutter/material.dart';

import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;

class CoursePriceSeal extends StatelessWidget {
  const CoursePriceSeal({
    super.key,
    required this.amount,
    required this.currency,
    this.original,
    this.compact = false,
    this.from = false,
  });

  /// A course sold by package: [amount] is where its packages start, so «من» is written over it («من ٣٠٠ ر.س»).
  final bool from;

  /// What the student pays now; 0 draws "Free".
  final double amount;
  final AppCurrency currency;

  /// The price before the discount; drawn struck above [amount] only when it is higher.
  final double? original;

  /// The smaller medallion for a card on the home; the hero uses the large one.
  final bool compact;

  static double diameterOf({required bool compact}) => compact ? AppSpace.xxl + AppSpace.xs : AppSpace.xxl + AppSpace.lg;

  bool get _free => amount <= 0;
  bool get _discounted => !_free && original != null && original! > amount;

  /// The text a screen reader says: "Price 450 EGP, was 600".
  String semanticLabel() {
    final now = coursePriceLabel(currency, amount);
    if (_free) return now;
    final base = from ? 'pkb_from'.tr.replaceAll('{price}', now) : now;
    return _discounted ? '$base, ${'price_seal_was'.tr} ${coursePriceLabel(currency, original!)}' : base;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = diameterOf(compact: compact);
    final ring = c.kit.warm;
    final style = appText(compact ? 14 : 17, w: FontWeight.w800, c: c.textDark, h: 1.05);
    final old = appText(compact ? 10 : 11.5, w: FontWeight.w500, c: c.textMedium, h: 1).copyWith(
      decoration: TextDecoration.lineThrough,
      decorationColor: c.textMedium,
    );
    final inner = d - AppBorder.strong * 2 - AppSpace.xxs * 2;
    return Semantics(
      label: semanticLabel(),
      child: ExcludeSemantics(
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: ring,
            boxShadow: [
              BoxShadow(color: c.textDark.withValues(alpha: .20), offset: const Offset(0, 4), blurRadius: 10, spreadRadius: -3),
              BoxShadow(color: c.textDark.withValues(alpha: .08), offset: const Offset(0, 1), blurRadius: 2),
            ],
          ),
          padding: const EdgeInsets.all(AppBorder.strong),
          child: DecoratedBox(
            // the paper face, a fine inner line of the ring colour inside it (the profile-picture look)
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: c.cardBg,
              border: Border.all(color: c.cardBg, width: AppSpace.xxs),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ring.withValues(alpha: .45), width: AppBorder.hairline),
              ),
              child: SizedBox(
                width: inner,
                height: inner,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xxs),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (from && !_free)
                            Text('price_seal_from'.tr, maxLines: 1, style: old.copyWith(decoration: TextDecoration.none))
                          else if (_discounted)
                            Text(coursePriceLabel(currency, original!), maxLines: 1, style: old),
                          Text(coursePriceLabel(currency, amount), maxLines: 1, textAlign: TextAlign.center, style: style),
                        ],
                      ),
                    ),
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
