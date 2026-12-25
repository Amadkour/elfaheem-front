// QA flow F08 (Alfaheem, D-2935): the package form's centre address, prefilled from the teacher profile (teacher A)
// or typed and saved to the profile (teacher B). Plain values: the form gets `defaultCenter` the way the page reads it
// from GET /me/teacher-profile, and the body is checked through `toLinkedJson`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/offer/offer_place_fields.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../ui/layout_harness.dart';
import '../ui/teachers_models_test.dart' show packageJson;

const _course = CourseBrief(id: 1, nameAr: 'دورة', modes: ['in_person'], places: ['center']);

PackageDraft _centreDraft() => PackageDraft.of(TeacherPackage.fromJson({...packageJson(), 'delivery': 'offline', 'location': null}))
  ..courseId = 1
  ..mode = 'in_person'
  ..groupType = 'group'
  ..place = 'center'
  ..location = '';

Future<void> _frames(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  late MyAuthProvider auth;
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() async {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    await storage.saveUser({'id': 7, 'name': 'T', 'gmail': 't@example.com', 'role': 'teacher'});
    auth = MyAuthProvider(storage: storage);
  });

  Future<void> pump(WidgetTester tester, Widget form) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 5200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: layoutHost(Scaffold(body: form), scale: 1, scaffold: false)));
    await _frames(tester);
  }

  testWidgets('A: the profile address is prefilled, editable, and the save switch is hidden', (tester) async {
    const addr = 'Olaya, Tahlia St, Riyadh';
    final d = _centreDraft();
    await pump(tester, PackageWizardForm(draft: d, course: _course, moreOpen: true, defaultCenter: addr, onSave: () {}));
    expect(d.location, addr);
    expect(find.text('pko_center_from_profile'.tr), findsOneWidget);
    expect(find.byKey(const ValueKey('package.save_center')), findsNothing);
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('package.location')), matching: find.byType(EditableText)), '$addr — hall 3');
    await _frames(tester, 4);
    expect(d.location, '$addr — hall 3');
    expect(find.text('pko_center_from_profile'.tr), findsNothing, reason: 'edited: no longer "from the profile"');
    final j = d.toLinkedJson();
    expect(j['location'], '$addr — hall 3');
    expect(j['save_center_address'], isFalse, reason: 'the edit is the package\'s only');
  });

  testWidgets('A: a profile that loads after the teacher typed does not overwrite the typed address', (tester) async {
    final d = _centreDraft();
    // the server said there is no centre address yet and the card can take one (GET /me/teacher/center-address
    // can_save, D-2979): the "save as my centre address" switch is offered
    await pump(tester, PackageWizardForm(draft: d, course: _course, moreOpen: true, canSaveCenter: true, onSave: () {}));
    expect(find.byKey(const ValueKey('package.save_center')), findsOneWidget);
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('package.location')), matching: find.byType(EditableText)), 'Typed');
    await _frames(tester, 4);
    await pump(tester, PackageWizardForm(draft: d, course: _course, moreOpen: true, defaultCenter: 'From profile', onSave: () {}));
    expect(d.location, 'Typed');
  });

  testWidgets('B: no profile address: Save shows the error under the field; ticked goes in the body', (tester) async {
    final d = _centreDraft()..title = 'Group B';
    var saved = 0;
    await pump(tester, PackageWizardForm(draft: d, course: _course, moreOpen: true, canSaveCenter: true, onSave: () => saved++));
    expect(d.location, isEmpty);
    expect(find.byKey(const ValueKey('package.save_center')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('package.save')));
    await tester.tap(find.byKey(const ValueKey('package.save')));
    await _frames(tester, 4);
    expect(saved, 0);
    expect(find.text('pko_address_required'.tr), findsOneWidget);
    await tester.enterText(find.descendant(of: find.byKey(const ValueKey('package.location')), matching: find.byType(EditableText)), 'Malqa, Riyadh');
    await _frames(tester, 4);
    await tester.ensureVisible(find.byKey(const ValueKey('package.save_center')));
    await tester.tap(find.byKey(const ValueKey('package.save_center')));
    await _frames(tester, 4);
    expect(d.saveCenterAddress, isTrue);
    expect(find.text('pko_address_required'.tr), findsNothing);
    final j = d.toLinkedJson();
    expect(j['location'], 'Malqa, Riyadh');
    await _frames(tester, 4);
    expect(j['save_center_address'], isTrue);
  });

  testWidgets('B: the server 422 field=location lands under the address field', (tester) async {
    final d = _centreDraft();
    await pump(tester, PackageWizardForm(draft: d, course: _course, moreOpen: true, errors: {packageErrorBlock('location'): 'Give the centre\'s address'}, onSave: () {}));
    expect(find.descendant(of: find.byKey(const ValueKey('package.location')), matching: find.text('Give the centre\'s address')), findsOneWidget);
  });

  testWidgets('the centre address block: no overflow', (tester) async {
    await expectNoLayoutErrors(tester, () => PackageCenterAddress(controller: TextEditingController(text: 'حي العليا، شارع التحلية، الرياض ' * 4), onChanged: (_) {}, canSave: true, save: true, onSave: (_) {}, error: 'pko_address_required'.tr));
    await expectNoLayoutErrors(tester, () => PackageCenterAddress(controller: TextEditingController(text: 'Olaya'), onChanged: (_) {}, fromProfile: true));
  });
}
