// lib/features/home/teacher/teacher_home_extra.dart — the teacher block of GET /api/v1/me/home (Track B.5).
//
// Pure: parsed from the payload, no widgets, no network. GET /teacher/dashboard stays the main aggregate;
// this call adds what it lacks — the earnings figures, the pending counters (used when the dashboard carries
// none), the inbox preview and counts, the unread notifications count — and an optional enrollment series when a server
// sends one (`enrollments_series`: numbers, oldest first; absent today → no bars are drawn), and last month's
// earnings when a server sends `earnings.last_month` (absent today → the earnings figure draws no trend).
// `shelf` (teacher home v2): my courses / study subjects and my store books for the home's bookcase; absent on an
// older server or with `teacher_home.library` off → the home keeps its course tiles.
// `today[]` / `upcoming[]` (round 2): the day's appointments (the hero's "Today's appointments" card) and the next
// ones after today (the "Coming up" card); `today` is null on a server that sends neither it nor `teaching_today`.
// An older server answers a bare 404 / 405: [teacherHomeExtraMissing] tells it apart, the tiles then stay hidden.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/home/me_home.dart' show MeLiveRoom, MeOnboardingItem, meHomeEvents;
import 'package:flutter_education_app/features/calendar/calendar_models.dart' show CalEvent;
import 'package:flutter_education_app/features/home/teacher/todo/teacher_todo_models.dart' show TodoList;

class TeacherHomeExtra {
  const TeacherHomeExtra({
    this.pending = const {},
    this.teachingCourses,
    this.earningsMonth,
    this.pendingPayout,
    this.earningsLastMonth,
    this.inboxPreview = const [],
    this.inboxCounts = const {},
    this.notificationsUnread,
    this.enrollmentSeries = const [],
    this.liveNow = const [],
    this.liveNowKnown = false,
    this.todo,
    this.onboarding = const [],
    this.transfers,
    this.review,
    this.shelf,
    this.today,
    this.upcoming = const [],
  });

  /// `today[]`: today's sessions, timetable slots, exams and meetings (UTC, by start); null on an older server (the
  /// hero then counts the weekly schedule). `teaching_today[]` joins it, so a session I teach is never missed.
  final List<CalEvent>? today;

  /// `upcoming[]`: the events after today, by start; empty on an older server.
  final List<CalEvent> upcoming;

  /// `shelf`: the bookcase's courses and books; null on an older server or switched off.
  final TeacherShelf? shelf;

  /// `pending_transfers`: the bank-transfer receipts waiting for the teacher; null on an older server.
  final TeacherPendingTransfers? transfers;

  /// `profile_review`: the teacher's own profile while the team reviews it (or refused it); null once approved.
  final TeacherProfileReview? review;

  /// `todo` (D-303): the automatic to-do list's top items + counts + states; null on an older server or when the
  /// super admin switched it off (teacher_home.todo) → the home draws the "Needs you" pills as before.
  final TodoList? todo;

  /// attendance_missing · materials_missing · grading · enrollment_requests.
  final Map<String, int> pending;
  final int? teachingCourses;

  /// Null when the server sent no `earnings` block (the hero then shows three figures, not four).
  final double? earningsMonth;
  final double? pendingPayout;

  /// Last month's earnings (`earnings.last_month`, optional): the hero's "+18 % on last month"; null = no trend.
  final double? earningsLastMonth;

  /// The unified inbox's most urgent items (raw rows of GET /me/inbox, ≤ 5) — InboxItem(raw) draws them.
  final List<Map<String, dynamic>> inboxPreview;

  /// `inbox_counts`: todo · news · offers · done · overdue · due_soon · mandatory (the home's inbox entry); empty
  /// on a server that sends none (the entry then counts the preview rows).
  final Map<String, int> inboxCounts;
  final int? notificationsUnread;

  /// Enrollments per day, oldest first; empty unless the server sends `enrollments_series`.
  final List<double> enrollmentSeries;

  /// `live_now[]`: meetings I'm invited to that are live right now (the home's "Live now" banner); my own course
  /// sessions are never in it (they have their own "Enter room" cards). [liveNowKnown] false on an older server.
  final List<MeLiveRoom> liveNow;
  final bool liveNowKnown;

  /// My open admission cases (D-1210): `onboarding[]` of the same payload.
  final List<MeOnboardingItem> onboarding;

  bool get hasEarnings => earningsMonth != null;

  /// The same block with [liveNow] replaced (a live event dropped / added a room before the reload answered).
  TeacherHomeExtra withLiveNow(List<MeLiveRoom> rooms) => TeacherHomeExtra(
        pending: pending,
        teachingCourses: teachingCourses,
        earningsMonth: earningsMonth,
        pendingPayout: pendingPayout,
        earningsLastMonth: earningsLastMonth,
        inboxPreview: inboxPreview,
        inboxCounts: inboxCounts,
        notificationsUnread: notificationsUnread,
        enrollmentSeries: enrollmentSeries,
        liveNow: rooms,
        liveNowKnown: liveNowKnown,
        todo: todo,
        onboarding: onboarding,
        transfers: transfers,
        review: review,
        shelf: shelf,
        today: today,
        upcoming: upcoming,
      );

  factory TeacherHomeExtra.fromJson(Map<String, dynamic> j) {
    final earnings = j['earnings'];
    double? money(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
    return TeacherHomeExtra(
      pending: {
        if (j['pending'] is Map)
          for (final e in (j['pending'] as Map).entries) '${e.key}': (e.value as num?)?.toInt() ?? 0,
      },
      teachingCourses: (j['teaching_courses'] as num?)?.toInt(),
      earningsMonth: earnings is Map ? money(earnings['month']) : null,
      pendingPayout: earnings is Map ? money(earnings['pending_payout']) : null,
      earningsLastMonth: earnings is Map ? money(earnings['last_month']) : null,
      inboxPreview: [
        if (j['inbox_preview'] is List)
          for (final x in j['inbox_preview'] as List)
            if (x is Map) Map<String, dynamic>.from(x),
      ],
      inboxCounts: {
        if (j['inbox_counts'] is Map)
          for (final e in (j['inbox_counts'] as Map).entries)
            if (e.value is num) '${e.key}': (e.value as num).toInt(),
      },
      notificationsUnread: (j['notifications_unread'] as num?)?.toInt(),
      enrollmentSeries: [
        if (j['enrollments_series'] is List)
          for (final v in j['enrollments_series'] as List)
            if (v is num) v.toDouble(),
      ],
      liveNow: [for (final x in j['live_now'] is List ? j['live_now'] as List : const []) MeLiveRoom.fromJson(x)]
          .whereType<MeLiveRoom>()
          .toList(),
      liveNowKnown: j['live_now'] is List,
      todo: j['todo'] is Map ? TodoList.fromJson(j['todo']) : null,
      onboarding: [for (final x in j['onboarding'] is List ? j['onboarding'] as List : const []) MeOnboardingItem.fromJson(x)].whereType<MeOnboardingItem>().toList(),
      transfers: TeacherPendingTransfers.fromJson(j['pending_transfers']),
      review: TeacherProfileReview.fromJson(j['profile_review']),
      shelf: TeacherShelf.fromJson(j['shelf']),
      today: _today(j),
      upcoming: meHomeEvents(j['upcoming'])..sort((a, b) => a.start.compareTo(b.start)),
    );
  }

  /// `today[]` with the `teaching_today[]` events it lacks (by id), by start; null when neither is a list.
  static List<CalEvent>? _today(Map<String, dynamic> j) {
    if (j['today'] is! List && j['teaching_today'] is! List) return null;
    final out = meHomeEvents(j['today']);
    final seen = {for (final e in out) e.id};
    for (final e in meHomeEvents(j['teaching_today'])) {
      if (seen.add(e.id)) out.add(e);
    }
    return out..sort((a, b) => a.start.compareTo(b.start));
  }
}

/// The bank-transfer receipts waiting for the teacher: how many, their sum (one currency only), the first names.
class TeacherPendingTransfers {
  const TeacherPendingTransfers({required this.count, this.sum, this.currency, this.names = const []});

  final int count;
  final double? sum;
  final String? currency;
  final List<String> names;

  static TeacherPendingTransfers? fromJson(Object? j) {
    if (j is! Map || j['count'] is! num) return null;
    return TeacherPendingTransfers(
      count: (j['count'] as num).toInt(),
      sum: (j['sum'] as num?)?.toDouble(),
      currency: j['currency']?.toString(),
      names: [for (final n in j['names'] is List ? j['names'] as List : const []) if (n is String && n.trim().isNotEmpty) n.trim()],
    );
  }
}

/// The team's review of the teacher's own profile.
class TeacherProfileReview {
  const TeacherProfileReview({required this.rejected, this.progress});

  final bool rejected;

  /// The share of the documents the team reviewed, 0..100; null without documents.
  final int? progress;

  static TeacherProfileReview? fromJson(Object? j) {
    if (j is! Map || (j['status'] != 'pending' && j['status'] != 'rejected')) return null;
    return TeacherProfileReview(rejected: j['status'] == 'rejected', progress: (j['progress'] as num?)?.toInt());
  }
}

/// FastAPI's bare "Not Found" (or a 405): the route is not on this server → hide what it would feed.
bool teacherHomeExtraMissing(ApiException e) =>
    e.statusCode == 405 || (e.statusCode == 404 && ApiException.asMap(e.body)?['detail'] == 'Not Found');

/// The teacher home's bookcase (`shelf` of GET /me/home): my courses and study subjects (published first, then the
/// newest, at most 30) and my own store books (newest first, at most 30; empty with the store off).
class TeacherShelf {
  const TeacherShelf({
    this.courses = const [],
    this.coursesTotal = 0,
    this.books = const [],
    this.booksTotal = 0,
    this.storeEnabled = false,
  });

  final List<TeacherShelfCourse> courses;
  final int coursesTotal;
  final List<TeacherShelfBook> books;
  final int booksTotal;
  final bool storeEnabled;

  bool get isEmpty => courses.isEmpty && books.isEmpty;

  static TeacherShelf? fromJson(Object? j) {
    if (j is! Map) return null;
    int n(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    final courses = [for (final x in j['courses'] is List ? j['courses'] as List : const []) ?TeacherShelfCourse.fromJson(x)];
    final books = [for (final x in j['books'] is List ? j['books'] as List : const []) ?TeacherShelfBook.fromJson(x)];
    return TeacherShelf(
      courses: courses,
      coursesTotal: j['courses_total'] is num ? n(j['courses_total']) : courses.length,
      books: books,
      booksTotal: j['books_total'] is num ? n(j['books_total']) : books.length,
      storeEnabled: j['store_enabled'] == true,
    );
  }
}

/// One course or study subject on the shelf.
class TeacherShelfCourse {
  const TeacherShelfCourse({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.programKind = 'course',
    this.published = true,
    this.students = 0,
    this.subjectId,
    this.imageUrl = '',
    this.type = '',
  });

  final int id;

  /// [type] is `live` / `recorded` when the server says; empty = not told (drawn as a plain course).
  final String nameAr, nameEn, programKind, imageUrl, type;
  final bool published;
  final int students;
  final int? subjectId;

  bool get isSubject => programKind == 'subject';

  static TeacherShelfCourse? fromJson(Object? j) {
    if (j is! Map || j['id'] is! num) return null;
    return TeacherShelfCourse(
      id: (j['id'] as num).toInt(),
      nameAr: '${j['name_ar'] ?? ''}'.trim(),
      nameEn: '${j['name_en'] ?? ''}'.trim(),
      programKind: '${j['program_kind'] ?? 'course'}',
      published: j['is_published'] != false,
      students: (j['students'] as num?)?.toInt() ?? 0,
      subjectId: (j['subject_id'] as num?)?.toInt(),
      imageUrl: '${j['image_url'] ?? ''}',
      type: '${j['type'] ?? ''}',
    );
  }
}

/// One of my store books on the shelf.
class TeacherShelfBook {
  const TeacherShelfBook({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    this.kind = 'book',
    this.status = 'published',
    this.sales = 0,
    this.coverUrl = '',
  });

  final int id;
  final String titleAr, titleEn, kind, status, coverUrl;
  final int sales;

  bool get isPublished => status == 'published';

  static TeacherShelfBook? fromJson(Object? j) {
    if (j is! Map || j['id'] is! num) return null;
    return TeacherShelfBook(
      id: (j['id'] as num).toInt(),
      titleAr: '${j['title_ar'] ?? ''}'.trim(),
      titleEn: '${j['title_en'] ?? ''}'.trim(),
      kind: '${j['kind'] ?? 'book'}',
      status: '${j['status'] ?? 'published'}',
      sales: (j['sales_count'] as num?)?.toInt() ?? 0,
      coverUrl: '${j['cover_url'] ?? ''}',
    );
  }
}
