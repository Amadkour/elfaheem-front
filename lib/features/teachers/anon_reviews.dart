// lib/features/teachers/anon_reviews.dart — what students wrote about a teacher: the stars, the words and the month.
// Never who wrote it: the server sends no name, id or picture, and nothing here could draw one.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/core/course_access.dart' show parseUtc;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'teachers_parts.dart' show UserText;

class AnonReview {
  const AnonReview({required this.rating, required this.text, this.createdAt});

  final double rating;
  final String text;
  final DateTime? createdAt;

  /// `reviews: [{rating, text, created_at}]` of GET /teachers/{id} and /public/u/{username}; one without words is left out.
  static List<AnonReview> listFrom(Object? raw) => [
        for (final r in raw is List ? raw : const [])
          if (r is Map && '${r['text'] ?? ''}'.trim().isNotEmpty)
            AnonReview(
              rating: r['rating'] is num ? (r['rating'] as num).toDouble() : 0,
              text: '${r['text']}'.trim(),
              createdAt: parseUtc(r['created_at']),
            ),
      ];
}

class AnonReviewList extends StatelessWidget {
  const AnonReviewList(this.reviews, {super.key});

  final List<AnonReview> reviews;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      for (final (i, r) in reviews.take(10).indexed) ...[
        if (i > 0) Divider(height: AppSpace.lg, color: c.kit.line),
        Row(children: [
          Expanded(
            child: Semantics(
              label: 'w3_review_stars'.tr.replaceAll('{n}', appNumber(r.rating, decimals: 1)),
              child: ExcludeSemantics(
                child: Row(children: [
                  for (var s = 1; s <= 5; s++)
                    Icon(s - .5 <= r.rating ? Icons.star_rounded : Icons.star_border_rounded, size: AppIconSize.sm, color: c.kit.warm),
                ]),
              ),
            ),
          ),
          if (r.createdAt != null)
            Flexible(child: Text(AppTime.date(r.createdAt!, pattern: 'MMMM y'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.meta(context))),
        ]),
        const SizedBox(height: AppSpace.xxs),
        UserText(r.text, style: AppType.body(context).copyWith(color: c.textDark)),
      ],
    ]);
  }
}
