// lib/features/calendar/timetable/teacher_timetable_models.dart — the teacher's weekly timetable (W32): the answer of
// `GET /api/v1/me/teacher/timetable` read defensively, and the pure layout of its grid (rows Saturday to Friday,
// columns hours). It is the weekly PATTERN of the teacher's packages, not this week's dates, and it never disagrees
// with the server's clash rule (it is built from the same bookings).
//
//   ttbAxis(items, padded:)   the hours the grid draws, in minutes after midnight (a class past midnight runs on:
//                             25:00 is 1 am of the same evening's row)
//   ttbDay(items)             one day's blocks in lanes; a fourth class at the same time folds into "+N"
//   ttbSubjectKeys(items)     the kit colour of every subject: its own, or a free one for a subject the kit lacks
library;

import 'dart:math' as math;

import 'package:flutter_education_app/design/app_subject_colors.dart';

/// Saturday to Friday, as wire weekdays (0 = Monday).
const List<int> kTtbDays = [5, 6, 0, 1, 2, 3, 4];

/// The most lanes one day shows at once; what is beyond folds into "+N" on the last of them.
const int kTtbLanes = 3;

/// The fewest hours the grid draws, so one class still sits in a timetable.
const int kTtbMinHours = 6;

/// The hours of a timetable with nothing in it: 3 pm to 9 pm.
const int _emptyFrom = 15 * 60;

const int _day = 24 * 60;

enum TtbKind { group, booking, freeSlot }

enum TtbState { open, paused, draft }

/// "17:30" / "17:30:00" → minutes after midnight; null when it is not a time of day.
int? ttbMinutes(Object? raw) {
  if (raw is! String) return null;
  final p = raw.trim().split(':');
  if (p.length < 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null || h < 0 || h > 24 || m < 0 || m > 59) return null;
  return (h * 60 + m) % _day;
}

String? _text(Object? v) {
  final s = v is String ? v.trim() : '';
  return s.isEmpty ? null : s;
}

int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

/// One weekly block: a group's class, a booked one-to-one class, or a time offered and still free.
class TtbItem {
  const TtbItem({
    required this.day,
    required this.start,
    required this.minutes,
    this.kind = TtbKind.group,
    this.state = TtbState.open,
    this.packageId,
    this.courseId,
    this.packageTitle,
    this.courseName,
    this.subject,
    this.colorKey,
    this.groupType,
    this.mode,
    this.place,
    this.centerName,
    this.studentName,
    this.students,
  });

  /// 0 = Monday.
  final int day;

  /// Minutes after midnight, and the length.
  final int start, minutes;
  final TtbKind kind;
  final TtbState state;
  final int? packageId, courseId, students;
  final String? packageTitle, courseName, subject, colorKey, groupType, mode, place, centerName, studentName;

  /// Past 24:00 for a class that ends after midnight.
  int get end => start + minutes;
  bool get free => kind == TtbKind.freeSlot;
  bool get paused => state == TtbState.paused;
  bool get draft => state == TtbState.draft;
  bool get individual => groupType == 'individual' || (groupType == null && kind != TtbKind.group);

  /// The words of a block: the package's name without the type its own line says ("Maths - Group" → "Maths").
  String get shortName {
    final title = packageTitle, course = courseName;
    if (title == null) return course ?? subject ?? '';
    if (course != null && title.startsWith('$course - ')) return course;
    return title;
  }

  /// What the block is coloured by.
  String get colorName => subject ?? courseName ?? packageTitle ?? '';

  static TtbItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final day = _int(raw['day']), start = ttbMinutes(raw['start']);
    if (day == null || day < 0 || day > 6 || start == null) return null;
    var minutes = _int(raw['minutes']) ?? 0;
    if (minutes <= 0) {
      final end = ttbMinutes(raw['end']);
      minutes = end == null ? 60 : (end - start + _day) % _day;
      if (minutes == 0) minutes = 60;
    }
    return TtbItem(
      day: day,
      start: start,
      minutes: math.min(minutes, _day),
      kind: switch (raw['kind']) { 'booking' => TtbKind.booking, 'free_slot' => TtbKind.freeSlot, _ => TtbKind.group },
      state: switch (raw['state']) { 'paused' => TtbState.paused, 'draft' => TtbState.draft, _ => TtbState.open },
      packageId: _int(raw['package_id']),
      courseId: _int(raw['course_id']),
      packageTitle: _text(raw['package_title']),
      courseName: _text(raw['course_name']),
      subject: _text(raw['subject']),
      colorKey: _text(raw['color_key']),
      groupType: _text(raw['group_type']),
      mode: _text(raw['mode']),
      place: _text(raw['place']),
      centerName: _text(raw['center_name']),
      studentName: _text(raw['student_name']),
      students: _int(raw['students']),
    );
  }
}

class TeacherTimetable {
  const TeacherTimetable({this.items = const [], this.tz});

  final List<TtbItem> items;
  final String? tz;

  /// Bad rows are skipped, never thrown on.
  factory TeacherTimetable.fromJson(Object? raw) {
    final m = raw is Map ? raw : const {};
    final list = m['items'];
    return TeacherTimetable(
      tz: _text(m['tz']),
      items: [
        for (final x in list is List ? list : const []) ?TtbItem.fromJson(x),
      ],
    );
  }
}

/// The hours the grid draws, `(from, to)` in whole hours as minutes: the classes, with an hour of air on each side when
/// [padded], and never fewer than [kTtbMinHours].
(int, int) ttbAxis(List<TtbItem> items, {bool padded = true}) {
  if (items.isEmpty) return (_emptyFrom, _emptyFrom + kTtbMinHours * 60);
  var from = items.map((i) => i.start).reduce(math.min) ~/ 60 * 60;
  var to = (items.map((i) => i.end).reduce(math.max) + 59) ~/ 60 * 60;
  if (padded) {
    from = math.max(0, from - 60);
    to += 60;
  }
  while (to - from < kTtbMinHours * 60) {
    to += 60;
    if (to - from < kTtbMinHours * 60 && from > 0) from -= 60;
  }
  return (from, to);
}

/// A block's place in its day: [lane] from 0; [more] is the classes a "+N" block stands for (then [item] is the first).
class TtbPlaced {
  const TtbPlaced(this.item, this.lane, {this.more = const []});
  final TtbItem item;
  final int lane;
  final List<TtbItem> more;

  int get start => more.isEmpty ? item.start : more.map((i) => i.start).reduce(math.min);
  int get end => more.isEmpty ? item.end : more.map((i) => i.end).reduce(math.max);
}

/// One day's blocks in lanes, and how many lanes the row needs (at least 1). Classes at the same time stand under each
/// other; where more than [kTtbLanes] meet, the last lane becomes one "+N" block. A real class takes the first lanes,
/// a free time or a draft folds first.
({List<TtbPlaced> blocks, int lanes}) ttbDay(List<TtbItem> items) {
  final sorted = [...items]..sort((a, b) {
      final s = a.start.compareTo(b.start);
      if (s != 0) return s;
      final r = _rank(a).compareTo(_rank(b));
      return r != 0 ? r : b.end.compareTo(a.end);
    });
  final out = <TtbPlaced>[];
  var lanes = 1;
  var i = 0;
  while (i < sorted.length) {
    // the classes that touch each other in time, as one bunch
    var end = sorted[i].end;
    var j = i + 1;
    while (j < sorted.length && sorted[j].start < end) {
      end = math.max(end, sorted[j].end);
      j++;
    }
    final bunch = sorted.sublist(i, j);
    var placed = _lay(bunch);
    if (placed.lanes > kTtbLanes) {
      final byRank = [...bunch]..sort((a, b) => _rank(a).compareTo(_rank(b)));
      final kept = <TtbItem>[], folded = <TtbItem>[];
      for (final x in byRank) {
        if (_lay([...kept, x]..sort((a, b) => a.start.compareTo(b.start))).lanes <= kTtbLanes - 1) {
          kept.add(x);
        } else {
          folded.add(x);
        }
      }
      kept.sort((a, b) => a.start.compareTo(b.start));
      folded.sort((a, b) => a.start.compareTo(b.start));
      final k = _lay(kept);
      placed = (
        blocks: [...k.blocks, TtbPlaced(folded.first, kTtbLanes - 1, more: folded)],
        lanes: kTtbLanes,
      );
    }
    out.addAll(placed.blocks);
    lanes = math.max(lanes, placed.lanes);
    i = j;
  }
  return (blocks: out, lanes: lanes);
}

int _rank(TtbItem i) => i.free ? 3 : (i.draft ? 2 : (i.paused ? 1 : 0));

({List<TtbPlaced> blocks, int lanes}) _lay(List<TtbItem> sorted) {
  final ends = <int>[];
  final blocks = <TtbPlaced>[];
  for (final x in sorted) {
    var lane = ends.indexWhere((e) => e <= x.start);
    if (lane < 0) {
      lane = ends.length;
      ends.add(x.end);
    } else {
      ends[lane] = x.end;
    }
    blocks.add(TtbPlaced(x, lane));
  }
  return (blocks: blocks, lanes: math.max(1, ends.length));
}

/// The kit's colours by family: a new subject takes a family no other subject of the timetable is in, before a second
/// shade of one that is.
const List<List<String>> _families = [
  ['quran', 'arabic'], // green
  ['code', 'physics', 'english'], // blue
  ['math'], // coral
  ['qudurat'], // amber
  ['chem', 'bio'], // turquoise
  ['islamic'], // bronze
];

/// Subject name → kit subject key. A subject the kit knows keeps its colour everywhere in the app; one it does not know
/// takes a colour no other subject of this timetable uses, so two subjects never look the same while colours last.
Map<String, String> ttbSubjectKeys(List<TtbItem> items) {
  final out = <String, String>{};
  final unknown = <String>{};
  for (final i in items) {
    final key = subjectKeyFor(i.subject, colorKey: i.colorKey);
    if (key == 'other') {
      unknown.add(i.colorName);
    } else {
      out[i.colorName] = key;
    }
  }
  final used = out.values.toSet();
  final fresh = [for (final f in _families) if (!f.any(used.contains)) f];
  final free = [
    for (final f in fresh) f.first,
    for (final f in fresh) ...f.skip(1),
    for (final f in _families) if (f.any(used.contains)) ...f.where((k) => !used.contains(k)),
  ];
  final names = unknown.where((n) => !out.containsKey(n)).toList()..sort();
  for (final (i, n) in names.indexed) {
    out[n] = i < free.length ? free[i] : 'other';
  }
  return out;
}
