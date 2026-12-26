// lib/features/teachers/teachers_parts.dart — small pieces the teacher and package screens share (plain values, no
// API): choice chips, subject badges, the rating line, the counts in both languages, a package's card and the
// package wizard's live summary.
library;

import 'package:flutter_education_app/core/app_digits.dart';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart' show EduArea, EduCatalog, EduGeoLabels;
import 'package:flutter_education_app/core/edu/edu_countries.dart' show EduCountries, pickEduCountry;
import 'package:flutter_education_app/design/edu_pickers.dart' show EduAreaLoader, EduAreaPicker;
import 'package:flutter_education_app/features/admin/admin_common.dart' show t;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show RecurrenceRule, describeRule;
import 'package:flutter_education_app/features/hubs/packages_hub.dart' show packagesPhoneOff;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/utils/widget/app_network_image.dart';

// ── counts ───────────────────────────────────────────────────────────────────

String sessionsText(int n) =>
    countText(n, ar1: 'حصة واحدة', ar2: 'حصتان', arFew: '{n} حصص', arMany: '{n} حصة', en1: '1 class', en: '{n} classes');

String minutesText(int n) =>
    countText(n, ar1: 'دقيقة واحدة', ar2: 'دقيقتان', arFew: '{n} دقائق', arMany: '{n} دقيقة', en1: '1 minute', en: '{n} minutes');

String seatsLeftText(int n) => countText(n,
    ar0: 'لا مقاعد متبقية',
    en0: 'No seats left',
    ar1: 'مقعد واحد متبقٍ',
    ar2: 'مقعدان متبقيان',
    arFew: '{n} مقاعد متبقية',
    arMany: '{n} مقعداً متبقياً',
    en1: '1 seat left',
    en: '{n} seats left');

/// One-to-one packages have students, not seats in a class: «يستقبل ٥ طلاب» = how many more the teacher still takes.
String packageTakesText(int n) => countText(n,
    ar1: 'pkb_takes_1'.tr, ar2: 'pkb_takes_2'.tr, arFew: 'pkb_takes_few'.tr, arMany: 'pkb_takes_many'.tr, en1: 'pkb_takes_1'.tr, en: 'pkb_takes_many'.tr);

/// The seats of a package for a learner: "3 seats left" ("takes 3 more students" for a one-to-one package) when the server says the number, "" when it does not.
String packageSeatsText(TeacherPackage p) => p.isRecorded
    ? ''
    : p.isClosedFull
    ? 'u6_full'.tr
    : p.seatsLeft == null || p.seatsLeft! <= 0
        ? ''
        : p.offer.isIndividual
            ? packageTakesText(p.seatsLeft!)
            : seatsLeftText(p.seatsLeft!);

/// The taken seats for the seat squares, from the free seats the server says (never `seats_taken`, which only the owner
/// gets, F18); null = draw no squares. A seat is drawn taken only when fewer than [TeacherPackage.maxStudents] remain
/// (a free count limited by an overbooking or the times is not "taken"). An individual package whose student picks
/// from the teacher's times draws no squares: its free count follows the times, so it says «N left» in words only.
int? packageSeatsShown(TeacherPackage p) {
  if (p.isRecorded) return null;
  if (p.offer.isIndividual && p.offer.timeMode == 'slots') return null;
  if (p.isClosedFull) return p.maxStudents;
  final left = p.seatsLeft;
  if (left == null) return null;
  return left < p.maxStudents ? (p.maxStudents - left).clamp(0, p.maxStudents) : 0;
}

/// Where an in-person package is held: the address, the area, or "agreed with the teacher"; null for an online one.
String? packagePlaceText({required bool inPerson, String? location, TeacherArea? area, bool arrange = false, bool teacherView = false}) {
  if (!inPerson) return null;
  final where = [
    if ((location ?? '').trim().isNotEmpty) location!.trim(),
    ?area?.label,
    if (arrange) (teacherView ? 'u6_place_arrange_t' : 'u6_place_arrange').tr,
  ];
  return where.isEmpty ? null : where.join(' · ');
}

String studentsText(int n) =>
    countText(n, ar1: 'طالب واحد', ar2: 'طالبان', arFew: '{n} طلاب', arMany: '{n} طالباً', en1: '1 student', en: '{n} students');

String reviewsText(int n) => countText(n,
    ar0: 'لا تقييمات بعد', en0: 'No reviews yet', ar1: 'تقييم واحد', ar2: 'تقييمان', arFew: '{n} تقييمات', arMany: '{n} تقييماً', en1: '1 review', en: '{n} reviews');

String packagesText(int n) =>
    countText(n, ar0: 'لا باقات', en0: 'No packages', ar1: 'باقة واحدة', ar2: 'باقتان', arFew: '{n} باقات', arMany: '{n} باقة', en1: '1 package', en: '{n} packages');

String yearsText(int n) =>
    countText(n, ar1: 'سنة واحدة', ar2: 'سنتان', arFew: '{n} سنوات', arMany: '{n} سنة', en1: '1 year', en: '{n} years');

String teachersText(int n) =>
    countText(n, ar1: 'معلم واحد', ar2: 'معلمان', arFew: '{n} معلمين', arMany: '{n} معلماً', en1: '1 teacher', en: '{n} teachers');

/// "3 of 10 seats": the noun follows the total.
String seatsTakenText(int taken, int max) => countText(max,
    ar1: '$taken من مقعد واحد', ar2: '$taken من مقعدين', arFew: '$taken من {n} مقاعد', arMany: '$taken من {n} مقعداً', en1: '$taken of 1 seat', en: '$taken of {n} seats');

String waitingText(int n) => countText(n,
    ar1: 'طالب واحد في الانتظار', ar2: 'طالبان في الانتظار', arFew: '{n} طلاب في الانتظار', arMany: '{n} طالباً في الانتظار', en1: '1 waiting', en: '{n} waiting');

String weeksText(int n) =>
    countText(n, ar1: 'أسبوع واحد', ar2: 'أسبوعان', arFew: '{n} أسابيع', arMany: '{n} أسبوعاً', en1: '1 week', en: '{n} weeks');

String outlinePartsText(int n) =>
    countText(n, ar0: 'لا أجزاء', en0: 'No parts', ar1: 'جزء واحد', ar2: 'جزءان', arFew: '{n} أجزاء', arMany: '{n} جزءاً', en1: '1 part', en: '{n} parts');

String outlinePointsText(int n) =>
    countText(n, ar0: 'لا نقاط', en0: 'No points', ar1: 'نقطة واحدة', ar2: 'نقطتان', arFew: '{n} نقاط', arMany: '{n} نقطة', en1: '1 point', en: '{n} points');

String paidSeatsText(int n) => countText(n,
    ar0: 'لا مقاعد مدفوعة', en0: 'No paid seats', ar1: 'مقعد مدفوع', ar2: 'مقعدان مدفوعان', arFew: '{n} مقاعد مدفوعة', arMany: '{n} مقعداً مدفوعاً', en1: '1 paid seat', en: '{n} paid seats');

/// Languages a teacher can tick (codes are what the profile stores).
const List<String> kTeacherLanguages = ['ar', 'en', 'fr', 'ur', 'tr', 'id'];

String teacherLanguageLabel(String code) => switch (code) {
      'ar' => t('العربية', 'Arabic'),
      'en' => t('الإنجليزية', 'English'),
      'fr' => t('الفرنسية', 'French'),
      'ur' => t('الأردية', 'Urdu'),
      'tr' => t('التركية', 'Turkish'),
      'id' => t('الإندونيسية', 'Indonesian'),
      _ => code,
    };

AppTone teacherStatusTone(String s) => switch (s) {
      'approved' => AppTone.success,
      'pending' => AppTone.warning,
      'rejected' => AppTone.danger,
      _ => AppTone.neutral,
    };

AppTone packageStatusTone(String s) => switch (s) {
      'published' => AppTone.success,
      'paused' => AppTone.warning,
      'closed' => AppTone.danger,
      _ => AppTone.neutral,
    };

AppTone packageReviewTone(PackageReviewState s) => switch (s) {
      PackageReviewState.approved => AppTone.success,
      PackageReviewState.pending => AppTone.warning,
      PackageReviewState.rejected => AppTone.danger,
      PackageReviewState.draft => AppTone.neutral,
    };

IconData teacherSubjectIcon(String s) => switch (s) {
      'tajweed' => Icons.record_voice_over_rounded,
      'fiqh' => Icons.balance_rounded,
      'nahw' => Icons.spellcheck_rounded,
      _ => Icons.menu_book_rounded,
    };

/// A calendar day ("YYYY-MM-DD" on the wire) in the reader's words; drawn at noon UTC so no zone moves the day.
String packageDayLabel(DateTime day) => AppTime.date(DateTime.utc(day.year, day.month, day.day, 12));

/// The package's days and times in one sentence ("Every day except Fri and Sat, 10:00 AM to 11:00 AM, for 8
/// sessions"), the wizard's own words (describeRule, D-1648). The rule always ends after [sessionsCount] dates, and
/// the clock is the teacher's zone, named when it is not the reader's. Null: no schedule (times agreed with the
/// teacher).
String? packageScheduleText(Map<String, dynamic>? schedule, int sessionsCount) {
  final r = RecurrenceRule.fromJson(schedule);
  if (r == null) return null;
  final fixed = sessionsCount > 0 ? r.copyWith(count: sessionsCount, clearEnd: true) : r;
  return describeRule(fixed, AppConfig.lang, sessions: true, withZone: true);
}

/// The first session's day: the rule's first REAL date (a skipped start date moves on, D-1649), else [startDate].
DateTime? packageFirstDay(Map<String, dynamic>? schedule, DateTime? startDate) =>
    RecurrenceRule.fromJson(schedule)?.firstDate() ?? startDate;

/// "Starts Sun 29 Nov 2026" with the weekday, so the first day reads at a glance.
String packageStartsText(DateTime day) =>
    '${t('تبدأ', 'Starts')} ${AppTime.date(DateTime.utc(day.year, day.month, day.day, 12), pattern: 'EEE d MMM y')}';

/// A list in the reader's language: "Arabic, English" / "العربية، الإنجليزية" (D-1650).
String teachersJoin(Iterable<String> items) => items.join(t('، ', ', '));

/// The Arabic form for the teacher's gender (a woman reads "المعلمة"); English has one form.
String teacherG(String? gender, String ar, String arFemale, String en) => t(gender == 'female' ? arFemale : ar, en);

/// The text direction of text a person typed (a name, a bio): from its first strong letter, so Arabic reads right to
/// left in the English app and the other way round (D-1651). Null: no letters, the page's own direction.
TextDirection? userTextDirection(String text) {
  for (final r in text.runes) {
    if ((r >= 0x0590 && r <= 0x08FF) || (r >= 0xFB1D && r <= 0xFDFF) || (r >= 0xFE70 && r <= 0xFEFF)) return TextDirection.rtl;
    if ((r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A) || (r >= 0xC0 && r <= 0x24F)) return TextDirection.ltr;
  }
  return null;
}

/// A [Text] of user-typed content laid out in its own direction and, as a paragraph, aligned to its own start
/// (D-1651). [block] false (a name, a title): only the direction; the line keeps its place in the page's layout, next
/// to its avatar.
class UserText extends StatelessWidget {
  const UserText(this.text, {super.key, this.style, this.maxLines, this.overflow, this.block = true});

  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final bool block;

  @override
  Widget build(BuildContext context) {
    final dir = userTextDirection(text);
    final page = Directionality.of(context);
    if (!block && dir != null && dir != page) {
      // a name keeps the page's side (next to its avatar) and reads in its own direction
      return Text(text, style: style, maxLines: maxLines, overflow: overflow, textDirection: dir,
          textAlign: page == TextDirection.ltr ? TextAlign.left : TextAlign.right);
    }
    final own = Text(text, style: style, maxLines: maxLines, overflow: overflow, textDirection: dir, textAlign: TextAlign.start);
    if (!block || dir == null || dir == page) return own;
    // the other direction from the page's: its start is the other side, so the block sits there too
    return Directionality(textDirection: dir, child: Align(alignment: AlignmentDirectional.centerStart, child: own));
  }
}

/// A title with a status chip at the line's trailing edge (D-1650): the chip keeps its own width (up to half the
/// line, then it ellipsizes) and the title takes the rest. A `Flexible` chip beside an `Expanded` title split the
/// line in half and left the chip floating mid-card on a wide window.
class TitleWithStatus extends StatelessWidget {
  const TitleWithStatus({super.key, required this.title, required this.status});

  final Widget title, status;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: title),
          const SizedBox(width: AppSpace.xs),
          ConstrainedBox(constraints: BoxConstraints(maxWidth: box.maxWidth / 2), child: status),
        ]),
      );
}

/// The name a person's avatar takes its letter from: without the titles ("الشيخ", "الأستاذة", "د.") and the article
/// "ال", so "الأستاذة منى" shows "م", not "ا" (D-1652).
String teacherInitialName(String name) {
  const titles = {
    'الشيخ', 'الشيخة', 'الأستاذ', 'الأستاذة', 'الاستاذ', 'الاستاذة', 'أ.', 'د.', 'دكتور', 'دكتورة', 'الدكتور',
    'الدكتورة', 'المعلم', 'المعلمة', 'Sheikh', 'Dr.', 'Mr.', 'Mrs.', 'Ms.',
  };
  final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final rest = words.where((w) => !titles.contains(w)).toList();
  var w = rest.isNotEmpty ? rest.first : (words.isNotEmpty ? words.first : '');
  if (w.startsWith('ال') && w.length > 3) w = w.substring(2);
  return w.isEmpty ? (name.trim().isEmpty ? '?' : name) : w;
}

// ── chips ────────────────────────────────────────────────────────────────────

/// A labelled row of choice chips (one or many). [keyPrefix] names each chip's ValueKey.
class TeachersChoiceRow extends StatelessWidget {
  const TeachersChoiceRow({
    super.key,
    required this.label,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onTap,
    this.keyPrefix = 'chip',
    this.enabled = true,
    this.required = false,
    this.helper,
  });

  final String label;
  final List<String> values;
  final bool Function(String v) selected;
  final String Function(String v) labelOf;
  final ValueChanged<String> onTap;
  final String keyPrefix;
  final bool enabled, required;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      AppFieldLabel(label, required: required),
      Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final v in values)
          AppChoiceChip(
            key: ValueKey('$keyPrefix.$v'),
            label: labelOf(v),
            selected: selected(v),
            onTap: enabled ? () => onTap(v) : () {},
          ),
      ]),
      if (helper != null) ...[
        const SizedBox(height: AppSpace.xxs),
        Text(helper!, style: AppType.meta(context).copyWith(color: c.textMedium)),
      ],
    ]);
  }
}

class TeacherSubjectBadges extends StatelessWidget {
  const TeacherSubjectBadges({super.key, required this.subjects});

  final List<String> subjects;

  @override
  Widget build(BuildContext context) => Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
        for (final s in subjects) AppStatusBadge(label: teacherSubjectLabel(s), tone: AppTone.brand, icon: teacherSubjectIcon(s), dense: true),
      ]);
}

/// V5: one "معلم قرآن موثّق / Verified Quran Teacher" badge per verified specialty (the server's own words). Nothing
/// when the card has none. [onHero] draws them on a hero (the on-hero roles).
class TeacherVerifiedBadges extends StatelessWidget {
  const TeacherVerifiedBadges({super.key, required this.badges, this.onHero = false});

  final List<TeacherBadge> badges;
  final bool onHero;

  @override
  Widget build(BuildContext context) {
    if (badges.isEmpty) return const SizedBox.shrink();
    final c = context.colors;
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: [
      for (final b in badges)
        onHero
            ? Semantics(
                key: ValueKey('teacher.badge.${b.key}'),
                label: b.label,
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xxs),
                    decoration: BoxDecoration(
                      color: c.heroGlass,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.verified_rounded, size: AppIconSize.sm, color: c.onHero),
                      const SizedBox(width: AppSpace.xxs),
                      Flexible(
                        child: Text(b.label,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.label(context).copyWith(color: c.onHero, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
                ),
              )
            : AppStatusBadge(key: ValueKey('teacher.badge.${b.key}'), label: b.label, tone: AppTone.success, icon: Icons.verified_rounded, dense: true),
    ]);
  }
}

/// "★ 4.8 · 12 reviews" (or "No reviews yet").
class TeacherRatingLine extends StatelessWidget {
  const TeacherRatingLine({super.key, required this.rating, required this.count, this.color});

  final double? rating;
  final int count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ink = color ?? c.textMedium;
    final r = rating;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.star_rounded, size: AppIconSize.sm, color: r == null ? ink : c.accent2),
      const SizedBox(width: AppSpace.xxs),
      Flexible(
        child: Text(
          r == null || count == 0 ? reviewsText(0) : appDigits('${r.toStringAsFixed(1)} · ${reviewsText(count)}'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.meta(context).copyWith(color: ink),
        ),
      ),
    ]);
  }
}

/// The price with the original struck through when a discount applies.
class PackagePriceText extends StatelessWidget {
  const PackagePriceText({super.key, required this.price, required this.finalPrice, required this.currency, this.discountPercent});

  final double price, finalPrice;
  final String currency;
  final int? discountPercent;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final discounted = (discountPercent ?? 0) > 0 && price > 0;
    return Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xxs, crossAxisAlignment: WrapCrossAlignment.center, children: [
      Text(packagePriceLabel(finalPrice, currency),
          style: AppType.figure(context).copyWith(color: finalPrice <= 0 ? c.success : c.textDark)),
      if (discounted) ...[
        Text(packagePriceLabel(price, currency),
            style: AppType.meta(context).copyWith(color: c.textLight, decoration: TextDecoration.lineThrough)),
        AppStatusBadge(label: t('خصم ${appPercent(discountPercent!)}', '$discountPercent% off'), tone: AppTone.warning, dense: true),
      ],
    ]);
  }
}

// ── package card (student side) ──────────────────────────────────────────────

/// One package on a teacher's page / list: title, the facts, seats left, the price and the join state.
class PackageCard extends StatelessWidget {
  const PackageCard({super.key, required this.package, this.onTap, this.showTeacher = false});

  final TeacherPackage package;
  final VoidCallback? onTap;
  final bool showTeacher;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = package;
    final state = packageJoinState(p);
    final mine = packageJoinMine(state) || packageJoinRefund(state);
    final badge = mine
        ? packageJoinLabel(state, position: p.myEnrollment?.position)
        // full with an open waiting list is still a way in, not a dead end (D-1653)
        : state == PackageJoinState.joinWaitlist
            ? t('قائمة انتظار مفتوحة', 'Waiting list open')
            : packageSeatsText(p);
    final place = packagePlaceText(inPerson: p.inPerson, location: p.location, area: TeacherArea.of(p.hub), arrange: p.hub.arrangeWithStudent);
    return AppCard(
      key: ValueKey('package.card.${p.id}'),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(teacherSubjectIcon(p.subject), size: AppIconSize.lg, color: c.primary),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              UserText(p.title, block: false, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
              const SizedBox(height: AppSpace.xxs),
              Text(
                [
                  if (p.isLinked && (p.course?.name ?? '').isNotEmpty) p.course!.name,
                  ...packageSubjectParts(p),
                  packageHowLabel(p, forStudent: true),
                  if (showTeacher && (p.teacher?.name ?? '').isNotEmpty) p.teacher!.name,
                ].join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.meta(context).copyWith(color: c.textMedium),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: AppSpace.sm),
        if (place != null) AppInfoRow(Icons.place_outlined, place),
        AppInfoRow(Icons.event_repeat_rounded, '${sessionsText(p.sessionsCount)} × ${minutesText(p.sessionMinutes)}'),
        if (packageScheduleText(p.schedule, p.sessionsCount) case final sched?)
          KeyedSubtree(key: ValueKey('package.card.schedule.${p.id}'), child: AppInfoRow(Icons.schedule_rounded, sched)),
        if (packageFirstDay(p.schedule, p.startDate) case final first?) AppInfoRow(Icons.event_rounded, packageStartsText(first)),
        const SizedBox(height: AppSpace.sm),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.xs,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            PackagePriceText(price: p.price, finalPrice: p.finalPrice, currency: p.currency, discountPercent: p.discountPercent),
            if (badge.isNotEmpty) AppStatusBadge(
              key: ValueKey('package.seats.${p.id}'),
              label: badge,
              tone: mine
                  ? switch (state) {
                      PackageJoinState.active => AppTone.success,
                      PackageJoinState.offered => AppTone.gold,
                      _ => AppTone.warning,
                    }
                  : state == PackageJoinState.joinWaitlist
                      ? AppTone.warning
                      : p.isClosedFull
                          ? AppTone.danger
                          : AppTone.info,
              dense: true,
            ),
          ],
        ),
      ]),
    );
  }
}

// ── the area (hubs U6) ───────────────────────────────────────────────────────

/// The platform country's areas: what its two levels are called, and the loader of the shared picker.
class TeacherAreas {
  const TeacherAreas({required this.load, this.labels = const EduGeoLabels()});

  final EduAreaLoader load;
  final EduGeoLabels labels;

  /// The platform country is the first one the server lists (the course form's rule). Every call is kept in memory.
  static Future<TeacherAreas> platform() async {
    final code = pickEduCountry(await EduCountries.load(), null)?.code ?? 'SA';
    final cat = await EduCatalog.instance.load(code);
    return TeacherAreas(
      labels: cat?.geoLabels ?? const EduGeoLabels(),
      load: (parent) => EduCatalog.instance.areas(code, parentId: parent),
    );
  }
}

/// Picks an area with the shared picker. A city picked in the filter can be widened to its whole governorate
/// ([widen]; the server finds every city inside it), and "any area" takes it off.
class TeacherAreaField extends StatefulWidget {
  const TeacherAreaField({super.key, required this.areas, required this.value, required this.onChanged, required this.label, this.widen = false});

  final Future<TeacherAreas> Function() areas;
  final TeacherArea? value;
  final ValueChanged<TeacherArea?> onChanged;
  final String label;
  final bool widen;

  @override
  State<TeacherAreaField> createState() => _TeacherAreaFieldState();
}

class _TeacherAreaFieldState extends State<TeacherAreaField> {
  late final Future<TeacherAreas> _areas = widget.areas();

  /// The city picked here, so "all of Cairo" can be taken back.
  TeacherArea? _city;

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    final city = v?.parentId != null ? v : _city;
    final whole = widget.widen && city?.parentId != null && city!.parentName.isNotEmpty && (v == city || v?.id == city.parentId);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      FutureBuilder<TeacherAreas>(
        future: _areas,
        builder: (context, s) {
          final a = s.data;
          return EduAreaPicker(
            label: widget.label,
            labels: a?.labels ?? const EduGeoLabels(),
            loadAreas: a?.load ?? (p) async => (await _areas).load(p),
            level1: v == null ? null : EduArea(id: v.id, key: '', nameAr: v.label, nameEn: v.label),
            onChanged: (l1, l2) {
              _city = l2 == null ? null : TeacherArea(id: l2.id, name: l2.name, parentId: l1.id, parentName: l1.name);
              widget.onChanged(_city ?? TeacherArea(id: l1.id, name: l1.name));
            },
          );
        },
      ),
      if (v != null) ...[
        const SizedBox(height: AppSpace.xs),
        Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, crossAxisAlignment: WrapCrossAlignment.center, children: [
          if (whole) ...[
            AppChip(key: const ValueKey('area.city'), label: city.name, selected: v.id == city.id, onTap: () => widget.onChanged(city)),
            AppChip(
              key: const ValueKey('area.whole'),
              label: 'u6_area_all'.tr.replaceFirst('{n}', city.parentName),
              selected: v.id == city.parentId,
              onTap: () {
                _city = city;
                widget.onChanged(TeacherArea(id: city.parentId!, name: city.parentName));
              },
            ),
          ],
          AppButton.ghost(
            key: const ValueKey('area.clear'),
            label: (widget.widen ? 'u6_area_any' : 'clear').tr,
            size: AppButtonSize.sm,
            onPressed: () {
              _city = null;
              widget.onChanged(null);
            },
          ),
        ]),
      ],
    ]);
  }
}

// ── the package wizard's live summary ────────────────────────────────────────

class PackageSummaryCard extends StatelessWidget {
  const PackageSummaryCard({super.key, required this.draft});

  final PackageDraft draft;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final d = draft;
    final total = d.finalPrice;
    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.xs),
          child: AppInfoRow(icon, text),
        );
    return AppCard(
      key: const ValueKey('package.summary'),
      highlight: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(t('ملخص الباقة', 'Package summary'), style: AppType.overline(context).copyWith(color: c.textMedium)),
        const SizedBox(height: AppSpace.xs),
        Text(d.title.trim().isEmpty ? t('بلا عنوان بعد', 'No title yet') : d.title.trim(),
            maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.section(context).copyWith(color: c.textDark)),
        const SizedBox(height: AppSpace.sm),
        line(Icons.menu_book_rounded,
            '${d.subject == null ? t('المادة لم تُختر', 'No subject yet') : teacherSubjectLabel(d.subject!)} · ${packageLevelLabel(d.level)}'),
        line(Icons.place_rounded,
            [
              packageDeliveryLabel(d.delivery),
              ?packagePlaceText(inPerson: d.needsLocation, location: d.location, area: d.area, arrange: d.arrangeWithStudent, teacherView: true),
            ].join(' · ')),
        if (d.showPhone && !packagesPhoneOff()) line(Icons.phone_outlined, 'u6_wz_phone_on'.tr),
        line(Icons.event_repeat_rounded, '${sessionsText(d.sessionsCount)} × ${minutesText(d.sessionMinutes)}'),
        if (d.durationWeeks != null || d.outline.isNotEmpty)
          line(Icons.view_agenda_outlined, [
            if (d.durationWeeks case final w?) weeksText(w),
            if (d.outline.isNotEmpty) outlinePartsText(d.outline.length),
          ].join(' · ')),
        line(Icons.schedule_rounded,
            packageScheduleText(d.schedule, d.sessionsCount) ?? t('بلا جدول: تتفق على المواعيد مع طلابك', 'No schedule: you agree the times with your students')),
        if (packageFirstDay(d.schedule, d.startDate) case final first?) line(Icons.event_rounded, packageStartsText(first)),
        line(Icons.groups_rounded, [
          studentsText(d.maxStudents),
          packageOverbookLabel(d.overbook),
          if (d.overbook == 'allow') d.overbookLimit == null ? t('بلا حد', 'no limit') : t('حتى ${d.overbookLimit} إضافية', 'up to ${d.overbookLimit} extra'),
        ].join(' · ')),
        const SizedBox(height: AppSpace.xs),
        PackagePriceText(price: d.price, finalPrice: total, currency: d.currency, discountPercent: d.discountPercent),
        if (d.maxStudents > 0 && total > 0) ...[
          const SizedBox(height: AppSpace.xxs),
          Text(
            '${t('عند الاكتمال', 'When full')}: ${packagePriceLabel(packageFinalPrice(total * d.maxStudents, 0), d.currency)}',
            style: AppType.meta(context).copyWith(color: c.textMedium),
          ),
        ],
      ]),
    );
  }
}

// ── V5 T4: the cover and the review state ────────────────────────────────────

/// A package's cover, 16:9: the image, or a calm tinted block with the subject's glyph when there is none.
class PackageCoverImage extends StatelessWidget {
  const PackageCoverImage({super.key, this.url, this.bytes, this.subject, this.radius});

  final String? url;

  /// A picked image not uploaded yet (wins over [url]).
  final Uint8List? bytes;
  final String? subject;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final Widget child;
    if (bytes != null) {
      child = Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true);
    } else if ((url ?? '').isNotEmpty) {
      child = AppNetworkImage(url: url!, fit: BoxFit.cover);
    } else {
      child = ColoredBox(
        color: appWashOn(context, c.primary),
        child: Center(child: Icon(teacherSubjectIcon(subject ?? ''), size: AppIconSize.xl, color: c.primary)),
      );
    }
    return ClipRRect(
      borderRadius: radius ?? AppRadius.cardAll,
      child: AspectRatio(aspectRatio: 16 / 9, child: child),
    );
  }
}

/// The review state as a chip ("Under review", "Approved", ...).
class PackageReviewChip extends StatelessWidget {
  const PackageReviewChip({super.key, required this.package});

  final TeacherPackage package;

  @override
  Widget build(BuildContext context) {
    final s = packageReviewState(package);
    return AppStatusBadge(
      key: ValueKey('package.review_chip.${s.name}'),
      label: packageReviewStateLabel(s),
      tone: packageReviewTone(s),
      dense: true,
    );
  }
}

/// What the review says about a package, for its teacher: rejected (the reason and "Edit and resubmit"), under
/// review (since when), approved with changes waiting (the live copy stays), approved whose last changes were turned
/// down (why), approved and live ([showLive]: edits wait for approval). Nothing for a draft.
class PackageReviewPanel extends StatelessWidget {
  const PackageReviewPanel({super.key, required this.package, this.onEditResubmit, this.showLive = true});

  final TeacherPackage package;

  /// "Edit and resubmit" on a rejected package (null = no button, e.g. inside the editor itself).
  final VoidCallback? onEditResubmit;
  final bool showLive;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = package;
    final reason = (p.reviewReason ?? '').trim();
    final List<Widget> parts;
    switch (packageReviewState(p)) {
      case PackageReviewState.rejected:
        parts = [
          _ReviewNote(
            key: const ValueKey('package.review.rejected'),
            icon: Icons.feedback_outlined,
            color: c.danger,
            text: reason.isEmpty
                ? t('لم تُعتمد الباقة. عدّلها وأرسلها من جديد.', 'The package was not approved. Change it and send it again.')
                : t('لم تُعتمد الباقة. سبب المراجعة:', 'The package was not approved. The reviewer wrote:'),
            reason: reason,
          ),
          if (onEditResubmit != null) ...[
            const SizedBox(height: AppSpace.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton.primary(
                key: const ValueKey('package.review.resubmit'),
                label: t('عدّل وأعد الإرسال', 'Edit and resubmit'),
                icon: Icons.edit_rounded,
                size: AppButtonSize.sm,
                onPressed: onEditResubmit,
              ),
            ),
          ],
        ];
      case PackageReviewState.pending:
        parts = [
          AppBanner(
            key: const ValueKey('package.review.pending'),
            icon: Icons.hourglass_top_rounded,
            color: c.warning,
            text: p.reviewSubmittedAt == null
                ? t('الباقة قيد المراجعة. تُنشر للطلاب فور اعتمادها، ونرسل لك إشعاراً.',
                    'The package is under review. It is published for students once approved, and we will let you know.')
                : t('أُرسلت للمراجعة في ${AppTime.date(p.reviewSubmittedAt!)}. تُنشر للطلاب فور اعتمادها.',
                    'Sent for review on ${AppTime.date(p.reviewSubmittedAt!)}. It is published for students once approved.'),
          ),
        ];
      case PackageReviewState.approved:
        parts = [
          if (p.hasPendingChanges)
            AppBanner(
              key: const ValueKey('package.review.changes_waiting'),
              icon: Icons.pending_actions_rounded,
              color: c.warning,
              text: t('تعديلاتك بانتظار موافقة الإدارة. يرى الطلاب النسخة المعتمدة حتى تُقبل.',
                  'Your changes are waiting for approval. Students see the approved version until they are accepted.'),
            )
          else if (reason.isNotEmpty)
            _ReviewNote(
              key: const ValueKey('package.review.changes_rejected'),
              icon: Icons.feedback_outlined,
              color: c.danger,
              text: t('لم تُقبل تعديلاتك الأخيرة، وبقيت النسخة المعتمدة. سبب المراجعة:',
                  'Your last changes were not accepted; the approved version stays. The reviewer wrote:'),
              reason: reason,
            )
          else if (showLive)
            AppBanner(
              key: const ValueKey('package.review.live'),
              icon: Icons.verified_outlined,
              color: c.success,
              text: t('الباقة معتمدة. أي تعديل تحفظه ينتظر موافقة الإدارة، وتبقى النسخة الحالية ظاهرة للطلاب.',
                  'The package is approved. Any change you save waits for approval, and students keep seeing the current version.'),
            ),
        ];
      case PackageReviewState.draft:
        parts = const [];
    }
    if (parts.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: parts);
  }
}

/// A review banner with the reviewer's own words under it, laid out in their own direction (an Arabic reason in the
/// English app reads right to left, D-1651).
class _ReviewNote extends StatelessWidget {
  const _ReviewNote({super.key, required this.icon, required this.color, required this.text, this.reason = ''});

  final IconData icon;
  final Color color;
  final String text, reason;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.sm, AppSpace.sm, AppSpace.sm, AppSpace.sm),
      decoration: BoxDecoration(
        color: c.isDark ? color.withValues(alpha: 0.16) : appWashOn(context, color),
        borderRadius: AppRadius.cardAll,
        border: c.isDark ? null : Border.all(color: color.withValues(alpha: 0.16), width: AppBorder.hairline),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: AppIconSize.md, color: appInk(context, color)),
        const SizedBox(width: AppSpace.sm),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(text, style: AppType.body(context).copyWith(color: c.textDark)),
            if (reason.isNotEmpty) ...[
              const SizedBox(height: AppSpace.xxs),
              UserText(reason, style: AppType.body(context).copyWith(color: c.textDark, fontWeight: FontWeight.w600)),
            ],
          ]),
        ),
      ]),
    );
  }
}
