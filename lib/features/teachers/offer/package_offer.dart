// lib/features/teachers/offer/package_offer.dart — what a course package offers (D-2930 family, D-2950): one
// student or a group, where, and how the times are set. Every package view of the server carries it as `offer`,
// read the same way by the teacher's form, the student's booking, the teacher's desk and the parent's page.
//
//   PackageTime    one weekly time {day 0..6 (0 = Monday, as RecurrenceRule.weekdays), start "HH:MM"} (+ taken)
//   PackageOffer   group_type · place · address (hidden or not) · area · time_mode · weekly_sessions · time_slots ·
//                  slots_free · approval (+ approval_stored) · tz · locked · bookable · contact (what a booking asks:
//                  none | basic = name + phone | home = + the address);
//                  [PackageOffer.fromJson] falls back to the legacy top-level keys (mode / place /
//                  arrange_with_student / max_students / needs_approval) for an older server.
//
// The wall time is the platform timezone's ([tz]); it is formatted, never converted (offer_labels.dart).
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/calendar/recurrence/recurrence_rule.dart' show recurrenceWeekOrder;

/// individual = one student in each session (several students may each book one-to-one); group = together.
const List<String> kPackageGroupTypes = ['individual', 'group'];

/// center = the teacher's centre; home = the student's home (individual only); agreed = no place fixed.
const List<String> kPackageOfferPlaces = ['center', 'home', 'agreed'];

/// fixed = the teacher sets the times: a group's weekly schedule, or (individual, D-3101) the weekly times he imposes
/// in `time_slots` (the student sees them and picks nothing); slots = the teacher lists his free times, the student
/// picks; agreed = the student proposes his own times and the teacher confirms.
const List<String> kPackageTimeModes = ['fixed', 'slots', 'agreed'];

/// What a booking asks (`offer.contact`): nothing, the name and phone, or those and the home address.
const List<String> kPackageContactKinds = ['none', 'basic', 'home'];

/// The server's limits (contract §2): at most 60 listed times, 1..7 sessions a week.
const int kPackageMaxSlots = 60;
const int kPackageMaxWeekly = 7;

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
String? _str(Object? v) => v == null || '$v'.trim().isEmpty ? null : '$v'.trim();

/// "9:5" / "09:05:00" → "09:05"; null when it is not a clock.
String? packageClock(Object? raw) {
  final s = _str(raw);
  if (s == null) return null;
  final p = s.split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1].length > 2 ? p[1].substring(0, 2) : p[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

/// One weekly time: [day] 0..6 (0 = Monday), [start] "HH:MM" in the platform's wall time.
class PackageTime {
  const PackageTime({required this.day, required this.start, this.taken = false, this.takenBy, this.requested = false});

  final int day;
  final String start;

  /// Held by a booking (approved, paying or paid): the teacher cannot remove it, others cannot pick it.
  final bool taken;

  /// The student holding it (owner view only).
  final int? takenBy;

  /// An open request asked for it (owner view; the server marks it `requested` / `requested_count`): it is not held
  /// yet, so the teacher may remove it, but the form warns first.
  final bool requested;

  /// Minutes after midnight (for sorting and the time picker).
  int get minutes {
    final p = start.split(':');
    return (int.tryParse(p.first) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
  }

  /// The same day and start (taken or not).
  bool same(PackageTime o) => o.day == day && o.start == start;

  Map<String, dynamic> toJson() => {'day': day, 'start': start};

  PackageTime copyWith({bool? taken}) => PackageTime(day: day, start: start, taken: taken ?? this.taken, takenBy: takenBy, requested: requested);

  /// The times of a JSON list, tolerant: bad rows are skipped, duplicates dropped, sorted by day then start.
  static List<PackageTime> listFrom(Object? raw) {
    final out = <PackageTime>[];
    if (raw is! List) return out;
    for (final e in raw) {
      if (e is! Map) continue;
      final day = _int(e['day']);
      final start = packageClock(e['start']);
      if (day == null || day < 0 || day > 6 || start == null) continue;
      final asked = e['requested'] == true || (_int(e['requested_count']) ?? 0) > 0 || (_int(e['requests']) ?? 0) > 0;
      final t = PackageTime(day: day, start: start, taken: e['taken'] == true, takenBy: _int(e['taken_by']), requested: asked);
      if (out.any(t.same)) continue;
      out.add(t);
    }
    return sortPackageTimes(out);
  }

  @override
  bool operator ==(Object other) => other is PackageTime && same(other) && other.taken == taken;

  @override
  int get hashCode => Object.hash(day, start, taken);

  @override
  String toString() => 'PackageTime($day $start${taken ? ' taken' : ''})';
}

/// One of the package's own times that clashes with a class the teacher already gives in another package (the owner's
/// 409 `time_taken`: `clashes` [{day, start, package_title, with: {day, start}}]).
class PackageClash {
  const PackageClash({required this.time, this.other, this.packageTitle, this.note});

  /// The time of the package being saved.
  final PackageTime time;

  /// The other package's class, and its name; null when an older server named only the time.
  final PackageTime? other;
  final String? packageTitle;

  /// The centre refused the time (409 `center_closed` / `center_busy`): the server's words, never whose class it is.
  final String? note;

  /// The clashes of a 409's detail, one per own time; an older server's `taken` list gives the times alone. [note]: a
  /// refusal of the centre.
  static List<PackageClash> listFrom(Map<Object?, Object?> detail, {String? note}) {
    final out = <PackageClash>[];
    void add(Object? raw, {Object? other, Object? title}) {
      final t = PackageTime.listFrom([raw]).firstOrNull;
      if (t == null || out.any((c) => c.time.same(t))) return;
      out.add(PackageClash(time: t, other: PackageTime.listFrom([other]).firstOrNull, packageTitle: _str(title), note: note));
    }

    if (detail['clashes'] case final List l) {
      for (final x in l) {
        if (x is Map) add(x, other: x['with'], title: x['package_title']);
      }
    }
    if (detail['taken'] case final List l) l.forEach(add);
    return out;
  }
}

/// Two of [times] overlap for classes of [minutes] (the server's rule, `package_times.overlaps`): they start closer than
/// one class, the week wrapping from Sunday night to Monday.
bool packageTimesOverlap(List<PackageTime> times, int minutes) {
  if (minutes <= 0) return false;
  const week = 7 * 1440;
  int at(PackageTime t) => t.day * 1440 + t.minutes;
  for (var i = 0; i < times.length; i++) {
    for (var j = i + 1; j < times.length; j++) {
      final gap = (at(times[i]) - at(times[j])).abs();
      if (gap < minutes || week - gap < minutes) return true;
    }
  }
  return false;
}

/// The weekdays in the order a week is read (0 = Monday on the wire): the app's one order ([recurrenceWeekOrder]).
List<int> packageWeekOrder([String? lang]) => recurrenceWeekOrder(lang);

/// [l] as a week is read ([packageWeekOrder]), then by start (a new list): what every screen lists.
List<PackageTime> packageTimesInWeekOrder(Iterable<PackageTime> l, [String? lang]) {
  final order = packageWeekOrder(lang);
  return [...l]..sort((a, b) => a.day != b.day ? order.indexOf(a.day) - order.indexOf(b.day) : a.minutes - b.minutes);
}

/// [l] sorted by day as the week is read, then start (a new list). Every list of times goes through it — the
/// teacher's form, the student's picker and summary, the parent's page — so all of them read Sunday first in
/// Arabic. The server keeps no order of its own.
List<PackageTime> sortPackageTimes(Iterable<PackageTime> l) => packageTimesInWeekOrder(l);

/// What a package offers. Every field may be null on a recorded package (no type, place or times).
class PackageOffer {
  const PackageOffer({
    this.groupType,
    this.place,
    this.placeAddress,
    this.placeAddressHidden = false,
    this.areaId,
    this.areaNameAr,
    this.areaNameEn,
    this.timeMode,
    this.weeklySessions,
    this.timeSlots = const [],
    this.slotsFree,
    this.approval = 'auto',
    this.approvalStored,
    this.approvalStoredKnown = false,
    this.tz = '',
    this.locked,
    this.lockedFields = const [],
    this.bookable,
    this.contact,
  });

  /// [raw] is the package JSON's `offer`, or the whole package JSON (its `offer` is read, and the legacy top-level
  /// keys fill what is missing). [package]: the package JSON when [raw] is the offer alone.
  factory PackageOffer.fromJson(Object? raw, {Object? package}) {
    Map<String, dynamic> m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    var o = m(raw);
    var p = m(package);
    // the whole package handed in: its `offer` is the offer
    if (p.isEmpty && (o.containsKey('offer') || o.containsKey('mode') || o.containsKey('max_students'))) {
      p = o;
      o = m(p['offer']);
    }
    final mode = _str(p['mode']);
    final recorded = mode == 'recorded';
    final legacyPlace = _str(p['place']);
    final arrange = p['arrange_with_student'] == true;
    final max = _int(p['max_students']);
    // legacy (migration 0266's backfill, worked out here for an older server)
    final legacyGroup = recorded || mode == null ? null : (max == 1 || legacyPlace == 'home' ? 'individual' : 'group');
    final groupType = o.containsKey('group_type') ? _str(o['group_type']) : legacyGroup;
    final String? place;
    if (o.containsKey('place')) {
      place = _str(o['place']);
    } else if (mode == 'in_person') {
      place = arrange && legacyPlace == 'center' ? 'agreed' : legacyPlace;
    } else {
      place = null;
    }
    final legacyTime = groupType == null ? null : (groupType == 'group' ? 'fixed' : 'agreed');
    // the area: a map {id, name_ar, name_en} or its name alone (a string)
    final rawArea = o.containsKey('area') ? o['area'] : p['area'];
    final area = rawArea is Map ? m(rawArea) : const <String, dynamic>{};
    final areaText = rawArea is Map ? null : _str(rawArea);
    final areaAr = _str(area['name_ar']) ?? _str(area['name']) ?? areaText, areaEn = _str(area['name_en']);
    final approval = _str(o['approval']) ?? (p['needs_approval'] == true ? 'approve' : 'auto');
    return PackageOffer(
      groupType: kPackageGroupTypes.contains(groupType) ? groupType : null,
      place: kPackageOfferPlaces.contains(place) ? place : null,
      placeAddress: o.containsKey('place_address') ? _str(o['place_address']) : _str(p['location']),
      placeAddressHidden: o['place_address_hidden'] == true,
      areaId: _int(area['id']) ?? _int(p['area_id']),
      areaNameAr: areaAr ?? areaEn,
      areaNameEn: areaEn ?? areaAr,
      timeMode: o.containsKey('time_mode')
          ? (kPackageTimeModes.contains(_str(o['time_mode'])) ? _str(o['time_mode']) : null)
          : legacyTime,
      weeklySessions: o.containsKey('weekly_sessions') ? _int(o['weekly_sessions']) : (groupType == null ? null : 1),
      timeSlots: PackageTime.listFrom(o['time_slots']),
      slotsFree: _int(o['slots_free']),
      approval: approval == 'approve' ? 'approve' : 'auto',
      approvalStored: switch (_str(o['approval_stored'])) { 'approve' => 'approve', 'auto' => 'auto', _ => null },
      approvalStoredKnown: o.containsKey('approval_stored'),
      tz: _str(o['tz']) ?? '',
      locked: switch (o['locked']) { final bool b => b, final List l => l.isNotEmpty, _ => null },
      lockedFields: [if (o['locked'] case final List l) for (final f in l) if (_str(f is Map ? f['field'] : f) case final String s) s],
      bookable: o['bookable'] is bool ? o['bookable'] as bool : null,
      contact: switch (_str(o['contact'])) { final String k when kPackageContactKinds.contains(k) => k, _ => null },
    );
  }

  /// individual | group | null (recorded).
  final String? groupType;

  /// center | home | agreed | null (not in person).
  final String? place;

  /// The exact centre address: the owner's, or a student allowed to see it; null when hidden ([placeAddressHidden]).
  final String? placeAddress;
  final bool placeAddressHidden;
  final int? areaId;

  /// The area's name in both languages; null = none.
  final String? areaNameAr, areaNameEn;

  /// The area's name in the app's language.
  String? get areaName => AppConfig.lang == 'ar' ? (areaNameAr ?? areaNameEn) : (areaNameEn ?? areaNameAr);

  /// fixed | slots | agreed | null (recorded). An individual `fixed` package (D-3101) carries its imposed weekly
  /// times in [timeSlots], as `slots` does its free ones.
  final String? timeMode;
  final int? weeklySessions;
  final List<PackageTime> timeSlots;

  /// slots mode: the listed times still free.
  final int? slotsFree;

  /// auto | approve (the effective value: agreed times always approve).
  final String approval;

  /// What the package itself stores (owner view, `approval_stored`): auto | approve, null = not set (the teacher's
  /// policy decides). [approvalStoredKnown] = the server sent the key (an older one does not).
  final String? approvalStored;
  final bool approvalStoredKnown;

  /// The shape is locked (any live booking, D-2941): `locked` true or the list of locked fields; null = not sent.
  final bool? locked;
  final List<String> lockedFields;

  /// The viewer may book it now (false = no: paused, closed, full, …); null = not sent (the older reading).
  final bool? bookable;

  /// What a booking asks of the student (the server's `offer.contact`, a string): none | basic (name + phone) | home
  /// (+ the address); null = not sent (an older server).
  final String? contact;

  /// The platform timezone of the times (IANA), '' when not sent.
  final String tz;

  bool get isIndividual => groupType == 'individual';
  bool get isGroup => groupType == 'group';

  /// The student chooses (slots) or proposes (agreed) his own weekly times when he books; never for a group or an
  /// individual `fixed` package (the teacher set them, D-3101).
  bool get studentPicksTimes => isIndividual && (timeMode == 'slots' || timeMode == 'agreed');

  /// Booking sends a request the teacher accepts before payment.
  bool get needsApproval => approval == 'approve' || timeMode == 'agreed';

  /// The listed times an open request asked for (owner view).
  List<PackageTime> get requestedSlots => [for (final s in timeSlots) if (s.requested) s];

  /// The free listed times (slots mode).
  List<PackageTime> get freeSlots => [for (final s in timeSlots) if (!s.taken) s];
}
