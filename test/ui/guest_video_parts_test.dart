// The guest video page's plain-values parts (D-2328 … D-2331): every widget through the layout harness (320×640 and
// 1400×900, ar / en, text scale 1.3) with long Arabic names, the bar's buttons (a null callback hides one, each
// fires once, a stream error shows reload, ±10 s give way below 360 px), the end card's variants (course + two
// next, course only, teacher only, nothing, a 200-high box), the code gate (idle, busy, error, locked, submit once,
// Enter submits) and GuestCourse.fromJson / priceLabel.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_price_tag.dart' show coursePriceLabel;
import 'package:flutter_education_app/features/home/student/models.dart' show AppCurrency;
import 'package:flutter_education_app/features/records/guest_video_parts.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _longAr = 'التفاضل والتكامل المتقدم للفرقة الثانية — الفصل الدراسي الثاني مع التطبيقات الهندسية والفيزيائية';

Map<String, dynamic> _json(int id, {Object? price = 450, Object? finalPrice = 300, bool free = false}) => {
      'id': id,
      'name_ar': '$_longAr $id',
      'name_en': 'Advanced calculus for the second year, term two, with engineering and physics uses $id',
      'image_url': null,
      'is_free': free,
      'price': price,
      'final_price': finalPrice,
      'currency': 'EGP',
      'teacher': {'name': 'د. عبد الرحمن محمد عبد العزيز الشناوي', 'image_url': null, 'username': 'dr.abdo'},
    };

GuestCourse _course(int id, {bool free = false}) => GuestCourse.fromJson(_json(id, free: free))!;

Widget _box(Widget child, {double height = 400}) => Center(
      child: SizedBox(height: height, child: AspectRatio(aspectRatio: 16 / 9, child: child)),
    );

Widget _bar({
  bool playing = false,
  bool error = false,
  VoidCallback? onPlayPause,
  VoidCallback? onBack,
  VoidCallback? onFwd,
  VoidCallback? onReload,
  VoidCallback? onAudio,
  VoidCallback? onFull,
  bool audioOnly = false,
}) =>
    Align(
      alignment: Alignment.bottomCenter,
      child: GuestPlayerControls(
        playing: playing,
        hasError: error,
        scrub: const LinearProgressIndicator(value: 0.4),
        onPlayPause: onPlayPause ?? () {},
        onBack10: onBack ?? () {},
        onForward10: onFwd ?? () {},
        onReload: onReload,
        audioOnly: audioOnly,
        onAudioOnly: onAudio,
        onFullscreen: onFull,
      ),
    );

void main() {
  setUpAll(() {
    translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    translation.addAll(jsonDecode(File('docs/teacher-home/strings/G1.json').readAsStringSync()) as Map<String, dynamic>);
  });
  setUp(() => AppConfig.lang = 'ar');

  group('GuestCourse', () {
    test('fromJson reads the public block and picks the name by language', () {
      final c = _course(7);
      expect(c.id, 7);
      expect(c.name, startsWith('التفاضل'));
      expect(c.teacherName, startsWith('د.'));
      expect(c.teacherUsername, 'dr.abdo');
      expect(c.price, 450);
      expect(c.finalPrice, 300);
      expect(c.isFree, isFalse);
      AppConfig.lang = 'en';
      expect(GuestCourse.fromJson(_json(7))!.name, startsWith('Advanced'));
      expect(GuestCourse.fromJson({..._json(7), 'name_en': null})!.name, startsWith('التفاضل'));
    });

    test('fromJson refuses what is not a course; prices parse from strings; final price defaults to price', () {
      expect(GuestCourse.fromJson(null), isNull);
      expect(GuestCourse.fromJson('x'), isNull);
      expect(GuestCourse.fromJson({'id': 0, 'name_ar': 'a'}), isNull);
      expect(GuestCourse.fromJson({'id': 3}), isNull);
      final s = GuestCourse.fromJson({'id': '3', 'name_en': 'A', 'price': '120.5'})!;
      expect(s.id, 3);
      expect(s.name, 'A');
      expect(s.finalPrice, 120.5);
      expect(s.teacherName, isNull);
      expect(s.currency, 'EGP');
      expect(GuestCourse.fromJson({'id': 4, 'name': 'B'})!.isFree, isTrue);
      expect(GuestCourse.fromJson(_json(5, free: true))!.isFree, isTrue);
    });

    test('listFrom keeps the order and skips bad entries', () {
      final l = GuestCourse.listFrom([_json(1), null, {'id': 2}, _json(3)]);
      expect(l.map((e) => e.id).toList(), [1, 3]);
      expect(GuestCourse.listFrom(null), isEmpty);
      expect(GuestCourse.listFrom({'id': 1}), isEmpty);
    });

    test('priceLabel is coursePriceLabel', () {
      for (final lang in ['ar', 'en']) {
        AppConfig.lang = lang;
        expect(_course(1).priceLabel(), coursePriceLabel(AppCurrency.egp, 300));
        expect(_course(1, free: true).priceLabel(), coursePriceLabel(AppCurrency.egp, 0));
        final usd = GuestCourse.fromJson({..._json(2), 'currency': 'usd'})!;
        expect(usd.priceLabel(), coursePriceLabel(AppCurrency.usd, 300));
      }
      expect(_course(1).wasLabel, isNotNull);
      expect(GuestCourse.fromJson(_json(1, finalPrice: 450))!.wasLabel, isNull);
    });

    test('guestRecommendOn follows the kill switch', () {
      final prev = AppConfig.disableList;
      addTearDown(() => AppConfig.disableList = prev);
      AppConfig.disableList = [];
      expect(guestRecommendOn, isTrue);
      AppConfig.disableList = [kGuestRecommendFeatureKey];
      expect(guestRecommendOn, isFalse);
    });
  });

  group('layout', () {
    testWidgets('the bar with every button and in audio mode', (t) async {
      await expectNoLayoutErrors(t, () => _bar(onAudio: () {}, onFull: () {}, onReload: () {}));
      await expectNoLayoutErrors(t, () => _bar(playing: true, audioOnly: true, onAudio: () {}, onFull: () {}));
      await expectNoLayoutErrors(t, () => _bar(error: true, onReload: () {}, onAudio: () {}, onFull: () {}));
    });

    testWidgets('the audio cover', (t) async {
      await expectNoLayoutErrors(t, () => _box(const GuestAudioCover(watermark: 'د. عبد الرحمن', site: 'alfheemacademy.com')));
      await expectNoLayoutErrors(t, () => _box(const GuestAudioCover(), height: 180));
    });

    testWidgets('course card, next courses, teacher link', (t) async {
      await expectNoLayoutErrors(
        t,
        () => ListView(padding: const EdgeInsets.all(16), children: [
          GuestCourseCard(course: _course(1), onOpen: () {}),
          GuestCourseCard(course: GuestCourse.fromJson({..._json(9), 'image_url': 'https://img.test/c.png'})!, onOpen: () {}),
          GuestCourseCard(course: _course(2, free: true), onOpen: () {}, compact: true),
          GuestNextCourses(courses: [for (var i = 3; i < 9; i++) _course(i)], onOpen: (_) {}),
          GuestTeacherLink(name: 'د. عبد الرحمن محمد عبد العزيز الشناوي أستاذ الرياضيات', onOpen: () {}),
          GuestTeacherLink(name: 'Sara', imageUrl: 'https://img.test/t.png', onOpen: () {}),
        ]),
      );
    });

    testWidgets('end card variants', (t) async {
      final variants = <Widget Function()>[
        () => GuestEndCard(course: _course(1), next: [_course(2), _course(3), _course(4)], onOpen: (_) {}, onReplay: () {}),
        () => GuestEndCard(course: _course(1), onOpen: (_) {}, onReplay: () {}),
        () => GuestEndCard(teacherName: 'د. عبد الرحمن محمد', onTeacher: () {}, onOpen: (_) {}, onReplay: () {}),
        () => GuestEndCard(onOpen: (_) {}, onReplay: () {}),
      ];
      for (final v in variants) {
        await expectNoLayoutErrors(t, () => _box(v()));
        await expectNoLayoutErrors(t, () => _box(v(), height: 200));
      }
    });

    testWidgets('the code gate', (t) async {
      final ctl = TextEditingController();
      addTearDown(ctl.dispose);
      Widget gate({bool busy = false, String? error, bool locked = false}) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: GuestCodeGate(
              title: _longAr,
              teacherName: 'د. عبد الرحمن محمد عبد العزيز',
              controller: ctl,
              onSubmit: () {},
              busy: busy,
              error: error,
              locked: locked,
            ),
          );
      await expectNoLayoutErrors(t, gate);
      await expectNoLayoutErrors(t, () => gate(busy: true));
      await expectNoLayoutErrors(t, () => gate(error: 'gv_code_wrong'.tr));
      await expectNoLayoutErrors(t, () => gate(locked: true));
    });
  });

  group('behaviour', () {
    testWidgets('a null callback hides its button; each fires once', (t) async {
      final hits = <String>[];
      await t.pumpWidget(layoutHost(_bar(
        onPlayPause: () => hits.add('play'),
        onBack: () => hits.add('back'),
        onFwd: () => hits.add('fwd'),
        onAudio: () => hits.add('audio'),
        onFull: () => hits.add('full'),
      )));
      for (final k in ['gv.play', 'gv.back10', 'gv.fwd10', 'gv.audio', 'gv.fullscreen']) {
        await t.tap(find.byKey(ValueKey(k)));
      }
      expect(hits, ['play', 'back', 'fwd', 'audio', 'full']);
      expect(find.byKey(const ValueKey('gv.reload')), findsNothing);

      await t.pumpWidget(layoutHost(_bar()));
      expect(find.byKey(const ValueKey('gv.audio')), findsNothing);
      expect(find.byKey(const ValueKey('gv.fullscreen')), findsNothing);
      expect(find.byKey(const ValueKey('gv.play')), findsOneWidget);
    });

    testWidgets('a stream error shows reload; audio mode says back to the video', (t) async {
      var reloads = 0;
      await t.pumpWidget(layoutHost(_bar(error: true, onReload: () => reloads++, onAudio: () {}, audioOnly: true)));
      expect(find.byKey(const ValueKey('gv.play')), findsNothing);
      await t.tap(find.byKey(const ValueKey('gv.reload')));
      expect(reloads, 1);
      expect(find.byTooltip('gv_audio_back'.tr), findsOneWidget);
    });

    testWidgets('below 360 px the ±10 s buttons go first', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(340, 640);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(layoutHost(_bar(onAudio: () {}, onFull: () {})));
      expect(find.byKey(const ValueKey('gv.back10')), findsNothing);
      expect(find.byKey(const ValueKey('gv.fullscreen')), findsOneWidget);
      t.view.physicalSize = const Size(800, 640);
      await t.pump();
      expect(find.byKey(const ValueKey('gv.back10')), findsOneWidget);
    });

    testWidgets('end card: subscribe, two next at most, replay; short boxes drop next then cover', (t) async {
      final opened = <int>[];
      var replays = 0;
      Widget end(double h) => layoutHost(_box(
            GuestEndCard(
              course: _course(1),
              next: [_course(2), _course(3), _course(4)],
              onOpen: (c) => opened.add(c.id),
              onReplay: () => replays++,
            ),
            height: h,
          ));
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1400, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(end(560));
      expect(find.text('gv_course_subscribe'.tr), findsOneWidget);
      expect(find.byKey(const ValueKey('gv.end.next.2')), findsOneWidget);
      expect(find.byKey(const ValueKey('gv.end.next.3')), findsOneWidget);
      expect(find.byKey(const ValueKey('gv.end.next.4')), findsNothing);
      for (final k in ['gv.end.subscribe', 'gv.end.next.3', 'gv.end.replay']) {
        await t.ensureVisible(find.byKey(ValueKey(k)));
        await t.pump();
        await t.tap(find.byKey(ValueKey(k)));
      }
      await t.pump(const Duration(milliseconds: 400));
      expect(opened, [1, 3]);
      expect(replays, 1);

      await t.pumpWidget(end(420));
      expect(find.byKey(const ValueKey('gv.end.next.2')), findsOneWidget);
      expect(find.byKey(const ValueKey('gv.end.next.3')), findsNothing);
      await t.pumpWidget(end(360));
      expect(find.byKey(const ValueKey('gv.end.next.2')), findsNothing);
      expect(find.byIcon(Icons.menu_book_rounded), findsOneWidget); // the cover still shows
      await t.pumpWidget(end(200));
      expect(find.byIcon(Icons.menu_book_rounded), findsNothing);
      expect(find.text('gv_end_line'.tr), findsNothing);
      expect(find.byKey(const ValueKey('gv.end.subscribe')), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('gv.end.replay')));
      await t.pump(const Duration(milliseconds: 400));
      expect(replays, 2);
    });

    testWidgets('end card without a course: the teacher, or watch again alone', (t) async {
      var teacher = 0;
      await t.pumpWidget(layoutHost(_box(GuestEndCard(
        teacherName: 'Sara',
        onTeacher: () => teacher++,
        onOpen: (_) {},
        onReplay: () {},
      ))));
      await t.tap(find.byKey(const ValueKey('gv.end.teacher')));
      await t.pump(const Duration(milliseconds: 400));
      expect(teacher, 1);
      expect(find.byKey(const ValueKey('gv.end.subscribe')), findsNothing);

      await t.pumpWidget(layoutHost(_box(GuestEndCard(teacherName: 'Sara', onOpen: (_) {}, onReplay: () {}))));
      expect(find.byKey(const ValueKey('gv.end.teacher')), findsNothing);
      expect(find.byKey(const ValueKey('gv.end.replay')), findsOneWidget);
    });

    testWidgets('next courses: nothing when empty; a tap opens that course', (t) async {
      GuestCourse? got;
      await t.pumpWidget(layoutHost(GuestNextCourses(courses: const [], onOpen: (_) {})));
      expect(find.text('gv_next_title'.tr), findsNothing);
      await t.pumpWidget(layoutHost(GuestNextCourses(courses: [_course(5)], onOpen: (c) => got = c)));
      await t.tap(find.byKey(const ValueKey('gv.next.5')));
      await t.pump(const Duration(milliseconds: 400));
      expect(got?.id, 5);
    });

    testWidgets('course card and teacher link open once', (t) async {
      var course = 0, teacher = 0;
      await t.pumpWidget(layoutHost(Column(children: [
        GuestCourseCard(course: _course(1), onOpen: () => course++),
        GuestTeacherLink(name: 'Sara', onOpen: () => teacher++),
      ])));
      await t.tap(find.byKey(const ValueKey('gv.course.open')));
      await t.tap(find.byKey(const ValueKey('gv.teacher')));
      await t.pump(const Duration(milliseconds: 400));
      expect((course, teacher), (1, 1));
      expect(find.text('gv_course_kicker'.tr), findsOneWidget);
    });

    testWidgets('code gate: the button and Enter submit once; busy and locked do not', (t) async {
      final ctl = TextEditingController();
      addTearDown(ctl.dispose);
      var submits = 0;
      Widget gate({bool busy = false, bool locked = false, String? error}) => layoutHost(SingleChildScrollView(
            child: GuestCodeGate(
              title: 'Lecture 3',
              controller: ctl,
              onSubmit: () => submits++,
              busy: busy,
              locked: locked,
              error: error,
            ),
          ));
      await t.pumpWidget(gate());
      await t.tap(find.byKey(const ValueKey('gv.code.open')));
      await t.pump(const Duration(milliseconds: 400));
      expect(submits, 1);
      await t.enterText(find.byType(TextField), 'AB12CD');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
      expect(submits, 2);
      expect(ctl.text, 'AB12CD');

      await t.pumpWidget(gate(error: 'gv_code_wrong'.tr));
      expect(find.text('gv_code_wrong'.tr), findsOneWidget);

      await t.pumpWidget(gate(busy: true));
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pump();
      expect(submits, 2);

      await t.pumpWidget(gate(locked: true, error: 'gv_code_wrong'.tr));
      expect(find.byKey(const ValueKey('gv.code.locked')), findsOneWidget);
      expect(t.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      await t.tap(find.byKey(const ValueKey('gv.code.open')), warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 400));
      expect(submits, 2);
    });
  });
}
