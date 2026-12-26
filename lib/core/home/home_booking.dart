// lib/core/home/home_booking.dart: one open booking of a teacher's package on a home (D-3130).
//
// The rows come with the home's own call, never with a request of their own: GET /me/home `package_bookings` (the
// student's) and GET /parent/overview `children[].package_bookings` (each child's). At most three per student, what
// waits for a payment first, each with its ONE next step.
library;

import '../../config/app_config.dart';

/// What happens next: [pay], [confirm] (nothing left to pay), [blocked] (accepted, but it cannot be paid now),
/// [waitTeacher], [waitSeat].
enum HomeBookingStep { pay, confirm, blocked, waitTeacher, waitSeat }

class HomeBooking {
  const HomeBooking({
    required this.enrollmentId,
    required this.packageId,
    this.studentId,
    this.title = '',
    this.courseAr = '',
    this.courseEn = '',
    this.teacher = '',
    this.step = HomeBookingStep.waitTeacher,
    this.held = false,
    this.amount = 0,
    this.currency = '',
    this.deadline,
  });

  final int enrollmentId, packageId;
  final int? studentId;
  final String title, courseAr, courseEn, teacher, currency;
  final HomeBookingStep step;

  /// The seat is held for the payment (an automatic approval too): never said as «the teacher accepted».
  final bool held;
  final double amount;

  /// The payment's end (UTC); null when none.
  final DateTime? deadline;

  /// The family acts now (the rest waits for the teacher or a seat).
  bool get needsMe => step == HomeBookingStep.pay || step == HomeBookingStep.confirm;

  String get course {
    final ar = AppConfig.lang == 'ar';
    final first = ar ? courseAr : courseEn, other = ar ? courseEn : courseAr;
    return first.trim().isNotEmpty ? first : other;
  }

  /// The package's title, else its course's.
  String get name => title.trim().isNotEmpty ? title : course;

  static HomeBooking? tryParse(Object? v) {
    if (v is! Map) return null;
    int? id(Object? x) => x is num ? x.toInt() : int.tryParse('${x ?? ''}');
    final enrollment = id(v['enrollment_id']), package = id(v['package_id']);
    if (enrollment == null || package == null) return null;
    final course = v['course'] is Map ? v['course'] as Map : const {};
    final due = '${v['deadline'] ?? ''}';
    final zoned = due.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(due);
    return HomeBooking(
      enrollmentId: enrollment,
      packageId: package,
      studentId: id(v['student_id']),
      title: '${v['title'] ?? ''}',
      courseAr: '${course['name_ar'] ?? ''}',
      courseEn: '${course['name_en'] ?? ''}',
      teacher: '${v['teacher_name'] ?? ''}',
      step: switch ('${v['step']}') {
        'pay' => HomeBookingStep.pay,
        'confirm' => HomeBookingStep.confirm,
        'blocked' => HomeBookingStep.blocked,
        'wait_seat' => HomeBookingStep.waitSeat,
        _ => HomeBookingStep.waitTeacher,
      },
      held: '${v['status']}' == 'pending_payment',
      amount: v['amount'] is num ? (v['amount'] as num).toDouble() : double.tryParse('${v['amount'] ?? ''}') ?? 0,
      currency: '${v['currency'] ?? ''}',
      deadline: due.isEmpty ? null : DateTime.tryParse(zoned ? due : '${due}Z')?.toUtc(),
    );
  }

  /// [] for anything but a list, while packages are switched off, or from an older server.
  static List<HomeBooking> listOf(Object? v) =>
      v is List && !AppConfig.disableList.contains('packages') ? [for (final x in v) ?tryParse(x)] : const [];
}
