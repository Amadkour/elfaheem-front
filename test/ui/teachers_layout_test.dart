// Learning Hub v2 teachers and packages (D-1620 .. D-1639) on a phone and a wide window, ar / en, text 1.3: the
// teacher's status card in every state, the onboarding wizard's frame and steps' plain parts, the package wizard's
// three steps with the live summary, my packages, the review queue and detail, the student's list, a teacher's
// page, a package's page in every join state, my teachers, the filter and reject forms.
// V5 (T3, T5): the documents step lists exactly the chosen specialty's types (with their kinds and size), the verified
// badge reads the server's words per specialty in both languages, the approve form and the review timeline.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/teachers/teacher_onboarding.dart';
import 'package:flutter_education_app/features/teachers/teacher_review_admin.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson, profileJson;

const _longName = 'الشيخة فاطمة عبد الرحمن محمد الأنصاري الحافظة المجازة بالقراءات العشر';

TeacherProfile _profile({String status = 'approved', bool packages = true}) => TeacherProfile.fromJson({
      ...profileJson(status: status),
      'name': _longName,
      'bio': 'معلمة قرآن منذ خمس عشرة سنة، أحفّظ بالتكرار والربط بين الآيات وأتابع كل طالبة أسبوعياً. ' * 4,
      'subjects': ['quran', 'tajweed', 'fiqh', 'nahw'],
      'documents': [
        {'id': 1, 'doc_type': 'ijazah', 'file_name': 'ijazah_hafs_an_asim_with_a_very_long_name_scan_2026.pdf', 'status': 'pending', 'size': 8400000},
        {'id': 2, 'doc_type': 'id', 'file_name': 'id.jpg', 'status': 'rejected', 'rejection_reason': 'الصورة غير واضحة، أرفق نسخة أوضح من الوجهين'},
      ],
      'packages': packages ? [packageJson(), packageJson(seatsTaken: 10, overbook: 'none', price: 12345.5)] : [],
      'reviews': [
        {'name': 'Ahmed Abdelrahman Mohammed', 'rating': 5, 'comment': 'Excellent and patient teacher. ' * 3},
      ],
    });

/// The catalogue as GET /teachers/specialties answers it: an ID asked of every specialty, two Quran documents (an
/// ijazah, PDF only up to 5 MB, and an optional recitation sample), one Nahw document.
List<TeacherSpecialty> specialtiesFixture() => teacherSpecialtiesFromJson({
      'items': [
        {
          'key': 'quran', 'name': 'القرآن الكريم', 'name_ar': 'القرآن الكريم', 'name_en': 'Quran',
          'badge_ar': 'معلم قرآن موثّق', 'badge_en': 'Verified Quran Teacher',
          'required_documents': [
            {'id': 1, 'key': 'id_card', 'title_ar': 'إثبات الهوية', 'title_en': 'Proof of identity', 'is_required': true, 'all_specialties': true, 'accept': ['jpg', 'png', 'pdf'], 'max_mb': 10},
            {'id': 2, 'key': 'ijazah', 'title_ar': 'الإجازة القرآنية بسند متصل إلى النبي صلى الله عليه وسلم', 'title_en': 'A Quran ijazah with a connected chain of narration', 'description_ar': 'صورة واضحة من الإجازة كاملة مع ختم الشيخ وتوقيعه', 'is_required': true, 'all_specialties': false, 'accept': ['pdf'], 'max_mb': 5},
            {'id': 3, 'key': 'recitation', 'title_ar': 'عينة تلاوة', 'title_en': 'A recitation sample', 'is_required': false, 'all_specialties': false, 'accept': ['pdf', 'jpg'], 'max_mb': 3},
          ],
        },
        {
          'key': 'nahw', 'name_ar': 'النحو', 'name_en': 'Nahw', 'badge_ar': 'معلم نحو موثّق', 'badge_en': 'Verified Nahw Teacher',
          'required_documents': [
            {'id': 1, 'key': 'id_card', 'title_ar': 'إثبات الهوية', 'title_en': 'Proof of identity', 'is_required': true, 'all_specialties': true},
            {'id': 4, 'key': 'grammar_cert', 'title_ar': 'شهادة في النحو', 'title_en': 'A grammar certificate', 'is_required': true, 'all_specialties': false, 'accept': ['pdf'], 'max_mb': 4},
          ],
        },
      ],
    });

TeacherPackage _pkg({Map<String, dynamic>? mine, int seatsTaken = 3, String overbook = 'waitlist', String status = 'published', bool owner = false}) =>
    TeacherPackage.fromJson({
      ...packageJson(owner: owner, mine: mine, seatsTaken: seatsTaken, overbook: overbook, status: status, price: 12345.5, discount: 15),
      'title': 'أحكام النون الساكنة والتنوين والميم الساكنة مع التطبيق على جزء عمّ كاملاً',
      'description': 'ثماني جلسات أسبوعية للمبتدئين. ' * 6,
    });

void main() {
  testWidgets('status card: every state', (tester) async {
    for (final s in ['none', 'draft', 'pending', 'rejected', 'approved']) {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(
          child: TeacherStatusCard(profile: s == 'none' ? TeacherProfile.empty : _profile(status: s), onStart: () {}, onFix: () {}),
        ),
      );
    }
  });

  testWidgets('onboarding frame, documents and the review summary', (tester) async {
    final p = _profile(status: 'rejected');
    await expectNoLayoutErrors(
      tester,
      () => TeacherWizardBody(
        step: TeacherStep.review,
        onStep: (_) {},
        onBack: () {},
        onNext: () {},
        nextLabel: 'Send for review',
        error: 'Write an introduction of at least 20 characters before you send it',
        child: TeacherReviewSummary(
          draft: TeacherProfileDraft.of(p)..bio = 'short',
          documents: p.documents,
          onEdit: (_) {},
        ),
      ),
    );
    await expectNoLayoutErrors(
      tester,
      () => TeacherWizardBody(
        step: TeacherStep.documents,
        onStep: (_) {},
        onBack: () {},
        onNext: () {},
        nextLabel: 'Next',
        locked: true,
        child: Column(children: [for (final d in p.documents) TeacherDocRow(doc: d, onRemove: () {})]),
      ),
    );
  });

  testWidgets('onboarding wizard steps (plain profile, no calls before an action)', (tester) async {
    for (final step in TeacherStep.values) {
      await expectNoLayoutErrors(tester, () => TeacherOnboardingWizard(initial: _profile(status: 'draft'), startAt: step, specialties: specialtiesFixture()), scaffold: false);
    }
  });

  testWidgets('package form: closed and with More options open', (tester) async {
    const course = CourseBrief(id: 1, nameAr: 'دورة', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);
    for (final open in [false, true]) {
      final d = PackageDraft.of(_pkg(owner: true))
        ..mode = 'live'
        ..overbook = 'waitlist';
      await expectNoLayoutErrors(
        tester,
        () => PackageWizardForm(draft: d, course: course, onSave: () {}, locked: open, moreOpen: open, error: open ? 'Seats: at least 1' : null),
      );
    }
  });

  testWidgets('my packages', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        for (final s in ['draft', 'published', 'paused', 'closed']) MyPackageCard(package: _pkg(status: s, owner: true), onEdit: () {}, onRoster: () {}),
        const MyPackagesSection(packages: []),
      ]),
    );
  });

  testWidgets('review queue card, detail and reject form', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => ListView(children: [
        TeacherReviewCard(profile: _profile(status: 'pending'), onTap: () {}),
        const TeacherRejectForm(),
      ]),
    );
    await expectNoLayoutErrors(tester, () => TeacherReviewDetail(profile: _profile(status: 'pending'), onApprove: () {}, onReject: () {}, onOpenDoc: (_) {}));
  });

  testWidgets('student list, filters and my teachers', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => TeachersBrowseView(
        filters: const TeacherFilters(subject: 'quran', gender: 'female', available: true),
        onFilters: (_) {},
        items: [for (var i = 0; i < 5; i++) _profile()],
        total: 41,
        loadingMore: true,
      ),
    );
    await expectNoLayoutErrors(tester, () => TeachersBrowseView(filters: const TeacherFilters(q: 'x'), onFilters: (_) {}, items: const []));
    await expectNoLayoutErrors(tester, () => const SingleChildScrollView(child: TeacherFiltersForm(initial: TeacherFilters(minRating: 4))));
    await expectNoLayoutErrors(
      tester,
      () => MyTeachersView(items: [
        MyTeacher(teacher: _profile(), activePackages: [_pkg()], nextSession: DateTime.utc(2026, 12, 1, 15)),
        MyTeacher(teacher: _profile()),
      ]),
    );
    await expectNoLayoutErrors(tester, () => const MyTeachersView(items: []));
  });

  testWidgets('a teacher page', (tester) async {
    await expectNoLayoutErrors(tester, () => TeacherProfileView(teacher: _profile(), onPackage: (_) {}));
    await expectNoLayoutErrors(tester, () => TeacherProfileView(teacher: _profile(packages: false)));
  });

  testWidgets('a package page in every join state', (tester) async {
    final soon = DateTime.now().toUtc().add(const Duration(minutes: 25)).toIso8601String().replaceAll('Z', '');
    final cases = <TeacherPackage>[
      _pkg(),
      _pkg(seatsTaken: 10, overbook: 'none'),
      _pkg(seatsTaken: 10),
      _pkg(mine: {'status': 'waitlisted', 'position': 4}),
      _pkg(mine: {'status': 'pending_payment', 'expires_at': soon}),
      _pkg(mine: {'status': 'offered', 'expires_at': soon}),
      _pkg(mine: {'status': 'active'}),
      _pkg(status: 'closed'),
    ];
    for (final p in cases) {
      await expectNoLayoutErrors(tester, () => PackageView(package: p, onJoin: () {}, onLeave: () {}));
    }
    await expectNoLayoutErrors(tester, () => PackageView(package: _pkg(), joinOff: true));
  });

  testWidgets('documents step lists exactly the chosen specialty\'s types, with kinds and size', (tester) async {
    final specs = specialtiesFixture();
    final docs = [
      TeacherDoc.fromJson({'id': 9, 'doc_type': 'other', 'file_name': 'ijazah_scan_with_a_rather_long_file_name_2026.pdf', 'status': 'pending', 'required_document_type_id': 2, 'specialty_key': 'quran', 'size': 4100000}),
      TeacherDoc.fromJson({'id': 10, 'doc_type': 'certificate', 'file_name': 'extra.jpg', 'status': 'pending'}),
    ];
    final missing = teacherMissingDocs(['quran'], specs, docs);
    expect(missing.map((m) => m.typeId), [1]); // the ID (every specialty); the ijazah is uploaded, the sample optional
    Widget step() => SingleChildScrollView(
          child: TeacherDocumentsStep(subjects: const ['quran'], specialties: specs, documents: docs, missing: missing, onUpload: (_, _) {}, onUploadOther: () {}),
        );
    await expectNoLayoutErrors(tester, step);
    // the Quran types and the common one, not Nahw's
    AppConfig.lang = 'en';
    await tester.pumpWidget(layoutHost(step()));
    expect(find.byKey(const ValueKey('teacher.doctype.2.quran')), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher.doctype.3.quran')), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher.doctype.1.all')), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher.doctype.4.nahw')), findsNothing);
    expect(find.byKey(const ValueKey('teacher.docs.missing')), findsOneWidget);
    expect(find.text('PDF · up to 5 MB'), findsOneWidget);
    // both specialties: Nahw's own type joins, the ID stays listed once
    Widget both() => SingleChildScrollView(
          child: TeacherDocumentsStep(subjects: const ['quran', 'nahw'], specialties: specs, documents: const [], missing: teacherMissingDocs(['quran', 'nahw'], specs, const [])),
        );
    await expectNoLayoutErrors(tester, both);
    AppConfig.lang = 'en';
    await tester.pumpWidget(layoutHost(both()));
    expect(find.byKey(const ValueKey('teacher.doctype.4.nahw')), findsOneWidget);
    expect(find.byKey(const ValueKey('teacher.doctype.1.all')), findsOneWidget);
    expect(teacherMissingDocs(['quran', 'nahw'], specs, const []).map((m) => (m.typeId, m.specialty ?? '-')).toList().length, 3);
    // the client-side check before an upload
    final ijazah = specs.first.documents[1];
    expect(teacherDocTypePickError(ijazah, 'a.jpg', 1000), isNotNull);
    expect(teacherDocTypePickError(ijazah, 'a.pdf', 6 * 1024 * 1024), contains('5'));
    expect(teacherDocTypePickError(ijazah, 'a.PDF', 1000), isNull);
    expect(teacherDocExtensionsFor(['jpg', 'pdf']), ['jpg', 'jpeg', 'pdf']);
  });

  testWidgets('documents step with no specialty: the one certificate is asked for, not "choose a specialty"', (tester) async {
    final specs = specialtiesFixture();
    Widget step([List<TeacherDoc> docs = const []]) => SingleChildScrollView(
          child: TeacherDocumentsStep(subjects: const [], specialties: specs, documents: docs, onUpload: (_, _) {}, onUploadOther: () {}),
        );
    await expectNoLayoutErrors(tester, step);
    for (final lang in ['ar', 'en']) {
      AppConfig.lang = lang;
      await tester.pumpWidget(layoutHost(step()));
      expect(find.text('tp28_docs_intro_plain'.tr), findsOneWidget);
      expect(find.text('tp28_docs_own'.tr), findsOneWidget);
      expect(find.text('tp28_docs_upload_own'.tr), findsOneWidget);
      expect(find.byKey(const ValueKey('teacher.wizard.adddoc')), findsOneWidget);
      expect(find.text('Choose a specialty first'), findsNothing);
    }
    // once a file is there the box offers one more
    await tester.pumpWidget(layoutHost(step([TeacherDoc.fromJson({'id': 10, 'doc_type': 'certificate', 'file_name': 'degree.pdf', 'status': 'pending'})])));
    expect(find.text('tp28_docs_upload_own'.tr), findsNothing);
    // with a specialty the free files are the optional extras
    await tester.pumpWidget(layoutHost(SingleChildScrollView(child: TeacherDocumentsStep(subjects: const ['quran'], specialties: specs, documents: const []))));
    expect(find.text('tp28_docs_own'.tr), findsNothing);
    expect(find.text('tp28_docs_other_hint'.tr), findsOneWidget);
  });

  testWidgets('the review step says where the teacher teaches in person', (tester) async {
    TeacherProfileDraft draft(List<String> delivery) => TeacherProfileDraft.of(_profile(status: 'draft'))
      ..delivery = delivery
      ..inpersonPlace = 'حي الملقا، الرياض';
    Widget view(List<String> delivery) =>
        SingleChildScrollView(child: TeacherReviewSummary(draft: draft(delivery), documents: const [], onEdit: (_) {}));
    await expectNoLayoutErrors(tester, () => view(const ['online', 'offline']));
    AppConfig.lang = 'ar';
    await tester.pumpWidget(layoutHost(view(const ['online', 'offline'])));
    expect(find.text('tp28_review_place'.tr), findsOneWidget);
    expect(find.text('حي الملقا، الرياض'), findsOneWidget);
    await tester.pumpWidget(layoutHost(view(const ['online'])));
    expect(find.text('حي الملقا، الرياض'), findsNothing, reason: 'online only: the place is not shown to students');
  });

  testWidgets('verified badge: the server\'s words per specialty, ar and en', (tester) async {
    final p = TeacherProfile.fromJson({
      ...profileJson(),
      'verified_specialties': [
        {'key': 'quran', 'name_ar': 'القرآن الكريم', 'name_en': 'Quran', 'badge_ar': 'معلم قرآن موثّق', 'badge_en': 'Verified Quran Teacher'},
        {'key': 'tajweed', 'name_ar': 'التجويد', 'name_en': 'Tajweed', 'badge_ar': 'معلم تجويد موثّق', 'badge_en': 'Verified Tajweed Teacher'},
      ],
    });
    expect(p.verified.map((b) => b.key), ['quran', 'tajweed']);
    for (final (lang, want) in [('ar', ['معلم قرآن موثّق', 'معلم تجويد موثّق']), ('en', ['Verified Quran Teacher', 'Verified Tajweed Teacher'])]) {
      AppConfig.lang = lang;
      await tester.pumpWidget(layoutHost(TeacherVerifiedBadges(badges: p.verified)));
      for (final w in want) {
        expect(find.text(w), findsOneWidget);
      }
    }
    // a badge without its own words falls back to the name
    AppConfig.lang = 'en';
    expect(const TeacherBadge(key: 'fiqh', nameAr: 'الفقه', nameEn: 'Fiqh').label, 'Verified Fiqh Teacher');
    await expectNoLayoutErrors(tester, () => ListView(children: [
          TeacherVerifiedBadges(badges: p.verified),
          TeacherListCard(teacher: p, onTap: () {}),
          TeacherStatusCard(profile: p),
        ]));
    await expectNoLayoutErrors(tester, () => TeacherProfileView(teacher: p, onPackage: (_) {}));
  });

  testWidgets('approve by specialty, the review timeline, the detail with badges', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: TeacherApproveForm(subjects: const ['quran', 'tajweed', 'fiqh', 'nahw'], specialties: specialtiesFixture(), gender: 'female')),
    );
    final events = teacherHistoryFromJson({
      'items': [
        {'id': 1, 'from_status': 'draft', 'to_status': 'pending', 'at': '2026-11-20T10:00:00', 'actor': {'id': 7, 'name': _longName, 'role': 'teacher'}},
        {'id': 2, 'from_status': 'pending', 'to_status': 'rejected', 'reason': 'صورة الإجازة غير واضحة، أرفق نسخة أوضح من الوجهين مع الختم', 'at': '2026-11-21T10:00:00', 'actor': {'id': 1, 'name': 'Admin', 'role': 'admin'}},
        {'id': 3, 'from_status': 'pending', 'to_status': 'approved', 'specialty': 'quran', 'at': '2026-11-22T10:00:00', 'actor': null},
      ],
    });
    expect(events.length, 3);
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TeacherHistoryTimeline(events: events)));
    await expectNoLayoutErrors(
      tester,
      () => TeacherReviewDetail(profile: _profile(status: 'pending'), onApprove: () {}, onReject: () {}, onOpenDoc: (_) {}, history: events, specialties: specialtiesFixture()),
    );
    await expectNoLayoutErrors(tester, () => TeacherReviewDetail(profile: _profile(status: 'pending'), historyFailed: true, onRetryHistory: () {}));
  });
}
