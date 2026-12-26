// Where a signed-out start lands (pure, unit-tested in test/ui/onboarding_start_route_test.dart).
//
//   signed in                      -> null (the usual role home, unchanged)
//   a link / URL entry             -> null (the router / resolveWebEntry decide, as before)
//   web, no URL                    -> /login (the website already did the pitch)
//   app, onboarding not seen       -> /onboarding
//   app, onboarding seen           -> /guest-search (it has Log in / Create account)
library;

String? decideSignedOutStart({
  required bool isAuthenticated,
  required bool isWeb,
  required bool onboardingSeen,
  required bool hasEntryLink,
}) {
  if (isAuthenticated || hasEntryLink) return null;
  if (isWeb) return '/login';
  return onboardingSeen ? '/guest-search' : '/onboarding';
}

/// The filters of an `/explore?subject=&level=&stage_id=&grade_id=&mode=&lang=` URL; `course=` opens that one course for a student, and
/// `package=` that course's package booking on top of it (the landing's «احجز», D-3104).
class ExploreRequest {
  const ExploreRequest({this.subject, this.level, this.stageId, this.gradeId, this.mode = 'any', this.lang, this.course, this.package});

  final int? subject;
  final int? level;

  /// The stage / grade picked on the landing («شوف كل الدورات»): the course filters' own ids (GET /edu/catalog).
  final int? stageId, gradeId;

  /// The landing's course rows (`/explore?course=12`): the course's student page with its booking, never its
  /// teacher's settings (the teacher's own `/courses/12`).
  final int? course;

  /// With [course]: the package whose booking opens on top of the subject page (D-3104).
  final int? package;
  final String mode; // any | online | center
  final String? lang; // ar | en

  /// The category to open: the level when there is one, else the subject.
  int? get categoryId => level ?? subject;

  /// The explorer's start filters (CourseFilters.fromQuery), null = none.
  Map<String, dynamic>? get filters =>
      stageId == null && gradeId == null ? null : {'stage_id': ?stageId, 'grade_id': ?gradeId};

  static bool matches(String? route) => route != null && (Uri.tryParse(route)?.path == '/explore');

  static ExploreRequest parse(String? route) {
    final q = Uri.tryParse(route ?? '')?.queryParameters ?? const <String, String>{};
    final mode = q['mode'];
    final lang = q['lang'];
    return ExploreRequest(
      subject: int.tryParse(q['subject'] ?? ''),
      level: int.tryParse(q['level'] ?? ''),
      stageId: int.tryParse(q['stage_id'] ?? ''),
      gradeId: int.tryParse(q['grade_id'] ?? ''),
      course: int.tryParse(q['course'] ?? ''),
      package: int.tryParse(q['package'] ?? ''),
      mode: (mode == 'online' || mode == 'center') ? mode! : 'any',
      lang: (lang == 'ar' || lang == 'en') ? lang : null,
    );
  }
}

/// `/start/institution` (the landing's "register my institution" link).
bool isInstitutionRoute(String? route) => route != null && Uri.tryParse(route)?.path == '/start/institution';

/// The role a `/register?role=teacher` URL asks to preselect.
String? registerRoleFromRoute(String? route) {
  final u = Uri.tryParse(route ?? '');
  if (u == null || u.path != '/register') return null;
  final r = u.queryParameters['role'];
  return (r == 'teacher' || r == 'student' || r == 'parent') ? r : null;
}
