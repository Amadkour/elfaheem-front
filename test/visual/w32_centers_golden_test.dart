// VISUAL review renders (tag visual, not a CI suite) of the teachers' centres (W32): the page, the form, the similar-name
// choice, the search and the admins' queue, in Arabic at 390 and 1366 px.
//
//   flutter test test/visual/w32_centers_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/teachers/centers/center_form_sheet.dart';
import 'package:flutter_education_app/features/teachers/centers/center_links_admin.dart';
import 'package:flutter_education_app/features/teachers/centers/center_search_sheet.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_models.dart';
import 'package:flutter_education_app/features/teachers/centers/centers_page.dart';
import 'package:flutter_test/flutter_test.dart';

import '../ui/w32_centers_test.dart' show FakeCenters, centerRequests, centerSamples;
import 'redesign/kit_golden_harness.dart';

const _sizes = [Size(390, 844), Size(1366, 900)];

Future<void> _settle(WidgetTester t) async {
  for (var i = 0; i < 14; i++) {
    await t.pump(const Duration(milliseconds: 60));
  }
}

Future<void> _shot(WidgetTester t, String name, Widget Function() build, {Future<void> Function(BuildContext)? open, Future<void> Function()? then, bool grow = false}) async {
  final storage = await kitGoldenSetUp();
  await kitRender(t, 'w32/$name', build,
      storage: storage, sizes: _sizes, modes: const [false], langs: const ['ar'], grow: grow, scaffold: false, root: open != null, act: (t) async {
    await _settle(t);
    if (open != null) {
      open(t.element(find.byType(TeacherCentersPage)));
      await _settle(t);
    }
    if (then != null) await then();
    await _settle(t);
  });
}

void main() {
  Widget page() => TeacherCentersPage(api: FakeCenters(items: centerSamples));
  testWidgets('page', (t) => _shot(t, 'page', page, grow: true));
  testWidgets('empty', (t) => _shot(t, 'empty', () => TeacherCentersPage(api: FakeCenters())));
  testWidgets('form', (t) => _shot(t, 'form', page, open: (c) => showCenterForm(c, api: FakeCenters())));
  testWidgets('form per day', (t) => _shot(t, 'form_days', page, open: (c) => showCenterForm(c, center: centerSamples[1], api: FakeCenters()), then: () async {
        await t.ensureVisible(find.byKey(const ValueKey('center.per_day')));
      }));
  testWidgets('similar', (t) => _shot(t, 'similar', page,
      open: (c) => showCenterForm(c,
          api: FakeCenters()
            ..createError = const ApiException(statusCode: 409, code: 'center_similar', message: 'فيه مركز باسم قريب: هو واحد منها؟', body: {
              'detail': {'code': 'center_similar', 'message': 'فيه مركز باسم قريب: هو واحد منها؟', 'matches': [{'id': 7, 'name': 'مركز النور', 'area': 'الرياض'}, {'id': 8, 'name': 'مركز النور للتدريب', 'link_status': 'pending'}]}
            })), then: () async {
        await t.enterText(find.descendant(of: find.byKey(const ValueKey('center.name')), matching: find.byType(EditableText)), 'مركز النور');
        await t.enterText(find.descendant(of: find.byKey(const ValueKey('center.address')), matching: find.byType(EditableText)), 'حي العليا');
        await t.tap(find.byKey(const ValueKey('center.save')));
      }));
  testWidgets('search', (t) => _shot(t, 'search', page,
      open: (c) => showCenterSearch(c, api: FakeCenters(found: const [CenterMatch(id: 7, name: 'مركز النور', area: 'الرياض'), CenterMatch(id: 8, name: 'مركز النور للتدريب', area: 'جدة')])), then: () async {
        await t.enterText(find.descendant(of: find.byKey(const ValueKey('center.search')), matching: find.byType(EditableText)), 'النور');
        await _settle(t);
        await t.tap(find.byKey(const ValueKey('center.join.7')));
      }));
  testWidgets('admin', (t) => _shot(t, 'admin', () => CenterLinksAdminPage(api: FakeCenters(requests: centerRequests))));
}
