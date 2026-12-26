/// features/home/student/models.dart  —  Student data models v3.2.0
library;

import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/app_market.dart';
import 'package:flutter_education_app/core/course_access.dart';
import 'package:flutter_education_app/utils/helpers.dart';
import 'package:flutter_education_app/utils/widget/rating_widget.dart';
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/category/model.dart';
import 'package:flutter_education_app/features/home/teacher/teacher_models.dart';
import 'package:flutter_education_app/features/courses/course_scope.dart' show CourseOrg;
import 'package:flutter_education_app/features/courses/course_setup.dart';
import 'package:flutter_education_app/features/courses/entry_exam/entry_exam.dart' show EntryExam;
import 'package:flutter_education_app/core/app_time.dart' show AppTime;
import 'package:flutter_education_app/design/app_names.dart';

export 'package:flutter_education_app/features/courses/discount_info.dart';

enum CourseStatus { all, inProgress, completed, withdrawn }

extension CourseStatusX on CourseStatus {
  /// Server-side value ("in_progress" / "completed"). `all` is UI-only
  /// (used for filter tabs) and never sent to/from the API.
  String? get apiValue => switch (this) {
    CourseStatus.inProgress => 'in_progress',
    CourseStatus.completed => 'completed',
    CourseStatus.all || CourseStatus.withdrawn => null,
  };

  String get labelKey => switch (this) {
    CourseStatus.inProgress => 'course_status_in_progress',
    CourseStatus.completed => 'course_status_completed',
    CourseStatus.all => 'filter_all',
    CourseStatus.withdrawn => 'md_p7_left',
  };

  String get label => labelKey.tr;

  static CourseStatus fromApiValue(String? v) => switch (v) {
    'completed' => CourseStatus.completed,
    _ => CourseStatus.inProgress,
  };
}

/// Currencies a teacher can price a course in. Shown as a translated,
/// highlighted horizontal chip list in the course form, and used to label
/// the price everywhere (teacher + student sides).
enum AppCurrency { sar, egp, usd }

extension AppCurrencyX on AppCurrency {
  /// Raw code sent to / received from the API.
  String get code => switch (this) {
    AppCurrency.sar => 'SAR',
    AppCurrency.egp => 'EGP',
    AppCurrency.usd => 'USD',
  };

  /// Short symbol appended to prices (e.g. "150 ر.س", "150 ج.م", "$150").
  String get symbol => switch (this) {
    AppCurrency.sar => 'ر.س',
    AppCurrency.egp => 'ج.م',
    AppCurrency.usd => '\$',
  };

  /// Translation key for the full currency name shown in the selector chip.
  /// Add these keys to your ar.json / en.json:
  ///   currency_sar: "ريال سعودي" / "Saudi Riyal"
  ///   currency_egp: "جنيه مصري" / "Egyptian Pound"
  ///   currency_usd: "دولار أمريكي" / "US Dollar"
  String get labelKey => switch (this) {
    AppCurrency.sar => 'currency_sar',
    AppCurrency.egp => 'currency_egp',
    AppCurrency.usd => 'currency_usd',
  };

  String get label => labelKey.tr;

  /// Formats a price with this currency's symbol, e.g. "150 ج.م" or "free".
  String format(double price) => price == 0
      ? 'free'.tr
      : '${price.toStringAsFixed(price.truncateToDouble() == price ? 0 : 2)} $symbol';

  /// The currency a new price starts in: the platform market's (the server's `default_country`).
  static AppCurrency get market => AppCurrency.values.firstWhere(
        (c) => c.code == AppMarket.currencyCode,
    orElse: () => AppCurrency.sar,
  );

  /// A row that came without a currency (or with one the app does not know) reads in the market's.
  static AppCurrency fromCode(String? code) {
    final wanted = (code ?? '').trim().toUpperCase();
    return AppCurrency.values.firstWhere((c) => c.code == wanted, orElse: () => market);
  }
}

enum CourseDetailTab { lessons, about, live, exam,analytics }

class SessionModel {
  final int id,
      courseId,
      durationMinutes,
      order,
      totalMaterial,
      completeMaterial;
  final String name, type;
  final String track; // lecture · section
  final String? description, recordingStatus;
  final DateTime? scheduledAt;
  final DateTime createdAt;
  String? recordingUrl;
  bool isCompleted;

  /// Whether finishing this session is enough to open the next one (`unlocks_next`): its videos watched (a pdf / link
  /// beside them does not hold the next lesson back) and its exam passed. An older server sends only `completeness`.
  final bool unlocksNext;
  final bool isLiveActive;
  final int progress;
  final RatingSummary? rateSummary;

  /// Live sessions: the teacher's per-session recording switch (`record_enabled`).
  final bool recordEnabled;

  /// The session's video image (`thumbnail_url`, D-1960): its recording's, else its first video's.
  final String? thumbnailUrl;

  SessionModel({
    this.track = 'lecture',
    this.recordEnabled = false,
    this.thumbnailUrl,
    required this.id,
    required this.courseId,
    required this.name,
    required this.type,
    required this.durationMinutes,
    required this.order,
    this.description,
    this.scheduledAt,
    this.recordingUrl,
    this.recordingStatus,
    this.isCompleted = false,
    bool? unlocksNext,
    required this.createdAt,
    required this.isLiveActive,
    required this.totalMaterial,
    required this.completeMaterial,
    required this.progress,
    this.rateSummary,
  }) : unlocksNext = unlocksNext ?? isCompleted;

  bool get isLive => type == 'live';

  bool get hasRecording =>
      recordingStatus == 'uploaded' && recordingUrl != null;

  String get scheduledLabel {
    if (scheduledAt == null) return '';
    try {
      final dt = scheduledAt ?? AppTime.now();
      return '${dt.day}/${dt.month}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return scheduledAt!.timeZoneName;
    }
  }

  factory SessionModel.fromJson(Map<String, dynamic> j) => SessionModel(
    id: j['id'] as int? ?? -1,
    courseId: j['course_id'] as int? ?? 0,
    name: sessionTitleOf(j),
    description: j['description'] as String? ?? '',
    type: j['type'] as String? ?? 'pre-recorded',
    track: j['track'] as String? ?? 'lecture',
    durationMinutes: j['duration_minutes'] as int? ?? 0,
    order: j['order'] as int? ?? 0,
    isLiveActive: j['is_live_active'] as bool? ?? false,
    recordEnabled: j['record_enabled'] == true, // D-1503: off unless the host set it
    thumbnailUrl: _thumbOf(j),
    rateSummary: j.containsKey('rate') && j['rate'] != null
        ? RatingSummary.fromJson(j['rate'] as Map<String, dynamic>)
        : null,
    scheduledAt: sessionInstantUtc(j['scheduled_at']),
    createdAt: j['created_at'] != null
        ? (j['created_at'] as String).toLocalSaTime
        : AppTime.now().toLocal(),
    recordingUrl: j['recording_url'] as String? ?? '',
    recordingStatus: j['recording_status'] as String? ?? '',
    totalMaterial: j['total_materials'] as int? ?? 0,
    completeMaterial: j['complete_materials'] as int? ?? 0,
    progress: ((j['progress'] as double?) ?? 0.0).toInt(),
    isCompleted: j['completeness'] as bool,
    unlocksNext: j['unlocks_next'] as bool?,
  );

  TeacherSessionItem get toTeacher => TeacherSessionItem(
    id: id,
    track: track,
    recordEnabled: recordEnabled,
    thumbnailUrl: thumbnailUrl,
    courseId: courseId,
    name: name,
    type: type,
    rateSummary: rateSummary,
    description: description,
    durationMinutes: durationMinutes,
    order: order,
    scheduledAt: scheduledAt,
    isLiveActive: isLiveActive,
    recordingUrl: recordingUrl,
    recordingStatus: recordingStatus,
    createdAt: createdAt,
    totalMaterial: totalMaterial,
    completeMaterial: completeMaterial,
    progress: progress,
  );

  SessionModel copyWith({bool? isCompleted, String? type}) => SessionModel(
    unlocksNext: isCompleted == true ? true : unlocksNext,
    track: track,
    recordEnabled: recordEnabled,
    thumbnailUrl: thumbnailUrl,
    id: id,
    courseId: courseId,
    name: name,
    type: type ?? this.type,
    durationMinutes: durationMinutes,
    order: order,
    description: description,
    scheduledAt: scheduledAt,
    createdAt: createdAt,
    isLiveActive: isLiveActive,
    recordingUrl: recordingUrl,
    recordingStatus: recordingStatus,
    isCompleted: isCompleted ?? this.isCompleted,
    totalMaterial: totalMaterial,
    completeMaterial: completeMaterial,
    progress: progress,
    rateSummary: rateSummary,
  );
}

/// A session's `scheduled_at` as the real UTC instant. The server stores naive UTC
/// ("2026-11-08T06:30:00", no zone), so a string without a zone is read as UTC — the
/// old `toLocalSaTime` read it as device-local and the course page drew 6:30 for 8:30.
/// A session's display title: the server flags its own generated titles with `title_auto` (an unnamed live or quick
/// session, and old rows that follow the old generated patterns), which are shown in the reader's language.
String sessionTitleOf(Map<String, dynamic> j) =>
    j['title_auto'] == true ? (AppConfig.lang == 'ar' ? 'حصة مباشرة' : 'Live session') : j['name'] as String? ?? '';

String? _thumbOf(Map<String, dynamic> j) {
  final v = j['thumbnail_url'];
  return v is String && v.isNotEmpty ? v : null;
}

DateTime? sessionInstantUtc(dynamic v) {
  final s = '${v ?? ''}'.trim();
  if (s.isEmpty || s == 'null') return null;
  final hasZone = s.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(s);
  return DateTime.tryParse(hasZone || s.length <= 10 ? s : '${s}Z')?.toUtc();
}

// ── TeacherSessionItem ────────────────────────────────────────────────────────
class TeacherSessionItem {
  final int id,
      courseId,
      durationMinutes,
      order,
      totalMaterial,
      completeMaterial;
  final String name;
  final String? description, type, roomUrl, recordingUrl, recordingStatus;
  final String track; // lecture · section
  final bool isLiveActive;
  final DateTime? scheduledAt;
  final DateTime createdAt;
  final int progress;
  final RatingSummary? rateSummary;

  /// Live sessions: record this session? (`record_enabled`, default off, D-1503).
  final bool recordEnabled;

  /// D-1110: this session takes attendance (`attendance_enabled`, default on).
  final bool attendanceEnabled;

  /// The session's video image (`thumbnail_url`, D-1960).
  final String? thumbnailUrl;

  const TeacherSessionItem({
    required this.id,
    this.thumbnailUrl,
    this.track = 'lecture',
    this.recordEnabled = false,
    this.attendanceEnabled = true,
    required this.courseId,
    required this.name,
    required this.durationMinutes,
    required this.order,
    this.description,
    this.type,
    required this.scheduledAt,
    required this.isLiveActive,
    this.roomUrl,
    this.recordingUrl,
    this.recordingStatus,
    required this.createdAt,
    required this.totalMaterial,
    required this.completeMaterial,
    required this.progress,
    this.rateSummary,
  });

  bool get isLive => type == 'live';

  bool get hasRecording =>
      recordingStatus == 'uploaded' && recordingUrl != null;

  String? get scheduledLabel {
    try {
      if (scheduledAt == null) return null;
      final dt = scheduledAt!.toLocal();
      return '${dt.day}/${dt.month}  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return scheduledAt!.toIso8601String();
    }
  }

  factory TeacherSessionItem.fromJson(Map<String, dynamic> j) {
    return TeacherSessionItem(
      id: j['id'] as int,
      courseId: j['course_id'] as int? ?? 0,
      name: sessionTitleOf(j),
      description: j['description'] as String?,
      type: j['type'] as String?,
      track: j['track'] as String? ?? 'lecture',
      scheduledAt: sessionInstantUtc(j['scheduled_at']),
      createdAt: j['created_at'] != null
          ? (j['created_at'] as String).toLocalSaTime
          : AppTime.now().toLocal(),
      durationMinutes: j['duration_minutes'] as int? ?? 0,
      order: j['order'] as int? ?? 0,
      isLiveActive: j['is_live_active'] as bool? ?? false,
      recordEnabled: j['record_enabled'] == true, // D-1503: off unless the host set it
      attendanceEnabled: j['attendance_enabled'] != false,
      thumbnailUrl: _thumbOf(j),
      roomUrl: j['room_url'] as String?,
      recordingUrl: j['recording_url'] as String?,
      recordingStatus: j['recording_status'] as String?,
      totalMaterial: j['total_materials'] as int? ?? 0,
      completeMaterial: j['complete_materials'] as int? ?? 0,
      progress: j.containsKey('progress')
          ? double.parse((j['progress'].toString()) as String? ?? '0.0').toInt()
          : 0,
      rateSummary: j.containsKey('rate') && j['rate'] != null
          ? RatingSummary.fromJson(j['rate'] as Map<String, dynamic>)
          : null,
    );
  }

  TeacherSessionItem copyWith({
    String? name,
    String? description,
    DateTime? scheduledAt,
    DateTime? createdAt,
    int? durationMinutes,
    int? order,
    bool? isLiveActive,
    String? roomUrl,
    String? recordingUrl,
    String? recordingStatus,
    int? totalMaterial,
    int? completeMaterial,
    bool? recordEnabled,
    bool? attendanceEnabled,
  }) => TeacherSessionItem(
      track: track,
    thumbnailUrl: thumbnailUrl,
    recordEnabled: recordEnabled ?? this.recordEnabled,
    attendanceEnabled: attendanceEnabled ?? this.attendanceEnabled,
    id: id,
    courseId: courseId,
    name: name ?? this.name,
    description: description ?? this.description,
    type: type,
    rateSummary: rateSummary,
    scheduledAt: scheduledAt ?? this.scheduledAt,
    durationMinutes: durationMinutes ?? this.durationMinutes,
    order: order ?? this.order,
    isLiveActive: isLiveActive ?? this.isLiveActive,
    roomUrl: roomUrl ?? this.roomUrl,
    recordingUrl: recordingUrl ?? this.recordingUrl,
    recordingStatus: recordingStatus ?? this.recordingStatus,
    createdAt: createdAt ?? this.createdAt,
    totalMaterial: totalMaterial ?? this.totalMaterial,
    completeMaterial: completeMaterial ?? this.completeMaterial,
    progress: progress,
  );
}

class TeacherProfileData {
  final int id;
  final String name;
  final String gmail;
  final String? phone;
  final String role;
  final String? country;
  final String? imageUrl;
  final bool isVerified;
  final bool isActive;
  final int loginTimes;
  final String registrationStep;
  final DateTime createdAt;
  final TeacherProfileDetail? teacherProfile;

  /// The confirmed @username (the server hides an auto-filled one): their one profile page `/@name` (D-853).
  final String? username;

  const TeacherProfileData({
    required this.id,
    required this.name,
    required this.gmail,
    this.phone,
    required this.role,
    this.country,
    this.imageUrl,
    required this.isVerified,
    required this.isActive,
    required this.loginTimes,
    required this.registrationStep,
    required this.createdAt,
    this.teacherProfile,
    this.username,
  });

  /// A course's / the doctors list's `teacher` block. The server blanks a teacher's contact fields there (`gmail`
  /// "", `phone` null) and may drop them and the account fields later, so none of them is required.
  factory TeacherProfileData.fromJson(Map<String, dynamic> j) =>
      TeacherProfileData(
        id: j['id'] as int,
        name: j['name'] as String,
        gmail: j['gmail'] as String? ?? '',
        phone: j['phone'] as String?,
        role: j['role'] as String? ?? 'teacher',
        country: j['country'] as String?,
        imageUrl: j['image_url'] as String?,
        isVerified: j['is_verified'] as bool? ?? false,
        isActive: j['is_active'] as bool? ?? true,
        loginTimes: (j['login_times'] as num?)?.toInt() ?? 0,
        registrationStep: j['registration_step'] as String? ?? '',
        createdAt: (j['created_at'] as String).toLocalSaTime,
        username: j['username'] is String && (j['username'] as String).trim().isNotEmpty ? (j['username'] as String).trim() : null,
        teacherProfile: j['teacher_profile'] != null
            ? TeacherProfileDetail.fromJson(
          j['teacher_profile'] as Map<String, dynamic>,
        )
            : null,
      );

  /// Two letters of the name without a title ("Dr. Omar Hassan" → "OH", not "DO" — M22).
  String get initials {
    final parts = name.withoutTitle.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (parts.length >= 2) return '${parts[0].characters.first}${parts[1].characters.first}'.toUpperCase();
    return parts.isNotEmpty ? parts[0].characters.first.toUpperCase() : '?';
  }
}

class TeacherProfileDetail {
  final int id;
  final int userId;
  final int experienceYears;
  final CategoryModel? specialization;
  final String teachingType;
  final String paymentType;
  final String? about;
  final DateTime createdAt;

  const TeacherProfileDetail({
    required this.id,
    required this.userId,
    required this.experienceYears,
    this.specialization,
    required this.teachingType,
    required this.paymentType,
    this.about,
    required this.createdAt,
  });

  factory TeacherProfileDetail.fromJson(Map<String, dynamic> j) =>
      TeacherProfileDetail(
        id: j['id'] as int,
        userId: j['user_id'] as int,
        experienceYears: j['experience_years'] as int,
        specialization: CategoryModel.fromJson(
          j['specialization'] as Map<String, dynamic>? ?? {},
        ),
        teachingType: j['teaching_type'] as String,
        paymentType: j['payment_type'] as String,
        about: j['about'] as String?,
        createdAt: (j['created_at'] as String).toLocalSaTime,
      );
}

/// Lightweight course card used for "next course", "recommended courses",
/// and "similar courses" — everything a small preview card needs, without
/// pulling in the full CourseModel (schedules/certificates/etc).
class CourseSummary with DiscountInfo {
  final int id;
  final String name;
  final String imageUrl;
  @override
  final double price;
  @override
  final double finalPrice;
  final AppCurrency currency;
  final double averageRating;
  @override
  final DateTime? discountEndsAt;
  @override
  final bool? discountActive;
  @override
  final double? discountPercentage;

  /// Sold only through its packages ([finalPrice] = its cheapest open one); its booking switch.
  final bool sellsByPackage, bookingClosed;

  const CourseSummary({
    required this.id,
    required this.name,
    this.imageUrl = '',
    this.price = 0,
    this.currency = AppCurrency.sar,
    this.averageRating = 0,
    required this.finalPrice,
    this.discountEndsAt,
    this.discountActive,
    this.discountPercentage,
    this.sellsByPackage = false,
    this.bookingClosed = false,
  });

  factory CourseSummary.fromJson(Map<String, dynamic> j) => CourseSummary(
    id: j['id'] as int,
    name: j['name'] as String? ?? '',
    imageUrl: j['image_url'] as String? ?? '',
    price: (j['fees'] as num?)?.toDouble() ?? 0,
    currency: AppCurrencyX.fromCode(j['currency'] as String?),
    averageRating: (j['average_rating'] as num?)?.toDouble() ?? 0,
    discountEndsAt: j['discount_ends_at'] != null
        ? DateTime.tryParse(j['discount_ends_at'] as String)
        : null,
    discountActive: j['discount_active'] as bool? ?? false,
    discountPercentage: (j['discount_percentage'] as num?)?.toDouble() ?? 0.0,
    finalPrice: (j['final_price'] as num?)?.toDouble() ?? 0.0,
    sellsByPackage: j['sells_by_package'] == true,
    bookingClosed: j['booking_closed'] == true,
  );
}

class CourseModel with DiscountInfo {
  final bool isPrivate;                                   // field
  /// The teacher's switch (D-2311): the price rides on the home card and the page's cover as a round seal.
  final bool showPriceHome;
  final bool allowResubscribe;                           // admin switch: repeat purchase allowed
  final String id, imageUrl, type;
  final CategoryModel? category;
  @override
  final double price;
  final double totalHours;
  final AppCurrency currency;
  final CourseStatus status;
  /// Null for a learner (D-1950: a student never sees how many are enrolled), and then the stat is not drawn.
  final int? studentsCount;
  final int sessionsCount;
  final bool isPublished;
  bool isEnrolled;

  /// The server's access verdict for this student (D-210); null on an older server or for a guest.
  final CourseAccess? access;

  /// The student's plan ran out (`access_expired`, or `access.reason == expired`).
  final bool accessExpired;
  bool isFavorite;
  bool isSubscribed;
  @override
  final DateTime? discountEndsAt;
  @override
  final bool? discountActive;
  @override
  final double? discountPercentage;

  // Progress fields — populated by the API for enrolled students.
  // Progress is based on materials only (0.0–100.0).
  int progress;
  int materialsTotal;
  final double expectedHours;
  @override
  final double? finalPrice;
  int materialsCompleted;
  final List<CourseSchedule> schedules;
  final List<CourseCertificate> certificates;
  final List<CourseTool> tools;
  final List<CoursePrerequisite> prerequisites;
  final TeacherProfileData? teacher;
  final RatingSummary? rateSummary;
  final List<CourseSummary> nextCourses;
  final List<CourseSummary> recommendedCourses;
  final List<CourseSummary> similarCourses;
  final List<CourseSummary> recentCompletedCourses;
  final int? discountDays;
  final String? titleAr, titleEn, descriptionAr, descriptionEn;

  /// The organization the course belongs to; null = a personal course (or an older server).
  final CourseOrg? org;

  /// Who the course is for and where it is held (D-1314).
  final CourseSetup setup;

  /// The course's entry exam (A7): null = none, or an older server.
  final EntryExam? entryExam;

  /// What the price pays for: month · term · year; null = free, or an older server.
  final String? billingPeriod;

  /// A class of the course is on today (course lists only).
  final bool liveToday;

  /// Courses → packages: a course sold only through its packages; its booking switch; open | closed | unavailable.
  final bool sellsByPackage, bookingClosed;
  final String bookingState;

  /// My own open booking of one of its packages: to_pay | requested | waitlisted; null = none (course lists only, D-3125).
  final String? myBooking;

  CourseModel({
    this.myBooking,
    this.sellsByPackage = false,
    this.bookingClosed = false,
    this.bookingState = 'open',
    this.billingPeriod,
    this.liveToday = false,
    this.org,
    this.setup = const CourseSetup(),
    this.entryExam,
    this.isPrivate = false,                                 // constructor
    this.showPriceHome = false,
    this.allowResubscribe = true,
    required this.id,
    required this.imageUrl,
    required this.price,
    required this.type,
    this.currency = AppCurrency.sar,
    this.status = CourseStatus.inProgress,
    this.category,
    this.studentsCount,
    this.sessionsCount = 0,
    this.totalHours = 0.0,
    this.isFavorite = false,
    this.isSubscribed = false,
    this.progress = 0,
    this.materialsTotal = 0,
    this.materialsCompleted = 0,
    this.schedules = const [],
    this.certificates = const [],
    this.tools = const [],
    this.prerequisites = const [],
    required this.isEnrolled,
    this.access,
    this.accessExpired = false,
    this.teacher,
    required this.isPublished,
    required this.expectedHours,
    this.rateSummary,
    this.nextCourses = const [],
    this.recommendedCourses = const [],
    this.similarCourses = const [],
    this.recentCompletedCourses = const [],
    this.finalPrice,
    this.discountEndsAt,
    this.discountActive,
    this.discountPercentage, this.discountDays, this.titleAr, this.titleEn, this.descriptionAr, this.descriptionEn,
  });

  int get hoursCount => totalHours.round();

  factory CourseModel.fromCategoryModel(CategoryCourseModel cat) => CourseModel(
    id: cat.id,
    category: CategoryModel(
      id: cat.id,
      nameEn: cat.title,
      nameAr: cat.title,
      imageUrl: cat.imageUrl,
      description: '',
    ),
    imageUrl: cat.imageUrl,
    price: cat.price,
    type: 'recorded',
    currency: AppCurrency.sar,
    status: CourseStatus.inProgress,
    certificates: [],
    tools: [],
    schedules: [],
    prerequisites: [],
    isEnrolled: false,
    teacher: null,
    isPublished: true,
    expectedHours: 0,
    finalPrice: cat.finalPrice,
    discountEndsAt: cat.discountEndsAt,
    discountActive: cat.discountActive,
    discountPercentage: cat.discountPercentage,
    // the card reads the title from these (a payload the full parser refused still shows its name)
    titleAr: cat.title,
    titleEn: cat.title,
  );

  factory CourseModel.fromJson(Map<String, dynamic> j) => CourseModel(
    id: j['id'].toString(),
    imageUrl: j['image_url'] as String? ?? '',
    isPrivate: j['is_private'] as bool? ?? false,
    showPriceHome: j['show_price_home'] as bool? ?? false,
    allowResubscribe: j['allow_resubscribe'] as bool? ?? true,
    category: j['category'] != null
        ? CategoryModel.fromJson(j['category'] as Map<String, dynamic>)
        : null,
    price: (j['fees'] as num?)?.toDouble() ?? 0.0,
    currency: AppCurrencyX.fromCode(j['currency'] as String?),
    status: CourseStatusX.fromApiValue(j['status'] as String?),
    studentsCount:
    ((j['students_count'] ?? j['enrollment_count']) as num?)?.toInt(),
    sessionsCount: j['sessions_count'] as int? ?? 0,
    totalHours: (j['total_hours'] as num?)?.toDouble() ?? 0.0,
    expectedHours: (j['expected_hours'] as num?)?.toDouble() ?? 0.0,
    teacher: j['teacher'] != null
        ? TeacherProfileData.fromJson(j['teacher'] as Map<String, dynamic>)
        : null,
    type: j['type'] as String? ?? 'recorded',
    isSubscribed: j['is_subscribed'] as bool? ?? false,
    isFavorite: j['is_favorite'] as bool? ?? false,
    progress: ((j['progress'] as num?)?.toDouble() ?? 0.0).round(), // round like /me/home and analytics (M3)
    materialsTotal: j['materials_total'] as int? ?? 0,
    materialsCompleted: j['materials_completed'] as int? ?? 0,
    schedules: (j['schedules'] as List? ?? [])
        .map((e) => CourseSchedule.fromJson(e as Map<String, dynamic>))
        .toList(),
    certificates: (j['certificates'] as List? ?? [])
        .map((e) => CourseCertificate.fromJson(e as Map<String, dynamic>))
        .toList(),
    tools: (j['tools'] as List? ?? [])
        .map((e) => CourseTool.fromJson(e as Map<String, dynamic>))
        .toList(),
    prerequisites: (j['prerequisites'] as List? ?? [])
        .map((e) => CoursePrerequisite.fromJson(e as Map<String, dynamic>))
        .toList(),
    sellsByPackage: j['sells_by_package'] == true,
    myBooking: j['my_booking'] as String?,
    bookingClosed: j['booking_closed'] == true,
    bookingState: (j['booking_state'] as String?) ?? (j['booking_closed'] == true ? 'closed' : 'open'),
    isEnrolled: j['is_enrolled'],
    access: CourseAccess.tryParse(j['access']),
    accessExpired: j['access_expired'] == true || (j['access'] is Map && (j['access'] as Map)['reason'] == 'expired'),
    isPublished: j['is_published'],
    rateSummary: j.containsKey('rate') && j['rate'] != null
        ? RatingSummary.fromJson(j['rate'] as Map<String, dynamic>)
        : null,
    nextCourses: (j['next_courses'] as List? ?? [])
        .map((e) => CourseSummary.fromJson(e as Map<String, dynamic>))
        .toList(),
    recommendedCourses: (j['recommended_courses'] as List? ?? [])
        .map((e) => CourseSummary.fromJson(e as Map<String, dynamic>))
        .toList(),
    similarCourses: (j['similar_courses'] as List? ?? [])
        .map((e) => CourseSummary.fromJson(e as Map<String, dynamic>))
        .toList(),
    recentCompletedCourses: (j['recent_completed_courses'] as List? ?? [])
        .map((e) => CourseSummary.fromJson(e as Map<String, dynamic>))
        .toList(),
    discountEndsAt: j['discount_ends_at'] != null
        ? DateTime.tryParse(j['discount_ends_at'] as String)
        : null,
    discountActive: j['discount_active'] as bool? ?? false,
    discountPercentage: (j['discount_percentage'] as num?)?.toDouble() ?? 0.0,
    finalPrice: (j['final_price'] as num?)?.toDouble() ?? 0.0,
    discountDays: (j['discount_days'] as num?)?.toInt(),
    titleAr: j['name_ar'] as String?,
    titleEn: j['name_en'] as String?,
    descriptionAr: j['description_ar'] as String?,
    descriptionEn: j['description_en'] as String?,
    org: CourseOrg.fromJson(j['org']),
    setup: CourseSetup.fromJson(j),
    billingPeriod: j['billing_period'] as String?,
    liveToday: j['is_live_today'] == true,
    entryExam: EntryExam.tryParse(j['entry_exam']),
  );

  /// Builds a minimal-but-valid CourseModel from a lightweight summary card
  /// (next/recommended/similar course), so tapping one can navigate straight
  /// into CourseDetailScreen — which then hydrates the rest via `refresh()`,
  /// the same sparse-then-hydrate pattern as `fromCategoryModel`.
  factory CourseModel.fromSummary(CourseSummary s) => CourseModel(
    id: s.id.toString(),
    imageUrl: s.imageUrl,
    price: s.price,
    currency: s.currency,
    type: 'recorded',
    isEnrolled: false,
    isPublished: true,
    expectedHours: 0,
    finalPrice: s.finalPrice,
    discountEndsAt: s.discountEndsAt,
    discountActive: s.discountActive,
    discountPercentage: s.discountPercentage,
  );

  TeacherCourse get toTeacherModel => TeacherCourse(
    org: org,
    setup: setup,
    titleAr: titleAr,
    titleEn: titleEn,
    descriptionAr: descriptionAr,
    descriptionEn: descriptionEn,
    id: int.parse(id),
    rateSummary: rateSummary,
    progress: progress,
    imageUrl: imageUrl,
    totalHours: totalHours,
    category: category,
    certificates: certificates,
    schedules: schedules,
    prerequisites: prerequisites,
    studentsCount: studentsCount ?? 0,
    sessionsCount: sessionsCount,
    tools: tools,
    isPublished: true,
    price: price,
    currency: currency,
    status: status,
    type: type,
    nextCourses: nextCourses,
    recommendedCourseIds: recommendedCourses.map((e) => e.id).toList(),
    similarCourses: similarCourses,
    expectedHours: expectedHours,
  );

  CourseModel copyWith({
    bool? isFavorite,
    int? progress,
    int? materialsTotal,
    int? materialsCompleted,
    List<SessionModel>? sessions,
    CategoryModel? category,
    int? studentsCount,
  }) => CourseModel(
    id: id,
    imageUrl: imageUrl,
    price: price,
    type: type,
    currency: currency,
    status: status,
    category: category ?? this.category,
    rateSummary: rateSummary,
    studentsCount: studentsCount ?? this.studentsCount,
    sessionsCount: sessionsCount,
    totalHours: totalHours,
    teacher: teacher,
    isFavorite: isFavorite ?? this.isFavorite,
    progress: progress ?? this.progress,
    materialsTotal: materialsTotal ?? this.materialsTotal,
    materialsCompleted: materialsCompleted ?? this.materialsCompleted,
    schedules: schedules,
    certificates: certificates,
    tools: tools,
    prerequisites: prerequisites,
    isEnrolled: isEnrolled,
    access: access,
    accessExpired: accessExpired,
    isPublished: isPublished,
    nextCourses: nextCourses,
    recommendedCourses: recommendedCourses,
    similarCourses: similarCourses,
    recentCompletedCourses: recentCompletedCourses,
    expectedHours: expectedHours,
    finalPrice: finalPrice,
    discountEndsAt: discountEndsAt,
    discountActive: discountActive,
    discountPercentage: discountPercentage,
    discountDays: discountDays,
    org: org,
    setup: setup,
    entryExam: entryExam,
    sellsByPackage: sellsByPackage,
    myBooking: myBooking,
    bookingClosed: bookingClosed,
    bookingState: bookingState,
  );
}

class AttendanceRecord {
  final int sessionId;
  final bool isCheckedIn;
  final String? checkInAt, checkOutAt;

  const AttendanceRecord({
    required this.sessionId,
    required this.isCheckedIn,
    this.checkInAt,
    this.checkOutAt,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> j) => AttendanceRecord(
    sessionId: j['session_id'] as int? ?? 0,
    isCheckedIn: j['check_in_date'] != null,
    checkInAt: j['check_in_date'] as String? ?? '',
    checkOutAt: j['check_out_date'] as String? ?? '',
  );
}