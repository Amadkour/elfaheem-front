// lib/features/courses/course_setup.dart — who a course is for and where it is held (Learning Hub phase 3, D-1314).
// Plain values parsed from the course response (`targets`, `subject`, `delivery_mode`, `country_code`, `area`,
// `address`); no widget and no provider here, so the form, the course page and the tests share one parse.
library;

import 'package:flutter_education_app/config/app_config.dart';

String _s(dynamic v) => v == null ? '' : '$v';

/// The server's `program_kind` as one of course | subject | quran (anything else is a course).
String courseProgramKind(dynamic v) => v == 'quran' || v == 'subject' ? '$v' : 'course';

/// A study subject must serve at least one stage: one grade of it or the whole stage (every grade); the server
/// answers 422 `subject_target_required` otherwise.
bool subjectTargetsOk(String programKind, List<CourseTarget> targets) =>
    programKind != 'subject' || targets.any((t) => t.stageId > 0);

String _pick(String ar, String en) {
  final first = AppConfig.lang == 'ar' ? ar : en;
  return first.isNotEmpty ? first : (AppConfig.lang == 'ar' ? en : ar);
}

/// The kind written on a course's cover, the ONE rule of the teacher's home shelf and of My courses (QA29 D30): a study
/// subject is a subject however it is taught; a course sold by package, taught in person or both ways is a plain
/// "course" (its packages say live / recorded / in person); only an online course of one way names it. [type] empty =
/// the server did not say.
String courseKindLabel({required String programKind, String type = '', String deliveryMode = 'online', bool byPackage = false}) {
  if (programKind == 'subject') return 'hv2_kind_subject'.tr;
  if (byPackage || deliveryMode != 'online') return 'hv2_kind_course'.tr;
  return switch (type) {
    'live' => 'cd_kind_live'.tr,
    'recorded' => 'cd_kind_recorded'.tr,
    _ => 'hv2_kind_course'.tr,
  };
}

/// One audience of a course: a whole stage ([gradeId] null) or one grade of a stage.
class CourseTarget {
  const CourseTarget({
    required this.stageId,
    this.gradeId,
    this.stageAr = '',
    this.stageEn = '',
    this.gradeAr = '',
    this.gradeEn = '',
  });

  factory CourseTarget.fromJson(Map<String, dynamic> j) => CourseTarget(
        stageId: (j['stage_id'] as num?)?.toInt() ?? 0,
        gradeId: (j['grade_id'] as num?)?.toInt(),
        stageAr: _s(j['stage_ar']),
        stageEn: _s(j['stage_en']),
        gradeAr: _s(j['grade_ar']),
        gradeEn: _s(j['grade_en']),
      );

  final int stageId;
  final int? gradeId;
  final String stageAr, stageEn, gradeAr, gradeEn;

  bool get wholeStage => gradeId == null;
  String get stageName => _pick(stageAr, stageEn);
  String get gradeName => _pick(gradeAr, gradeEn);

  /// "Secondary - Grade 2", or the stage alone for a whole-stage target.
  String get label => wholeStage ? stageName : '$stageName - $gradeName';

  Map<String, dynamic> toJson() => {'stage_id': stageId, 'grade_id': gradeId};

  @override
  bool operator ==(Object other) => other is CourseTarget && other.stageId == stageId && other.gradeId == gradeId;
  @override
  int get hashCode => Object.hash(stageId, gradeId);
}

/// A named catalog row (a subject or an area).
class CourseNamed {
  const CourseNamed({required this.id, this.nameAr = '', this.nameEn = '', this.parent});

  static CourseNamed? from(dynamic j) {
    if (j is! Map || j['id'] == null) return null;
    return CourseNamed(
      id: (j['id'] as num).toInt(),
      nameAr: _s(j['name_ar']),
      nameEn: _s(j['name_en']),
      parent: CourseNamed.from(j['parent']),
    );
  }

  final int id;
  final String nameAr, nameEn;

  /// The level-1 area of a level-2 one.
  final CourseNamed? parent;
  String get name => _pick(nameAr, nameEn);
}

class CourseSetup {
  const CourseSetup({
    this.deliveryMode = 'online',
    this.countryCode,
    this.subject,
    this.area,
    this.address,
    this.targets = const [],
    this.programKind = 'course',
    this.joinByRequest = false,
    this.capacityOnline,
    this.capacityInPerson,
    this.inPersonPlace,
  });

  factory CourseSetup.fromJson(Map<String, dynamic> j) {
    final addr = (j['address'] as String?)?.trim();
    return CourseSetup(
      deliveryMode: const {'online', 'in_person', 'both'}.contains(j['delivery_mode']) ? '${j['delivery_mode']}' : 'online',
      countryCode: j['country_code'] as String?,
      subject: CourseNamed.from(j['subject']),
      area: CourseNamed.from(j['area']),
      address: addr == null || addr.isEmpty ? null : addr,
      targets: [
        for (final t in (j['targets'] as List? ?? const []))
          if (t is Map) CourseTarget.fromJson(Map<String, dynamic>.from(t)),
      ],
      programKind: courseProgramKind(j['program_kind']),
      joinByRequest: j['join_by_request'] == true,
      capacityOnline: _seats(j['capacity_online']),
      capacityInPerson: _seats(j['capacity_in_person']),
      inPersonPlace: const {'center', 'home', 'both'}.contains(j['in_person_place']) ? '${j['in_person_place']}' : null,
    );
  }

  static int? _seats(Object? v) => v is num && v > 0 ? v.toInt() : null;

  /// Seats by request (server 0227, lib/features/courses/seats/): students ask for a seat, remote or in person, and
  /// join once the teacher accepted. A capacity is the mode's seats (null = no limit). Read only while the kill
  /// switch `courses.seat_requests` is on.
  final bool joinByRequest;
  final int? capacityOnline, capacityInPerson;

  /// course | subject | quran (D-1343: a Quran program is a course with `program_kind = 'quran'`; home v2: a study
  /// subject is a course with `program_kind = 'subject'` that serves at least one grade).
  final String programKind;

  /// online | in_person | both.
  final String deliveryMode;
  final String? countryCode;
  final CourseNamed? subject, area;

  /// Only for the teacher, admins and enrolled students (the server leaves it out otherwise).
  final String? address;
  final List<CourseTarget> targets;

  bool get inPerson => deliveryMode != 'online';

  /// Where the in-person class happens: `center`, `home` or `both` (null = not said: the centre). For a course sold by
  /// package the server derives it from the open packages (D-2480).
  final String? inPersonPlace;

  /// The short place names of the badge, only the places that exist: «في المركز», «في المنزل» (none for a remote course).
  List<String> get placeBits => !inPerson
      ? const []
      : [
          if (inPersonPlace != 'home') 'ip_at_center'.tr,
          if (inPersonPlace == 'home' || inPersonPlace == 'both') 'ip_badge_home_short'.tr,
        ];

  /// Nothing to show: an older server, or a course that has none of it.
  bool get isEmpty => targets.isEmpty && subject == null && area == null && !inPerson;
}
