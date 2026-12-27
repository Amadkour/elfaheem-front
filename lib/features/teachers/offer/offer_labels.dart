// lib/features/teachers/offer/offer_labels.dart — the words of a package's offer (D-2950): its type, place, time
// mode, one weekly time and the times in one line. Shared by the teacher's form and cards, the student's booking and
// the parent's page, so both sides read the same words.
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_time.dart';
import 'package:flutter_education_app/core/plural.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceDayName;
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart' show packageScheduleText;

/// individual → «انفرادي», group → «جماعي»; null (recorded) → ''.
String packageTypeLabel(String? groupType) => switch (groupType) {
      'individual' => 'pko_type_individual'.tr,
      'group' => 'pko_type_group'.tr,
      _ => '',
    };

/// The name a new package gives itself (plan W32, A4): «<course> - جماعي في المركز». The course's [subject] when it has
/// no name yet; the place only when it is taught in person. '' until it is known how it is taught.
String packageAutoTitle({required String courseName, String subject = '', String? mode, String? groupType, String? place}) {
  final label = switch (mode) {
    null => '',
    'recorded' => 'pkn_recorded'.tr,
    'in_person' => [
        packageTypeLabel(groupType),
        switch (place) { 'center' => 'pkn_at_center'.tr, 'home' => 'pkn_at_home'.tr, 'agreed' => 'pkn_by_agreement'.tr, _ => '' },
      ].where((x) => x.isNotEmpty).join(' '),
    _ => packageTypeLabel(groupType),
  };
  if (label.isEmpty) return '';
  var name = courseName.trim().isEmpty ? subject.trim() : courseName.trim();
  if (name.isEmpty) return label;
  final room = kPackageTitleMax - label.length - 3;
  if (name.length > room) name = name.substring(0, room).trimRight();
  return '$name - $label';
}

/// The longest name the server takes.
const int kPackageTitleMax = 200;

/// The place in a short chip: [forStudent] words it for the person booking it (the home visit «في بيتك», an agreed
/// place «المكان بالاتفاق مع المعلم»); the teacher's own reading is «المكان بالاتفاق».
String packagePlaceLabelV2(String? place, {bool forStudent = false}) => switch (place) {
      'center' => 'pko_place_center'.tr,
      'home' => (forStudent ? 'pko_place_home_you' : 'pko_place_home').tr,
      'agreed' => (forStudent ? 'pko_place_agreed_student' : 'pko_place_agreed_short').tr,
      _ => '',
    };

/// fixed → «مواعيد ثابتة», slots → «من أوقات المعلم» (the teacher's own form: [forTeacher] «أوقات أحددها»),
/// agreed → «المواعيد بالاتفاق».
String packageTimeModeLabel(String? mode, {bool forTeacher = false}) => switch (mode) {
      'fixed' => 'pko_tm_fixed'.tr,
      'slots' => (forTeacher ? 'pko_tm_slots_teacher' : 'pko_tm_slots').tr,
      'agreed' => 'pko_tm_agreed'.tr,
      _ => '',
    };

/// "Monday 5:00 PM" (the platform's 12h / 24h; the wall time is never converted).
String packageTimeText(PackageTime t) => '${recurrenceDayName(t.day)} ${AppTime.clock(t.start)}';

/// "2 sessions a week".
String packageWeeklyText(int n) => countText(
      n,
      ar1: 'pko_weekly_1'.tr,
      ar2: 'pko_weekly_2'.tr,
      arFew: 'pko_weekly_few'.tr,
      arMany: 'pko_weekly_many'.tr,
      en1: 'pko_weekly_1'.tr,
      en: 'pko_weekly_few'.tr,
    );

/// "3 times free".
String packageFreeTimesText(int n) => countText(
      n,
      ar1: 'pko_free_1'.tr,
      ar2: 'pko_free_2'.tr,
      arFew: 'pko_free_few'.tr,
      arMany: 'pko_free_many'.tr,
      en1: 'pko_free_1'.tr,
      en: 'pko_free_few'.tr,
    );

/// The times in one line: a group's "Fixed times"; an individual package's weekly number with how the times are
/// set ("2 sessions a week · from the teacher's times · 3 times free"). '' for a recorded package.
String packageTimesSummary(PackageOffer o) {
  if (o.groupType == null) return '';
  if (o.isGroup || o.timeMode == 'fixed') return packageTimeModeLabel('fixed');
  final sep = AppConfig.lang == 'ar' ? '، ' : ' · ';
  return [
    if ((o.weeklySessions ?? 0) > 0) packageWeeklyText(o.weeklySessions!),
    packageTimeModeLabel(o.timeMode),
    if (o.timeMode == 'slots' && o.slotsFree != null) packageFreeTimesText(o.slotsFree!),
  ].where((x) => x.isNotEmpty).join(sep);
}

/// Type · place · time mode, the chips of a package card ('' parts left out).
List<String> packageOfferChips(PackageOffer o, {bool forStudent = false}) => [
      packageTypeLabel(o.groupType),
      packagePlaceLabelV2(o.place, forStudent: forStudent),
      if (o.isIndividual) packageTimeModeLabel(o.timeMode, forTeacher: !forStudent),
    ].where((x) => x.isNotEmpty).toList();

/// The weekly times listed one after another as the week is read (Sunday first in Arabic): "Sunday 5:00 PM,
/// Tuesday 5:00 PM".
String packageTimesListText(List<PackageTime> times) =>
    packageTimesInWeekOrder(times).map(packageTimeText).join(AppConfig.lang == 'ar' ? '، ' : ', ');

/// «السبت 5:00 م: عندك حصة في باقة «س» السبت 5:00 م. اختر وقت ثاني.» (without the package's name when it is not told).
String packageClashText(PackageClash x) {
  if (x.note != null) return '${packageTimeText(x.time)}: ${x.note}';
  final other = x.other, title = x.packageTitle;
  if (other == null || title == null) return 'w30p_clash_plain'.tr.replaceAll('{time}', packageTimeText(x.time));
  return 'w30p_clash'
      .tr
      .replaceAll('{time}', packageTimeText(x.time))
      .replaceAll('{with}', packageTimeText(other))
      .replaceAll('{package}', title);
}

/// The teacher's one line for «who sets the times» (D-3101, D-3107), the same on every teacher screen:
///   group                the schedule in words, or «ما حددت مواعيد المجموعة» while it has none;
///   individual fixed     the imposed times ("Sunday 5:00 PM, Tuesday 5:00 PM");
///   individual slots     "The student picks 2 of your times";
///   individual agreed    "By agreement".
/// [schedule] / [sessionsCount]: the group's recurrence and its sessions (the package's own). '' for recorded.
String packageTimesLine(PackageOffer o, {Map<String, dynamic>? schedule, int sessionsCount = 0}) {
  if (o.groupType == null) return '';
  if (o.isGroup) return packageScheduleText(schedule, sessionsCount) ?? 'w27t_line_group_none'.tr;
  return switch (o.timeMode) {
    'fixed' => o.timeSlots.isEmpty ? 'w27t_line_fixed_none'.tr : packageTimesListText(o.timeSlots),
    'slots' => 'w27t_line_slots'.tr.replaceAll('{n}', appNumber(o.weeklySessions ?? 1)),
    'agreed' => 'w27t_line_agreed'.tr,
    _ => '',
  };
}
