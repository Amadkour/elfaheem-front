// lib/features/teachers/teachers_models.dart — Learning Hub v2 teachers and packages (D-1620 .. D-1639): the shapes
// of docs/learning-hub-v2/CONTRACT.md §1 (TeacherProfile) and §2 (Package), the subject list, the wizard checks and
// the one mapping from a package to what its Join button says (packageJoinState).
//
// One flow for every subject (quran, tajweed, fiqh, nahw): the Quran teacher card (lib/features/quran/) reads the
// same table on the server, so this file replaces nothing there; the Quran pages link here.
library;

import 'package:flutter_education_app/core/money_text.dart';
import 'package:flutter_education_app/core/app_market.dart';
import 'dart:typed_data';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart' show PackageSeatRule, packageModeLabel, packagePlaceLabel;
import 'package:flutter_education_app/core/app_digits.dart' show appNumber;
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrencyX, CourseModel;
import 'package:flutter_education_app/features/hubs/packages_hub.dart' show PackageArea, PackageHubInfo, TeacherFromPrice, packageHubBody, packagesPhoneOff, teacherFromPrice;
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatContact, seatRequestsOff;
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart' show TeachCenter;
import 'package:flutter_education_app/features/teachers/offer/package_offer.dart';
import 'anon_reviews.dart';

String _t(String ar, String en) => AppConfig.lang == 'ar' ? ar : en;

// ── closed lists (server enums) ───────────────────────────────────────────────

const List<String> kTeacherSubjects = ['quran', 'tajweed', 'fiqh', 'nahw'];
const List<String> kTeacherGenders = ['male', 'female'];
const List<String> kTeacherDocTypes = ['ijazah', 'certificate', 'id', 'other'];
/// Kept from the Quran card (Corrections v2 C1): how a session is held, and where (a separate list).
const List<String> kTeacherSessionTypes = ['individual', 'group'];
const List<String> kTeacherDeliveryModes = ['online', 'offline'];
const List<String> kPackageLevels = ['all', 'beginner', 'intermediate', 'advanced'];
const List<String> kPackageDeliveries = ['online', 'offline', 'both'];
const List<String> kPackageOverbook = ['none', 'allow', 'waitlist'];
const List<String> kPackageCurrencies = ['SAR', 'USD', 'EGP'];

/// Image or PDF, at most 10 MB (the server sniffs the bytes again).
const List<String> kTeacherDocExtensions = ['pdf', 'png', 'jpg', 'jpeg', 'webp'];
const int kTeacherDocMaxBytes = 10 * 1024 * 1024;

String teacherSubjectLabel(String s) => switch (s) {
      'quran' => _t('القرآن', 'Quran'),
      'tajweed' => _t('التجويد', 'Tajweed'),
      'fiqh' => _t('الفقه', 'Fiqh'),
      'nahw' => _t('النحو', 'Arabic grammar'),
      _ => teacherSpecialtyName(s) ?? s,
    };

String teacherGenderLabel(String? g) => switch (g) {
      'male' => _t('معلم', 'Male teacher'),
      'female' => _t('معلمة', 'Female teacher'),
      _ => _t('غير محدد', 'Not set'),
    };

String teacherDocTypeLabel(String d) => switch (d) {
      'ijazah' => _t('إجازة', 'Ijazah'),
      'certificate' => _t('شهادة', 'Certificate'),
      'id' => _t('إثبات هوية', 'ID document'),
      _ => _t('مستند آخر', 'Other document'),
    };

String teacherStatusLabel(String? s) => switch (s) {
      'approved' => _t('معتمد', 'Approved'),
      'pending' => _t('تحت المراجعة', 'Under review'),
      'rejected' => _t('مرفوض', 'Rejected'),
      'draft' => _t('مسودة', 'Draft'),
      _ => _t('ما بدأ', 'Not started'),
    };

String teacherSessionTypeLabel(String s) => switch (s) {
      'group' => _t('جماعي', 'Group'),
      _ => _t('فردي', 'One to one'),
    };

String packageLevelLabel(String l) => switch (l) {
      'beginner' => _t('مبتدئ', 'Beginner'),
      'intermediate' => _t('متوسط', 'Intermediate'),
      'advanced' => _t('متقدم', 'Advanced'),
      _ => _t('كل المستويات', 'All levels'),
    };

String packageDeliveryLabel(String d) => switch (d) {
      'offline' => _t('حضوري', 'In person'),
      'both' => _t('أونلاين وحضوري', 'Online and in person'),
      _ => _t('أونلاين', 'Online'),
    };

/// What a package says about its subject, in order: a package linked to a course reads its COURSE's subject (none = no
/// subject line at all, never a default), an old one its own subject and level.
List<String> packageSubjectParts(TeacherPackage p, {bool level = true}) => p.isLinked
    ? [if ((p.course?.subject ?? '').isNotEmpty) p.course!.subject]
    : [teacherSubjectLabel(p.subject), if (level) packageLevelLabel(p.level)];

/// How a package is taught: a linked one by its mode (and place when in person), an old one by its delivery.
String packageHowLabel(TeacherPackage p, {bool forStudent = false}) {
  final m = p.mode;
  if (!p.isLinked || m == null) return packageDeliveryLabel(p.delivery);
  return [packageModeLabel(m), if (m == 'in_person' && p.place != null) packagePlaceLabel(p.place!, forStudent: forStudent)].join(' · ');
}

String packageStatusLabel(String s) => switch (s) {
      'published' => _t('منشورة', 'Published'),
      'paused' => _t('موقّفة مؤقتًا', 'Paused'),
      'closed' => _t('مغلقة', 'Closed'),
      _ => _t('مسودة', 'Draft'),
    };

/// One line per overbooking choice (the wizard shows it under the choice).
String packageOverbookLabel(String o) => switch (o) {
      'allow' => _t('اسمح بالزيادة', 'Allow extra seats'),
      'waitlist' => _t('قائمة انتظار', 'Waiting list'),
      _ => _t('بدون زيادة', 'No extra seats'),
    };

String packageOverbookHelp(String o) => switch (o) {
      'allow' => _t('الحجز يستمر بعد ما تكتمل المقاعد، وأنت تقرر كيف تستوعبهم.',
          'Booking stays open after the seats fill; you decide how to fit everyone.'),
      'waitlist' => _t('إذا اكتملت، الطلاب يدخلون قائمة انتظار بدون دفع، وأول واحد ياخذ المقعد إذا طلع أحد.',
          'When full, students join a waiting list without paying; the first moves up when a seat frees.'),
      _ => _t('إذا اكتملت المقاعد يوقف الحجز.', 'Booking stops when the seats are full.'),
    };

// ── parsing helpers ──────────────────────────────────────────────────────────

int _int(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? d;
int? _intOrNull(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');
double _dbl(Object? v, [double d = 0]) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? d;
double? _dblOrNull(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');
String _str(Object? v) => v == null ? '' : '$v';
String? _strOrNull(Object? v) => v == null || '$v'.isEmpty ? null : '$v';
List<String> _strs(Object? v) => [if (v is List) for (final e in v) if (e != null && '$e'.isNotEmpty) '$e'];
Map<String, dynamic> _map(Object? v) => v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};
List<Map<String, dynamic>> _maps(Object? v) => [if (v is List) for (final e in v) if (e is Map) Map<String, dynamic>.from(e)];

/// The server's naive UTC strings ("…Z"-less) read as UTC.
DateTime? teachersParseUtc(Object? v) {
  if (v is! String || v.isEmpty) return null;
  final hasZone = v.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(v);
  return DateTime.tryParse(hasZone ? v : '${v}Z')?.toUtc();
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// "YYYY-MM-DD" → a local calendar day (null when not a date).
DateTime? parseYmd(Object? v) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch('${v ?? ''}');
  if (m == null) return null;
  return DateTime(int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
}

String formatYmd(DateTime d) => _ymd(d);

// ── teacher profile ──────────────────────────────────────────────────────────

class TeacherDoc {
  const TeacherDoc({
    required this.id,
    required this.docType,
    required this.fileName,
    this.status = 'pending',
    this.rejectionReason,
    this.size,
    this.typeId,
    this.specialtyKey,
  });

  factory TeacherDoc.fromJson(Map<String, dynamic> j) => TeacherDoc(
        id: _int(j['id']),
        docType: _str(j['doc_type']).isEmpty ? 'other' : _str(j['doc_type']),
        fileName: _str(j['file_name']),
        status: _str(j['status']).isEmpty ? 'pending' : _str(j['status']),
        rejectionReason: _strOrNull(j['rejection_reason']),
        size: _intOrNull(j['size'] ?? j['file_size']),
        typeId: _intOrNull(j['required_document_type_id']),
        specialtyKey: _strOrNull(j['specialty_key']),
      );

  final int id;
  final String docType, fileName, status;
  final String? rejectionReason;

  /// V5: the required document type this file fulfils (null = a free document) and the specialty it is for.
  final int? typeId;
  final String? specialtyKey;

  /// Bytes, when the server sends it (the contract does not promise it; the wizard knows it at upload).
  final int? size;

  bool get isPdf => fileName.toLowerCase().endsWith('.pdf');
}


class TeacherProfile {
  const TeacherProfile({
    required this.userId,
    this.name = '',
    this.avatarUrl,
    this.gender,
    this.subjects = const [],
    this.bio = '',
    this.qualifications = '',
    this.languages = const [],
    this.yearsExperience = 0,
    this.goals = const [],
    this.sessionTypes = const [],
    this.delivery = const [],
    this.inpersonPlace = '',
    this.inpersonAddress = '',
    this.status = 'draft',
    this.rejectionReason,
    this.submittedAt,
    this.reviewedAt,
    this.documents = const [],
    this.rating,
    this.reviewsCount = 0,
    this.packagesCount = 0,
    this.nextFree,
    this.nextFreeIsDay = false,
    this.studentsCount,
    this.isFavorite,
    this.from = (price: null, currency: '', subjectPackages: null, freeTrial: false),
    this.packages = const [],
    this.reviews = const [],
    this.verified = const [],
    this.documentsMissing = const [],
    this.teaches = const [],
    this.courses = const [],
  });

  /// No profile yet (GET /me/teacher-profile answered 404 `no_profile`): a fresh draft.
  static const TeacherProfile empty = TeacherProfile(userId: 0, status: 'none');

  factory TeacherProfile.fromJson(Object? raw) {
    final j = _map(raw);
    final g = _str(j['gender']);
    // the badges first: they teach the catalogue a specialty's names before the subjects are read
    final verified = [for (final b in _maps(j['verified_specialties'])) TeacherBadge.fromJson(b)];
    return TeacherProfile(
      userId: _int(j['user_id'] ?? j['id']),
      name: _str(j['name']),
      avatarUrl: _strOrNull(j['avatar_url']),
      gender: switch (g) { 'male' || 'm' => 'male', 'female' || 'f' => 'female', _ => null },
      // every server subject is kept, even one the catalogue has not taught this app yet: only pickers filter
      subjects: [for (final s in _strs(j['subjects'])) if (s.trim().isNotEmpty) s],
      bio: _str(j['bio']),
      qualifications: _str(j['qualifications']),
      languages: _strs(j['languages']),
      yearsExperience: _int(j['years_experience']),
      goals: _strs(j['goals']),
      sessionTypes: _strs(j['session_types']),
      delivery: [for (final d in _strs(j['delivery'])) if (kTeacherDeliveryModes.contains(d)) d],
      inpersonPlace: _str(j['inperson_place']),
      inpersonAddress: _str(j['inperson_address']),
      status: _str(j['status']).isEmpty ? 'draft' : _str(j['status']),
      rejectionReason: _strOrNull(j['rejection_reason']),
      submittedAt: teachersParseUtc(j['submitted_at']),
      reviewedAt: teachersParseUtc(j['reviewed_at']),
      documents: [for (final d in _maps(j['documents'])) TeacherDoc.fromJson(d)],
      rating: _dblOrNull(j['rating']),
      reviewsCount: _int(j['reviews_count']),
      packagesCount: _int(j['packages_count']),
      nextFree: teachersParseUtc(j['next_free']),
      nextFreeIsDay: _str(j['next_free_kind']) == 'day',
      packages: [for (final p in _maps(j['packages'])) TeacherPackage.fromJson(p)],
      reviews: AnonReview.listFrom(j['reviews']),
      studentsCount: _intOrNull(j['students_count']),
      isFavorite: j['is_favorite'] is bool ? j['is_favorite'] as bool : null,
      from: teacherFromPrice(j),
      verified: verified,
      documentsMissing: [for (final m in _maps(j['documents_missing'])) TeacherMissingDoc.fromJson(m)],
      teaches: [
        for (final x in _maps(j['teaches']))
          if (_str(x['name_ar']).isNotEmpty || _str(x['name_en']).isNotEmpty) (ar: _str(x['name_ar']), en: _str(x['name_en'])),
      ],
      courses: [for (final c in _maps(j['courses'])) ?_courseCard(c)],
    );
  }

  /// A catalogue card of the teacher's own course; one that does not parse is skipped, never failing the page.
  static CourseModel? _courseCard(Map<String, dynamic> j) {
    try {
      return CourseModel.fromJson({...j}..remove('teacher'));
    } catch (_) {
      return null;
    }
  }

  final int userId;
  final String name;
  final String? avatarUrl;
  final String? gender;

  /// The specialties the platform verifies (Quran, grammar, ...); what the teacher teaches is [taughtNames].
  final List<String> subjects;

  /// The subjects of the teacher's published courses, as the server reads them (empty from an older server).
  final List<({String ar, String en})> teaches;

  /// The teacher's published courses (only on GET /teachers/{id}).
  final List<CourseModel> courses;

  /// What this teacher teaches, in words: their courses' subjects, else the verified specialties.
  List<String> get taughtNames => teaches.isEmpty
      ? [for (final s in subjects) teacherSubjectLabel(s)]
      : [for (final x in teaches) AppConfig.lang == 'ar' ? (x.ar.isEmpty ? x.en : x.ar) : (x.en.isEmpty ? x.ar : x.en)];
  final String bio, qualifications;
  final List<String> languages;
  final int yearsExperience;
  final List<String> goals, sessionTypes;

  /// online / offline (Corrections v2 C1).
  final List<String> delivery;

  /// Where the teacher teaches in person (server 0227): the city / area, public; and the exact address, which only
  /// the teacher's own view carries (students get it on an accepted seat request).
  final String inpersonPlace, inpersonAddress;

  /// draft | pending | approved | rejected ("none" = no profile yet, never from the server).
  final String status;
  final String? rejectionReason;
  final DateTime? submittedAt, reviewedAt;
  final List<TeacherDoc> documents;
  final double? rating;
  final int reviewsCount, packagesCount;
  final DateTime? nextFree;

  /// [nextFree] is only a package's start date (no schedule yet, `next_free_kind: day`, D-1703): a day, not a time.
  final bool nextFreeIsDay;
  final List<TeacherPackage> packages;

  /// The newest ones with words; the server never says who wrote them.
  final List<AnonReview> reviews;

  /// Students taught so far (null below the server's minimum, so a group's seats cannot be read from it).
  final int? studentsCount;

  /// In my favorites; null = an older server (no heart).
  final bool? isFavorite;

  /// The cheapest package of the asked subject, as the list's server says it (a card carries no packages).
  final TeacherFromPrice from;

  /// V5: the specialties an admin verified ("Verified Quran Teacher"), in the catalogue's order.
  final List<TeacherBadge> verified;

  /// V5 (the owner's and the admins' view): the required documents still owed, one per specialty and type.
  final List<TeacherMissingDoc> documentsMissing;

  bool get exists => status != 'none';
  bool get approved => status == 'approved';
  bool get pending => status == 'pending';
  bool get rejected => status == 'rejected';

  /// Documents can be removed until the profile is approved (DELETE refuses afterwards).
  bool get docsEditable => !approved;
}

/// What the wizard sends with PUT /me/teacher-profile (the whole object).
class TeacherProfileDraft {
  TeacherProfileDraft({
    this.name = '',
    this.gender,
    List<String>? subjects,
    this.bio = '',
    this.qualifications = '',
    List<String>? languages,
    this.yearsExperience = 0,
    this.avatarUrl,
    List<String>? goals,
    List<String>? sessionTypes,
    List<String>? delivery,
    this.inpersonPlace = '',
    this.inpersonAddress = '',
  })  : subjects = subjects ?? [],
        languages = languages ?? [],
        goals = goals ?? [],
        sessionTypes = sessionTypes ?? [],
        delivery = delivery ?? [];

  factory TeacherProfileDraft.of(TeacherProfile p) => TeacherProfileDraft(
        name: p.name,
        gender: p.gender,
        subjects: [...p.subjects],
        bio: p.bio,
        qualifications: p.qualifications,
        languages: [...p.languages],
        yearsExperience: p.yearsExperience,
        avatarUrl: p.avatarUrl,
        goals: [...p.goals],
        sessionTypes: [...p.sessionTypes],
        delivery: [...p.delivery],
        inpersonPlace: p.inpersonPlace,
        inpersonAddress: p.inpersonAddress,
      );

  /// The in-person place and address (see [TeacherProfile.inpersonPlace]).
  String inpersonPlace, inpersonAddress;

  String name;
  String? gender;
  List<String> subjects;
  String bio, qualifications;
  List<String> languages;
  int yearsExperience;
  String? avatarUrl;
  List<String> goals, sessionTypes, delivery;

  Map<String, dynamic> toJson() => {
        'name': name.trim(),
        'gender': gender,
        'subjects': [
          for (final s in kTeacherSubjects) if (subjects.contains(s)) s,
          // a subject outside the built-in four is sent as is: dropping it because the catalogue is not loaded
          // yet would remove an admin-added specialty from the profile
          for (final s in {...subjects}) if (!kTeacherSubjects.contains(s) && s.trim().isNotEmpty) s,
        ],
        'bio': bio.trim(),
        'qualifications': qualifications.trim(),
        'languages': [for (final l in languages) if (l.trim().isNotEmpty) l.trim()],
        'years_experience': yearsExperience,
        'avatar_url': avatarUrl,
        'goals': goals,
        'session_types': [for (final s in kTeacherSessionTypes) if (sessionTypes.contains(s)) s],
        'delivery': [for (final d in kTeacherDeliveryModes) if (delivery.contains(d)) d],
        // sent only while the seats feature is on: without the keys the server leaves both as they are
        if (!AppConfig.disableList.contains('courses.seat_requests')) ...{
          'inperson_place': inpersonPlace.trim(),
          'inperson_address': inpersonAddress.trim(),
        },
      };

  /// Changing one of these on an approved profile sends it back to review (contract §1).
  bool reReviewsAgainst(TeacherProfile p) =>
      p.approved &&
      (gender != p.gender ||
          qualifications.trim() != p.qualifications.trim() ||
          !subjects.every(p.subjects.contains)); // a dropped specialty claims nothing new: no review
}

/// The onboarding wizard's steps.
enum TeacherStep { profile, subjects, documents, review }

/// The first problem of one wizard step (null = the step may be left). Mirrors the server's `profile_incomplete`
/// (name, gender, bio, ≥ 1 document) plus the ranges the fields allow.
String? teacherStepError(TeacherStep step, TeacherProfileDraft d, {int documents = 0, List<TeacherMissingDoc> missing = const []}) {
  switch (step) {
    case TeacherStep.profile:
      if (d.name.trim().length < 2) return _t('اكتب اسمك مثل ما يشوفه الطلاب', 'Write your name as students will see it');
      if (d.name.trim().length > 120) return _t('الاسم أطول من 120 حرف', 'The name is longer than 120 characters');
      if (d.gender == null) return _t('اختر: معلم أو معلمة', 'Choose: male or female teacher');
      if (d.bio.trim().length < 20) return _t('اكتب نبذة من 20 حرف على الأقل', 'Write an introduction of at least 20 characters');
      if (d.bio.trim().length > 4000) return _t('النبذة أطول من 4000 حرف', 'The introduction is longer than 4000 characters');
      if (d.yearsExperience < 0 || d.yearsExperience > 70) return _t('سنوات الخبرة من 0 إلى 70', 'Years of experience run from 0 to 70');
      return null;
    case TeacherStep.subjects:
      if (d.qualifications.trim().length > 2000) return _t('المؤهلات أطول من 2000 حرف', 'The qualifications are longer than 2000 characters');
      return null;
    case TeacherStep.documents:
      if (documents < 1) return _t('ارفع مستند واحد على الأقل (شهادة أو إجازة)', 'Attach at least one document (an ijazah or a certificate)');
      if (missing.isNotEmpty) {
        return _t('ارفع المستندات المطلوبة أول: ${missing.map((m) => m.title).join('، ')}',
            'Upload the required documents first: ${missing.map((m) => m.title).join(', ')}');
      }
      return null;
    case TeacherStep.review:
      for (final s in TeacherStep.values) {
        if (s == TeacherStep.review) break;
        final e = teacherStepError(s, d, documents: documents, missing: missing);
        if (e != null) return e;
      }
      return null;
  }
}

/// The first step with a problem (the review step's "Fix" goes there), null when the draft can be submitted.
TeacherStep? teacherFirstBadStep(TeacherProfileDraft d, {int documents = 0, List<TeacherMissingDoc> missing = const []}) {
  for (final s in TeacherStep.values) {
    if (s == TeacherStep.review) break;
    if (teacherStepError(s, d, documents: documents, missing: missing) != null) return s;
  }
  return null;
}

/// A document picked on the device: the checks the wizard runs before sending it (null = fine).
String? teacherDocPickError(String fileName, int bytes) {
  final ext = fileName.contains('.') ? fileName.substring(fileName.lastIndexOf('.') + 1).toLowerCase() : '';
  if (!kTeacherDocExtensions.contains(ext)) return _t('صورة أو ملف PDF بس', 'Only an image or a PDF');
  if (bytes <= 0) return _t('الملف فاضي', 'The file is empty');
  if (bytes > kTeacherDocMaxBytes) return _t('الملف أكبر من 10 ميجابايت', 'The file is larger than 10 MB');
  return null;
}

// ── specialties (V5 T3, D-1935..) ─────────────────────────────────────────────

/// What the app knows of the server's specialty catalogue (key → Arabic, English name): filled by
/// GET /teachers/specialties and by every card's verified badges, so a specialty a super admin added after this
/// build is still named (and kept on a card).
final Map<String, (String, String)> _specialtyNames = {};

/// Remembers a specialty's two names (a blank name keeps what was known).
void teacherRememberSpecialty(String key, String nameAr, String nameEn) {
  if (key.isEmpty) return;
  final was = _specialtyNames[key];
  _specialtyNames[key] = (nameAr.isEmpty ? (was?.$1 ?? key) : nameAr, nameEn.isEmpty ? (was?.$2 ?? key) : nameEn);
}

/// The catalogue name of [key] in the reader's language, or null when the app has not seen it.
String? teacherSpecialtyName(String key) {
  final n = _specialtyNames[key];
  return n == null ? null : _t(n.$1, n.$2);
}

/// A built-in subject or one the catalogue named.
bool teacherKnownSpecialty(String key) => kTeacherSubjects.contains(key) || _specialtyNames.containsKey(key);

/// The file kinds a required document may take (the server's order).
const List<String> kTeacherDocKinds = ['pdf', 'jpg', 'png', 'webp'];

/// The platform's cap for one document, in MB.
const int kTeacherDocPlatformMaxMb = 10;

/// The picker's extensions for [accept] kinds (jpg also takes .jpeg).
List<String> teacherDocExtensionsFor(List<String> accept) => [
      for (final k in accept.isEmpty ? kTeacherDocKinds : accept) ...[k, if (k == 'jpg') 'jpeg'],
    ];

/// "PDF, JPG" in the reader's language list.
String teacherDocKindsLabel(List<String> accept) =>
    (accept.isEmpty ? kTeacherDocKinds : accept).map((k) => k.toUpperCase()).join(_t('، ', ', '));

/// One document type a specialty asks for (`required_documents[]` of GET /teachers/specialties).
class TeacherDocType {
  const TeacherDocType({
    required this.id,
    this.key = '',
    this.titleAr = '',
    this.titleEn = '',
    this.descriptionAr,
    this.descriptionEn,
    this.iconName,
    this.isRequired = true,
    this.groupKey,
    this.countryCodes = const [],
    this.allSpecialties = true,
    this.accept = kTeacherDocKinds,
    this.maxMb = kTeacherDocPlatformMaxMb,
  });

  factory TeacherDocType.fromJson(Map<String, dynamic> j) {
    final accept = [for (final k in _strs(j['accept'])) if (kTeacherDocKinds.contains(k.toLowerCase())) k.toLowerCase()];
    final mb = _int(j['max_mb'], kTeacherDocPlatformMaxMb);
    return TeacherDocType(
      id: _int(j['id']),
      key: _str(j['key']),
      titleAr: _str(j['title_ar'] ?? j['title']),
      titleEn: _str(j['title_en'] ?? j['title_ar'] ?? j['title']),
      descriptionAr: _strOrNull(j['description_ar']),
      descriptionEn: _strOrNull(j['description_en']),
      iconName: _strOrNull(j['icon_name']),
      isRequired: j['is_required'] != false,
      groupKey: _strOrNull(j['group_key']),
      countryCodes: _strs(j['country_codes']),
      allSpecialties: j['all_specialties'] != false,
      accept: accept.isEmpty ? kTeacherDocKinds : accept,
      maxMb: mb < 1 || mb > kTeacherDocPlatformMaxMb ? kTeacherDocPlatformMaxMb : mb,
    );
  }

  final int id;
  final String key, titleAr, titleEn;
  final String? descriptionAr, descriptionEn, iconName, groupKey;
  final bool isRequired;

  /// Empty = asked in every country; otherwise only of a teacher living in one of them.
  final List<String> countryCodes;

  /// Asked of every specialty (listed once, not per specialty).
  final bool allSpecialties;
  final List<String> accept;
  final int maxMb;

  String get title => _t(titleAr, titleEn.isEmpty ? titleAr : titleEn);
  String? get description => AppConfig.lang == 'ar' ? descriptionAr : (descriptionEn ?? descriptionAr);

  /// "PDF, JPG · up to 5 MB".
  String get rulesLabel => '${teacherDocKindsLabel(accept)} · ${_t('حتى $maxMb ميجابايت', 'up to $maxMb MB')}';
}

/// One specialty of the catalogue (GET /teachers/specialties, or the super admin's list).
class TeacherSpecialty {
  const TeacherSpecialty({
    required this.key,
    this.nameAr = '',
    this.nameEn = '',
    this.badgeAr = '',
    this.badgeEn = '',
    this.enabled = true,
    this.sort = 0,
    this.documents = const [],
  });

  factory TeacherSpecialty.fromJson(Map<String, dynamic> j) {
    final s = TeacherSpecialty(
      key: _str(j['key']),
      nameAr: _str(j['name_ar'] ?? j['name']),
      nameEn: _str(j['name_en'] ?? j['name']),
      badgeAr: _str(j['badge_ar']),
      badgeEn: _str(j['badge_en']),
      enabled: j['enabled'] != false,
      sort: _int(j['sort']),
      documents: [for (final d in _maps(j['required_documents'])) TeacherDocType.fromJson(d)],
    );
    teacherRememberSpecialty(s.key, s.nameAr, s.nameEn);
    return s;
  }

  final String key, nameAr, nameEn, badgeAr, badgeEn;
  final bool enabled;
  final int sort;
  final List<TeacherDocType> documents;

  String get name => _t(nameAr.isEmpty ? key : nameAr, nameEn.isEmpty ? (nameAr.isEmpty ? key : nameAr) : nameEn);

  /// The badge of a verified teacher; the server's own words, else `Verified <name> Teacher`.
  String get badge => _t(badgeAr.isEmpty ? 'معلم ${nameAr.isEmpty ? key : nameAr} موثّق' : badgeAr,
      badgeEn.isEmpty ? 'Verified ${nameEn.isEmpty ? key : nameEn} Teacher' : badgeEn);

  Map<String, dynamic> toAdminJson() => {
        'key': key,
        'name_ar': nameAr.trim(),
        'name_en': nameEn.trim(),
        'badge_ar': badgeAr.trim().isEmpty ? null : badgeAr.trim(),
        'badge_en': badgeEn.trim().isEmpty ? null : badgeEn.trim(),
        'enabled': enabled,
        'sort': sort,
      };
}

List<TeacherSpecialty> teacherSpecialtiesFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [for (final m in _maps(items)) TeacherSpecialty.fromJson(m)];
}

/// The built-in four, for when the catalogue cannot be read (the server's seed has the same keys).
List<TeacherSpecialty> teacherDefaultSpecialties() => [
      for (final k in kTeacherSubjects) TeacherSpecialty(key: k, nameAr: _arSubject(k), nameEn: _enSubject(k)),
    ];

String _arSubject(String k) => switch (k) { 'quran' => 'القرآن الكريم', 'tajweed' => 'التجويد', 'fiqh' => 'الفقه', 'nahw' => 'النحو', _ => k };
String _enSubject(String k) => switch (k) { 'quran' => 'Quran', 'tajweed' => 'Tajweed', 'fiqh' => 'Fiqh', 'nahw' => 'Grammar', _ => k };

/// A verified specialty on a card (`verified_specialties[]`).
class TeacherBadge {
  const TeacherBadge({required this.key, this.nameAr = '', this.nameEn = '', this.badgeAr = '', this.badgeEn = ''});

  factory TeacherBadge.fromJson(Map<String, dynamic> j) {
    final b = TeacherBadge(
      key: _str(j['key']),
      nameAr: _str(j['name_ar']),
      nameEn: _str(j['name_en']),
      badgeAr: _str(j['badge_ar']),
      badgeEn: _str(j['badge_en']),
    );
    teacherRememberSpecialty(b.key, b.nameAr, b.nameEn);
    return b;
  }

  final String key, nameAr, nameEn, badgeAr, badgeEn;

  /// "معلم قرآن موثّق" / "Verified Quran Teacher".
  String get label => TeacherSpecialty(key: key, nameAr: nameAr, nameEn: nameEn, badgeAr: badgeAr, badgeEn: badgeEn).badge;
}

/// A required document still owed (`documents_missing[]`, also the 400 `documents_missing` refusal's `missing`).
class TeacherMissingDoc {
  const TeacherMissingDoc({required this.typeId, this.specialty, this.key = '', this.titleAr = '', this.titleEn = '', this.groupKey});

  factory TeacherMissingDoc.fromJson(Map<String, dynamic> j) => TeacherMissingDoc(
        typeId: _int(j['document_type_id']),
        specialty: _strOrNull(j['specialty']),
        key: _str(j['key']),
        titleAr: _str(j['title_ar']),
        titleEn: _str(j['title_en']),
        groupKey: _strOrNull(j['group_key']),
      );

  final int typeId;

  /// Null: a type asked of every specialty.
  final String? specialty;
  final String key, titleAr, titleEn;
  final String? groupKey;

  String get title {
    final own = _t(titleAr, titleEn.isEmpty ? titleAr : titleEn);
    return specialty == null ? own : '$own (${teacherSubjectLabel(specialty!)})';
  }
}

List<TeacherMissingDoc> teacherMissingDocsFromJson(Object? raw) => [for (final m in _maps(raw)) TeacherMissingDoc.fromJson(m)];

/// The required documents the chosen [subjects] still owe, worked out on the device (the server's submit check,
/// without the country rule: a type limited to some countries is never counted here, the server decides it).
/// One entry per (specialty, type); a type asked of every specialty is listed once with a null specialty; an "any
/// one of" group needs one upload of any of its types.
List<TeacherMissingDoc> teacherMissingDocs(List<String> subjects, List<TeacherSpecialty> catalogue, List<TeacherDoc> docs) {
  final out = <TeacherMissingDoc>[];
  final seen = <String>{};
  bool has(TeacherDocType t, String key) => docs.any((d) =>
      d.typeId == t.id && d.status != 'rejected' && (t.allSpecialties || d.specialtyKey == null || d.specialtyKey == key));
  for (final key in subjects) {
    final s = catalogue.where((x) => x.key == key).firstOrNull;
    if (s == null) continue;
    final asked = [for (final t in s.documents) if (t.countryCodes.isEmpty) t];
    final groups = <String, (bool, bool)>{};
    for (final t in asked) {
      if (t.groupKey == null) continue;
      final g = groups[t.groupKey!] ?? (false, false);
      groups[t.groupKey!] = (g.$1 || t.isRequired, g.$2 || has(t, key));
    }
    for (final t in asked) {
      final owed = t.groupKey != null ? (groups[t.groupKey!]!.$1 && !groups[t.groupKey!]!.$2) : (t.isRequired && !has(t, key));
      final spec = t.allSpecialties ? null : key;
      // a group is owed once (its first type names it)
      final id = t.groupKey != null ? 'g:$spec:${t.groupKey}' : '$spec:${t.id}';
      if (owed && seen.add(id)) {
        out.add(TeacherMissingDoc(typeId: t.id, specialty: spec, key: t.key, titleAr: t.titleAr, titleEn: t.titleEn, groupKey: t.groupKey));
      }
    }
  }
  return out;
}

/// A picked file against one required type (null = fine): its kind and its size.
String? teacherDocTypePickError(TeacherDocType t, String fileName, int bytes) {
  final ext = fileName.contains('.') ? fileName.substring(fileName.lastIndexOf('.') + 1).toLowerCase() : '';
  final kind = ext == 'jpeg' ? 'jpg' : ext;
  if (!t.accept.contains(kind)) {
    return _t('هذا المستند يقبل: ${teacherDocKindsLabel(t.accept)}', 'This document takes: ${teacherDocKindsLabel(t.accept)}');
  }
  if (bytes <= 0) return _t('الملف فاضي', 'The file is empty');
  if (bytes > t.maxMb * 1024 * 1024) return _t('الملف أكبر من ${t.maxMb} ميجابايت', 'The file is larger than ${t.maxMb} MB');
  return null;
}

/// One event of a card's review history (GET /admin/teachers/{id}/history).
class TeacherCardEvent {
  const TeacherCardEvent({required this.id, this.fromStatus, required this.toStatus, this.specialty, this.reason, this.at, this.actorName, this.actorRole});

  factory TeacherCardEvent.fromJson(Map<String, dynamic> j) {
    final a = j['actor'] is Map ? _map(j['actor']) : null;
    return TeacherCardEvent(
      id: _int(j['id']),
      fromStatus: _strOrNull(j['from_status']),
      toStatus: _str(j['to_status']),
      specialty: _strOrNull(j['specialty']),
      reason: _strOrNull(j['reason']),
      at: teachersParseUtc(j['at']),
      actorName: a == null ? null : _strOrNull(a['name']),
      actorRole: a == null ? null : _strOrNull(a['role']),
    );
  }

  final int id;
  final String? fromStatus;
  final String toStatus;
  final String? specialty, reason;
  final DateTime? at;
  final String? actorName, actorRole;
}

List<TeacherCardEvent> teacherHistoryFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [for (final m in _maps(items)) TeacherCardEvent.fromJson(m)];
}

// ── packages ─────────────────────────────────────────────────────────────────

class PackageTeacher {
  const PackageTeacher({required this.userId, this.name = '', this.avatarUrl, this.gender});

  factory PackageTeacher.fromJson(Object? raw) {
    final j = _map(raw);
    return PackageTeacher(userId: _int(j['user_id'] ?? j['id']), name: _str(j['name']), avatarUrl: _strOrNull(j['avatar_url']), gender: _strOrNull(j['gender']));
  }

  final int userId;
  final String name;
  final String? avatarUrl, gender;
}

class PackageEnrollment {
  const PackageEnrollment({
    required this.status,
    this.position,
    this.expiresAt,
    this.contact,
    this.times,
    this.declineReason,
    this.byParent = false,
    this.seriesId,
    this.payBy,
    this.priceDue,
    this.timesChanged = false,
    this.endedBooking,
  });

  static PackageEnrollment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = Map<String, dynamic>.from(raw);
    final s = _str(j['status']);
    if (s.isEmpty) return null;
    return PackageEnrollment(
      status: s,
      position: _intOrNull(j['position']),
      expiresAt: teachersParseUtc(j['expires_at'] ?? j['hold_until'] ?? j['offer_expires_at']),
      contact: j['contact'] is Map ? SeatContact.fromJson(j['contact']) : null,
      times: j['times'] is List ? PackageTime.listFrom(j['times']) : null,
      declineReason: _strOrNull(j['decline_reason']),
      byParent: j['by_parent'] == true,
      seriesId: _intOrNull(j['series_id']),
      payBy: teachersParseUtc(j['pay_by']),
      priceDue: j['price_due'] == null ? null : _dbl(j['price_due']),
      timesChanged: j['times_changed'] == true,
      endedBooking: PackageEndedBooking.fromJson(j['ended_booking']),
    );
  }

  /// An approved request: pay before this (the 72 h expiry, D-2939); null = not sent.
  final DateTime? payBy;

  /// What the student pays now (the price at payment time, D-2941); null = not sent (the package's price).
  final double? priceDue;

  /// The teacher confirmed other times than the ones asked for.
  final bool timesChanged;

  /// My last booking that ended (cancelled / expired / the package closed); null = none.
  final PackageEndedBooking? endedBooking;

  /// D-2936: the weekly times this booking holds (individual packages; null = none chosen), the teacher's reason for
  /// a decline, booked by a linked parent, and the student's own calendar series once paid.
  final List<PackageTime>? times;
  final String? declineReason;
  final bool byParent;
  final int? seriesId;

  /// pending_payment (a 30 min hold) | active | waitlisted | offered (24 h to pay) | expired | cancelled
  /// (Corrections v2 C3) | refund_due (paid after the hold, the package was full: no seat, the money is reviewed).
  final String status;
  final int? position;

  /// When a pending_payment hold or an offer ends (the countdown).
  final DateTime? expiresAt;

  /// The student's own home visit address (a home package; null = not given yet). Only they and the owner read it.
  final SeatContact? contact;

  /// The seat is mine or held for me (expired / cancelled are not: the student may join again).
  bool get live => const {'pending_payment', 'active', 'waitlisted', 'offered'}.contains(status);
}

/// The teacher's centre address for a new package (GET /me/teacher/center-address, D-2935): [address] ('' = none),
/// where it came from ([source]: profile | package | …), and whether a typed one may be saved as his ([canSave]:
/// he has a teacher card and it has no address; the server ignores `save_center_address` otherwise).
class TeacherCenterAddress {
  const TeacherCenterAddress({this.address = '', this.source, this.canSave = false});

  factory TeacherCenterAddress.fromJson(Object? raw) {
    final j = _map(raw);
    return TeacherCenterAddress(address: _str(j['address']).trim(), source: _strOrNull(j['source']), canSave: j['can_save'] == true);
  }

  final String address;
  final String? source;
  final bool canSave;
}

/// A booking of mine that ended (`ended_booking`): a map {status, ended_at, reason} or just `true`.
class PackageEndedBooking {
  const PackageEndedBooking({this.status, this.at, this.reason});

  static PackageEndedBooking? fromJson(Object? raw) {
    if (raw == true) return const PackageEndedBooking();
    if (raw is String && raw.trim().isNotEmpty) return PackageEndedBooking(status: raw.trim());
    if (raw is! Map) return null;
    final j = Map<String, dynamic>.from(raw);
    return PackageEndedBooking(
      status: _strOrNull(j['status']),
      at: teachersParseUtc(j['ended_at'] ?? j['at'] ?? j['updated_at']),
      reason: _strOrNull(j['reason']),
    );
  }

  /// cancelled | expired | closed | … (null = not said).
  final String? status;
  final DateTime? at;
  final String? reason;
}

/// The course a package belongs to, as the package view carries it.
class PackageCourseRef {
  const PackageCourseRef({required this.id, this.nameAr = '', this.nameEn = '', this.subjectAr = '', this.subjectEn = '', this.bookingClosed = false, this.isPublished = false});

  factory PackageCourseRef.fromJson(Object? raw) {
    final j = _map(raw);
    return PackageCourseRef(
      id: _int(j['id']),
      nameAr: _str(j['name_ar']),
      nameEn: _str(j['name_en']),
      subjectAr: _str(j['subject_ar']),
      subjectEn: _str(j['subject_en']),
      bookingClosed: j['booking_closed'] == true,
      isPublished: j['is_published'] == true,
    );
  }

  final int id;
  final String nameAr, nameEn, subjectAr, subjectEn;
  final bool bookingClosed, isPublished;

  String get name => _pick(nameAr, nameEn);
  String get subject => _pick(subjectAr, subjectEn);

  static String _pick(String ar, String en) {
    final first = _t(ar, en);
    return first.isNotEmpty ? first : (ar.isNotEmpty ? ar : en);
  }
}

class TeacherPackage {
  const TeacherPackage({
    required this.id,
    this.teacherId = 0,
    this.teacher,
    this.subject = 'quran',
    this.title = '',
    this.description = '',
    this.goal = '',
    this.level = 'all',
    this.delivery = 'online',
    this.location,
    this.sessionsCount = 8,
    this.sessionMinutes = 60,
    this.schedule,
    this.seriesId,
    this.startDate,
    this.maxStudents = 10,
    this.overbook = 'none',
    this.overbookLimit,
    this.price = 0,
    this.currency = AppMarket.fallbackCurrency,
    this.discountPercent,
    this.finalPrice = 0,
    this.status = 'draft',
    int? seatsTaken,
    this.waitlistCount = 0,
    this.myEnrollment,
    this.createdAt,
    this.coverUrl,
    this.durationWeeks,
    this.outline = const [],
    this.reviewStatus,
    this.reviewReason,
    this.reviewSubmittedAt,
    this.reviewDecidedAt,
    bool? approved,
    this.hasPendingChanges = false,
    this.pendingChanges = const {},
    this.hub = const PackageHubInfo(),
    this.courseId,
    this.course,
    this.mode,
    this.place,
    this.needsContact = false,
    this.needsApproval = false,
    this.seatsTotal,
    String? state,
    bool? isOpen,
    this.courseClosed = false,
    this.deletable = false,
    this.offer = const PackageOffer(),
    this.pausedByAdmin = false,
    this.endedBooking,
    this.centerId,
    this.centerName,
  })  : _state = state,
        _isOpen = isOpen,
        _approved = approved,
        _seatsTaken = seatsTaken;

  /// The area, the shared phone, the honest seat count … (hubs B3).
  final PackageHubInfo hub;

  factory TeacherPackage.fromJson(Object? raw) {
    final j = _map(raw);
    final teacher = j['teacher'] is Map ? PackageTeacher.fromJson(j['teacher']) : null;
    final price = _dbl(j['price']);
    final discount = _intOrNull(j['discount_percent']);
    return TeacherPackage(
      id: _int(j['id']),
      teacherId: _int(j['teacher_id'] ?? teacher?.userId),
      teacher: teacher,
      subject: _str(j['subject']).isEmpty ? 'quran' : _str(j['subject']),
      title: _str(j['title']),
      description: _str(j['description']),
      goal: _str(j['goal']),
      level: _str(j['level']).isEmpty ? 'all' : _str(j['level']),
      delivery: _str(j['delivery']).isEmpty ? 'online' : _str(j['delivery']),
      location: _strOrNull(j['location']),
      sessionsCount: _int(j['sessions_count'], 1),
      sessionMinutes: _int(j['session_minutes'], 60),
      schedule: j['schedule'] is Map ? Map<String, dynamic>.from(j['schedule'] as Map) : null,
      seriesId: _intOrNull(j['series_id']),
      startDate: parseYmd(j['start_date']),
      maxStudents: _int(j['max_students'], 1),
      overbook: _str(j['overbook']).isEmpty ? 'none' : _str(j['overbook']),
      overbookLimit: _intOrNull(j['overbook_limit']),
      price: price,
      currency: _str(j['currency']).isEmpty ? AppMarket.currencyCode : _str(j['currency']).toUpperCase(),
      discountPercent: discount,
      finalPrice: j['final_price'] == null ? packageFinalPrice(price, discount) : _dbl(j['final_price']),
      status: _str(j['status']).isEmpty ? 'draft' : _str(j['status']),
      seatsTaken: _intOrNull(j['seats_taken']),
      waitlistCount: _int(j['waitlist_count']),
      myEnrollment: PackageEnrollment.fromJson(j['my_enrollment']),
      createdAt: teachersParseUtc(j['created_at']),
      coverUrl: _strOrNull(j['cover_url']),
      durationWeeks: _intOrNull(j['duration_weeks']),
      outline: packageOutlineFromJson(j['outline']),
      reviewStatus: _strOrNull(j['review_status']),
      reviewReason: _strOrNull(j['review_reason']),
      reviewSubmittedAt: teachersParseUtc(j['review_submitted_at']),
      reviewDecidedAt: teachersParseUtc(j['review_decided_at']),
      approved: j['approved'] is bool ? j['approved'] as bool : null,
      hasPendingChanges: j['has_pending_changes'] == true || _map(j['pending_changes']).isNotEmpty,
      pendingChanges: _map(j['pending_changes']),
      hub: PackageHubInfo.fromJson(j),
      courseId: _intOrNull(j['course_id']),
      course: j['course'] is Map ? PackageCourseRef.fromJson(j['course']) : null,
      mode: _strOrNull(j['mode']),
      place: _strOrNull(j['place']),
      needsContact: j['needs_contact'] == true,
      needsApproval: j['needs_approval'] == true,
      seatsTotal: _intOrNull(j['seats_total']),
      state: _strOrNull(j['state']),
      isOpen: j['is_open'] is bool ? j['is_open'] as bool : null,
      courseClosed: j['course_closed'] == true,
      deletable: j['deletable'] == true,
      offer: PackageOffer.fromJson(j['offer'], package: j),
      pausedByAdmin: j['paused_by_admin'] == true || _map(j['offer'])['paused_by_admin'] == true,
      centerId: _intOrNull(j['center_id']) ?? _intOrNull(_map(_map(j['offer'])['center'])['id']),
      centerName: _strOrNull(_map(_map(j['offer'])['center'])['name']) ?? _strOrNull(_map(j['offer'])['center_name']),
      endedBooking: PackageEndedBooking.fromJson(j['ended_booking']) ?? PackageEndedBooking.fromJson(_map(j['my_enrollment'])['ended_booking']),
    );
  }

  /// The teacher's centre it is given at (plan W32): null = a typed address, or not at a centre. The name is told only
  /// to those who may see the address.
  final int? centerId;
  final String? centerName;

  /// The super admin paused it (D-2930 post-moderation): the teacher cannot reopen it himself.
  final bool pausedByAdmin;

  /// My last booking of it that ended (the view's `ended_booking`, top level or in `my_enrollment`); null = none.
  final PackageEndedBooking? endedBooking;

  /// The shape is locked (D-2941): the server's `offer.locked`, else (an older server) a seat is taken.
  bool get offerLocked => offer.locked ?? seatsTaken > 0;

  /// D-2930: what the package offers (type, place, times, approval), the same view for every reader.
  final PackageOffer offer;

  /// Courses → packages (PLAN §1): the course it belongs to (null = an old package), how it is taught and where.
  final int? courseId;
  final PackageCourseRef? course;

  /// live | recorded | in_person, and for in person center | home.
  final String? mode, place;

  /// A home package: booking it takes the student's visit address (`needs_contact`; an older server says it by the
  /// place alone).
  final bool needsContact;

  /// D-2920: booking this package sends a request the teacher accepts first (the student's details go with it; the
  /// payment comes after the yes). False once this student was accepted.
  final bool needsApproval;

  /// The student gives an address with the booking (a home visit package).
  bool get asksAddress => needsContact || (isLinked && mode == 'in_person' && place == 'home');

  /// The seats of the package (null = recorded: none).
  final int? seatsTotal;
  final String? _state;
  final bool? _isOpen;

  /// The course is closed for booking: the package shows dimmed whatever its own switch says.
  final bool courseClosed;

  /// No subscriber ever: the owner may delete it.
  final bool deletable;

  bool get isLinked => courseId != null;
  bool get isRecorded => mode == 'recorded';

  /// open | closed | full | in_review | rejected (the server's word; an older server's is worked out).
  String get state =>
      _state ??
      (reviewStatus == 'pending'
          ? 'in_review'
          : reviewStatus == 'rejected'
              ? 'rejected'
              : status == 'published'
                  ? (isFull ? 'full' : 'open')
                  : 'closed');

  /// The teacher's own switch: published, or waiting for review to open.
  bool get isOpenNow => _isOpen ?? (status == 'published' || state == 'in_review');

  /// The seats of the package: [seatsTotal], else [maxStudents]; null for recorded.
  int? get seats => isRecorded ? null : (seatsTotal ?? maxStudents);

  final int id, teacherId;
  final PackageTeacher? teacher;
  final String subject, title, description, goal, level, delivery;
  final String? location;
  final int sessionsCount, sessionMinutes;
  final Map<String, dynamic>? schedule;
  final int? seriesId;
  final DateTime? startDate;
  final int maxStudents;
  final String overbook;

  /// overbook = allow: extra seats above [maxStudents] (null = no limit).
  final int? overbookLimit;
  final double price;
  final String currency;
  final int? discountPercent;
  final double finalPrice;
  final String status;
  final int waitlistCount;
  final int? _seatsTaken;

  /// The booked seats: the OWNER's and the staff's number. A learner is never told it (0 here), so a learner's screen
  /// reads [seatsLeft] and [isFull] only.
  int get seatsTaken => _seatsTaken ?? 0;
  final PackageEnrollment? myEnrollment;
  final DateTime? createdAt;

  /// V5: the cover image, the length in weeks (1 – 104) and the outline (parts with their points).
  final String? coverUrl;
  final int? durationWeeks;
  final List<PackageOutlineItem> outline;

  /// V5 review (plan decisions 11 – 13): null | pending | approved | rejected, and the reviewer's words (on an approved
  /// package, why its last changes were turned down).
  final String? reviewStatus, reviewReason;
  final DateTime? reviewSubmittedAt, reviewDecidedAt;
  final bool? _approved;

  /// An approved package's edit waiting for the super admin; [pendingChanges] = {field: proposed value} (owner only).
  final bool hasPendingChanges;
  final Map<String, dynamic> pendingChanges;

  /// Approved and live: the server's `approved`, else review_status approved, or an older package already published
  /// (null review_status, decision 12).
  bool get approved => _approved ?? (reviewStatus == 'approved' || (reviewStatus == null && status != 'draft'));

  /// The cover waiting for approval (an approved package's new cover), else null.
  String? get pendingCoverUrl {
    final v = pendingChanges['cover_url'];
    return v is String && v.isNotEmpty ? v : null;
  }

  /// The free seats as the SERVER says them, never worked out here: a learner gets the number only when few remain.
  /// Null = many, no limit, or not said: draw nothing.
  int? get seatsLeft => hub.seatsLeft;

  /// No seat left. The server's own word; an older server's owner view is worked out from its `seats_taken`.
  bool get isFull => hub.full ?? (_seatsTaken != null && _seatsTaken >= maxStudents);

  /// Full and nothing more can be taken (an allowed overbooking with room left is not).
  bool get isClosedFull =>
      hub.full ?? isFull && !(overbook == 'allow' && (overbookLimit == null || seatsTaken < maxStudents + overbookLimit!));

  /// Held in a place (also or only), or the place is agreed with each student.
  bool get inPerson => delivery != 'online' || hub.arrangeWithStudent;
  bool get hasDiscount => (discountPercent ?? 0) > 0 && price > 0;
  bool get isFree => finalPrice <= 0;
}

/// One part of a package's outline: a title and its points (`outline[]`; at most [kPackageOutlineMaxParts] parts of
/// [kPackageOutlineMaxPoints] points).
class PackageOutlineItem {
  const PackageOutlineItem({required this.title, this.points = const []});

  factory PackageOutlineItem.fromJson(Object? raw) {
    final m = raw is Map ? raw : const {};
    return PackageOutlineItem(
      title: '${m['title'] ?? ''}',
      points: [if (m['points'] is List) for (final p in m['points'] as List) if ('${p ?? ''}'.trim().isNotEmpty) '$p'],
    );
  }

  final String title;
  final List<String> points;

  Map<String, dynamic> toJson() => {'title': title.trim(), 'points': [for (final p in points) if (p.trim().isNotEmpty) p.trim()]};
}

List<PackageOutlineItem> packageOutlineFromJson(Object? raw) => [if (raw is List) for (final e in raw) PackageOutlineItem.fromJson(e)];

/// The server's outline limits (package_service._outline).
const int kPackageOutlineMaxParts = 40, kPackageOutlineMaxPoints = 30;
const int kPackageOutlineTitleMax = 200, kPackageOutlinePointMax = 300;

/// The length in weeks (PackageIn.duration_weeks).
const int kPackageMinWeeks = 1, kPackageMaxWeeks = 104;

/// The cover (POST /packages/{id}/cover): JPG, PNG or WEBP of 5 MB at most.
const List<String> kPackageCoverExtensions = ['jpg', 'jpeg', 'png', 'webp'];
const int kPackageCoverMaxBytes = 5 * 1024 * 1024;

/// Why a picked cover cannot be sent (null = fine).
String? packageCoverPickError(String fileName, int bytes) {
  final dot = fileName.lastIndexOf('.');
  final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
  if (!kPackageCoverExtensions.contains(ext)) return _t('اختر صورة JPG أو PNG أو WEBP', 'Choose a JPG, PNG or WEBP image');
  if (bytes > kPackageCoverMaxBytes) return _t('حجم الصورة أكبر من 5 ميجابايت', 'The image is larger than 5 MB');
  if (bytes == 0) return _t('الملف فاضي', 'The file is empty');
  return null;
}

/// Where a package stands with the review, as its teacher sees it.
enum PackageReviewState {
  /// never sent (or the review is switched off and it is not live yet)
  draft,
  pending,
  approved,
  rejected,
}

PackageReviewState packageReviewState(TeacherPackage p) {
  if (p.reviewStatus == 'pending') return PackageReviewState.pending;
  if (p.approved) return PackageReviewState.approved;
  if (p.reviewStatus == 'rejected') return PackageReviewState.rejected;
  return PackageReviewState.draft;
}

String packageReviewStateLabel(PackageReviewState s) => switch (s) {
      PackageReviewState.pending => _t('تحت المراجعة', 'Under review'),
      PackageReviewState.approved => _t('معتمدة', 'Approved'),
      PackageReviewState.rejected => _t('مرفوضة', 'Rejected'),
      PackageReviewState.draft => _t('ما انرسلت للمراجعة', 'Not sent for review'),
    };

/// price × (1 − discount %), rounded to cents (what the server's `final_price` is).
double packageFinalPrice(double price, int? discountPercent) {
  final d = (discountPercent ?? 0).clamp(0, 90);
  return (price * (100 - d) / 100 * 100).roundToDouble() / 100;
}

/// The one price text (the course formatter: "free", "150 ج.م", "EGP 150", "$150").
String packagePriceLabel(double price, String currency) => coursePriceLabel(AppCurrencyX.fromCode(currency), price);

/// What the student's button shows for a package.
enum PackageJoinState {
  /// a free seat is open
  join,

  /// a paid seat is open: Join starts the checkout
  pay,

  /// full, overbook = waitlist: join the waiting list (never charged)
  joinWaitlist,

  /// full, overbook = none
  full,

  /// draft / paused: not open
  notOpen,
  closed,

  /// my seat
  active,
  waitlisted,

  /// a seat held 30 min for my payment: "Pay now" with a countdown
  pendingPayment,

  /// promoted from the waiting list: 24 h to pay, highlighted
  offered,

  /// the card was declined and the seat given up: enrol again
  retryPayment,

  /// paid after the hold ran out on a full package: no seat, the team reviews the money
  refundDue,

  /// the same, and a seat is free again: enrolling takes it on that money, with no second charge
  refundSeatFree,

  /// its teacher or an admin looks at a package that is not approved yet
  underReview,

  /// my booking ended and the package takes no new one (`ended_booking`)
  ended,
}

PackageJoinState packageJoinState(TeacherPackage p) {
  switch (p.myEnrollment?.status) {
    case 'active':
      return PackageJoinState.active;
    case 'waitlisted':
      return PackageJoinState.waitlisted;
    case 'pending_payment':
      return PackageJoinState.pendingPayment;
    case 'offered':
      return PackageJoinState.offered;
  }
  if (p.myEnrollment?.status == 'refund_due') {
    return p.status == 'published' && !p.isClosedFull ? PackageJoinState.refundSeatFree : PackageJoinState.refundDue;
  }
  // an accepted request keeps its payment whatever happened to booking since (D-2939: it holds the place)
  final approved = p.myEnrollment?.status == 'approved';
  // expired / cancelled / none: the student may join again, unless booking is shut
  final shut = p.status == 'closed' || (p.courseClosed && !approved);
  if (shut || (p.offer.bookable == false && !approved && p.status == 'published' && !p.isClosedFull)) {
    if (p.endedBooking != null) return PackageJoinState.ended;
    if (shut) return PackageJoinState.closed;
    return PackageJoinState.notOpen;
  }
  if (p.reviewStatus == 'pending' && !p.approved) return PackageJoinState.underReview;
  if (p.status != 'published') return PackageJoinState.notOpen;
  if (p.isClosedFull) return p.overbook == 'waitlist' ? PackageJoinState.joinWaitlist : PackageJoinState.full;
  if (p.isFree) return PackageJoinState.join;
  return p.hub.retryPayment ? PackageJoinState.retryPayment : PackageJoinState.pay;
}

/// The words of a join state (a button label for the open ones, a status line for the others).
/// The Arabic is the product's own (pkb_join_* keys: Saudi in Alfaheem, F10).
String packageJoinLabel(PackageJoinState s, {int? position}) => switch (s) {
      PackageJoinState.join => 'pkb_join_join'.tr,
      PackageJoinState.pay => 'pkb_join_pay'.tr,
      PackageJoinState.joinWaitlist => 'pkb_join_waitlist'.tr,
      PackageJoinState.full => 'pkb_join_full'.tr,
      PackageJoinState.notOpen => 'pkb_join_not_open'.tr,
      PackageJoinState.closed => 'pkb_join_closed'.tr,
      PackageJoinState.active => 'pkb_join_active'.tr,
      PackageJoinState.waitlisted => position == null
          ? 'pkb_join_waitlisted'.tr
          : 'pkb_join_waitlisted_n'.tr.replaceAll('{n}', appNumber(position)),
      PackageJoinState.pendingPayment => 'pkb_join_pending'.tr,
      PackageJoinState.offered => 'pkb_join_offered'.tr,
      PackageJoinState.retryPayment => 'u6_retry_action'.tr,
      PackageJoinState.refundDue => 'u6_refund_chip'.tr,
      PackageJoinState.refundSeatFree => 'u6_refund_take'.tr,
      PackageJoinState.underReview => 'u6_review_chip'.tr,
      PackageJoinState.ended => 'pko_booking_ended'.tr,
    };

/// True when the state is a button the student can press (pending payment = "Pay now").
bool packageJoinActionable(PackageJoinState s) => const {
      PackageJoinState.join,
      PackageJoinState.pay,
      PackageJoinState.joinWaitlist,
      PackageJoinState.pendingPayment,
      PackageJoinState.offered,
      PackageJoinState.retryPayment,
      PackageJoinState.refundSeatFree,
    }.contains(s);

/// My money is with the platform and I have no seat.
bool packageJoinRefund(PackageJoinState s) => s == PackageJoinState.refundDue || s == PackageJoinState.refundSeatFree;

/// The seat is mine or held for me.
bool packageJoinMine(PackageJoinState s) =>
    s == PackageJoinState.active || s == PackageJoinState.waitlisted || s == PackageJoinState.pendingPayment || s == PackageJoinState.offered;

/// "12:04" / "23 h 10 min" left on a hold or an offer (null when there is no end or it passed).
String? packageHoldLeft(DateTime? endsAt, {DateTime? now}) {
  if (endsAt == null) return null;
  final d = endsAt.difference((now ?? DateTime.now()).toUtc());
  if (d.isNegative) return null;
  if (d.inHours >= 1) return _t('${d.inHours} س ${d.inMinutes % 60} د', '${d.inHours} h ${d.inMinutes % 60} min');
  return '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
}

/// D-2920: where a booking the teacher approves first stands (null = the package books directly, or the seat is held).
enum PackageRequestState {
  /// Book = send a request with my details
  ask,

  /// sent, the teacher has not answered («قيد الانتظار»)
  waiting,

  /// the teacher said yes: pay next
  approved,

  /// the teacher said no: I may ask again
  declined,
}

PackageRequestState? packageRequestState(TeacherPackage p) {
  switch (p.myEnrollment?.status) {
    case 'requested':
      return PackageRequestState.waiting;
    case 'approved':
      return PackageRequestState.approved;
    case 'declined':
      return PackageRequestState.declined;
  }
  if (p.needsApproval && !(p.myEnrollment?.live ?? false) && p.myEnrollment?.status != 'refund_due') return PackageRequestState.ask;
  return null;
}

/// POST /packages/{id}/enroll.
class PackageEnrollResult {
  const PackageEnrollResult({required this.status, this.position, this.checkout, this.expiresAt});

  factory PackageEnrollResult.fromJson(Object? raw) {
    final j = _map(raw);
    final checkout = j['checkout'] is Map ? Map<String, dynamic>.from(j['checkout'] as Map) : null;
    return PackageEnrollResult(
      status: _str(j['status']).isEmpty ? 'active' : _str(j['status']),
      position: _intOrNull(j['position']),
      checkout: checkout,
      expiresAt: teachersParseUtc(j['expires_at'] ?? j['hold_until']),
    );
  }

  /// active | waitlisted | pending_payment (a paid seat, held 30 min until paid).
  final String status;
  final int? position;

  /// The store-style payment start (Corrections v2 C2): `{url, token, provider, amount_minor, is_sandbox}`.
  final Map<String, dynamic>? checkout;
  final DateTime? expiresAt;

  /// The page to open: the store's `url` (an older shape's `checkout_url` is read too).
  String get checkoutUrl => checkout == null ? '' : '${checkout!['url'] ?? checkout!['checkout_url'] ?? ''}'.trim();

  bool get needsPayment => checkoutUrl.isNotEmpty;
  bool get waitlisted => status == 'waitlisted';

  /// D-2920: sent to the teacher, nothing to pay yet.
  bool get requested => status == 'requested';

  /// The state the package shows right after this answer.
  PackageJoinState get state => needsPayment
      ? PackageJoinState.pendingPayment
      : waitlisted
          ? PackageJoinState.waitlisted
          : PackageJoinState.active;
}

/// One roster row (GET /packages/{id}/enrollments).
class PackageRosterRow {
  const PackageRosterRow({
    this.enrollmentId = 0,
    required this.studentId,
    required this.name,
    this.avatarUrl,
    required this.status,
    this.position,
    this.joinedAt,
    this.contact,
    this.place,
    this.times,
    this.declineReason,
    this.byParent = false,
    this.parentName,
  });

  /// The server nests the person: `{id, student: {user_id, name, avatar_url}, status, position, …}`
  /// (`package_service.py`); a flat row is still read for an older shape.
  factory PackageRosterRow.fromJson(Map<String, dynamic> j, {String? place}) {
    final st = _map(j['student']);
    return PackageRosterRow(
      enrollmentId: _int(j['id']),
      studentId: _int(st['user_id'] ?? st['id'] ?? j['student_id'] ?? j['user_id']),
      name: _str(st['name'] ?? j['name'] ?? j['student_name']),
      avatarUrl: _strOrNull(st['avatar_url'] ?? st['image_url'] ?? j['avatar_url'] ?? j['image_url']),
      status: _str(j['status']),
      position: _intOrNull(j['position']),
      joinedAt: teachersParseUtc(j['created_at'] ?? j['joined_at']),
      // a home package's address, sent to the owner and admins only; none yet = the student has not entered it
      contact: j['contact'] is Map ? SeatContact.fromJson(j['contact']) : null,
      place: _strOrNull(j['place']) ?? place,
      times: j['times'] is List ? PackageTime.listFrom(j['times']) : null,
      declineReason: _strOrNull(j['decline_reason']),
      byParent: j['by_parent'] == true,
      parentName: _strOrNull(_map(j['parent'])['name'] ?? j['parent_name']),
    );
  }

  /// D-2936 / D-2940: the weekly times the student chose, the decline reason, and a booking a linked parent made.
  final List<PackageTime>? times;
  final String? declineReason;
  final bool byParent;
  final String? parentName;

  /// The row's own id (the accept / decline of a request, D-2920).
  final int enrollmentId;
  final int studentId;
  final String name;
  final String? avatarUrl;

  /// … | requested (a booking waiting for my yes, D-2920) | approved (accepted, not paid yet) | declined
  final String status;
  final int? position;
  final DateTime? joinedAt;

  /// The home visit address (null = none sent) and the package's place (`center` | `home`; the roster answer's).
  final SeatContact? contact;
  final String? place;
}

List<PackageRosterRow> packageRosterFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  final place = raw is Map ? _strOrNull(raw['place']) : null;
  return [for (final m in _maps(items)) PackageRosterRow.fromJson(m, place: place)];
}

/// A package payment that arrived with no seat to give, so the money goes back (GET /admin/packages/refunds-due;
/// D-1640). [reason] is `left` | `closed` | `duplicate`.
class PackageRefundDue {
  const PackageRefundDue({
    required this.paymentId,
    required this.packageId,
    required this.packageTitle,
    required this.studentId,
    required this.studentName,
    required this.amount,
    required this.currency,
    this.provider = '',
    this.gatewayId,
    required this.reason,
    this.paidAt,
  });

  factory PackageRefundDue.fromJson(Map<String, dynamic> j) {
    final pkg = _map(j['package']), st = _map(j['student']);
    return PackageRefundDue(
      paymentId: _int(j['payment_id'] ?? j['id']),
      packageId: _int(pkg['id']),
      packageTitle: _str(pkg['title']),
      studentId: _int(st['user_id'] ?? st['id']),
      studentName: _str(st['name']),
      amount: _dbl(j['amount']),
      currency: _str(j['currency']),
      provider: _str(j['provider']),
      gatewayId: _strOrNull(j['gateway_id']),
      reason: _str(j['reason']),
      paidAt: teachersParseUtc(j['paid_at']),
    );
  }

  final int paymentId, packageId, studentId;
  final String packageTitle, studentName, currency, provider, reason;
  final double amount;
  final String? gatewayId;
  final DateTime? paidAt;
}

List<PackageRefundDue> packageRefundsFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [for (final m in _maps(items)) PackageRefundDue.fromJson(m)];
}

/// Why the payment is owed back, as one plain sentence.
String packageRefundReasonText(String reason) => switch (reason) {
      'left' => _t('الطالب طلع من الباقة قبل ما توصل الدفعة.', 'The student left the package before the payment arrived.'),
      'closed' => _t('انقفلت الباقة قبل ما توصل الدفعة.', 'The package was closed before the payment arrived.'),
      'duplicate' => _t('الطالب دفع لمقعد مدفوع من قبل.', 'The student paid for a seat that was already paid.'),
      _ => _t('هالدفعة ما أعطت مقعد.', 'This payment gave no seat.'),
    };

List<TeacherPackage> packagesFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [for (final m in _maps(items)) TeacherPackage.fromJson(m)];
}

// ── the teacher's dashboard (GET /me/teacher/dashboard, V5 T4) ─────────────────

/// What one package earned: the teacher's net share of its paid seats (refunds left out).
class PackageEarnings {
  const PackageEarnings({this.total = 0, this.pending = 0, this.paidSeats = 0});

  factory PackageEarnings.fromJson(Object? raw) {
    final j = _map(raw);
    return PackageEarnings(total: _dbl(j['total']), pending: _dbl(j['pending']), paidSeats: _int(j['paid_seats']));
  }

  final double total, pending;
  final int paidSeats;
}

/// One package on the dashboard: its card (a [TeacherPackage] with the review fields), its students and earnings.
class TeacherDashboardPackage {
  const TeacherDashboardPackage({required this.package, this.students = 0, this.earnings = const PackageEarnings()});

  factory TeacherDashboardPackage.fromJson(Map<String, dynamic> j) => TeacherDashboardPackage(
        package: TeacherPackage.fromJson(j),
        students: _int(j['students']),
        earnings: PackageEarnings.fromJson(j['earnings']),
      );

  final TeacherPackage package;

  /// Active seats (the waiting list is the package's `waitlistCount`).
  final int students;
  final PackageEarnings earnings;
}

/// One bar of the earnings chart (`earnings.by_package[]`: only packages with a paid seat).
class PackageEarningRow {
  const PackageEarningRow({required this.packageId, this.title = '', this.currency = AppMarket.fallbackCurrency, this.total = 0, this.pending = 0, this.paidSeats = 0});

  factory PackageEarningRow.fromJson(Map<String, dynamic> j) => PackageEarningRow(
        packageId: _int(j['package_id']),
        title: _str(j['title']),
        currency: _str(j['currency']).isEmpty ? AppMarket.currencyCode : _str(j['currency']).toUpperCase(),
        total: _dbl(j['total']),
        pending: _dbl(j['pending']),
        paidSeats: _int(j['paid_seats']),
      );

  final int packageId;
  final String title, currency;
  final double total, pending;
  final int paidSeats;
}

/// One currency's earnings (`earnings.by_currency[]`, biggest total first).
class CurrencyEarning {
  const CurrencyEarning({required this.currency, this.total = 0, this.pending = 0, this.packagesTotal = 0, this.paidSeats = 0});

  factory CurrencyEarning.fromJson(Map<String, dynamic> j) => CurrencyEarning(
        currency: _str(j['currency']).isEmpty ? AppMarket.currencyCode : _str(j['currency']).toUpperCase(),
        total: _dbl(j['total']),
        pending: _dbl(j['pending']),
        packagesTotal: _dbl(j['packages_total']),
        paidSeats: _int(j['paid_seats']),
      );

  final String currency;
  final double total, pending, packagesTotal;
  final int paidSeats;
}

class TeacherDashboard {
  const TeacherDashboard({
    this.packages = const [],
    this.students = 0,
    this.total = 0,
    this.pending = 0,
    this.packagesTotal = 0,
    this.byPackage = const [],
    this.byCurrency = const [],
    this.mainCurrency,
  });

  factory TeacherDashboard.fromJson(Object? raw) {
    final j = _map(raw);
    final e = _map(j['earnings']);
    return TeacherDashboard(
      packages: [for (final m in _maps(j['packages'])) TeacherDashboardPackage.fromJson(m)],
      students: _int(j['students']),
      total: _dbl(e['total']),
      pending: _dbl(e['pending']),
      packagesTotal: _dbl(e['packages_total']),
      byPackage: [for (final m in _maps(e['by_package'])) PackageEarningRow.fromJson(m)],
      byCurrency: [for (final m in _maps(e['by_currency'])) CurrencyEarning.fromJson(m)],
      mainCurrency: _str(e['currency']).isEmpty ? null : _str(e['currency']).toUpperCase(),
    );
  }

  final List<TeacherDashboardPackage> packages;

  /// Distinct students with an active seat in any of my packages.
  final int students;

  /// Everything earned (courses too) and the part not paid out yet; [packagesTotal] = the packages' share.
  final double total, pending, packagesTotal;
  final List<PackageEarningRow> byPackage;

  /// Earnings per currency; an old server sends none, so [earningsByCurrency] falls back to the single totals.
  final List<CurrencyEarning> byCurrency;
  final String? mainCurrency;

  /// One row per currency; the old totals as the only row when the server sent no `by_currency`.
  List<CurrencyEarning> get earningsByCurrency => byCurrency.isNotEmpty
      ? byCurrency
      : [CurrencyEarning(currency: currency, total: total, pending: pending, packagesTotal: packagesTotal)];

  /// The currency the totals are read in: the one most of the earning packages (else of all packages) use.
  String get currency {
    if (mainCurrency != null) return mainCurrency!;
    final counts = <String, int>{};
    final from = byPackage.isNotEmpty ? [for (final r in byPackage) r.currency] : [for (final p in packages) p.package.currency];
    for (final c in from) {
      counts[c] = (counts[c] ?? 0) + 1;
    }
    if (counts.isEmpty) return AppMarket.currencyCode;
    return (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  /// The chart compares like with like: every earning package in one currency.
  bool get chartable => byPackage.length >= 2 && byPackage.every((r) => r.currency == byPackage.first.currency);
}

/// An amount of money in the reader's language ("450 ر.س" / "SAR 450"); zero reads "0", never "free".
String packageMoneyText(double amount, String currency) {
  if (amount != 0) return packagePriceLabel(amount, currency);
  return moneyLabel(0, currency);
}

/// What the package wizard edits (POST / PUT /packages: the whole object).
class PackageDraft {
  PackageDraft({
    this.subject,
    this.title = '',
    this.description = '',
    this.goal = '',
    this.level = 'all',
    this.delivery = 'online',
    this.location = '',
    this.sessionsCount = 8,
    this.sessionMinutes = 60,
    this.startDate,
    this.schedule,
    this.maxStudents = 10,
    this.overbook = 'waitlist',
    this.overbookLimit,
    this.price = 0,
    // F09: a new package takes its course's currency (the wizard sets it); before that, the riyal
    this.currency = 'SAR',
    this.discountPercent = 0,
    this.durationWeeks,
    List<PackageOutlinePart>? outline,
    this.coverUrl,
    this.area,
    this.arrangeWithStudent = false,
    this.showPhone = false,
    this.courseId,
    this.mode,
    this.place,
    this.open = true,
    this.seats,
    this.groupType,
    this.timeMode,
    this.weeklySessions,
    List<PackageTime>? timeSlots,
    this.approval,
    this.saveCenterAddress = false,
  })  : outline = outline ?? [],
        timeSlots = timeSlots ?? [];

  /// Sensible defaults: the teacher's first subject, 8 sessions of an hour from next week, 10 seats with a waiting
  /// list, free until a price is typed.
  factory PackageDraft.defaults({List<String> subjects = const [], DateTime? today}) {
    final d = today ?? DateTime.now();
    return PackageDraft(
      subject: subjects.isEmpty ? null : subjects.first,
      startDate: DateTime(d.year, d.month, d.day).add(const Duration(days: 7)),
    );
  }

  /// An approved package's waiting edit is what the teacher keeps editing (V5, decision 11): the PUT replaces the
  /// waiting changes, so starting from the live copy would drop them.
  factory PackageDraft.of(TeacherPackage p) {
    final pending = p.pendingChanges;
    if (pending.isEmpty) return PackageDraft._of(p);
    final merged = <String, dynamic>{
      'id': p.id,
      'subject': p.subject,
      'title': p.title,
      'description': p.description,
      'goal': p.goal,
      'level': p.level,
      'delivery': p.delivery,
      'location': p.location,
      'sessions_count': p.sessionsCount,
      'session_minutes': p.sessionMinutes,
      'schedule': p.schedule,
      'start_date': p.startDate == null ? null : _ymd(p.startDate!),
      'max_students': p.maxStudents,
      'overbook': p.overbook,
      'overbook_limit': p.overbookLimit,
      'price': p.price,
      'currency': p.currency,
      'discount_percent': p.discountPercent,
      'duration_weeks': p.durationWeeks,
      'outline': [for (final o in p.outline) o.toJson()],
      'cover_url': p.coverUrl,
      'status': p.status,
      'area_id': p.hub.areaId,
      'arrange_with_student': p.hub.arrangeWithStudent,
      'show_phone': p.hub.showPhone,
      ...pending,
    };
    final d = PackageDraft._of(TeacherPackage.fromJson(merged)).._takeOffer(p.offer, p);
    // the waiting edit names its area by id only: the live one's name when it is the same
    if (d.area != null && d.area!.id == p.hub.areaId) d.area = TeacherArea.of(p.hub);
    return d;
  }

  factory PackageDraft._of(TeacherPackage p) => PackageDraft._plain(p).._takeOffer(p.offer, p);

  /// The offer's fields (D-2930): type, place (agreed included), time mode, weekly number, times, approval, the
  /// centre address. A recorded package has none.
  void _takeOffer(PackageOffer o, TeacherPackage p) {
    editing = true;
    // D-2938: what the package stores goes back untouched unless the teacher moves the switch
    storedApproval = o.approvalStoredKnown ? o.approvalStored : o.approval;
    sendStoredAsIs = o.approvalStoredKnown;
    if (p.isRecorded) return;
    groupType = o.groupType;
    if (p.mode == 'in_person' && o.place != null) place = o.place;
    timeMode = o.timeMode;
    weeklySessions = o.weeklySessions;
    timeSlots
      ..clear()
      ..addAll(o.timeSlots);
    approval = o.approval;
    if (place == 'agreed') arrangeWithStudent = true;
    final addr = o.placeAddress?.trim() ?? '';
    if (place == 'center' && addr.isNotEmpty) location = addr;
    centerId = place == 'center' ? p.centerId : null;
  }

  factory PackageDraft._plain(TeacherPackage p) => PackageDraft(
        subject: p.subject,
        title: p.title,
        description: p.description,
        goal: p.goal,
        level: p.level,
        delivery: p.delivery,
        location: p.location ?? '',
        sessionsCount: p.sessionsCount,
        sessionMinutes: p.sessionMinutes,
        startDate: p.startDate,
        schedule: p.schedule == null ? null : Map<String, dynamic>.from(p.schedule!),
        maxStudents: p.maxStudents,
        overbook: p.overbook,
        overbookLimit: p.overbookLimit,
        price: p.price,
        currency: p.currency,
        discountPercent: p.discountPercent ?? 0,
        durationWeeks: p.durationWeeks,
        outline: [for (final o in p.outline) PackageOutlinePart(title: o.title, points: [...o.points])],
        coverUrl: p.coverUrl,
        area: TeacherArea.of(p.hub),
        arrangeWithStudent: p.hub.arrangeWithStudent,
        showPhone: p.hub.showPhone,
        courseId: p.courseId,
        mode: p.mode,
        place: p.place,
        open: p.isOpenNow,
        seats: p.isRecorded ? null : p.maxStudents,
      );

  /// Courses → packages: the course (never changes after the first save), how it is taught, where (in person only:
  /// center | home | agreed, D-2934), the "open now" switch (create only), and the seats (null = recorded: none).
  int? courseId;
  String? mode, place;
  bool open;
  int? seats;

  /// D-2933 .. D-2938: individual | group (null = not chosen: group, or individual at the student's home), fixed |
  /// slots | agreed, the weekly number (individual), the teacher's listed times (slots), auto | approve (null = the
  /// default below), and "save this as my centre address" (the profile has none).
  String? groupType, timeMode;
  int? weeklySessions;
  final List<PackageTime> timeSlots;
  String? approval;
  bool saveCenterAddress;

  /// The teacher's centre the package is given at (plan W32), with what is known of it; null = the typed address.
  /// [centersKnown]: the server has the centres, so «no centre» is said too. Without either the key is left out.
  int? centerId;
  TeachCenter? center;
  bool centersKnown = false;

  /// An edit of a saved package ([PackageDraft.of]): its stored approval ([storedApproval], null = not set: the
  /// teacher's policy decides) is sent back as it is until the teacher moves the switch ([approvalTouched]).
  /// [sendStoredAsIs] = the server told the stored value (`offer.approval_stored`); otherwise the key is left out of
  /// the PUT and the server keeps what it has.
  bool editing = false;
  String? storedApproval;
  bool sendStoredAsIs = false;
  bool approvalTouched = false;

  /// The teacher moved the approval switch.
  void setApproval(bool on) {
    approval = on ? 'approve' : 'auto';
    approvalTouched = true;
  }

  /// The teacher's per-mode policy (GET /me/teacher/seat-policy: online | in_person | home → auto | approve), the
  /// default of a new package's approval. Never sent.
  Map<String, String> approvalPolicy = const {};

  /// The package's type: null for recorded (or no mode yet).
  String? get kind => mode == null || mode == 'recorded' ? null : (groupType ?? (place == 'home' ? 'individual' : 'group'));
  bool get isIndividual => kind == 'individual';

  /// The time mode that is sent: a group's fixed schedule; an individual's «who sets the times» (D-3101, D-3107):
  /// fixed (the teacher imposes them), agreed (the student proposes), else slots (the student picks from the
  /// teacher's free times, the default of a new package).
  String? get effectiveTimeMode => switch (kind) {
        null => null,
        'group' => 'fixed',
        _ => timeMode == 'fixed' || timeMode == 'agreed' ? timeMode : 'slots',
      };

  /// An individual package whose times the teacher imposes (D-3101): one student in them, the weekly number is their
  /// count.
  bool get isIndividualFixed => isIndividual && effectiveTimeMode == 'fixed';

  /// The weekly number of an individual package (2 until the teacher picks; the imposed times' count when fixed).
  int? get effectiveWeekly {
    if (!isIndividual) return null;
    if (isIndividualFixed) return timeSlots.isEmpty ? 1 : (timeSlots.length > kPackageMaxWeekly ? kPackageMaxWeekly : timeSlots.length);
    return weeklySessions ?? kPackageDefaultWeekly;
  }

  /// The teacher must approve whatever the switch says: the student proposes the times (D-2936).
  bool get approvalForced => effectiveTimeMode == 'agreed';

  /// The policy mode of this package (the seat policy page's three cards).
  String get _policyMode => mode == 'in_person' ? (place == 'home' || place == 'agreed' ? 'home' : 'in_person') : 'online';

  /// The approval switch is shown: not for a recorded package (it is booked at once), and not while the requests are
  /// switched off (kill switch `courses.seat_requests`) unless agreed times force it.
  bool get approvalShown => kind != null && (approvalForced || !seatRequestsOff());

  /// auto | approve as shown (D-2938): a recorded package auto; forced by agreed times; else the teacher's choice
  /// (an edit starts on the package's own value); else his policy for the mode (only the modes he set); else approve
  /// at home / by agreement and auto for the rest. The kill switch `courses.seat_requests` only hides the switch:
  /// the server ignores the value while it is off, and a package keeps its own for when it is on again.
  String get effectiveApproval {
    if (kind == null) return 'auto';
    if (approvalForced) return 'approve';
    if (approval == 'approve' || approval == 'auto') return approval!;
    final p = approvalPolicy[_policyMode];
    if (p == 'approve' || p == 'auto') return p!;
    return mode == 'in_person' && (place == 'home' || place == 'agreed') ? 'approve' : 'auto';
  }

  String? subject;
  String title, description, goal, level, delivery, location;
  int sessionsCount, sessionMinutes;
  DateTime? startDate;
  Map<String, dynamic>? schedule;
  int maxStudents;
  String overbook;

  /// overbook = allow: extra seats (null = no limit).
  int? overbookLimit;
  double price;
  String currency;
  int discountPercent;

  /// V5: the length in weeks (null = not said) and the outline the wizard edits in place.
  int? durationWeeks;
  final List<PackageOutlinePart> outline;

  /// The cover shown now (the live one, or the one waiting for approval), and a newly picked image that is sent
  /// after the package is saved (POST /packages/{id}/cover needs its id). Never in [toJson].
  String? coverUrl;
  Uint8List? coverBytes;
  String? coverName;

  /// In person: the area (the students' area filter finds it), and "the place is agreed with each student".
  TeacherArea? area;
  bool arrangeWithStudent;

  /// The teacher's phone is given to the students who ask to agree with them on THIS package.
  bool showPhone;

  bool get needsLocation => delivery != 'online';

  /// The weekly number a new individual package starts with.
  static const int kPackageDefaultWeekly = 2;
  double get finalPrice => packageFinalPrice(price, discountPercent);

  /// The body of a package linked to a course (POST / PUT): no subject, the course gives it. [create] adds the course
  /// and the open switch (a PUT never changes the course).
  Map<String, dynamic> toLinkedJson({bool create = true}) {
    delivery = mode == 'in_person' ? 'offline' : 'online';
    final j = toJson()..remove('subject');
    j['mode'] = mode;
    j['place'] = mode == 'in_person' ? place : null;
    if (mode != 'in_person') {
      for (final k in ['location', 'area_id', 'arrange_with_student']) {
        j.remove(k);
      }
    } else {
      // D-2934 / D-2935: the centre has its address; home and agreed have none (agreed has no area either)
      j['arrange_with_student'] = place == 'agreed';
      j['location'] = place == 'center' && location.trim().isNotEmpty ? location.trim() : null;
      if (place == 'agreed') j['area_id'] = null;
      j['save_center_address'] = place == 'center' && centerId == null && saveCenterAddress;
      // the centre's own address and area go with it; a typed address stays the draft's for «another address»
      if (place == 'center' && centerId != null) {
        if (center?.address case final a?) j['location'] = a;
        if (center?.areaId case final a?) j['area_id'] = a;
      }
    }
    if (centersKnown || centerId != null) j['center_id'] = mode == 'in_person' && place == 'center' ? centerId : null;
    final tm = effectiveTimeMode;
    j['group_type'] = kind;
    j['time_mode'] = tm;
    j['weekly_sessions'] = effectiveWeekly;
    // the student's free choices (slots) or the teacher's imposed times (individual fixed, D-3101); a group sends none
    final listsTimes = tm == 'slots' || isIndividualFixed;
    j['time_slots'] = listsTimes ? [for (final s in sortPackageTimes(timeSlots)) s.toJson()] : <Map<String, dynamic>>[];
    // D-2938: an edit sends the stored approval untouched (or leaves it out) until the teacher moves the switch
    if (kind == null) {
      j['approval'] = 'auto';
    } else if (approvalForced) {
      j['approval'] = 'approve';
    } else if (editing && !approvalTouched) {
      if (sendStoredAsIs) {
        j['approval'] = storedApproval;
      } else {
        j.remove('approval');
      }
    } else {
      j['approval'] = effectiveApproval;
    }
    // D-2937: a one-to-one package has no waiting list (the times decide when it is full)
    if (kind == 'individual') {
      j['overbook'] = 'none';
      j['overbook_limit'] = null;
    }
    if (isIndividualFixed) {
      // D-3101: one student in the imposed times; another student at other times is another package
      j['max_students'] = 1;
    } else if (PackageSeatRule.usesSeats(mode)) {
      j['max_students'] = seats ?? maxStudents;
    } else {
      j.remove('max_students');
    }
    if (create) {
      j['course_id'] = courseId;
      j['open'] = open;
    }
    return j;
  }

  Map<String, dynamic> toJson() => {
        'subject': subject,
        'title': title.trim(),
        'description': description.trim(),
        'goal': goal.trim(),
        'level': level,
        'delivery': delivery,
        'location': needsLocation && location.trim().isNotEmpty ? location.trim() : null,
        'sessions_count': sessionsCount,
        'session_minutes': sessionMinutes,
        'schedule': schedule,
        'start_date': startDate == null ? null : _ymd(startDate!),
        'max_students': maxStudents,
        'overbook': overbook,
        'overbook_limit': overbook == 'allow' ? overbookLimit : null,
        'price': price,
        'currency': currency,
        'discount_percent': discountPercent <= 0 ? null : discountPercent,
        'duration_weeks': durationWeeks,
        // with the phone switched off the server answers `show_phone: false` for everybody: the key is left out, so a save
        // never wipes the teacher's own choice
        ...packageHubBody(
          areaId: needsLocation ? area?.id : null,
          clearArea: true,
          arrangeWithStudent: needsLocation && arrangeWithStudent,
          showPhone: packagesPhoneOff() ? null : showPhone,
        ),
        'outline': [
          for (final o in outline)
            if (o.title.trim().isNotEmpty || o.points.any((x) => x.trim().isNotEmpty)) o.toItem().toJson(),
        ],
      };
}

/// One part of the outline while the wizard edits it.
class PackageOutlinePart {
  PackageOutlinePart({this.title = '', List<String>? points}) : points = points ?? [];

  String title;
  final List<String> points;

  PackageOutlineItem toItem() => PackageOutlineItem(title: title, points: points);
}

/// The outline's problems (empty = fine): a part with points needs a title, and the server's limits.
String? packageOutlineError(List<PackageOutlinePart> outline) {
  if (outline.length > kPackageOutlineMaxParts) {
    return _t('المحتوى $kPackageOutlineMaxParts جزء على الأكثر', 'The outline has $kPackageOutlineMaxParts parts at most');
  }
  for (final o in outline) {
    if (o.points.length > kPackageOutlineMaxPoints) {
      return _t('الجزء $kPackageOutlineMaxPoints نقطة على الأكثر', 'A part has $kPackageOutlineMaxPoints points at most');
    }
    if (o.title.trim().isEmpty && o.points.any((x) => x.trim().isNotEmpty)) return _t('اكتب عنوان كل جزء', 'Give every part a title');
  }
  return null;
}

/// The package wizard's steps.
enum PackageStep { basics, cover, outline, schedule, price }

/// Field → problem for one step (empty = the step may be left). The ranges are the contract's (§2).
Map<String, String> packageStepErrors(PackageStep step, PackageDraft d, {DateTime? today, bool locked = false}) {
  final e = <String, String>{};
  switch (step) {
    case PackageStep.basics:
      if (d.subject == null || d.subject!.trim().isEmpty) e['subject'] = _t('اختر المادة', 'Choose the subject');
      if (d.title.trim().length < 3) e['title'] = _t('اكتب عنوان من 3 أحرف على الأقل', 'Write a title of at least 3 characters');
      if (d.title.trim().length > 200) e['title'] = _t('العنوان أطول من 200 حرف', 'The title is longer than 200 characters');
      if (d.description.trim().length > 4000) e['description'] = _t('الوصف أطول من 4000 حرف', 'The description is longer than 4000 characters');
      if (d.needsLocation && d.location.trim().isEmpty && d.area == null && !d.arrangeWithStudent) e['location'] = 'u6_wz_place_needed'.tr;
    case PackageStep.cover:
      if (d.coverBytes != null && d.coverBytes!.length > kPackageCoverMaxBytes) e['cover'] = _t('حجم الصورة أكبر من 5 ميجابايت', 'The image is larger than 5 MB');
    case PackageStep.outline:
      final w = d.durationWeeks;
      if (w != null && (w < kPackageMinWeeks || w > kPackageMaxWeeks)) e['duration_weeks'] = _t('المدة من 1 إلى 104 أسابيع', 'The length is 1 to 104 weeks');
      if (packageOutlineError(d.outline) case final o?) e['outline'] = o;
    case PackageStep.schedule:
      if (d.sessionsCount < 1 || d.sessionsCount > 200) e['sessions_count'] = _t('عدد الحصص من 1 إلى 200', 'Sessions run from 1 to 200');
      if (d.sessionMinutes < 15 || d.sessionMinutes > 240) e['session_minutes'] = _t('مدة الحصة من 15 إلى 240 دقيقة', 'A session lasts 15 to 240 minutes');
      if (d.startDate == null) {
        e['start_date'] = _t('اختر تاريخ البدء', 'Choose the start date');
      } else if (!locked) {
        final n = today ?? DateTime.now();
        if (d.startDate!.isBefore(DateTime(n.year, n.month, n.day))) e['start_date'] = _t('تاريخ البدء فات', 'The start date is in the past');
      }
    case PackageStep.price:
      if (d.price < 0) e['price'] = _t('السعر ما يقل عن صفر', 'The price cannot be below zero');
      if (d.price > 1000000) e['price'] = _t('السعر كبير مرة', 'The price is too high');
      if (d.discountPercent < 0 || d.discountPercent > 90) e['discount_percent'] = _t('الخصم من 0 إلى 90٪', 'The discount runs from 0 to 90 %');
      if (d.maxStudents < 1 || d.maxStudents > 500) e['max_students'] = _t('عدد الطلاب من 1 إلى 500', 'Students run from 1 to 500');
      if (d.overbook == 'allow' && d.overbookLimit != null && (d.overbookLimit! < 1 || d.overbookLimit! > 500)) {
        e['overbook_limit'] = _t('المقاعد الإضافية من 1 إلى 500، أو اتركها فاضية بدون حد',
            'Extra seats run from 1 to 500, or leave it blank for no limit');
      }
      if (!kPackageOverbook.contains(d.overbook)) e['overbook'] = _t('اختر وش يصير عند الاكتمال', 'Choose what happens when full');
  }
  return e;
}

/// Every step's problems at once (the Save button checks this).
Map<String, String> packageDraftErrors(PackageDraft d, {DateTime? today, bool locked = false}) => {
      for (final s in PackageStep.values) ...packageStepErrors(s, d, today: today, locked: locked),
    };

// ── discovery ────────────────────────────────────────────────────────────────

/// An area a person picked or a package is in: a city, or a whole governorate ([parentId] null).
class TeacherArea {
  const TeacherArea({required this.id, this.name = '', this.parentId, this.parentName = ''});

  static TeacherArea? of(PackageHubInfo h) {
    final PackageArea? a = h.area;
    if (a != null) return TeacherArea(id: a.id, name: a.name.text, parentId: a.parentId);
    return h.areaId == null ? null : TeacherArea(id: h.areaId!);
  }

  final int id;
  final String name, parentName;
  final int? parentId;

  /// "مدينة نصر، القاهرة"; an area known by its number only reads "the chosen area".
  String get label {
    final s = [name, parentName].where((x) => x.isNotEmpty).join(_t('، ', ', '));
    return s.isEmpty ? 'u6_area_saved'.tr : s;
  }
}

class TeacherFilters {
  const TeacherFilters({this.area, this.subject, this.gender, this.delivery, this.priceMin, this.priceMax, this.minRating, this.available = false, this.q = ''});

  static const TeacherFilters none = TeacherFilters();

  /// In-person packages of this area. The teachers' list has no area, so with one the page lists PACKAGES
  /// (GET /packages?area_id): [matchesPackage] applies the rest, and the rating is not asked.
  final TeacherArea? area;

  final String? subject, gender, delivery;
  final double? priceMin, priceMax, minRating;
  final bool available;
  final String q;

  /// How many filters are set (the search text is not a filter).
  int get count => [area, subject, gender, delivery, priceMin, priceMax, minRating].where((e) => e != null).length + (available ? 1 : 0);

  /// What GET /packages cannot filter by, checked here: the teacher's gender, the price, a free seat, the words.
  bool matchesPackage(TeacherPackage p) {
    final words = q.trim().toLowerCase();
    return (gender == null || p.teacher?.gender == null || p.teacher!.gender == gender) &&
        (priceMin == null || p.finalPrice >= priceMin!) &&
        (priceMax == null || p.finalPrice <= priceMax!) &&
        (!available || !p.isClosedFull || p.overbook == 'waitlist') &&
        (words.isEmpty || '${p.title} ${p.teacher?.name ?? ''}'.toLowerCase().contains(words));
  }

  TeacherFilters copyWith({
    Object? area = _keep,
    Object? subject = _keep,
    Object? gender = _keep,
    Object? delivery = _keep,
    Object? priceMin = _keep,
    Object? priceMax = _keep,
    Object? minRating = _keep,
    bool? available,
    String? q,
  }) =>
      TeacherFilters(
        area: area == _keep ? this.area : area as TeacherArea?,
        subject: subject == _keep ? this.subject : subject as String?,
        gender: gender == _keep ? this.gender : gender as String?,
        delivery: delivery == _keep ? this.delivery : delivery as String?,
        priceMin: priceMin == _keep ? this.priceMin : priceMin as double?,
        priceMax: priceMax == _keep ? this.priceMax : priceMax as double?,
        minRating: minRating == _keep ? this.minRating : minRating as double?,
        available: available ?? this.available,
        q: q ?? this.q,
      );

  Map<String, dynamic> toQuery({required int page, int size = 20}) => {
        if (subject != null) 'subject': subject,
        if (gender != null) 'gender': gender,
        if (delivery != null) 'delivery': delivery,
        if (priceMin != null) 'price_min': _num(priceMin!),
        if (priceMax != null) 'price_max': _num(priceMax!),
        if (minRating != null) 'min_rating': _num(minRating!),
        if (available) 'available': 'true',
        if (q.trim().isNotEmpty) 'q': q.trim(),
        'page': page,
        'size': size.clamp(1, 50),
      };

  static String _num(double v) => v == v.truncateToDouble() ? '${v.toInt()}' : '$v';
}

const Object _keep = Object();

class TeacherListPage {
  const TeacherListPage({required this.items, required this.total, required this.page});

  factory TeacherListPage.fromJson(Object? raw) {
    final j = _map(raw);
    final items = [for (final m in _maps(j['items'])) TeacherProfile.fromJson(m)];
    return TeacherListPage(items: items, total: _int(j['total'], items.length), page: _int(j['page'], 1));
  }

  final List<TeacherProfile> items;
  final int total, page;
}

/// GET /me/teachers: a teacher of mine with the packages I am in and the next session.
class MyTeacher {
  const MyTeacher({required this.teacher, this.activePackages = const [], this.nextSession, this.sessionsDone = 0, this.sessionsTotal = 0});

  /// The first active package's classes held, of how many; 0 of 0 when the server does not say (the bar is not drawn).
  final int sessionsDone, sessionsTotal;

  factory MyTeacher.fromJson(Map<String, dynamic> j) {
    final next = j['next_session'];
    return MyTeacher(
      teacher: TeacherProfile.fromJson(j['teacher'] is Map ? j['teacher'] : j),
      activePackages: [for (final p in _maps(j['active_packages'])) TeacherPackage.fromJson(p)],
      nextSession: next is Map ? teachersParseUtc(next['starts_at']) : teachersParseUtc(next),
      sessionsDone: _int(j['sessions_done']),
      sessionsTotal: _int(j['sessions_total']),
    );
  }

  final TeacherProfile teacher;
  final List<TeacherPackage> activePackages;
  final DateTime? nextSession;
}

List<MyTeacher> myTeachersFromJson(Object? raw) {
  final items = raw is Map ? raw['items'] : raw;
  return [for (final m in _maps(items)) MyTeacher.fromJson(m)];
}
