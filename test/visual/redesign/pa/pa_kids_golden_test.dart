// Review renders of the parent's Children pages (Pa2Kids: list, detail, course, locked, consent, revoke) with the CAST
// family, 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/parent/005_* … 013_*. Not a CI suite.
//
//   flutter test test/visual/redesign/pa/pa_kids_golden_test.dart --update-goldens [--plain-name detail]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/data_lab/data_lab_models.dart';
import 'package:flutter_education_app/features/games/games_progress.dart';
import 'package:flutter_education_app/features/nahw/nahw_tab.dart';
import 'package:flutter_education_app/features/parent/pa_child_pages.dart';
import 'package:flutter_education_app/features/parent/parent_consent.dart';
import 'package:flutter_education_app/features/parent/parent_dashboard_screen.dart';
import 'package:flutter_education_app/features/parent/parent_overview.dart';
import 'package:flutter_education_app/features/quran/quran_progress.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/pa_fakes.dart';
import '../kit_golden_harness.dart';
import 'pa_golden_harness.dart';

void main() {
  late StorageService storage;
  setUp(() async => storage = await kitGoldenSetUp());

  Future<void> kidsTab(WidgetTester t) => paTap(t, const ValueKey('nav.children'));

  testWidgets('pa kids list', (t) => paRender(t, 'kids', () => const ParentDashboardScreen(), storage: storage, act: (t) async {
        // the Children tab in the sidebar (wide) or the bottom bar (phone): the home has the same word on cards
        final label = t.any(find.text('الأبناء')) ? 'الأبناء' : 'Children';
        final side = find.byKey(const ValueKey('app.shell.side'));
        final bar = t.any(side) ? side : find.byKey(const ValueKey('app.shell.bottom'));
        await t.tap(find.descendant(of: bar, matching: find.text(label)).first, warnIfMissed: false);
        for (var i = 0; i < 10; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
      }));
  testWidgets('pa kids detail', (t) => paRender(t, 'kid_detail', () => const ParentChildPage(childId: paReem), storage: storage, pushed: true));
  testWidgets('pa kids course', (t) => paRender(t, 'kid_course', () => ParentChildCoursePage(
        childId: paReem,
        childName: 'ريم العنزي',
        course: DlCourseBlock.fromJson((paProfile(paReem)['courses'] as List).first as Map<String, dynamic>),
        subject: ParentOverviewData.fromJson(paOverview()).children.first.pulse!.subjects.first,
        teachers: ParentOverviewData.fromJson(paOverview()).children.first.pulse!.teachers,
        withdrawn: DlProfile.fromJson(paProfile(paReem)).withdrawn,
      ), storage: storage, pushed: true));
  testWidgets('pa kids locked', (t) => paRender(t, 'kid_locked', () => const ParentChildGamesPage(studentId: paSara, studentName: 'سارة العنزي'), storage: storage, pushed: true));
  testWidgets('pa kids games', (t) => paRender(t, 'kid_games', () => const ParentChildGamesPage(studentId: paReem, studentName: 'ريم العنزي'), storage: storage, pushed: true));
  testWidgets('pa kids quran', (t) => paRender(t, 'kid_quran', () => const QuranProgressPage.child(childId: paReem, name: 'ريم العنزي'), storage: storage, pushed: true));
  testWidgets('pa kids nahw', (t) => paRender(t, 'kid_nahw', () => const ParentChildNahwPage(studentId: paFaisal, studentName: 'فيصل العنزي'), storage: storage, pushed: true));
  // a sheet is a route above the captured page: its content is drawn as the page
  testWidgets('pa kids consent', (t) => paRender(t, 'kid_consent', () => Builder(
          builder: (context) => Center(
              child: TextButton(
                  key: const ValueKey('ask'),
                  onPressed: () => showParentConsentDialog(context, childName: 'سارة العنزي', grade: 'الصف الرابع الابتدائي'),
                  child: const SizedBox(width: 40, height: 40)))),
      storage: storage, pushed: true, root: true, langs: const ['ar'], act: (t) => paTap(t, const ValueKey('ask'))));
  testWidgets('pa kids revoke', (t) => paRender(t, 'kid_revoke', () => const ParentRevokeSheet(childName: 'ريم العنزي'), storage: storage, pushed: true, langs: const ['ar']));
  // keeps the helper referenced (tab keys differ per shell kind)
  test('helper', () => kidsTab);
}
