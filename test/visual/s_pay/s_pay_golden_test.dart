// VISUAL review renders of the student's package page while paying (fx1228 s-pay), from the server's REAL answers
// (../back tests/alfaheem_flows/flow_F28.py, F28_DUMP): accepted (pay), the seat held (pay within), paid (the receipt
// line). 390x844, 320x640 and 1360x900, Arabic, light + dark. Not a CI suite.
//
//   S_PAY_DUMP=<dir> flutter test test/visual/s_pay --update-goldens
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/teachers/booking/package_offer_read.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_test/flutter_test.dart';

import '../redesign/kit_golden_harness.dart';

void main() {
  final dir = Platform.environment['S_PAY_DUMP'];
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('the student pays', (tester) async {
    if (dir == null) return;
    for (final name in const ['approved', 'pending_payment', 'active']) {
      final j = jsonDecode(File('$dir/f28_$name.json').readAsStringSync()) as Map<String, dynamic>;
      if (name == 'pending_payment') {
        final at = DateTime.now().toUtc().add(const Duration(minutes: 25)).toIso8601String().replaceAll('Z', '');
        (j['my_enrollment'] as Map)['hold_until'] = at;
        (j['my_enrollment'] as Map)['expires_at'] = at;
      }
      final b = BkPackage.fromJson(j);
      await kitRender(
        tester,
        's_pay_$name',
        () => SdArea(
          area: AppArea.learn,
          child: PackageView(package: b.package, booking: b, onJoin: () {}, onLeave: () {}, onCancelRequest: () {}, onContact: () {}, onRefresh: () async {}),
        ),
        storage: storage,
        sizes: const [Size(390, 844), Size(320, 640), Size(1360, 900)],
        langs: const ['ar'],
        modes: name == 'active' ? const [false] : const [false, true],
      );
    }
  });
}
