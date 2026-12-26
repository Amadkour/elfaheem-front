// features/courses/teacher/wizard/wizard_steps.dart — the four steps of the course wizard (type and basics, audience,
// price, review and publish; D-2311) and the three folded "More options" of the review (privacy and path, weekly
// times, extras), with what the form says about each: the issue that stops Next, the one-line summary, "ready n of 5".
// Plain functions over the draft and the provider, so the shell, the steps and the tests share one answer.
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/features/courses/course_list_card.dart' show courseSubjectKeyOf;
import 'package:flutter_education_app/features/courses/course_setup_views.dart' show courseSubjectTargetRequiredText;
import 'package:flutter_education_app/features/courses/teacher/course_form_provider.dart';
import 'package:flutter_education_app/features/courses/teacher/course_privacy_card.dart';
import 'package:flutter_education_app/features/courses/teacher/wizard/course_form_draft.dart';
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX;
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName;
import 'package:flutter_education_app/features/home/teacher/schedules/schedules_provider.dart' show kDayOrder;
import 'package:flutter_education_app/features/courses/seats/seat_plan_section.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show seatRequestsOff;
import 'package:flutter_education_app/core/plural.dart' show countText;

/// The four things a course needs to be published. Privacy, the weekly times (a legacy course only, D-3100) and the
/// extras are not steps: they are the review's folded "More options" ([WizardMore]).
enum CourseWizardStep {
  basics(Icons.notes_rounded, 'th_wz_s_basics'),
  audience(Icons.school_outlined, 't1_wz_s_audience'),
  pricing(Icons.account_balance_wallet_outlined, 'th_wz_s_price'),
  review(Icons.fact_check_outlined, 't1_wz_s_review');

  const CourseWizardStep(this.icon, this.labelKey);

  final IconData icon;
  final String labelKey;

  /// The courses -> packages flow (a new personal course sold by package) names the same four steps differently: what
  /// I teach, how I teach, the packages, review and publish. The screen sets it while it is open.
  static bool packagesFlow = false;

  String get label {
    if (!packagesFlow) return labelKey.tr;
    final ar = AppConfig.lang == 'ar';
    return switch (this) {
      CourseWizardStep.basics => ar ? 'وش أدرّس؟' : 'What I teach',
      CourseWizardStep.audience => ar ? 'كيف أُدرّس؟' : 'How I teach',
      CourseWizardStep.pricing => ar ? 'الباقة الأولى' : 'First package',
      CourseWizardStep.review => ar ? 'مراجعة ونشر' : 'Review and publish',
    };
  }
}

/// The review's folded cards, in their order.
enum WizardMore {
  privacy(Icons.shield_outlined, 't1_wz_s_privacy'),
  schedule(Icons.calendar_month_outlined, 't1_wz_s_schedule'),
  extras(Icons.add_circle_outline_rounded, 't1_wz_s_extras');

  const WizardMore(this.icon, this.labelKey);

  final IconData icon;
  final String labelKey;

  String get label => labelKey.tr;
}

/// What stops a save in a folded card (null: nothing): the private course's code.
String? wizardMoreIssue(WizardMore m, CourseFormDraft d) =>
    m == WizardMore.privacy ? CoursePrivacyCard.validateCode(d.isPrivate, d.accessCode.text) : null;

/// The "Step n of 4: Basics" line.
String wizardStepLine(CourseWizardStep s) =>
    appDigits('${'t1_wz_step_word'.tr} ${s.index + 1} ${'t1_wz_of'.tr} ${CourseWizardStep.values.length}: ${s.label}');

/// The "Next: Pricing" line (the last step says Publish).
String wizardNextLine(CourseWizardStep s) {
  final next = s.index + 1 < CourseWizardStep.values.length ? CourseWizardStep.values[s.index + 1].label : 't1_wz_publish_word'.tr;
  return '${'t1_wz_next_is'.tr}: $next';
}

/// What stops the teacher leaving [step] (null: nothing). Field validators show their own text on the visible step;
/// this is the same rule for a step that is not on screen (the final save checks every step).
String? wizardStepIssue(CourseWizardStep step, CourseFormDraft d, CourseFormProvider p) {
  if (CourseWizardStep.packagesFlow) return _packagesStepIssue(step, d, p);
  switch (step) {
    case CourseWizardStep.basics:
      if (!d.hasBasics) return 'cf_title_required'.tr;
      // an in-person course needs its available seats (D-2470); it no longer asks for a place or an area
      // while the course's own detail failed to load the field is not on screen (the next step offers Retry)
      return !p.setupLoadFailed && p.seatsInPersonMissing ? seatInPersonRequiredText() : null;
    case CourseWizardStep.pricing:
      final v = d.discountPercent.text.trim();
      if (v.isNotEmpty) {
        final n = double.tryParse(v);
        if (n == null || n <= 0 || n > 100) return 'discount_percentage_validator'.tr;
      }
      return null;
    case CourseWizardStep.audience:
      return p.subjectTargetsValid ? null : courseSubjectTargetRequiredText();
    case CourseWizardStep.review:
      // the folded cards live on the review: their rule is the review's
      for (final m in WizardMore.values) {
        final issue = wizardMoreIssue(m, d);
        if (issue != null) return issue;
      }
      return null;
  }
}

/// The packages flow's rule per step: "what" = the title and the audience, "how" = the place of an in-person course (its
/// seats are the packages' business now), the packages step stops nothing (the server says why a course cannot be
/// published), the review keeps its folded cards' rule.
String? _packagesStepIssue(CourseWizardStep step, CourseFormDraft d, CourseFormProvider p) {
  switch (step) {
    case CourseWizardStep.basics:
      if (!d.hasBasics) return 'cf_title_required'.tr;
      return p.subjectTargetsValid ? null : courseSubjectTargetRequiredText();
    case CourseWizardStep.audience:
      return null;
    case CourseWizardStep.pricing:
      return null;
    case CourseWizardStep.review:
      for (final m in WizardMore.values) {
        final issue = wizardMoreIssue(m, d);
        if (issue != null) return issue;
      }
      return null;
  }
}

/// The first step with an issue, or null.
CourseWizardStep? wizardFirstIssue(CourseFormDraft d, CourseFormProvider p) {
  for (final s in CourseWizardStep.values) {
    if (wizardStepIssue(s, d, p) != null) return s;
  }
  return null;
}

/// D-3100: times belong to the package, never to the course. The weekly-times card (and its auto meetings) is kept
/// only where nothing else can hold the times: a legacy course (edited, not sold by package, with saved times, so its
/// data is neither lost nor hidden) or a course with no packages flow at all. Latched when the form opens
/// ([CourseFormProvider.keepsSchedule]): deleting the last row keeps the card. A course sold by package never has it.
bool wizardKeepsSchedule(CourseFormDraft d, CourseFormProvider p) => p.keepsSchedule && !p.soldByPackage && !CourseWizardStep.packagesFlow;

/// The things the review counts: title, price, audience, privacy (indices 0..3), and the weekly times of a legacy
/// course ([wizardKeepsSchedule]) last.
List<bool> wizardReadiness(CourseFormDraft d, CourseFormProvider p) => [
      d.hasBasics,
      (double.tryParse(d.price.text) ?? 0) > 0,
      p.targets.isNotEmpty && wizardStepIssue(CourseWizardStep.audience, d, p) == null,
      wizardMoreIssue(WizardMore.privacy, d) == null,
      if (wizardKeepsSchedule(d, p)) p.form.schedules.isNotEmpty || p.pendingSchedules.isNotEmpty,
    ];

String _num(double? v) => v == null ? '' : appNumber(v, decimals: 2);

/// A price per month of a plan of [months] months, "37.5" (empty when the price is not a number).
String wizardPerMonth(String priceText, int months) {
  final v = double.tryParse(priceText);
  if (v == null || v <= 0) return '';
  return appNumber(v / months, decimals: 1);
}

/// "Sunday" of the server's day key ('sunday').
String wizardDayName(String key) {
  final i = kDayOrder.indexOf(key);
  return i < 0 ? key : recurrenceDayName(i);
}

/// "7:30 PM – 8:20 PM".
String wizardRange(String start, String end) => '${AppTime.clock(start)} – ${AppTime.clock(end)}';

/// Minutes between two "HH:MM" strings (0 when they do not parse or run backwards).
int wizardMinutes(String start, String end) {
  int? m(String s) {
    final p = s.split(':');
    if (p.length < 2) return null;
    final h = int.tryParse(p[0]), mi = int.tryParse(p[1]);
    return h == null || mi == null ? null : h * 60 + mi;
  }

  final a = m(start), b = m(end);
  return a == null || b == null || b <= a ? 0 : b - a;
}

String _join(List<String> parts) => parts.where((e) => e.trim().isNotEmpty).join(AppConfig.lang == 'ar' ? '، ' : ', ');

/// The kind of program in words: "Learning course", "Study subject", "Quran program".
String wizardKindLabel(String kind) => switch (kind) {
      'subject' => 'th_wz_kind_subject'.tr,
      'quran' => 'th_wz_kind_quran'.tr,
      _ => 'th_wz_kind_course'.tr,
    };

/// The review's line for [step] (one or two sentences).
String wizardSummary(CourseWizardStep step, CourseFormDraft d, CourseFormProvider p) {
  final cur = p.selectedCurrency.symbol;
  final ar = AppConfig.lang == 'ar';
  String join(List<String> parts) => _join(parts);
  switch (step) {
    case CourseWizardStep.basics:
      final title = (ar ? d.titleAr.text : d.titleEn.text).trim();
      final fallback = (ar ? d.titleEn.text : d.titleAr.text).trim();
      final spec = '${p.selectedSpecialization?['text'] ?? ''}';
      return join([wizardKindLabel(p.programKind), title.isEmpty ? fallback : title, spec]);
    case CourseWizardStep.pricing:
      final y = double.tryParse(d.price.text);
      final six = double.tryParse(d.priceSixMonths.text);
      final mo = double.tryParse(d.priceMonthly.text);
      final def = p.defaultPlanIndex;
      final parts = <String>[
        if (y != null) '${'t1_wz_plan_year'.tr} ${_num(y)} $cur${def == 0 ? ' (${'t1_wz_default_short'.tr})' : ''}',
        if (six != null) '${'t1_wz_plan_six'.tr} ${_num(six)}${def == 1 ? ' (${'t1_wz_default_short'.tr})' : ''}',
        if (mo != null) '${'t1_wz_plan_month'.tr} ${_num(mo)}${def == 2 ? ' (${'t1_wz_default_short'.tr})' : ''}',
      ];
      final dp = double.tryParse(d.discountPercent.text);
      if (dp != null && dp > 0) {
        final days = int.tryParse(d.discountDays.text);
        parts.add('${'t1_wz_discount_short'.tr} ${appPercent(dp, decimals: 2)}${days == null ? '' : ' ${'t1_wz_for'.tr} ${appNumber(days)} ${'t1_wz_days_short'.tr}'}');
      }
      if (parts.isNotEmpty && d.showPriceHome) parts.add('th_wz_on_home_short'.tr);
      return parts.isEmpty ? 't1_wz_none'.tr : join(parts);
    case CourseWizardStep.audience:
      final targets = p.targets.map((t) => t.label).toList();
      return join(targets);
    case CourseWizardStep.review:
      return '';
  }
}

/// How the course is attended, in words: "Remote", "In person at the centre", "Remote and home visits", …
String wizardPlaceText(CourseFormProvider p) {
  // sold by package: the course says only "in person"; each package says where (D-2480)
  final inPerson = p.soldByPackage ? 'r2_wz_mode_in_person'.tr : switch (p.inPersonPlace) {
    'home' => 'r2_wz_line_home'.tr,
    'both' => 'r2_wz_line_center_home'.tr,
    _ => 'r2_wz_line_center'.tr,
  };
  return switch (p.deliveryMode) {
    'in_person' => inPerson,
    'both' => '${'r2_wz_line_remote'.tr}${'r2_wz_and_join'.tr}$inPerson',
    _ => 'r2_wz_line_remote'.tr,
  };
}

/// "n seats" (Arabic's 1 / 2 / 3–10 / 11+ forms).
String wizardSeatsText(int n) => countText(n,
    ar1: 'مقعد واحد', ar2: 'مقعدان', arFew: '{n} مقاعد', arMany: '{n} مقعدًا', en1: '1 seat', en: '{n} seats');

/// The review's summary line: the kind, the place and the seats ("Subject · In person at the centre and at home ·
/// 20 seats"). The seats: their sum when every offered mode has a number, "open seats" when one has no limit, nothing
/// while seats by request are off.
String wizardDeliveryLine(CourseFormProvider p) {
  final parts = [wizardKindLabel(p.programKind), wizardPlaceText(p)];
  if (p.inPerson || (!seatRequestsOff() && p.seatsOn)) {
    // the in-person seats always count (D-2470); remote's only while seats by request are on
    final caps = [for (final m in p.offeredSeatModes) if (m != 'online' || !seatRequestsOff()) p.seatCapacity(m)];
    parts.add(caps.every((c) => c != null) ? wizardSeatsText(caps.fold<int>(0, (a, c) => a + c!)) : 'r2_wz_seats_open'.tr);
  }
  return parts.join(' · ');
}

/// The folded card's line for [m] (what it holds, or "None").
String wizardMoreSummary(WizardMore m, CourseFormDraft d, CourseFormProvider p) {
  String join(List<String> parts) => _join(parts);
  switch (m) {
    case WizardMore.privacy:
      final hrs = double.tryParse(d.hours.text);
      return join([
        d.isPrivate ? 't1_wz_private_short'.tr + (d.accessCode.text.isEmpty ? '' : ' ${appDigits(d.accessCode.text)}') : 't1_wz_public_short'.tr,
        if (hrs != null && hrs > 0) '${_num(hrs)} ${'t1_wz_hours_short'.tr}',
      ]);
    case WizardMore.schedule:
      final all = [
        ...p.form.schedules.map((s) => '${wizardDayName(s.day)} ${AppTime.clock(s.startTime)}'),
        ...p.pendingSchedules.map((s) => '${wizardDayName(s.day)} ${AppTime.clock(s.startTime)}'),
      ];
      if (all.isEmpty) return 't1_wz_no_slots_short'.tr;
      return join([...all, if (p.autoMeetings && p.deliveryMode != 'in_person') 'r2_wz_meet_auto_short'.tr]);
    case WizardMore.extras:
      final parts = [
              if (d.reelCtrl.hasPending || d.reelCtrl.existingUrl != null) 't1_wz_video'.tr,
              if (p.form.certificates.isNotEmpty) 'certificates_section'.tr,
              if (p.form.tools.isNotEmpty) 'tools_section'.tr,
              if (p.form.prerequisites.isNotEmpty) 'prerequisites_section'.tr,
      ];
      return parts.isEmpty ? 't1_wz_none'.tr : join(parts);
  }
}

/// The course's title in the app's language (the other language's when that one is empty).
String wizardTitle(CourseFormDraft d) {
  final ar = AppConfig.lang == 'ar';
  final a = (ar ? d.titleAr.text : d.titleEn.text).trim();
  return a.isNotEmpty ? a : (ar ? d.titleEn.text : d.titleAr.text).trim();
}

/// The kit subject of the course being written (its cover colour and glyph).
String wizardSubjectKey(CourseFormDraft d, CourseFormProvider p) =>
    courseSubjectKeyOf(wizardTitle(d), subject: '${p.selectedSpecialization?['text'] ?? ''}');

/// The price a student pays on the default plan, before and after the discount: (now, before, "-15%"); now is null
/// while no price is entered.
(String?, String?, String?) wizardPreviewPrice(CourseFormDraft d, CourseFormProvider p) {
  final plans = [d.price, d.priceSixMonths, d.priceMonthly];
  final i = p.defaultPlanIndex.clamp(0, plans.length - 1);
  final v = double.tryParse(plans[i].text) ?? double.tryParse(d.price.text);
  if (v == null || v <= 0) return (null, null, null);
  final cur = p.selectedCurrency.symbol;
  final dp = double.tryParse(d.discountPercent.text);
  if (dp == null || dp <= 0 || dp > 100) return ('${_num(v)} $cur', null, null);
  final now = (v * (100 - dp) / 100 * 100).roundToDouble() / 100;
  return ('${_num(now)} $cur', _num(v), '-${appPercent(dp, decimals: 2)}');
}

/// The price on the seal (CoursePriceSeal): what a student pays on the default plan, and the price before the discount
/// (null without one). 0 when no price is entered: the course is free.
(double, double?) wizardSealPrice(CourseFormDraft d, CourseFormProvider p) {
  final plans = [d.price, d.priceSixMonths, d.priceMonthly];
  final i = p.defaultPlanIndex.clamp(0, plans.length - 1);
  final v = double.tryParse(plans[i].text) ?? double.tryParse(d.price.text);
  if (v == null || v <= 0) return (0, null);
  final dp = double.tryParse(d.discountPercent.text);
  if (dp == null || dp <= 0 || dp > 100) return (v, null);
  return ((v * (100 - dp) / 100 * 100).roundToDouble() / 100, v);
}

/// "Get your course ready": the cover, the description, the weekly times (a legacy course only, D-3100), the first
/// class, published. [packages] (the courses -> packages flow: how many the course has): "Add a package" takes the
/// first class's place, because a course sold by package is published only with one.
List<(String, bool)> wizardReadyItems(CourseFormDraft d, CourseFormProvider p, {int? packages}) => [
      ('t1_wz_rd_cover'.tr, d.logoBytes != null || (d.coverUrl ?? '').isNotEmpty),
      ('t1_wz_rd_desc'.tr, d.descAr.text.trim().isNotEmpty || d.descEn.text.trim().isNotEmpty),
      if (wizardKeepsSchedule(d, p)) ('t1_wz_rd_weekly'.tr, p.form.schedules.isNotEmpty || p.pendingSchedules.isNotEmpty),
      if (packages != null) ('w28_wz_rd_package'.tr, packages > 0) else ('t1_wz_rd_first'.tr, (d.course?.sessionsCount ?? 0) > 0),
      ('t1_wz_rd_publish'.tr, d.isEdit && d.isPublished),
    ];

/// The cover tag of a course sold by package, in words: "In person", "Live", "Recorded", "Live and recorded", and
/// "Remote and in person" for both.
String wizardHowTag(CourseFormProvider p) => switch (p.deliveryMode) {
      'in_person' => 'r2_wz_mode_in_person'.tr,
      'both' => 'w28_wz_tag_both'.tr,
      _ => switch (p.teachingType) {
          'live' => 't1_wz_type_live'.tr,
          'recorded' => 't1_wz_type_rec'.tr,
          _ => 'w28_wz_tag_live_rec'.tr,
        },
    };

/// "450", "37.5".
String wizardNum(double v) => _num(v);

/// The line under the price a student sees: the default plan, when the discount ends, the other plans after the
/// discount ("Yearly, the discount ends in 10 days, or 6 months for 221 SAR, or monthly for 72.25 SAR").
String wizardPriceLine(CourseFormDraft d, CourseFormProvider p) {
  final ar = AppConfig.lang == 'ar';
  final cur = p.selectedCurrency.symbol;
  final dp = double.tryParse(d.discountPercent.text);
  final off = dp != null && dp > 0 && dp <= 100 ? dp : 0.0;
  double after(double v) => (v * (100 - off) / 100 * 100).roundToDouble() / 100;
  final plans = [
    ('t1_wz_plan_year_adv'.tr, 't1_wz_plan_six'.tr, double.tryParse(d.price.text)),
    ('t1_wz_plan_six_adv'.tr, 't1_wz_plan_six'.tr, double.tryParse(d.priceSixMonths.text)),
    ('t1_wz_plan_month_adv'.tr, 't1_wz_plan_month'.tr, double.tryParse(d.priceMonthly.text)),
  ];
  final names = ['t1_wz_plan_year'.tr, 't1_wz_plan_six'.tr, 't1_wz_plan_month'.tr];
  final def = p.defaultPlanIndex.clamp(0, 2);
  final parts = <String>[plans[def].$1];
  final days = int.tryParse(d.discountDays.text);
  if (off > 0 && days != null && days > 0) parts.add('${'t1_wz_disc_ends'.tr} ${appNumber(days)} ${'t1_wz_days_unit'.tr}');
  for (var i = 0; i < plans.length; i++) {
    final v = plans[i].$3;
    if (i == def || v == null || v <= 0) continue;
    parts.add('${'t1_wz_or'.tr} ${names[i]} ${'t1_wz_for_price'.tr} ${_num(after(v))} $cur');
  }
  return parts.join(ar ? '، ' : ', ');
}
