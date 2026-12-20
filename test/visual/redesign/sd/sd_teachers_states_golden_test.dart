// VISUAL review renders of every Stu2Teachers state (S11): the filter sheet, one teacher's profile, a package in each
// join state (open, full, waiting, held, offered, active, the leave sheet) and my teachers, at 390x844 and 1360x900,
// Arabic (English for the list scenes), light, Reduce motion ON. Into test/visual/redesign/sd/goldens/; compared by
// eye with D:/platform/redesign-ref/ref/student/14[4-9]_*, 15[0-4]_*.
//
//   flutter test test/visual/redesign/sd/sd_teachers_states_golden_test.dart --update-goldens [--plain-name profile]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/config/app_config.dart' show translation;
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/features/hubs/packages_hub.dart';
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teachers_hub_parts.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/fake_api.dart';
import '../../../ui/course_full_checkout_test.dart' show confirmCheckout, courseFullApi, courseFullScreen;
import '../kit_golden_harness.dart';
import 'sd_demo.dart';

TeacherPackage _pkg(int id, String ar, String en, {int sessions = 8, double price = 680, int max = 10, int taken = 4, String overbook = 'none', Map<String, dynamic>? mine, Map<String, dynamic> more = const {}}) =>
    TeacherPackage.fromJson({
      'id': id,
      'teacher_id': 1,
      'teacher': {'user_id': 1, 'name': sdT('أ. ماجد الشهري', 'Mr Majed Alshehri'), 'gender': 'male'},
      'subject': 'fiqh',
      'title': sdT(ar, en),
      'description': sdT('نبدأ باختبار قصير ثم نمضي بخطة واضحة.', 'A short test first, then a clear plan.'),
      'level': 'all',
      'delivery': 'online',
      'sessions_count': sessions,
      'session_minutes': 50,
      'schedule': {'freq': 'weekly', 'interval': 1, 'weekdays': [0, 2], 'start_date': '2026-12-06', 'start_time': '19:30', 'end_time': '20:20', 'tz': 'Africa/Cairo'},
      'outline': [{'title': sdT('الطهارة', 'Purity')}, {'title': sdT('الوضوء', 'Ablution')}, {'title': sdT('الصلاة', 'Prayer')}],
      'start_date': '2026-12-06',
      'max_students': max,
      'overbook': overbook,
      'price': price,
      'currency': 'EGP',
      'final_price': price,
      'status': 'published',
      ..._seats(max, taken),
      'my_enrollment': mine,
      ...more,
    });

/// A learner's answer: full or not, the number only when 5 or fewer are left, never the taken seats.
Map<String, dynamic> _seats(int max, int taken) => {'full': taken >= max, 'seats_left': max - taken <= 5 ? max - taken : null};

Map<String, dynamic> _area(int id, String ar, String en) => {'id': id, 'name_ar': ar, 'name_en': en, 'level': 2, 'parent_id': 1};

Future<TeacherAreas> _areas() async => TeacherAreas(
      load: (parent) async => parent == null ? const [EduArea(id: 1, key: 'cairo', nameAr: 'القاهرة', nameEn: 'Cairo', hasChildren: true)] : const [EduArea(id: 11, key: 'nasr', nameAr: 'مدينة نصر', nameEn: 'Nasr City', level: 2)],
    );

TeacherProfile _teacher() => TeacherProfile.fromJson({
      'user_id': 1,
      'name': sdT('أ. ماجد الشهري', 'Mr Majed Alshehri'),
      'gender': 'male',
      'status': 'approved',
      'subjects': ['fiqh', 'nahw'],
      'bio': sdT('أدرّس الفقه والنحو منذ تسع سنوات. أبدأ معك باختبار قصير، وبعدها نمضي بخطة واضحة.',
          'I have taught fiqh and grammar for nine years. We start with a short test, then follow a clear plan.'),
      'qualifications': sdT('ماجستير أصول الفقه\nجامعة الأزهر، ٢٠١٧', 'Master of Usul al-Fiqh\nAl-Azhar University, 2017'),
      'languages': ['ar'],
      'years_experience': 9,
      'session_types': ['group', 'individual'],
      'delivery': ['online'],
      'rating': 4.9,
      'reviews_count': 213,
      'packages_count': 3,
      'reviews': [
        {'name': sdT('يوسف إبراهيم', 'Yousef Ibrahim'), 'rating': 5, 'comment': sdT('شرحه واضح وصبور، ورفعت درجتي في شهر.', 'Clear and patient, my grade went up in a month.')},
        {'name': sdT('عمر حسن', 'Omar Hassan'), 'rating': 5, 'comment': sdT('يتابع كل طالب بنفسه ويشجّعنا.', 'Follows every student himself and encourages us.')},
      ],
      'packages': [
        _pkgJson(31, sdT('حصة تجربة', 'Trial session'), sessions: 1, price: 120, max: 1, taken: 0),
        _pkgJson(32, sdT('باقة التأسيس', 'Foundation pack'), sessions: 8, price: 680, taken: 6),
        _pkgJson(33, sdT('باقة المراجعة', 'Revision pack'), sessions: 12, price: 960, taken: 10),
      ],
    });

Map<String, dynamic> _pkgJson(int id, String title, {int sessions = 8, double price = 680, int max = 10, int taken = 4}) => {
      'id': id,
      'teacher_id': 1,
      'subject': 'fiqh',
      'title': title,
      'sessions_count': sessions,
      'session_minutes': 50,
      'max_students': max,
      'price': price,
      'final_price': price,
      'currency': 'EGP',
      'status': 'published',
      ..._seats(max, taken),
    };

TeacherProfile _tp(int id, String ar, String en, List<String> subs) => TeacherProfile.fromJson({
      'user_id': id,
      'name': sdT(ar, en),
      'gender': 'male',
      'subjects': subs,
      'delivery': ['online'],
      'session_types': ['group'],
      'rating': 4.8,
      'reviews_count': 140,
    });

void main() {
  late StorageService storage;
  setUpAll(() async {
    storage = await kitGoldenSetUp();
    final sp = File('docs/v11-home/strings/new_s11.json');
    if (sp.existsSync()) translation.addAll(jsonDecode(sp.readAsStringSync()) as Map<String, dynamic>);
    final u6 = File('docs/hubs/strings/new_u6.json');
    if (u6.existsSync()) translation.addAll(jsonDecode(u6.readAsStringSync()) as Map<String, dynamic>);
  });

  testWidgets('filter sheet', (tester) async {
    await kitRender(
      tester,
      'sd_teachers_filter',
      () => SdArea(
        area: AppArea.learn,
        child: TeachersBrowseView(
          filters: TeacherFilters.none,
          areas: _areas,
          onFilters: (_) {},
          total: 3,
          items: [_tp(1, 'أ. ماجد الشهري', 'Mr Majed Alshehri', ['fiqh']), _tp(2, 'أ. فهد المطيري', 'Mr Fahad Almutairi', ['nahw'])],
        ),
      ),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
      grow: false,
      root: true,
      act: (t) async => t.tap(find.byKey(const ValueKey('teachers.filters'))),
    );
  });

  testWidgets('profile', (tester) async {
    await kitRender(
      tester,
      'sd_teacher_profile',
      () => SdArea(area: AppArea.learn, child: TeacherProfileView(teacher: _teacher(), onPackage: (_) {}, onRefresh: () async {}, onMessage: () {})),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });

  testWidgets('pack states', (tester) async {
    final soon = DateTime.now().toUtc().add(const Duration(minutes: 27, seconds: 40));
    final day = DateTime.now().toUtc().add(const Duration(hours: 23, minutes: 10));
    for (final (name, pk) in [
      ('sd_pack_open', _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions')),
      ('sd_pack_full', _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', taken: 10)),
      ('sd_pack_wait', _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', taken: 10, overbook: 'waitlist', mine: {'status': 'waitlisted', 'position': 2})),
      ('sd_pack_hold', _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', mine: {'status': 'pending_payment', 'expires_at': soon.toIso8601String().replaceAll('Z', '')})),
      ('sd_pack_offered', _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', taken: 10, overbook: 'waitlist', mine: {'status': 'offered', 'expires_at': day.toIso8601String().replaceAll('Z', '')})),
      ('sd_pack_active', _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', mine: {'status': 'active'})),
    ]) {
      await kitRender(
        tester,
        name,
        () => SdArea(area: AppArea.learn, child: PackageView(package: pk, onJoin: () {}, onLeave: () {})),
        storage: storage,
        modes: const [false],
        langs: const ['ar'],
      );
    }
    await kitRender(
      tester,
      'sd_pack_leave',
      () => SdArea(
          area: AppArea.learn,
          child: PackageView(package: _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', mine: {'status': 'active'}), onJoin: () {}, onLeave: () {})),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
      grow: false,
      root: true,
      act: (t) async => t.tap(find.byKey(const ValueKey('package.leave'))),
    );
  });

  testWidgets('mine', (tester) async {
    MyTeacher m(int id, String ar, String en, String sub, String pAr, String pEn, int sessions) => MyTeacher(
          teacher: _tp(id, ar, en, [sub]),
          activePackages: [_pkg(40 + id, pAr, pEn, sessions: sessions)],
          nextSession: DateTime.utc(2026, 12, 6, 17, 30),
        );
    await kitRender(
      tester,
      'sd_my_teachers',
      () => SdArea(
        area: AppArea.learn,
        child: MyTeachersView(
          items: [
            m(1, 'أ. ماجد الشهري', 'Mr Majed Alshehri', 'fiqh', 'باقة التأسيس', 'Foundation pack', 8),
            m(2, 'أ. خالد العتيبي', 'Mr Khalid Alotaibi', 'nahw', 'باقة المحادثة', 'Talk pack', 12),
            m(3, 'الشيخ سعد الدوسري', 'Sheikh Saad Aldosari', 'quran', 'حلقة تثبيت الحفظ', 'Memorisation circle', 10),
          ],
          onTeacher: (_) {},
          onPackage: (_) {},
          onBrowse: () {},
          onMessage: (_) {},
        ),
      ),
      storage: storage,
      modes: const [false],
      langs: const ['ar'],
    );
  });

  testWidgets('u6 checkout', (tester) async {
    mockRequestPlugins();
    for (final paid in const [true, false]) {
      final api = courseFullApi(paid: paid)..install();
      await kitRender(tester, paid ? 'u6_course_full_paid' : 'u6_course_full', courseFullScreen,
          storage: storage, modes: const [false], langs: const ['ar', 'en'], grow: false, scaffold: false, act: confirmCheckout);
      api.uninstall();
    }
  });

  // hubs U6, into D:/platform/design-match/hubs/u6
  testWidgets('u6', (tester) async {
    const soon = {'status': 'pending_payment'};
    final in25 = DateTime.now().toUtc().add(const Duration(minutes: 25)).toIso8601String().replaceAll('Z', '');
    TeacherPackage pk({int taken = 4, Map<String, dynamic>? mine, Map<String, dynamic> more = const {}}) =>
        _pkg(32, 'باقة التأسيس، ٨ حصص', 'Foundation pack, 8 sessions', taken: taken, mine: mine, more: more);
    final person = {'delivery': 'offline', 'area': _area(11, 'مدينة نصر', 'Nasr City'), 'area_id': 11, 'arrange_with_student': true, 'show_phone': true};
    Future<void> render(String name, Widget Function() w, {bool both = false, bool grow = true, bool root = false, Future<void> Function(WidgetTester)? act}) =>
        kitRender(tester, name, () => SdArea(area: AppArea.learn, child: w()),
            storage: storage, modes: both ? const [false, true] : const [false], langs: both ? const ['ar', 'en'] : const ['ar'], grow: grow, root: root, act: act);
    Widget view(TeacherPackage p, {bool unconfirmed = false, DateTime? until}) => PackageView(
        package: p, unconfirmed: unconfirmed, holdUntil: until, onJoin: () {}, onLeave: () {}, onContact: () {}, onOthers: () {}, onRefresh: () async {});

    await render(
        'u6_area',
        both: true,
        () => TeachersBrowseView(
              filters: const TeacherFilters(area: TeacherArea(id: 11, name: 'مدينة نصر', parentId: 1, parentName: 'القاهرة'), delivery: 'offline'),
              onFilters: (_) {},
              items: const [],
              total: 3,
              areas: _areas,
              onMine: () {},
              packages: [pk(taken: 8, more: person), pk(more: {...person, 'id': 33}), pk(taken: 10, more: {...person, 'id': 34, 'location': sdT('مركز النور، شارع عباس العقاد', 'Al Noor centre, Abbas El Akkad St')})],
            ));
    await render('u6_area_empty', () => TeachersBrowseView(filters: const TeacherFilters(area: TeacherArea(id: 1, name: 'القاهرة')), onFilters: (_) {}, items: const [], packages: const [], areas: _areas));
    await render('u6_in_person', both: true, () => view(pk(taken: 8, more: person)));
    await render('u6_full', () => view(pk(taken: 10)));
    await render('u6_hold', () => view(pk(mine: {...soon, 'expires_at': in25}), unconfirmed: true));
    await render('u6_retry', () => view(pk(more: {'retry_payment': true})));
    await render('u6_refund', both: true, () => view(pk(taken: 10, mine: {'status': 'refund_due'})));
    await render('u6_refund_free', () => view(pk(taken: 8, mine: {'status': 'refund_due'})));
    await render('u6_limit', () => view(pk(), until: DateTime.now().add(const Duration(hours: 3, minutes: 12))));
    await render('u6_review', () => view(pk(more: {'status': 'draft', 'review_status': 'pending'})));
    await render('u6_contact', both: true, grow: false, root: true, () => Builder(
        builder: (c) => TextButton(
            key: const ValueKey('go'),
            onPressed: () => showAppSheet<void>(c, (_) => PackageContactSheet(
                teacher: sdT('أ. ماجد الشهري', 'Mr Majed Alshehri'), contact: const PackageContact(teacherId: 1, conversationId: 3, chat: 'open', phone: '+20 100 000 0000'), onChat: () {})),
            child: const SizedBox(height: 40, width: 40))), act: (t) async => t.tap(find.byKey(const ValueKey('go'))));
    await render('u6_wizard', both: true, () => PackageWizardForm(
        draft: PackageDraft.of(pk(more: person))..area = const TeacherArea(id: 11, name: 'مدينة نصر', parentId: 1, parentName: 'القاهرة'), areas: _areas, onSave: () {}, course: const CourseBrief(id: 1, nameAr: 'دورة', nameEn: 'Course', modes: ['in_person'], places: ['center', 'home'])));
  });
}
