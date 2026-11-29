// Review renders of the subject page's book (SubjectBookStage): closed at half the page width (at most
// AppHeroMetrics.bookMaxWide on the web) and opened in place, on the enrolled page and the guest page. Not a CI
// suite.
//
//   flutter test test/visual/redesign/book --update-goldens
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/redesign/bk_fakes.dart';
import '../../../support/redesign/sb_subject_fakes.dart';
import '../kit_golden_harness.dart';

Future<void> _open(WidgetTester t) async {
  await t.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'sb_subj_tap_book_hint'.tr).first);
}

void main() {
  late StorageService storage;
  setUpAll(() async => storage = await kitGoldenSetUp());

  testWidgets('enrolled: closed', (t) async {
    await kitRender(t, 'book_subject_closed', () => demoSubjectSpace(), storage: storage, modes: const [false], grow: false);
  });

  testWidgets('enrolled: open', (t) async {
    await kitRender(t, 'book_subject_open', () => demoSubjectSpace(), storage: storage, modes: const [false], grow: false,
        act: _open);
  });

  testWidgets('guest: closed', (t) async {
    await kitRender(t, 'book_guest_closed', () => demoGuestSpace(), storage: storage, modes: const [false], grow: false);
  });

  testWidgets('guest: open', (t) async {
    await kitRender(t, 'book_guest_open', () => demoGuestSpace(), storage: storage, modes: const [false], grow: false,
        act: _open);
  });
}
