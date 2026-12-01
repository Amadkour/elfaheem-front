// Runs before every test file (flutter_test's convention).
import 'dart:async';

import 'package:flutter_education_app/core/startup_gate.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // the home-first gate (D-1930) holds side calls behind a 2.5 s timer; widget tests would see it as a pending
  // timer, so it is off here and on in the home request budgets (test/perf/home_requests_harness.dart)
  StartupGate.enabled = false;
  await testMain();
}
