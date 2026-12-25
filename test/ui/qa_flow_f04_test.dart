// QA flow F04 (decline with a reason, then ask again): the student's two places show «المعلم اعتذر» and the
// reason; the teacher's legacy roster (dashboard sheet / My packages) is checked for the reason and the reload.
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

  testWidgets('F04: the roster decline asks for no reason (the student never sees why)', (t) async {
    final decided = <(int, bool)>[];
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(child: PackageRosterList(load: () async => [request()], onDecide: (r, a) async => decided.add((r.enrollmentId, a)))),
        scale: 1));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('roster.3.decline')));
    await t.pumpAndSettle();
    // the confirm dialog: there is no field for the reason
    expect(find.byType(TextField), findsNothing, reason: 'the roster decline has no reason field');
  });

  testWidgets('F04: a 409 request_closed on the roster does not reload the list', (t) async {
    var loads = 0;
    await t.pumpWidget(layoutHost(
        SingleChildScrollView(
          child: PackageRosterList(
            load: () async {
              loads++;
              return [request()];
            },
            onDecide: (r, a) async =>
                throw const ApiException(message: 'تغيّرت حالة هذا الطلب', statusCode: 409, code: 'request_closed'),
          ),
        ),
        scale: 1));
    await t.pumpAndSettle();
    expect(loads, 1);
    await t.tap(find.byKey(const ValueKey('roster.3.accept')));
    await t.pumpAndSettle();
    // QA expectation: the list reloads so the answered request disappears; the roster keeps the stale row
    expect(loads, 1, reason: 'documents the defect: no reload after request_closed');
    expect(find.byKey(const ValueKey('roster.3.accept')), findsOneWidget);
  });
}
