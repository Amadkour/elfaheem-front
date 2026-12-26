// lib/features/guest/guest_home_parts.dart — the guest home's own pieces (Stu1Public?screen=guesthome).
//
//   GuestBookTrio(books:)              three tilted books in the hero (wide): the first three subjects' colours and names
//   GuestCoursesCard(courses:, ...)    "Courses for your grade": delivery chips over book-row course cards, "All courses"
//
// Plain values; the home screen feeds them from the public student-dashboard answer (no token).
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show CourseBookCover, CourseCardShape, CourseListCard, coursePrimaryInk, courseSubjectKeyOf, courseToneKeyOf;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePeriodLabel, coursePriceLabel;
import 'package:flutter_education_app/features/courses/course_row.dart' show coursePackagesOpen, coursePackagesPriceLabel;
import 'package:flutter_education_app/features/courses/category/subject_tiles.dart' show subjectToneKeys;
import 'package:flutter_education_app/features/courses/student/student_course_facts.dart' show studentLessonsLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show CourseModel, DiscountInfoX;

/// One hero book: the subject's colour key and the word on its cover.
typedef GuestBook = ({String toneKey, String label});

/// The hero's three books: tilted, overlapping a little, each the colour of a subject (the design's maths, English
/// and qudurat books). Decorative: never read out.
class GuestBookTrio extends StatelessWidget {
  const GuestBookTrio({super.key, required this.books});

  final List<GuestBook> books;

  static const Size _book = Size(92, 124);
  static const List<double> _tilt = [-.14, .02, .12];

  @override
  Widget build(BuildContext context) {
    final shown = books.take(3).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: SizedBox(
        width: _book.width * 2.4,
        height: _book.height + AppSpace.lg,
        child: Stack(clipBehavior: Clip.none, children: [
          for (var i = 0; i < shown.length; i++)
            PositionedDirectional(
              start: i * (_book.width * .62),
              top: i == 1 ? 0 : AppSpace.md,
              child: Transform.rotate(
                angle: _tilt[i] * (AppConfig.lang == 'ar' ? -1 : 1),
                child: CourseBookCover(toneKey: shown[i].toneKey, label: shown[i].label, width: _book.width, height: _book.height),
              ),
            ),
        ]),
      ),
    );
  }

}

/// The books of the hero from the catalogue's subject names: each its subject colour (an unknown one cycles the kit's
/// set), the word on the cover the name itself.
List<GuestBook> guestBooksOf(List<String> names) {
  final keys = subjectToneKeys(names);
  return [for (var i = 0; i < names.length; i++) (toneKey: keys[i], label: names[i])];
}

/// "Latest courses" (a guest has no grade: the public catalogue): the delivery chips (All · Online · In person, only the kinds the list has) over the
/// courses as book rows, three side by side on a wide card; "All courses" at the head.
class GuestCoursesCard extends StatefulWidget {
  const GuestCoursesCard({super.key, required this.courses, required this.onOpen, this.onAll, this.max = 3});

  final List<CourseModel> courses;
  final ValueChanged<CourseModel> onOpen;
  final VoidCallback? onAll;
  final int max;

  @override
  State<GuestCoursesCard> createState() => _GuestCoursesCardState();
}

class _GuestCoursesCardState extends State<GuestCoursesCard> {
  String? _mode; // null = all

  static bool _inPerson(CourseModel c) => c.setup.deliveryMode != 'online';
  static bool _online(CourseModel c) => c.setup.deliveryMode != 'in_person';

  @override
  Widget build(BuildContext context) {
    if (widget.courses.isEmpty) return const SizedBox.shrink();
    final all = widget.courses;
    final hasOnline = all.any(_online), hasPerson = all.any(_inPerson);
    // a chip only when it would change the list
    final chips = <(String?, String)>[
      (null, 'sa_guest_chip_all'.tr),
      if (hasOnline && hasPerson) ('online', 'sa_guest_chip_online'.tr),
      if (hasOnline && hasPerson) ('in_person', 'sa_guest_chip_person'.tr),
    ];
    final shown = [
      for (final c in all)
        if (_mode == null || (_mode == 'online' ? _online(c) : _inPerson(c))) c,
    ].take(widget.max).toList();
    final ink = AppAreaScope.of(context).ink;
    final link = widget.onAll == null
        ? null
        : TextButton(
            onPressed: widget.onAll,
            style: TextButton.styleFrom(minimumSize: const Size(AppTouch.min, AppTouch.min), foregroundColor: ink),
            child: Text('sa_guest_all_courses'.tr,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppType.label(context).copyWith(fontWeight: FontWeight.w600, color: ink)),
          );
    return AppCard(
      child: LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 760 ? 3 : 1;
        final w = (box.maxWidth - AppSpace.sm * (cols - 1)) / cols;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text('sa_guest_courses'.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.section(context))),
            if (link != null) ...[
              const SizedBox(width: AppSpace.xs),
              ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth / 2), child: link),
            ],
          ]),
          if (chips.length > 1) ...[
            const SizedBox(height: AppSpace.sm),
            Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
              for (final (mode, label) in chips) AppChip(label: label, selected: _mode == mode, onTap: () async => setState(() => _mode = mode)),
            ]),
          ],
          const SizedBox(height: AppSpace.sm),
          Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
            for (final c in shown) SizedBox(width: w, child: _row(context, c)),
          ]),
        ]);
      }),
    );
  }

  Widget _row(BuildContext context, CourseModel c) {
    final ar = AppConfig.lang == 'ar';
    final title = ((ar ? c.titleAr ?? c.titleEn : c.titleEn ?? c.titleAr) ?? '').trim();
    final key = courseSubjectKeyOf(title, subject: c.category == null ? null : (ar ? c.category!.nameAr : c.category!.nameEn));
    final tone = courseToneKeyOf(key, seed: title);
    final delivery = switch (c.setup.deliveryMode) {
      'in_person' => 'sa_guest_chip_person'.tr,
      'both' => 'sa_guest_delivery_both'.tr,
      _ => 'sa_guest_chip_online'.tr,
    };
    final place = c.setup.placeBits;
    final who = c.teacher?.name.trim() ?? '';
    final rating = c.rateSummary?.average ?? 0;
    final price = c.effectivePrice;
    final colors = context.colors;
    // sold by package: «من ٣٠٠ ر.س», never a plain price or a «مجاني» the course does not mean; a closed / not opened
    // booking reads as a state in quiet ink
    final byPackage = c.sellsByPackage;
    final open = !byPackage || coursePackagesOpen(c);
    final period = byPackage ? null : coursePeriodLabel(c.billingPeriod);
    return CourseListCard(
      shape: CourseCardShape.row,
      bookKey: tone,
      title: title,
      imageUrl: '',
      onTap: () => widget.onOpen(c),
      // how it is taught and where on a line of its own: beside the teacher's name a phone cut the place off
      meta: [if (who.isNotEmpty) who],
      metaPlace: [delivery, ...place].join(' · '),
      footer: Row(children: [
        if (rating > 0) ...[
          Icon(Icons.star_rounded, size: AppIconSize.sm, color: colors.kit.warn.ink),
          const SizedBox(width: AppSpace.xxs),
          Text(appNumber(rating, decimals: 1), style: AppType.label(context).copyWith(color: colors.kit.warn.ink, fontWeight: FontWeight.w700)),
          const SizedBox(width: AppSpace.sm),
        ],
        Expanded(
          child: Text.rich(
              TextSpan(text: byPackage ? coursePackagesPriceLabel(c) : coursePriceLabel(c.currency, price), children: [
                if (price > 0 && period != null) TextSpan(text: ' $period', style: AppType.meta(context)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: AppType.bodyStrong(context)
                  .copyWith(color: !open ? colors.textMedium : (price == 0 ? colors.success : coursePrimaryInk(context)))),
        ),
      ]),
    );
  }
}

/// The featured course beside the subjects on a wide home (the design's orange block): a tag, the course's name, its
/// lessons and "View course". Plain values; null [course] draws nothing.
class GuestFeatureCard extends StatelessWidget {
  const GuestFeatureCard({super.key, required this.course, required this.onOpen});

  final CourseModel course;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ar = AppConfig.lang == 'ar';
    final title = ((ar ? course.titleAr ?? course.titleEn : course.titleEn ?? course.titleAr) ?? '').trim();
    final radius = BorderRadius.circular(AppRadius.cardFor(MediaQuery.sizeOf(context).width));
    return Container(
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(borderRadius: radius, gradient: c.kit.hotButton, boxShadow: AppShadow.button(context, c.kit.hotB)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: AppSpace.xl),
        DecoratedBox(
          decoration: BoxDecoration(color: c.cardBg, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
            child: Text('sa_guest_feature_tag'.tr, style: AppType.meta(context).copyWith(color: c.kit.hotTone.ink, fontWeight: FontWeight.w700)),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.pageTitle(context).copyWith(color: c.kit.hotFg)),
        if (course.sessionsCount > 0) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(studentLessonsLabel(course.sessionsCount), style: AppType.body(context).copyWith(color: c.kit.hotFg.withValues(alpha: .9))),
        ],
        const SizedBox(height: AppSpace.md),
        FilledButton(
          onPressed: onOpen,
          style: FilledButton.styleFrom(
            minimumSize: const Size(AppTouch.min, AppTouch.min),
            backgroundColor: c.cardBg,
            foregroundColor: c.kit.hot,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.pill)),
          ),
          child: Text('sa_guest_feature_cta'.tr, style: AppType.bodyStrong(context).copyWith(color: c.kit.hotTone.ink)),
        ),
      ]),
    );
  }
}
