// QA flow F19 (D-2930 family): the front's side of the kill switches and the policy defaults, on plain values.
//
//   * the package form's approval as sent (PackageDraft.effectiveApproval / toLinkedJson): prefilled from the policy
//     GET /me/teacher/seat-policy returns, the D-2938 default, and what an edit sends while `courses.seat_requests`
//     is off
//   * the subject page's one primary action (subjectPrimaryAction) with the platform booking (`booking`) off
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/seats/seat_models.dart' show SeatsApi, kSeatRequestsFeature;
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart'
    show SubjectPrimary, subjectPrimaryAction;
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show PackageDraft;

/// What GET /me/teacher/seat-policy answers for a teacher who set only the centre to approve (the server fills every
/// mode not set with "approve", seat_requests.policy_view).
const Map<String, String> kPolicyCentreOnly = {'in_person': 'approve', 'home': 'approve', 'online': 'approve'};

/// What the package form keeps of that answer (D-2985): only the modes in `explicit`.
final Map<String, String> kExplicitCentreOnly =
    SeatsApi.explicitPolicyOf({'policy': kPolicyCentreOnly, 'explicit': ['in_person']});

PackageDraft draft({required String mode, String? place, String? groupType, String? approval}) =>
    PackageDraft(courseId: 1, mode: mode, place: place, groupType: groupType, approval: approval, title: 'x');

void main() {
  setUp(() => AppConfig.disableList = []);
  tearDown(() => AppConfig.disableList = []);

  group('approval prefill (D-2938)', () {
    test('centre policy approve: a new centre package is sent approve', () {
      final d = draft(mode: 'in_person', place: 'center', groupType: 'group')..approvalPolicy = kExplicitCentreOnly;
      expect(d.effectiveApproval, 'approve');
      expect(d.toLinkedJson()['approval'], 'approve');
    });

    test('a live group package of a teacher who only set the centre is sent auto (default for the rest)', () {
      final d = draft(mode: 'live', groupType: 'group')..approvalPolicy = kExplicitCentreOnly;
      expect(d.effectiveApproval, 'auto', reason: 'the policy GET fills unset modes with approve');
    });

    test('no policy loaded: approve at home / by agreement, auto at the centre', () {
      expect(draft(mode: 'in_person', place: 'agreed', groupType: 'group').effectiveApproval, 'approve');
      expect(draft(mode: 'in_person', place: 'center', groupType: 'group').effectiveApproval, 'auto');
    });

    test('agreed times are always sent approve, even with seat requests off', () {
      AppConfig.disableList = [kSeatRequestsFeature];
      // D-3101: a new individual package starts on slots; the student proposing his times is chosen
      final d = draft(mode: 'live', groupType: 'individual')..timeMode = 'agreed';
      expect(d.effectiveTimeMode, 'agreed');
      expect(d.toLinkedJson()['approval'], 'approve');
    });

    test('editing a package stored approve while seat requests are off keeps approve', () {
      AppConfig.disableList = [kSeatRequestsFeature];
      final d = draft(mode: 'in_person', place: 'center', groupType: 'group', approval: 'approve');
      expect(d.toLinkedJson(create: false)['approval'], 'approve',
          reason: 'the switch is off now; the teacher\'s choice must survive for when it comes back');
    });
  });

  group('platform booking off (D-2932)', () {
    test('a course sold by package keeps «اختر باقة»', () {
      expect(
          subjectPrimaryAction(
              sellsByPackage: true,
              anyPackageOpen: true,
              hasBooking: false,
              bookable: false,
              canEnroll: true,
              entryGate: false,
              bookingNote: false),
          SubjectPrimary.choosePackage);
    });

    test('an ordinary course with booking off: no «احجز المادة», the course join stays', () {
      expect(
          subjectPrimaryAction(
              sellsByPackage: false,
              anyPackageOpen: false,
              hasBooking: false,
              bookable: false,
              canEnroll: true,
              entryGate: false,
              bookingNote: false),
          SubjectPrimary.join);
    });
  });
}
