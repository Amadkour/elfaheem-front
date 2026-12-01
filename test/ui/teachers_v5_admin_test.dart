// V5 T5 on a phone and a wide window, ar / en, text 1.3: the package review queue card and the opened package (a new
// one in full, an edit as live vs proposed), the reject form, the in-app document viewer (loading, error, an image),
// and the super admin's specialties list and form.
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/admin_doc_viewer.dart';
import 'package:flutter_education_app/features/teachers/package_review_admin.dart';
import 'package:flutter_education_app/features/teachers/teacher_specialties_admin.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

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
      ...packageJson(status: kind == 'new' ? 'draft' : 'published', price: 12345.5, discount: 15),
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
