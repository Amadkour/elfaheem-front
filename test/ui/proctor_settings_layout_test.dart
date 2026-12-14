import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings.dart';
import 'package:flutter_education_app/features/exams/proctor/proctor_settings_form.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

void main() {
  testWidgets('settings form: no overflow, open and locked', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          ProctorSettingsForm(options: ProctorOptions.preset('strict'), limits: const ProctorLimits(forced: {'leave'}), onChanged: (_) {}, adjustOpen: true),
          ProctorSettingsForm(options: ProctorOptions.preset('standard'), limits: const ProctorLimits(teacherCanChange: false), onChanged: (_) {}, adjustOpen: true),
          ProctorSettingsForm(options: ProctorOptions.off, limits: const ProctorLimits(allowLock: false, allowEvidencePhotos: false), onChanged: (_) {}, presetsOnly: true),
        ]),
      ),
    );
  });

  testWidgets('limits form: no overflow', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: Column(children: [
          ProctorLimitsForm(limits: const ProctorLimits(forced: {'device_check'}), onChanged: (_) {}),
          ProctorLimitsForm(limits: const ProctorLimits(), ceiling: const ProctorLimits(allowLock: false, forced: {'leave'}), onChanged: (_) {}),
        ]),
      ),
    );
  });
}
