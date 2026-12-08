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
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';
import 'sd_demo.dart';

TeacherPackage _pkg(int id, String ar, String en, {int sessions = 8, double price = 680, int max = 10, int taken = 4, String overbook = 'none', Map<String, dynamic>? mine}) =>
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
      'seats_taken': taken,
      'waitlist_count': overbook == 'waitlist' ? 3 : 0,
      'my_enrollment': mine,
    });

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
      'seats_taken': taken,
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
  });

  testWidgets('filter sheet', (tester) async {
    await kitRender(
      tester,
      'sd_teachers_filter',
      () => SdArea(
        area: AppArea.learn,
        child: TeachersBrowseView(
          filters: TeacherFilters.none,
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
}
