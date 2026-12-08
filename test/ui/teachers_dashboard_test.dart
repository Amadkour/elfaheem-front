// V5 T4: the package wizard's new steps (cover, outline + length) and its review states, the teacher's packages
// dashboard (loading, empty, data, error) on a phone and a wide window, ar / en, text 1.3; the review banners
// (rejected: the reason and "Edit and resubmit"; approved with changes: the waiting banner), the primary action per
// review state, the draft's outline / pending-changes round trip and the dashboard's parsing.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_dashboard.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson;

const _longTitle = 'أحكام النون الساكنة والتنوين والميم الساكنة مع التطبيق العملي على سور جزء عمّ كاملة';
const _reason = 'الوصف لا يذكر عدد الحصص الأسبوعية ولا المستوى المطلوب للطالب، أضفهما ثم أعد الإرسال من فضلك';

/// A 1×1 PNG (a picked cover not uploaded yet).
final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

TeacherPackage _pkg({String status = 'draft', String? review, String? reason, Map<String, dynamic>? pending, bool? approved}) =>
    TeacherPackage.fromJson({
      ...packageJson(owner: true, status: status, price: 450),
      'title': _longTitle,
      'review_status': review,
      'review_reason': reason,
      'review_submitted_at': review == 'pending' ? '2026-11-30T10:00:00' : null,
      'approved': ?approved,
      'pending_changes': pending,
      'has_pending_changes': pending != null && pending.isNotEmpty,
      'duration_weeks': 8,
      'outline': [
        {'title': 'المقدمة', 'points': ['تعريف الأحكام', 'مخارج الحروف']},
        {'title': _longTitle, 'points': <String>[]},
      ],
    });

Map<String, dynamic> _dashRow(int id, {String review = 'approved', String? reason, bool changes = false, String currency = 'EGP', double total = 1250.5}) => {
      'id': id,
      'title': id.isOdd ? _longTitle : 'Tajweed for beginners',
      'subject': 'tajweed',
      'status': review == 'approved' ? 'published' : 'draft',
      'cover_url': null,
      'review_status': review,
      'review_reason': reason,
      'approved': review == 'approved',
      'has_pending_changes': changes,
      'price': 450,
      'final_price': 405,
      'currency': currency,
      'start_date': '2026-12-07',
      'max_students': 12,
      'seats_taken': 9,
      'students': 8,
      'waitlist_count': 3,
      'earnings': {'total': total, 'pending': 300, 'paid_seats': 7},
    };

TeacherDashboard _dashboard() => TeacherDashboard.fromJson({
      'packages': [
        _dashRow(1, changes: true),
        _dashRow(2, review: 'rejected', reason: _reason, total: 0),
        _dashRow(3, review: 'pending', total: 0),
      ],
      'students': 16,
      'earnings': {
        'total': 98765.25,
        'pending': 1200,
        'packages_total': 2500.5,
        'by_package': [
          {'package_id': 1, 'title': _longTitle, 'currency': 'EGP', 'total': 1250.5, 'pending': 300, 'paid_seats': 7},
          {'package_id': 4, 'title': 'Tajweed for beginners', 'currency': 'EGP', 'total': 1250, 'pending': 0, 'paid_seats': 5},
        ],
      },
    });

TeacherDashboard _multiCurrency(int n) => TeacherDashboard.fromJson({
      'packages': [_dashRow(1)],
      'students': 4,
      'earnings': {
        'total': 5000,
        'pending': 100,
        'packages_total': 4000,
        'currency': 'EGP',
        'by_currency': [
          for (final (i, c) in ['EGP', 'USD', 'SAR'].take(n).indexed)
            {'currency': c, 'total': 5000.0 / (i + 1), 'pending': 100, 'packages_total': 4000, 'paid_seats': 3},
        ],
        'by_package': <Object>[],
      },
    });

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('by_currency parses; an old payload falls back to its single totals', () {
    final d = _multiCurrency(3);
    expect(d.earningsByCurrency.map((r) => r.currency).toList(), ['EGP', 'USD', 'SAR']);
    expect(d.earningsByCurrency[1].total, 2500);
    final old = _dashboard();
    expect(old.byCurrency, isEmpty);
    expect(old.earningsByCurrency, hasLength(1));
    expect(old.earningsByCurrency.first.total, 98765.25);
  });

  testWidgets('dashboard shows one earnings row per currency, no overflow', (tester) async {
    for (final n in [1, 3]) {
      await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TeacherDashboardBody(data: _multiCurrency(n), onNew: () {})));
    }
  });

  group('layout', () {
    testWidgets('wizard: the cover step, empty and with a new image', (tester) async {
      for (final bytes in [null, _png]) {
        final d = PackageDraft.of(_pkg())..coverBytes = bytes;
        await expectNoLayoutErrors(
          tester,
          () => PackageWizardForm(draft: d, package: _pkg(), onSave: ({required bool publish}) {}, initialStep: PackageStep.cover),
        );
      }
    });

    testWidgets('wizard: the outline step with parts, points and an error', (tester) async {
      final d = PackageDraft.of(_pkg())..outline.add(PackageOutlinePart(points: ['نقطة بلا عنوان للجزء']));
      await expectNoLayoutErrors(
        tester,
        () => PackageWizardForm(draft: d, onSave: ({required bool publish}) {}, initialStep: PackageStep.outline, error: packageOutlineError(d.outline)),
      );
    });

    testWidgets('wizard: every review state', (tester) async {
      final states = [
        _pkg(),
        _pkg(review: 'pending'),
        _pkg(review: 'rejected', reason: _reason),
        _pkg(status: 'published', review: 'approved'),
        _pkg(status: 'published', review: 'approved', pending: {'title': 'New title', 'price': 500}),
        _pkg(status: 'published', review: 'approved', reason: _reason),
      ];
      for (final p in states) {
        await expectNoLayoutErrors(
          tester,
          () => PackageWizardForm(draft: PackageDraft.of(p), package: p, subjects: const ['tajweed'], onSave: ({required bool publish}) {}, initialStep: PackageStep.price),
        );
      }
      // no verified specialty: the picker says so
      await expectNoLayoutErrors(tester, () => PackageWizardForm(draft: PackageDraft(), subjects: const [], onSave: ({required bool publish}) {}));
    });

    testWidgets('dashboard: loading, empty, error and data', (tester) async {
      Widget body(TeacherDashboardBody b) => SingleChildScrollView(child: b);
      await expectNoLayoutErrors(tester, () => body(const TeacherDashboardBody(loading: true)));
      await expectNoLayoutErrors(tester, () => body(TeacherDashboardBody(data: const TeacherDashboard(), onNew: () {})));
      await expectNoLayoutErrors(tester, () => body(TeacherDashboardBody(error: 'تعذّر الاتصال بالخادم، حاول مرة أخرى', onRetry: () {})));
      await expectNoLayoutErrors(tester, () => body(TeacherDashboardBody(data: _dashboard(), onNew: () {}, onOpen: (_) {}, onRoster: (_) {}, busyId: 3)));
    });

    testWidgets('my packages card in every review state', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => ListView(children: [
          for (final p in [
            _pkg(),
            _pkg(review: 'pending'),
            _pkg(review: 'rejected', reason: _reason),
            _pkg(status: 'published', review: 'approved', pending: {'price': 500}),
          ])
            MyPackageCard(package: p, onEdit: () {}, onSubmit: () {}, onRoster: () {}),
        ]),
      );
    });
  });

  group('review banners', () {
    Future<void> pump(WidgetTester tester, Widget w) async {
      AppConfig.lang = 'en';
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 3000);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(layoutHost(w is PackageWizardForm ? w : SingleChildScrollView(child: w), scale: 1));
      await tester.pump();
    }

    testWidgets('a rejected package shows the reason and "Edit and resubmit"', (tester) async {
      var tapped = 0;
      await pump(tester, PackageReviewPanel(package: _pkg(review: 'rejected', reason: 'Add the weekly sessions'), onEditResubmit: () => tapped++));
      expect(find.textContaining('Add the weekly sessions'), findsOneWidget);
      expect(find.text('Edit and resubmit'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('package.review.resubmit')));
      expect(tapped, 1);
    });

    testWidgets('a rejected package keeps Edit on its card when the review is switched off', (tester) async {
      final p = _pkg(review: 'rejected', reason: 'Add the weekly sessions');
      await pump(tester, MyPackageCard(package: p, reviewOn: false, onEdit: () {}));
      expect(find.byKey(ValueKey('mypackage.edit.${p.id}')), findsOneWidget);
      // with the review on, "Edit and resubmit" in the panel is the way in
      await pump(tester, MyPackageCard(package: p, onEdit: () {}));
      expect(find.byKey(ValueKey('mypackage.edit.${p.id}')), findsNothing);
      expect(find.byKey(const ValueKey('package.review.resubmit')), findsOneWidget);
    });

    testWidgets('an approved package with changes shows the waiting banner', (tester) async {
      await pump(tester, PackageReviewPanel(package: _pkg(status: 'published', review: 'approved', pending: {'price': 500})));
      expect(find.byKey(const ValueKey('package.review.changes_waiting')), findsOneWidget);
      expect(find.textContaining('waiting for approval'), findsOneWidget);
      expect(find.byKey(const ValueKey('package.review.resubmit')), findsNothing);
    });

    testWidgets('the dashboard card of a rejected package offers "Edit and resubmit"', (tester) async {
      var opened = 0;
      final d = _dashboard();
      await pump(tester, TeacherDashboardCard(item: d.packages[1], onOpen: () => opened++));
      expect(find.textContaining(_reason), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('package.review.resubmit')));
      expect(opened, 1);
      await pump(tester, TeacherDashboardCard(item: d.packages[0]));
      expect(find.byKey(const ValueKey('package.review.changes_waiting')), findsOneWidget);
    });

    testWidgets('the wizard\'s primary button follows the review state', (tester) async {
      Future<String> label(TeacherPackage? p, {bool reviewOn = true}) async {
        await pump(
          tester,
          PackageWizardForm(draft: p == null ? PackageDraft.defaults(subjects: ['quran']) : PackageDraft.of(p), package: p, reviewOn: reviewOn, onSave: ({required bool publish}) {}, initialStep: PackageStep.price),
        );
        final b = find.descendant(of: find.byKey(const ValueKey('package.publish')), matching: find.byType(Text));
        return tester.widget<Text>(b.first).data!;
      }

      expect(await label(null), 'Save and send for review');
      expect(await label(_pkg(review: 'rejected', reason: 'x')), 'Save and resubmit for review');
      expect(await label(_pkg(status: 'published', review: 'approved')), 'Save the changes for approval');
      expect(await label(null, reviewOn: false), 'Save and publish');
    });
  });

  group('models', () {
    test('the primary action per review state', () {
      expect(packageSaveAction(null, reviewOn: true), PackageSaveAction.submit);
      expect(packageSaveAction(_pkg(), reviewOn: true), PackageSaveAction.submit);
      expect(packageSaveAction(_pkg(review: 'rejected'), reviewOn: true), PackageSaveAction.submit);
      expect(packageSaveAction(_pkg(review: 'pending'), reviewOn: true), PackageSaveAction.save);
      expect(packageSaveAction(_pkg(status: 'published', review: 'approved'), reviewOn: true), PackageSaveAction.saveForApproval);
      // an older published package (null review_status) is approved (decision 12)
      expect(packageSaveAction(_pkg(status: 'published'), reviewOn: true), PackageSaveAction.saveForApproval);
      expect(packageSaveAction(_pkg(), reviewOn: false), PackageSaveAction.publish);
      expect(packageSaveAction(_pkg(status: 'published'), reviewOn: false), PackageSaveAction.save);
    });

    test('the draft carries the outline, the length and an approved package\'s waiting changes', () {
      final d = PackageDraft.of(_pkg());
      expect(d.durationWeeks, 8);
      expect(d.outline.length, 2);
      d.outline.add(PackageOutlinePart(title: '  ', points: ['  ']));
      final j = d.toJson();
      expect(j['duration_weeks'], 8);
      expect((j['outline'] as List).length, 2); // the empty part is dropped
      expect((j['outline'] as List).first, {'title': 'المقدمة', 'points': ['تعريف الأحكام', 'مخارج الحروف']});
      expect(j.containsKey('cover_url'), isFalse);

      final waiting = PackageDraft.of(_pkg(status: 'published', review: 'approved', pending: {
        'title': 'New title',
        'price': 500.0,
        'cover_url': 'https://cdn.example/c.webp',
        'outline': [
          {'title': 'Only part', 'points': ['a']},
        ],
      }));
      expect(waiting.title, 'New title');
      expect(waiting.price, 500);
      expect(waiting.coverUrl, 'https://cdn.example/c.webp');
      expect(waiting.outline.single.title, 'Only part');
      expect(waiting.sessionsCount, 8); // untouched fields stay live
    });

    test('outline limits', () {
      expect(packageOutlineError([PackageOutlinePart(title: 'a', points: ['b'])]), isNull);
      expect(packageOutlineError([PackageOutlinePart(points: ['b'])]), isNotNull);
      expect(packageOutlineError(List.generate(41, (_) => PackageOutlinePart(title: 'a'))), isNotNull);
      expect(packageOutlineError([PackageOutlinePart(title: 'a', points: List.filled(31, 'x'))]), isNotNull);
      expect(packageStepErrors(PackageStep.outline, PackageDraft()..durationWeeks = 105).keys, ['duration_weeks']);
      expect(packageStepErrors(PackageStep.outline, PackageDraft()..durationWeeks = 104), isEmpty);
    });

    test('the subject picker offers the verified specialties only', () {
      expect(packageSubjectChoices(['quran'], null), ['quran']);
      expect(packageSubjectChoices(['quran'], 'fiqh'), ['quran', 'fiqh']); // an older package keeps its own
      final verified = TeacherProfile.fromJson({
        'user_id': 7,
        'status': 'approved',
        'subjects': ['quran', 'nahw'],
        'verified_specialties': [
          {'key': 'quran', 'name_ar': 'القرآن', 'name_en': 'Quran'},
        ],
      });
      expect(teacherPackageSubjects(verified), ['quran']);
      final older = TeacherProfile.fromJson({'user_id': 7, 'status': 'approved', 'subjects': ['quran', 'nahw']});
      expect(teacherPackageSubjects(older), ['quran', 'nahw']);
    });

    test('the cover pick checks the kind and the size', () {
      expect(packageCoverPickError('a.png', 100), isNull);
      expect(packageCoverPickError('a.webp', 100), isNull);
      expect(packageCoverPickError('a.gif', 100), isNotNull);
      expect(packageCoverPickError('a.jpg', kPackageCoverMaxBytes + 1), isNotNull);
    });

    test('the dashboard reads the server\'s shape', () {
      final d = _dashboard();
      expect(d.packages.length, 3);
      expect(d.students, 16);
      expect(d.currency, 'EGP');
      expect(d.chartable, isTrue);
      final first = d.packages.first;
      expect(first.students, 8);
      expect(first.earnings.paidSeats, 7);
      expect(first.package.hasPendingChanges, isTrue);
      expect(packageReviewState(d.packages[1].package), PackageReviewState.rejected);
      expect(packageReviewState(d.packages[2].package), PackageReviewState.pending);
      AppConfig.lang = 'en';
      expect(packageMoneyText(0, 'EGP'), 'EGP 0');
      expect(packageMoneyText(1250.5, 'USD'), r'$1250.50');
      final mixed = TeacherDashboard.fromJson({
        'packages': [],
        'earnings': {
          'by_package': [
            {'package_id': 1, 'currency': 'SAR', 'total': 1},
            {'package_id': 2, 'currency': 'SAR', 'total': 1},
            {'package_id': 3, 'currency': 'EGP', 'total': 1},
          ],
        },
      });
      expect(mixed.currency, 'SAR');
      expect(mixed.chartable, isFalse);
    });

    test('the new review codes have texts in both languages', () {
      const codes = ['review_required', 'teacher_not_approved', 'specialty_not_verified', 'already_pending', 'already_approved',
        'package_closed', 'bad_file', 'not_pending', 'package_locked'];
      for (final c in codes) {
        final e = ApiException(statusCode: 409, message: 'server', code: c);
        AppConfig.lang = 'en';
        final en = teachersErrorText(e);
        AppConfig.lang = 'ar';
        final ar = teachersErrorText(e);
        expect(en, isNot('server'), reason: c);
        expect(ar, isNot(en), reason: c);
      }
    });
  });
}
