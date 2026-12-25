// QA flow F01 (fx1226/int): the package a teacher saved is exactly what a guest and a student see. The fixture is the
// REAL visitor payload of GET /api/v1/courses/{id}/packages from the back flow script
// (back tests/alfaheem_flows/flow_F01.py, F01_DUMP=…): «البيت», group, at the centre, 222 SAR, 10 seats, auto.
// Checks: the parse, the card (title, price, «احجز», no platform «مع مجموعة / فردي» choice, the address hidden), the
// subject page's one primary action, every screen size, ar / en, text scale 1.3.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_packages_section.dart';
import 'package:flutter_education_app/features/courses/student/details/course_detail_screen.dart' show SubjectPrimary, subjectPrimaryAction;
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart' show packagePriceLabel;
import 'package:flutter_test/flutter_test.dart';

import '../ui/layout_harness.dart';

const _visitorPayload = r'''{"items": [{"id": 1, "teacher_id": 2, "teacher": {"user_id": 2, "name": "f01_teacher", "avatar_url": null, "gender": null}, "subject": null, "title": "البيت", "description": null, "goal": null, "level": "all", "delivery": "offline", "location": null, "sessions_count": 8, "session_minutes": 60, "schedule": null, "series_id": null, "start_date": "2026-12-25", "max_students": 10, "overbook": "none", "overbook_limit": null, "price": 222.0, "currency": "SAR", "discount_percent": null, "final_price": 222.0, "status": "published", "seats_taken": null, "waitlist_count": null, "full": false, "seats_left": null, "my_enrollment": null, "retry_payment": false, "created_at": "2026-12-25T15:45:50.740606", "area": null, "area_id": null, "arrange_with_student": false, "show_phone": false, "hold_policy": null, "cover_url": null, "duration_weeks": null, "outline": [], "review_status": null, "review_reason": null, "review_submitted_at": null, "review_decided_at": null, "approved": true, "has_pending_changes": false, "pending_changes": null, "course_id": 1, "course": {"id": 1, "name_ar": "كيمياء", "name_en": "كيمياء", "subject": null, "subject_ar": null, "subject_en": null, "booking_closed": false, "is_published": true}, "mode": "in_person", "place": "center", "seats_total": 10, "state": "open", "is_open": true, "course_closed": false, "deletable": null, "subject_ar": null, "subject_en": null, "offer": {"group_type": "group", "place": "center", "place_address": null, "place_address_hidden": true, "area": null, "time_mode": "fixed", "weekly_sessions": 1, "time_slots": [], "slots_free": null, "approval": "auto", "tz": "Africa/Cairo"}, "needs_contact": false, "needs_approval": false}], "course_closed": false, "sells_by_package": true, "booking_state": "open"}''';

BkCoursePackages _read() => BkCoursePackages.fromJson(jsonDecode(_visitorPayload));

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('the server payload parses into one open package «البيت» at 222', () {
    final l = _read();
    expect(l.list.sellsByPackage, isTrue);
    expect(l.list.items.length, 1);
    final p = l.list.items.single;
    expect(p.title, 'البيت');
    expect(p.finalPrice, 222);
    expect(p.state, 'open');
    expect(l.cheapestOpen?.id, p.id);
    final o = l.byId[p.id]!.offer!;
    expect(o.groupType, 'group');
    expect(o.place, 'center');
    expect(l.byId[p.id]!.approves, isFalse);
  });

  test('a course sold by package: the subject page offers «اختر باقة», never the platform booking', () {
    final a = subjectPrimaryAction(
        sellsByPackage: true, anyPackageOpen: true, hasBooking: false, bookable: true, canEnroll: true, entryGate: false, bookingNote: false);
    expect(a, SubjectPrimary.choosePackage);
  });

  testWidgets('the card: title, price, Book, no platform group / one-to-one choice', (tester) async {
    final l = _read();
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: CoursePackagesView(list: l.list, offers: l.byId, onBook: (_) {}))));
    await tester.pump();
    expect(find.text('البيت'), findsOneWidget);
    expect(find.text(packagePriceLabel(222, 'SAR')), findsOneWidget);
    expect(find.byKey(ValueKey('course.package.book.${l.list.items.single.id}')), findsOneWidget);
    for (final w in ['مع مجموعة', 'فردي؟', 'مع مجموعة أم فردي؟']) {
      expect(find.textContaining(w), findsNothing, reason: 'platform booking choice «$w» shown');
    }
    expect(find.textContaining('حي الروضة'), findsNothing, reason: 'the exact address is hidden from a visitor');
  });

  testWidgets('no overflow', (tester) async {
    await expectNoLayoutErrors(tester, () {
      final l = _read();
      return SingleChildScrollView(child: CoursePackagesView(list: l.list, offers: l.byId, onBook: (_) {}));
    });
  });
}
