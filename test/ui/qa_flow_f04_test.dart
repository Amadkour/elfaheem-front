// QA flow F04 (decline with a reason, then ask again), round 2: the teacher's legacy roster (an older package with
// no course, from the dashboard sheet / My packages) asks the reason the student and the parent read, and reloads
// after any refusal so an answered request disappears. A course package's students are its course desk's bookings
// page (D-2943): flow_r2_teacher_test.dart checks that routing.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart' show PackageRosterList;
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  setUp(() => AppConfig.lang = 'ar');

  PackageRosterRow request() => PackageRosterRow.fromJson({
        'id': 9,
        'student': {'user_id': 3, 'name': 'سارة محمد'},
        'status': 'requested',
        'contact': {'name': 'سارة', 'phone': '+966 50 111 2222'},
      });

  testWidgets('F04: the roster decline asks for the reason and sends it', (t) async {
    final decided = <(int, bool, String?)>[];
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(
            child: PackageRosterList(load: () async => [request()], onDecide: (r, a, reason) async => decided.add((r.enrollmentId, a, reason)))),
        scale: 1));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('roster.3.decline')));
    await t.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget, reason: 'the reason field');
    await t.enterText(find.byType(TextField), 'الباقة اكتملت عندي');
    await t.tap(find.byKey(const ValueKey('seat_inbox.reason_confirm')));
    await t.pumpAndSettle();
    expect(decided.single, (9, false, 'الباقة اكتملت عندي'));
  });

  testWidgets('F04: a 409 request_closed on the roster reloads the list', (t) async {
    var loads = 0;
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(
          child: PackageRosterList(
            load: () async {
              loads++;
              return loads == 1 ? [request()] : const <PackageRosterRow>[];
            },
            onDecide: (r, a, reason) async =>
                throw const ApiException(message: 'تغيّرت حالة هذا الطلب', statusCode: 409, code: 'request_closed'),
          ),
        ),
        scale: 1));
    await t.pumpAndSettle();
    expect(loads, 1);
    await t.tap(find.byKey(const ValueKey('roster.3.accept')));
    await t.pumpAndSettle();
    expect(loads, 2, reason: 'the server\'s list after the refusal');
    expect(find.byKey(const ValueKey('roster.3.accept')), findsNothing);
  });
}
