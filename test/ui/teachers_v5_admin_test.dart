// V5 T5 on a phone and a wide window, ar / en, text 1.3: the package review queue card and the opened package (a new
// one in full, an edit as live vs proposed), the reject form, the in-app document viewer (loading, error, an image),
// and the super admin's specialties list and form.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/admin/governance/admin_perms.dart';
import 'package:flutter_education_app/features/teachers/admin_doc_viewer.dart';
import 'package:flutter_education_app/features/teachers/package_review_admin.dart';
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart';
import 'package:flutter_education_app/features/teachers/teachers_api.dart' show teachersErrorCode;
import 'package:flutter_education_app/features/teachers/teacher_specialties_admin.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';
import 'teachers_layout_test.dart' show specialtiesFixture;
import 'teachers_models_test.dart' show packageJson;

/// A 1×1 transparent PNG.
final Uint8List _png = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01,
  0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

const _longTitle = 'أحكام النون الساكنة والتنوين والميم الساكنة مع التطبيق على جزء عمّ كاملاً للمبتدئين';

PackageReviewItem _item({String? kind = 'new', String? status = 'pending', Map<String, dynamic>? pending, Map<String, dynamic>? live, String? reason}) =>
    PackageReviewItem.fromJson({
      ...packageJson(owner: true, status: kind == 'new' ? 'draft' : 'published', price: 12345.5, discount: 15),
      'title': _longTitle,
      'description': 'ثماني جلسات أسبوعية للمبتدئين. ' * 6,
      'teacher': {'user_id': 7, 'name': 'الشيخة فاطمة عبد الرحمن محمد الأنصاري الحافظة المجازة', 'gender': 'female'},
      'kind': kind,
      'review_status': status,
      'review_reason': reason,
      'review_submitted_at': '2026-11-30T10:00:00',
      'duration_weeks': 8,
      'outline': [
        {'title': 'النون الساكنة والتنوين', 'points': ['الإظهار', 'الإدغام بغنة وبغير غنة', 'الإقلاب', 'الإخفاء الحقيقي']},
        {'title': 'الميم الساكنة', 'points': ['الإخفاء الشفوي']},
      ],
      'pending_changes': pending,
      'live': live,
    });

void main() {
  testWidgets('package review: queue cards, a new package, an edit side by side, the reject form', (tester) async {
    final changes = _item(
      kind: 'changes',
      status: 'approved',
      pending: {
        'title': 'عنوان جديد أطول بكثير من العنوان السابق ليختبر التفاف السطر في العمودين',
        'price': 15000,
        'start_date': '2026-12-20',
        'outline': [
          {'title': 'درس جديد', 'points': ['نقطة']},
        ],
      },
      live: {'title': _longTitle, 'price': 12345.5, 'start_date': '2026-12-06', 'outline': []},
    );
    expect(changes.isChanges, isTrue);
    expect(changes.pending.keys, ['title', 'price', 'start_date', 'outline']);
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        PackageReviewCard(item: _item(), onTap: () {}),
        PackageReviewCard(item: changes, onTap: () {}),
        PackageReviewCard(item: _item(kind: null, status: 'rejected', reason: 'الوصف لا يذكر المستوى')),
        const PackageRejectForm(),
      ]),
    );
    await expectNoLayoutErrors(tester, () => PackageReviewDetail(item: _item(), onApprove: () {}, onReject: () {}));
    await expectNoLayoutErrors(
      tester,
      () => PackageReviewDetail(item: changes, onApprove: () {}, onReject: () {}, error: 'Students enrolled since the edit was sent (Start date)'),
    );
    AppConfig.lang = 'en';
    await tester.pumpWidget(layoutHost(PackageReviewDetail(item: changes)));
    expect(find.byKey(const ValueKey('package.review.change.price')), findsOneWidget);
    expect(packageRejectReasonError('no'), isNotNull);
    expect(packageRejectReasonError('  bad   cover  '), isNull);
    expect(packageFieldValue('duration_weeks', 8), '8 weeks');
  });

  testWidgets('a price change is printed in the package currency, the discount as a percent', (tester) async {
    AppConfig.lang = 'en';
    expect(packageFieldValue('price', 15000, currency: 'SAR'), packagePriceLabel(15000, 'SAR'));
    expect(packageFieldValue('price', '99.5', currency: 'EGP'), packagePriceLabel(99.5, 'EGP'));
    expect(packageFieldValue('discount_percent', 15), '15%');
    expect(packageFieldValue('discount_percent', 12.5), '12.5%');
    await tester.pumpWidget(layoutHost(const SingleChildScrollView(
      child: PackageChangeRow(field: 'price', live: 100, proposed: 150, currency: 'SAR'),
    )));
    expect(find.text(packagePriceLabel(150, 'SAR')), findsOneWidget);
    expect(find.text(packagePriceLabel(100, 'SAR')), findsOneWidget);
  });

  testWidgets('approve form: an admin-added specialty gets its checkbox, with or without the catalogue', (tester) async {
    AppConfig.lang = 'en';
    final p = TeacherProfile.fromJson({'user_id': 5, 'subjects': ['v5fix_added'], 'status': 'pending'});
    expect(p.subjects, ['v5fix_added']);
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: TeacherApproveForm(subjects: p.subjects))));
    expect(find.byKey(const ValueKey('teacher.approve.v5fix_added')), findsOneWidget);
    await tester.pumpWidget(layoutHost(SingleChildScrollView(
      child: TeacherApproveForm(
        subjects: p.subjects,
        specialties: const [TeacherSpecialty(key: 'v5fix_added', nameAr: 'الصرف', nameEn: 'Morphology')],
      ),
    )));
    expect(find.byKey(const ValueKey('teacher.approve.v5fix_added')), findsOneWidget);
    expect(find.text('Verified Morphology Teacher'), findsOneWidget);
    // Approve only for a profile waiting for review
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 4000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(layoutHost(TeacherReviewDetail(profile: p, onApprove: () {}, onReject: () {}), scale: 1));
    expect(find.byKey(const ValueKey('teacher.review.approve')), findsOneWidget);
    // the subject filter: the catalogue's keys, the built-in four before it loads, the chosen one kept
    expect(teacherReviewSubjectChoices(const []), kTeacherSubjects);
    expect(teacherReviewSubjectChoices(const [TeacherSpecialty(key: 'quran'), TeacherSpecialty(key: 'v5fix_added')]), ['quran', 'v5fix_added']);
    expect(teacherReviewSubjectChoices(const [TeacherSpecialty(key: 'quran')], selected: 'nahw'), ['quran', 'nahw']);
  });

  group('package review calls', () {
    late FakeApi fake;
    final bodies = <String, Object?>{};
    var reads = 0;
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockRequestPlugins();
      bodies.clear();
      reads = 0;
      fake = FakeApi({
        'GET /api/v1/admin/packages/review': (_) => {'items': [], 'total': 30, 'page': 1, 'has_more': true, 'review_on': true},
        'GET /api/v1/packages/42': (_) {
          reads++;
          return {
            ...packageJson(owner: true, status: 'draft', price: 100),
            'id': 42,
            'kind': 'new',
            'review_status': 'pending',
            'review_submitted_at': reads == 1 ? '2026-11-30T10:00:00.123456' : '2026-11-30T11:00:00',
          };
        },
        'POST /api/v1/admin/packages/42/approve': (o) {
          bodies['approve'] = o.data;
          return const FakeResponse(409, {'detail': {'code': 'changed_since_review', 'message': 'تغيّرت'}});
        },
        'POST /api/v1/admin/packages/42/reject': (o) {
          bodies['reject'] = o.data;
          return {...packageJson(owner: true, status: 'draft', price: 100), 'id': 42};
        },
      }, latency: const Duration(milliseconds: 1))
        ..install();
    });
    tearDown(() => fake.uninstall());

    test('approve / reject send review_submitted_at as the queue gave it', () async {
      final api = PackageReviewApi();
      final it = await api.item(42);
      expect(it.submittedAtRaw, '2026-11-30T10:00:00.123456');
      await api.reject(42, ' too short? no ', submittedAt: it.submittedAtRaw);
      expect(bodies['reject'], {'reason': 'too short? no', 'review_submitted_at': '2026-11-30T10:00:00.123456'});
      try {
        await api.approve(42, submittedAt: it.submittedAtRaw);
        fail('should throw');
      } catch (e) {
        expect(teachersErrorCode(e), 'changed_since_review');
      }
      expect(bodies['approve'], {'review_submitted_at': '2026-11-30T10:00:00.123456'});
    });

    testWidgets('a notification past page 1 reads the package; changed_since_review reloads it', (tester) async {
      AppConfig.lang = 'en';
      AdminPerms.instance.set({'packages.review'}); // the buttons follow the right
      addTearDown(() => AdminPerms.instance.set(null));
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 2400);
      addTearDown(tester.view.reset);
      await tester.runAsync(() async {
        await tester.pumpWidget(layoutHost(PackageReviewQueuePage(api: PackageReviewApi(), openId: 42), scale: 1));
        for (var i = 0; i < 20 && find.byKey(const ValueKey('package.review.approve')).evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 50));
        }
      });
      expect(reads, 1);
      expect(find.byKey(const ValueKey('package.review.approve')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('package.review.approve')));
      await tester.pumpAndSettle();
      // the confirm dialog
      await tester.tap(find.text('Approve').last);
      await tester.runAsync(() async {
        for (var i = 0; i < 20 && reads < 2; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 50));
        }
      });
      expect(bodies['approve'], {'review_submitted_at': '2026-11-30T10:00:00.123456'});
      expect(reads, 2);
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('document viewer: loading, error, an image', (tester) async {
    await expectNoLayoutErrors(tester, () => const AdminDocView(fileName: 'ijazah.pdf', isPdf: true, progress: 0.4));
    await expectNoLayoutErrors(tester, () => AdminDocView(fileName: 'id.jpg', isPdf: false, error: 'The document cannot be opened right now', onRetry: () {}));
    await expectNoLayoutErrors(tester, () => AdminDocView(fileName: 'id_card_front_and_back_scan.png', isPdf: false, bytes: _png));
    await tester.pumpWidget(layoutHost(AdminDocView(fileName: 'id.png', isPdf: false, bytes: _png)));
    expect(find.byKey(const ValueKey('doc.viewer.image')), findsOneWidget);
  });

  testWidgets('specialties admin: the list and the form', (tester) async {
    final specs = [
      ...specialtiesFixture(),
      const TeacherSpecialty(key: 'fiqh_maliki', nameAr: 'الفقه المالكي على مذهب الإمام مالك بن أنس', nameEn: 'Maliki jurisprudence after Imam Malik ibn Anas', enabled: false, sort: 3),
    ];
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(
        child: TeacherSpecialtiesView(items: specs, documents: {for (final s in specs) s.key: s.documents}, onEdit: (_) {}, onToggle: (_, _) {}),
      ),
    );
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: TeacherSpecialtiesView(items: [])));
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: TeacherSpecialtyForm()));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TeacherSpecialtyForm(initial: specs.first)));
    expect(kSpecialtyKeyRe.hasMatch('quran'), isTrue);
    expect(kSpecialtyKeyRe.hasMatch('Quran'), isFalse);
    expect(kSpecialtyKeyRe.hasMatch('averyverylongkey'), isFalse);
  });
}
