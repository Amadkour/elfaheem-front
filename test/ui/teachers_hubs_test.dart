// Hubs U6: teachers and packages answered by the server the way it answers a LEARNER (no `seats_taken`, no waiting
// count): the seats are only the server's own words, the states after a declined / late payment or too many holds, the
// area filter, "Agree with the teacher", the subject a tab opens on, and the wizard's place and phone fields.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/edu/edu_catalog.dart';
import 'package:flutter_education_app/features/auth/auth_provider.dart';
import 'package:flutter_education_app/features/hubs/packages_hub.dart';
import 'package:flutter_education_app/features/rewards/rewards_models.dart' show kRewardsCouponsKey;
import 'package:flutter_education_app/features/teachers/course_packages/course_packages_models.dart';
import 'package:flutter_education_app/features/teachers/package_wizard.dart';
import 'package:flutter_education_app/features/teachers/teacher_discovery.dart';
import 'package:flutter_education_app/features/teachers/teachers_hub_parts.dart';
import 'package:flutter_education_app/features/teachers/teachers_models.dart';
import 'package:flutter_education_app/features/teachers/teachers_parts.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';
import 'teachers_models_test.dart' show packageJson, profileJson;

/// Cairo (1) with Nasr City (11), and Giza (2) with no cities.
Future<TeacherAreas> _areas() async => TeacherAreas(
      load: (parent) async => parent == null
          ? const [
              EduArea(id: 1, key: 'cairo', nameAr: 'القاهرة', nameEn: 'Cairo', hasChildren: true),
              EduArea(id: 2, key: 'giza', nameAr: 'الجيزة', nameEn: 'Giza'),
            ]
          : const [EduArea(id: 11, key: 'nasr', nameAr: 'مدينة نصر', nameEn: 'Nasr City', level: 2)],
    );

TeacherPackage _pkg([Map<String, dynamic> over = const {}]) => TeacherPackage.fromJson({...packageJson(), ...over});

Map<String, dynamic> _area([int id = 11]) => {'id': id, 'name_ar': 'مدينة نصر', 'name_en': 'Nasr City', 'level': 2, 'parent_id': 1};

Future<void> _frames(WidgetTester tester, [int n = 10]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const _fcourse = CourseBrief(id: 1, nameAr: 'دورة', modes: ['live', 'recorded', 'in_person'], places: ['center', 'home']);

void main() {
  late MyAuthProvider auth;
  setUpAll(() {
    translation = {
      ...jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>,
      if (File('docs/hubs/strings/new_u6.json').existsSync()) ...jsonDecode(File('docs/hubs/strings/new_u6.json').readAsStringSync()) as Map<String, dynamic>,
    };
  });
  setUp(() async {
    AppConfig.lang = 'en';
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    final storage = await StorageService.getInstance();
    await storage.saveUser({'id': 5, 'name': 'Ali', 'gmail': 'u@example.com', 'role': 'student'});
    auth = MyAuthProvider(storage: storage);
  });
  tearDown(() => AppConfig.setDisableList(const []));

  Future<void> pump(WidgetTester tester, Widget page) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ChangeNotifierProvider<MyAuthProvider>.value(value: auth, child: layoutHost(page, scale: 1, scaffold: false)));
    await _frames(tester);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  FakeApi serve(Map<String, FakeHandler> routes) {
    mockRequestPlugins();
    final api = FakeApi(routes, latency: const Duration(milliseconds: 10))..install();
    addTearDown(api.uninstall);
    return api;
  }

  group('seats', () {
    test('only the server\'s number, never worked out from seats_taken or the size', () {
      final many = _pkg({'seats_left': null, 'full': false});
      expect((many.seatsLeft, packageSeatsText(many), packageSeatsShown(many)), (null, '', null));
      final owner = TeacherPackage.fromJson(packageJson(owner: true)..['seats_left'] = null);
      expect((owner.seatsTaken, owner.seatsLeft), (3, null));
      final few = _pkg({'seats_left': 2, 'full': false});
      expect((few.seatsLeft, packageSeatsText(few)), (2, seatsLeftText(2)));
      final full = _pkg({'seats_left': 0, 'full': true});
      expect((full.isClosedFull, packageSeatsText(full)), (true, 'Full'));
    });

    testWidgets('the card: a chip with few left, "Full" when full, nothing when many', (tester) async {
      for (final (over, text) in [
        ({'seats_left': 2, 'full': false}, seatsLeftText(2)),
        ({'seats_left': 0, 'full': true, 'overbook': 'none'}, 'Full'),
        ({'seats_left': 0, 'full': true, 'overbook': 'waitlist'}, 'Waiting list open'),
        ({'seats_left': null, 'full': false}, null),
      ]) {
        await pump(tester, Scaffold(body: ListView(children: [PackageCard(package: _pkg(over))])));
        if (text == null) {
          expect(find.textContaining('left'), findsNothing);
          expect(find.text('Full'), findsNothing);
        } else {
          expect(find.text(text), findsOneWidget);
        }
      }
      await close(tester);
    });

    test('a teacher card\'s "from" price is the server\'s', () {
      final p = TeacherProfile.fromJson({...profileJson(), 'from_price': 120, 'from_currency': 'EGP'});
      expect(teacherFromLabel(p), contains('120'));
      expect(teacherFromLabel(TeacherProfile.fromJson({...profileJson(), 'packages': []})), isNull);
    });
  });

  group('states', () {
    test('what the server says → the state', () {
      const refund = {'status': 'refund_due'};
      for (final (over, want) in <(Map<String, dynamic>, PackageJoinState)>[
        ({'retry_payment': true}, PackageJoinState.retryPayment),
        ({'full': true, 'seats_left': 0, 'overbook': 'none', 'retry_payment': true}, PackageJoinState.full),
        ({'full': true, 'seats_left': 0, 'my_enrollment': refund}, PackageJoinState.refundDue),
        ({'my_enrollment': refund}, PackageJoinState.refundSeatFree),
        ({'status': 'closed', 'my_enrollment': refund}, PackageJoinState.refundDue),
        ({'status': 'draft', 'review_status': 'pending'}, PackageJoinState.underReview),
        ({'full': true, 'seats_left': 0, 'my_enrollment': {'status': 'pending_payment'}}, PackageJoinState.pendingPayment),
      ]) {
        expect(packageJoinState(_pkg(over)), want, reason: '$over');
      }
    });

    testWidgets('each state says what happened and what to do next', (tester) async {
      final soon = DateTime.now().toUtc().add(const Duration(minutes: 25)).toIso8601String().replaceAll('Z', '');
      final held = {'my_enrollment': {'status': 'pending_payment', 'expires_at': soon}};
      for (final (over, unconfirmed, texts, keys, gone) in <(Map<String, dynamic>, bool, List<String>, List<String>, List<String>)>[
        ({'full': true, 'seats_left': 0, 'overbook': 'none'}, false, ['u6_full', 'u6_full_body'], ['package.others'], ['package.join.full']),
        ({'retry_payment': true}, false, ['u6_retry_title', 'u6_retry_body'], ['package.join.retryPayment'], []),
        (held, false, ['u6_hold_body'], ['package.join.pendingPayment', 'package.leave'], ['package.check']),
        (held, true, ['u6_hold_wait', 'u6_hold_unpaid'], ['package.check', 'package.join.pendingPayment'], []),
        ({'full': true, 'seats_left': 0, 'my_enrollment': {'status': 'refund_due'}}, false, ['u6_refund_title', 'u6_refund_body'], [], ['package.join.refundDue', 'package.leave']),
        ({'my_enrollment': {'status': 'refund_due'}}, false, ['u6_refund_title', 'u6_refund_free_body', 'u6_refund_take'], ['package.join.refundSeatFree'], []),
        ({'status': 'draft', 'review_status': 'pending'}, false, ['u6_review_chip', 'u6_review_body'], [], ['package.join.underReview', 'package.contact']),
      ]) {
        await pump(
            tester,
            Scaffold(
                body: PackageView(package: _pkg(over), unconfirmed: unconfirmed, onJoin: () {}, onLeave: () {}, onContact: () {}, onOthers: () {}, onRefresh: () async {})));
        for (final s in texts) {
          expect(find.text(s.tr), findsWidgets, reason: '$over: $s');
        }
        for (final k in keys) {
          expect(find.byKey(ValueKey(k)), findsOneWidget, reason: '$over: $k');
        }
        for (final k in gone) {
          expect(find.byKey(ValueKey(k)), findsNothing, reason: '$over: $k');
        }
      }
      await close(tester);
    });

    testWidgets('429 seat_hold_limit: the page says when booking opens again, no dead button', (tester) async {
      AppConfig.setDisableList(const [kRewardsCouponsKey]);
      serve({
        'GET /api/v1/packages/11': (_) => packageJson(),
        'POST /api/v1/packages/11/enroll': (_) => const FakeResponse(429, {
              'detail': {'code': 'seat_hold_limit', 'message': 'x', 'retry_after_minutes': 90},
            }),
      });
      await pump(tester, const PackagePage(packageId: 11));
      await tester.tap(find.byKey(const ValueKey('package.join.pay')));
      await _frames(tester);
      // D-2955: the booking sheet confirms first; the refusal closes it and the page counts down
      await tester.tap(find.byKey(const ValueKey('pkb.next')));
      await _frames(tester);
      expect(find.text('u6_limit_title'.tr), findsOneWidget);
      expect(find.text('u6_limit_body'.tr), findsOneWidget);
      expect(find.byKey(const ValueKey('package.join.pay')), findsNothing);
      await close(tester);
    });
  });

  group('find a teacher', () {
    testWidgets('opened from a tab: that subject only, Back returns to the tab', (tester) async {
      final api = serve({
        'GET /api/v1/teachers': (_) => {'items': [profileJson()], 'total': 1, 'page': 1},
      });
      await pump(tester, Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => openTeachers(c, subject: 'nahw'), child: const Text('tab')))));
      await tester.tap(find.text('tab'));
      await _frames(tester);
      final q = api.calls.singleWhere((c) => c.path == '/api/v1/teachers').query;
      expect(q['subject'], 'nahw');
      expect(find.byType(TeacherListCard), findsOneWidget);
      await tester.pageBack();
      await _frames(tester);
      expect(find.byType(TeachersTab), findsNothing);
      expect(find.text('tab'), findsOneWidget);
      await close(tester);
    });

    testWidgets('switched off: a page that says so, no request', (tester) async {
      AppConfig.setDisableList(const ['teacher_discovery']);
      final api = serve({});
      await pump(tester, const TeachersTab(pushed: true));
      expect(find.text('u6_teachers_off'.tr), findsOneWidget);
      expect(api.calls, isEmpty);
      await close(tester);
    });

    testWidgets('an area lists the in-person packages there; taking it off lists teachers again', (tester) async {
      final api = serve({
        'GET /api/v1/teachers': (_) => {'items': [profileJson()], 'total': 1, 'page': 1},
        'GET /api/v1/packages': (_) => {
              'items': [
                {...packageJson(), 'id': 21, 'delivery': 'offline', 'area_id': 11, 'area': _area()},
                {...packageJson(price: 900, discount: null), 'id': 22, 'delivery': 'offline'},
              ],
              'total': 2,
              'page': 1,
            },
      });
      await pump(tester, const TeachersTab());
      final view = tester.widget<TeachersBrowseView>(find.byType(TeachersBrowseView));
      view.onFilters(const TeacherFilters(subject: 'tajweed', area: TeacherArea(id: 11, name: 'Nasr City'), delivery: 'offline', priceMax: 600));
      await _frames(tester);
      final q = api.calls.singleWhere((c) => c.path == '/api/v1/packages').query;
      expect((q['area_id'].toString(), q['delivery'], q['subject']), ('11', 'offline', 'tajweed'));
      expect(find.byType(PackageCard), findsOneWidget, reason: 'the 900 one is over the highest price');
      expect(find.byKey(const ValueKey('teachers.area')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('teachers.area.remove')));
      await _frames(tester);
      expect(find.byType(PackageCard), findsNothing);
      expect(find.byType(TeacherListCard), findsOneWidget);
      await close(tester);
    });
  });

  group('agree with the teacher', () {
    Map<String, dynamic> inPerson([Map<String, dynamic> over = const {}]) =>
        {...packageJson(), 'delivery': 'offline', 'location': null, 'arrange_with_student': true, ...over};

    testWidgets('asked on the tap only; the phone is drawn only when the server sends one', (tester) async {
      var answer = <String, dynamic>{'teacher_id': 7, 'conversation_id': null, 'chat': 'chat_off', 'phone': '+20 100 000 0000', 'phone_shared': true};
      final api = serve({
        'GET /api/v1/packages/11': (_) => inPerson({'show_phone': true}),
        'POST /api/v1/packages/11/contact': (_) => answer,
      });
      await pump(tester, const PackagePage(packageId: 11));
      expect(api.calls.where((c) => c.path.endsWith('/contact')), isEmpty);
      expect(find.text('u6_place_arrange'.tr), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('package.contact')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('package.contact')));
      await _frames(tester);
      expect(find.byKey(const ValueKey('contact.phone')), findsOneWidget);
      expect(find.text('+20 100 000 0000'), findsOneWidget);
      expect(find.byKey(const ValueKey('contact.why')), findsOneWidget);
      expect(find.byKey(const ValueKey('contact.chat')), findsNothing);
      Navigator.of(tester.element(find.byType(PackageContactSheet))).pop();
      await _frames(tester);

      answer = {'teacher_id': 7, 'conversation_id': null, 'chat': 'blocked', 'phone': null};
      await tester.tap(find.byKey(const ValueKey('package.contact')));
      await _frames(tester);
      expect(find.byKey(const ValueKey('contact.phone')), findsNothing);
      expect(find.textContaining('u6_contact_blocked'.tr), findsOneWidget);
      await close(tester);
    });

    testWidgets('an online package offers it only to who holds a seat', (tester) async {
      for (final (over, n) in [
        ({'delivery': 'online'}, findsNothing),
        ({'delivery': 'online', 'my_enrollment': {'status': 'waitlisted', 'position': 1}}, findsNothing),
        ({'delivery': 'online', 'my_enrollment': {'status': 'active'}}, findsOneWidget),
        ({'delivery': 'both'}, findsOneWidget),
      ]) {
        await pump(tester, Scaffold(body: PackageView(package: _pkg(over), onContact: () {})));
        expect(find.byKey(const ValueKey('package.contact')), n, reason: '$over');
      }
      await close(tester);
    });
  });

  group('the wizard', () {
    test('the body keeps every field and adds the area, the agreement and the phone', () {
      final p = _pkg({'delivery': 'offline', 'area_id': 11, 'area': _area(), 'arrange_with_student': true, 'show_phone': true, 'duration_weeks': 4, 'outline': [{'title': 'One', 'points': ['a']}]});
      final b = PackageDraft.of(p).toJson();
      expect((b['area_id'], b['arrange_with_student'], b['show_phone']), (11, true, true));
      expect(
          b.keys.toSet(),
          {
            'subject', 'title', 'description', 'goal', 'level', 'delivery', 'location', 'sessions_count', 'session_minutes', 'schedule', 'start_date', //
            'max_students', 'overbook', 'overbook_limit', 'price', 'currency', 'discount_percent', 'duration_weeks', 'outline', //
            'area_id', 'arrange_with_student', 'show_phone',
          });
      expect((b['title'], b['duration_weeks'], b['price'], b['location']), (p.title, 4, 300, 'مسجد النور'));
      // online: no place, and an old area is cleared on the server
      final online = (PackageDraft.of(p)..delivery = 'online').toJson();
      expect((online.containsKey('area_id'), online['area_id'], online['arrange_with_student']), (true, null, false));
    });

    test('the phone switched off by the platform: the key is left out, the choice stays', () {
      AppConfig.setDisableList(const [kPackagesPhoneFeature]);
      expect(PackageDraft.of(_pkg({'show_phone': false})).toJson().containsKey('show_phone'), isFalse);
    });

    test('a waiting edit\'s place is what the teacher keeps editing', () {
      final d = PackageDraft.of(_pkg({
        'delivery': 'offline', 'area_id': 2, 'area': _area(2), 'review_status': 'approved',
        'pending_changes': {'area_id': 11, 'arrange_with_student': true, 'show_phone': true},
      }));
      expect((d.area?.id, d.arrangeWithStudent, d.showPhone), (11, true, true));
    });

    testWidgets('in person: at the centre (default location, area) or by agreement (no place); the phone switch', (tester) async {
      final d = PackageDraft.of(_pkg({'delivery': 'offline', 'location': null}))
        ..mode = 'in_person'
        ..place = 'center';
      await pump(tester, Scaffold(body: PackageWizardForm(draft: d, course: _fcourse, moreOpen: true, areas: _areas, defaultCenter: 'My centre', onSave: () {})));
      expect(find.byKey(const ValueKey('package.area')), findsOneWidget);
      expect(find.byKey(const ValueKey('package.location')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('package.place.center')));
      await tester.tap(find.byKey(const ValueKey('package.place.center')));
      await _frames(tester, 3);
      expect(d.location, 'My centre', reason: 'the teacher\'s default centre');
      expect(find.text('u6_wz_phone_seat'.tr), findsNothing);
      expect(find.text('u6_wz_phone_open'.tr), findsOneWidget);
      await tester.ensureVisible(find.byKey(const ValueKey('package.place.agree')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('package.place.agree')));
      await _frames(tester, 3);
      expect(d.arrangeWithStudent, isTrue);
      expect(find.byKey(const ValueKey('package.location')), findsNothing, reason: 'by agreement: no place');
      await tester.ensureVisible(find.byKey(const ValueKey('package.phone')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('package.phone')));
      await _frames(tester, 3);
      expect(d.showPhone, isTrue);
      await close(tester);

      // remote: nobody without a seat can ask for the number
      await pump(tester, Scaffold(body: PackageWizardForm(draft: PackageDraft.of(_pkg({'delivery': 'online'}))..mode = 'live', course: _fcourse, moreOpen: true, areas: _areas, onSave: () {})));
      expect(find.byKey(const ValueKey('package.area')), findsNothing);
      expect(find.text('u6_wz_phone_seat'.tr), findsOneWidget);
      await close(tester);

      AppConfig.setDisableList(const [kPackagesPhoneFeature]);
      await pump(tester, Scaffold(body: PackageWizardForm(draft: PackageDraft.of(_pkg()), course: _fcourse, moreOpen: true, areas: _areas, onSave: () {})));
      expect(find.byKey(const ValueKey('package.phone')), findsNothing);
      await close(tester);
    });
  });

  testWidgets('no overflow: area results, the filter form, the contact sheet, every new state, the wizard\'s place', (tester) async {
    const longArea = TeacherArea(id: 11, name: 'التجمع الخامس والقاهرة الجديدة والعاصمة الإدارية', parentId: 1, parentName: 'القاهرة');
    await expectNoLayoutErrors(
      tester,
      () => TeachersBrowseView(
        filters: const TeacherFilters(area: longArea),
        onFilters: (_) {},
        items: const [],
        total: 2,
        packages: [_pkg({'area': _area(), 'delivery': 'offline'}), _pkg({'full': true, 'seats_left': 0})],
        areas: _areas,
      ),
    );
    await expectNoLayoutErrors(tester, () => TeachersBrowseView(filters: const TeacherFilters(area: longArea), onFilters: (_) {}, items: const [], packages: const []));
    await expectNoLayoutErrors(tester, () => SingleChildScrollView(child: TeacherFiltersForm(initial: const TeacherFilters(area: longArea), areas: _areas)));
    await expectNoLayoutErrors(
        tester,
        () => const SingleChildScrollView(
            child: PackageContactSheet(
                teacher: 'الشيخة فاطمة عبد الرحمن محمد الأنصاري الحافظة المجازة بالقراءات العشر',
                contact: PackageContact(teacherId: 7, conversationId: 3, chat: 'open', phone: '+20 100 000 0000'))));
    for (final over in <Map<String, dynamic>>[
      {'retry_payment': true},
      {'full': true, 'seats_left': 0, 'my_enrollment': {'status': 'refund_due'}},
      {'my_enrollment': {'status': 'refund_due'}},
      {'status': 'draft', 'review_status': 'pending'},
      {'full': true, 'seats_left': 0, 'overbook': 'none'},
    ]) {
      await expectNoLayoutErrors(tester, () => PackageView(package: _pkg({...over, 'show_phone': true}), onJoin: () {}, onLeave: () {}, onContact: () {}, onOthers: () {}));
    }
    await expectNoLayoutErrors(tester, () => PackageView(package: _pkg(), holdUntil: DateTime.now().add(const Duration(hours: 3)), onJoin: () {}));
    await expectNoLayoutErrors(
        tester,
        () => PackageWizardForm(
            draft: PackageDraft.of(_pkg({'delivery': 'offline'}))
              ..mode = 'in_person'
              ..area = longArea
              ..showPhone = true,
            course: _fcourse,
            moreOpen: true,
            areas: _areas,
            onSave: () {}));
  });
}
