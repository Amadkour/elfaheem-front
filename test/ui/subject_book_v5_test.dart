// The course book, V5 B2 (SubjectBookStage on the enrolled student's subject page): what opens it (a resting mouse,
// being whole on a touch screen, a tap that holds it open), Reduce motion, the spine's side in Arabic and English,
// the bookmark page's three states with their buttons, the kill switch, the payload, and no layout error on the
// open spread at any size / language / text scale.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart';
import 'package:flutter_education_app/features/courses/course_space/subject_space.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import '../support/redesign/sb_subject_fakes.dart';
import 'layout_harness.dart';

// a tablet: from Breakpoints.mobile the book opens in place (a phone's small book opens in a sheet, `.pf.cmp`)
const _phone = Size(820, 1180);
const _wide = Size(1360, 900);

Finder _labelled(String key) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == key.tr);

/// The book's own box (the Semantics around it; the pill under it is not part of it).
Finder get _book => find.descendant(
    of: find.byType(SubjectBookStage),
    matching: find.byWidgetPredicate((w) =>
        w is Semantics &&
        (w.properties.label == 'sb_subj_close_book'.tr || w.properties.label == 'sb_subj_tap_book_hint'.tr)));

bool _isOpen(WidgetTester t) => t.widget<Semantics>(_book).properties.expanded ?? false;

/// The turning leaf: the Positioned that holds the Transform (left 0 while the cover is still on the book, one book
/// to the side once its back has landed).
Positioned _leaf(WidgetTester t) => t.widget<Positioned>(find.descendant(
    of: find.byType(SubjectBookStage), matching: find.byWidgetPredicate((w) => w is Positioned && w.child is Transform)));

Future<void> _pumpPage(WidgetTester t, Widget page, {Size size = _phone, String lang = 'ar', bool reduce = false}) async {
  AppConfig.lang = lang;
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(layoutHost(
    reduce
        ? Builder(
            builder: (context) =>
                MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: page))
        : page,
    scale: 1,
  ));
  await t.pump();
}

/// Lets a turn finish (no pumpAndSettle: the hero's shapes never rest).
Future<void> _settle(WidgetTester t) async {
  await t.pump();
  await t.pump(const Duration(milliseconds: 700));
}

Future<TestGesture> _mouse(WidgetTester t) async {
  final g = await t.createGesture(kind: PointerDeviceKind.mouse);
  await g.addPointer(location: const Offset(2, 2));
  addTearDown(g.removePointer);
  return g;
}

void main() {
  late String lang;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    lang = AppConfig.lang;
  });
  tearDown(() => AppConfig.lang = lang);

  group('a mouse', () {
    testWidgets('resting on the book opens it after the intent delay; leaving the spread closes it', (t) async {
      final g = await _mouse(t);
      await _pumpPage(t, demoSubjectSpace(bookmark: CourseBookmarkState.resume), size: _wide);
      // a mouse is plugged in: being on screen opens nothing
      await _settle(t);
      expect(_isOpen(t), isFalse);

      final book = t.getRect(_book);
      await g.moveTo(book.center);
      await t.pump(const Duration(milliseconds: 100));
      expect(_isOpen(t), isFalse, reason: 'not before the intent delay');
      await t.pump(const Duration(milliseconds: 100));
      expect(_isOpen(t), isTrue);
      await _settle(t);

      // Arabic: the cover's back lies to the right of the book; the mouse over it keeps the book open
      await g.moveTo(book.center + Offset(book.width, 0));
      await t.pump(const Duration(milliseconds: 100));
      expect(_isOpen(t), isTrue);

      // the open spread is centred where the book stood: half a book past either side of it
      await g.moveTo(book.center + Offset(-book.width * 1.2, 0));
      await t.pump(const Duration(milliseconds: 100));
      expect(_isOpen(t), isFalse);
    });

    testWidgets('only crossing the book opens nothing', (t) async {
      final g = await _mouse(t);
      await _pumpPage(t, demoSubjectSpace(), size: _wide);
      final book = t.getRect(_book);
      await g.moveTo(book.center);
      await t.pump(const Duration(milliseconds: 60));
      await g.moveTo(book.bottomLeft + const Offset(-80, 80));
      await _settle(t);
      expect(_isOpen(t), isFalse);
    });

    testWidgets('a click on the open book holds it open; a click on a held book closes it', (t) async {
      final g = await _mouse(t);
      await _pumpPage(t, demoSubjectSpace(), size: _wide);
      final book = t.getRect(_book);
      await g.moveTo(book.center);
      await _settle(t);
      expect(_isOpen(t), isTrue);

      // open, the book has slid half a book toward the end (the spread is centred where it stood)
      await t.tapAt(t.getRect(_book).center);
      await t.pump();
      await g.moveTo(const Offset(2, 2));
      await _settle(t);
      expect(_isOpen(t), isTrue, reason: 'held open by the click');

      await g.moveTo(t.getRect(_book).center);
      await t.pump(const Duration(milliseconds: 200));
      await t.tapAt(t.getRect(_book).center);
      await _settle(t);
      expect(_isOpen(t), isFalse, reason: 'closed by hand, though the mouse is still on it');

      await g.moveTo(const Offset(2, 2));
      await t.pump(const Duration(milliseconds: 50));
      await g.moveTo(book.center);
      await _settle(t);
      expect(_isOpen(t), isTrue, reason: 'left and came back: it opens again');
    });
  });

  group('a touch screen', () {
    testWidgets('whole on screen opens it; scrolled out closes it; back again opens it', (t) async {
      await _pumpPage(t, demoSubjectSpace(bookmark: CourseBookmarkState.resume));
      await t.pump(const Duration(milliseconds: 100));
      expect(_isOpen(t), isFalse, reason: 'not before it has rested on screen');
      await t.pump(const Duration(milliseconds: 300));
      expect(_isOpen(t), isTrue);
      await _settle(t);

      final position = t.state<ScrollableState>(find.byType(Scrollable).first).position;
      position.jumpTo(600);
      await t.pump();
      await t.pump();
      expect(_isOpen(t), isFalse);

      position.jumpTo(0);
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(_isOpen(t), isFalse);
      await t.pump(const Duration(milliseconds: 300));
      expect(_isOpen(t), isTrue);
    });

    testWidgets('a small scroll does not shut the open book', (t) async {
      await _pumpPage(t, demoSubjectSpace());
      await _settle(t);
      expect(_isOpen(t), isTrue);
      final position = t.state<ScrollableState>(find.byType(Scrollable).first).position;
      final book = t.getRect(_book);
      // a quarter of the book under the top edge: still more than half of it on screen
      position.jumpTo(book.top + book.height / 4);
      await t.pump();
      await t.pump();
      expect(_isOpen(t), isTrue);
    });

    testWidgets('a tap closes the book that opened by itself, a second one holds it open', (t) async {
      await _pumpPage(t, demoSubjectSpace());
      await _settle(t);
      expect(_isOpen(t), isTrue);

      await t.tap(_book);
      await _settle(t);
      expect(_isOpen(t), isFalse, reason: 'it stays closed while it is still on screen');

      await t.tap(_book);
      await _settle(t);
      expect(_isOpen(t), isTrue);
      t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(600);
      await t.pump();
      await t.pump();
      expect(_isOpen(t), isTrue, reason: 'held open by the tap');
    });

    testWidgets('a tap toggles a book that never opens by itself; the pill closes it', (t) async {
      await _pumpPage(t, demoSubjectSpace(bookAuto: false));
      await _settle(t);
      expect(_isOpen(t), isFalse);
      await t.tap(_book);
      await _settle(t);
      expect(_isOpen(t), isTrue);
      await t.tap(find.byType(SubjectBookHint));
      await _settle(t);
      expect(_isOpen(t), isFalse);
    });
  });

  testWidgets('Reduce motion: the cover lands at once', (t) async {
    await _pumpPage(t, demoSubjectSpace(bookAuto: false), reduce: true);
    final width = t.getSize(_book).width;
    expect(_leaf(t).left, 0);
    await t.tap(_book);
    await t.pump();
    await t.pump();
    expect(_leaf(t).left, width, reason: 'the cover\'s back lies beside the spine, no frame in between');
    expect((_leaf(t).child as Transform).transform.storage[0], closeTo(1, 1e-9), reason: 'flat');

    // with motion, the same two frames leave the cover on the book
    await _pumpPage(t, const SizedBox());
    await _pumpPage(t, demoSubjectSpace(bookAuto: false));
    await t.tap(_book);
    await t.pump();
    await t.pump();
    expect(_leaf(t).left, 0);
    await _settle(t);
  });

  testWidgets('the spine is on the right in Arabic, on the left in English', (t) async {
    for (final (lang, hinge, side) in [('ar', Alignment.centerRight, 1), ('en', Alignment.centerLeft, -1)]) {
      await _pumpPage(t, const SizedBox(), lang: lang);
      await _pumpPage(t, demoSubjectSpace(bookAuto: false), lang: lang);
      final width = t.getSize(_book).width;
      await t.tap(_book);
      await t.pump();
      await t.pump(const Duration(milliseconds: 150));
      expect((_leaf(t).child as Transform).alignment, hinge, reason: '$lang: the cover turns on its spine');
      await _settle(t);
      expect(_leaf(t).left, side * width, reason: '$lang: the cover\'s back lands past the spine');
    }
  });

  group('the bookmark page', () {
    Future<void> open(WidgetTester t) async {
      // the book's own entrance (a wobble) has come to rest: sizes on the page are final
      await t.pump(const Duration(seconds: 2));
      await t.tap(_book, warnIfMissed: false);
      await _settle(t);
      await t.pump();
    }

    testWidgets('start: "Start here" opens the first lesson', (t) async {
      final opened = <(int, int?)>[];
      await _pumpPage(
        t,
        demoSubjectSpace(bookAuto: false, bookmark: CourseBookmarkState.start, onBookStep: (s) => opened.add((s.sessionId, s.materialId))),
      );
      await open(t);
      expect(find.text('v5_book_start'.tr), findsOneWidget);
      expect(find.text('v5_book_start_note'.tr), findsOneWidget);
      expect(find.text('v5_book_certificate'.tr), findsNothing);
      await t.tap(find.byKey(const ValueKey('book_continue')));
      expect(opened, [(7, null)]);
      expect(_isOpen(t), isTrue, reason: 'the button is not a tap on the book');
    });

    testWidgets('continue: the last thing done with its date, the next step, the streak', (t) async {
      final opened = <(int, int?)>[];
      await _pumpPage(
        t,
        demoSubjectSpace(bookAuto: false, bookmark: CourseBookmarkState.resume, onBookStep: (s) => opened.add((s.sessionId, s.materialId))),
      );
      await open(t);
      final mark = demoBookmark(CourseBookmarkState.resume);
      expect(find.text('v5_book_continue'.tr), findsOneWidget);
      expect(find.text('v5_book_last_done'.tr), findsOneWidget);
      expect(find.text(mark.last!.title), findsWidgets);
      expect(find.text(mark.next!.title), findsWidgets);
      expect(find.text(sbStreak(5)), findsOneWidget);
      expect(find.textContaining('v5_book_last_activity'.tr.split('{').first), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('book_continue')));
      expect(opened, [(8, null)]);
      // under a finger the button is a full target, though the page is drawn scaled down
      final button = t.getRect(find.byKey(const ValueKey('book_continue')));
      expect(button.height, greaterThanOrEqualTo(48 - 1e-6));
      expect(button.width, greaterThanOrEqualTo(48));
    });

    testWidgets('Continue opens the unfinished last step (resume) before next, with its position (D-1938)', (t) async {
      final opened = <CourseBookmarkStep>[];
      final mark = demoBookmark(CourseBookmarkState.resume);
      await _pumpPage(
        t,
        SubjectSpace(
          title: 'الرياضيات',
          teacher: 'أ. ماجد',
          bookAuto: false,
          courseId: 41,
          imageUrl: '',
          bookmarkLoader: (_) async => CourseBookmark(
            courseId: 41,
            state: CourseBookmarkState.resume,
            done: 6,
            total: 24,
            last: mark.last,
            next: mark.next,
            resume: const CourseBookmarkStep(sessionId: 7, materialId: 3, kind: 'material', materialType: 'video', positionSeconds: 95),
          ),
          onBookStep: opened.add,
        ),
      );
      await open(t);
      await t.tap(find.byKey(const ValueKey('book_continue')));
      expect(opened.single.materialId, 3);
      expect(opened.single.positionSeconds, 95);
    });

    testWidgets('with no onBookStep the path\'s own step of that session opens', (t) async {
      var tapped = 0;
      await _pumpPage(
        t,
        SubjectSpace(
          title: 'الرياضيات',
          teacher: 'أ. ماجد',
          bookAuto: false,
          courseId: 41,
          imageUrl: '',
          bookmarkLoader: (_) async => demoBookmark(CourseBookmarkState.resume),
          steps: [
            const SubjectStep(id: 's7', number: 1, title: 'a', meta: 'm', state: SubjectStepState.done),
            SubjectStep(id: 's8', number: 2, title: 'b', meta: 'm', onTap: () => tapped++),
          ],
        ),
      );
      await open(t);
      await t.tap(find.byKey(const ValueKey('book_continue')));
      expect(tapped, 1);
    });

    testWidgets('review: "Review" and the certificate', (t) async {
      final certs = <int>[];
      await _pumpPage(t, demoSubjectSpace(bookAuto: false, bookmark: CourseBookmarkState.review, onCertificate: certs.add));
      await open(t);
      expect(find.text('v5_book_review'.tr), findsOneWidget);
      expect(find.text('v5_book_done_all'.tr), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('book_certificate')));
      expect(certs, [9]);
      final cert = t.getRect(find.byKey(const ValueKey('book_certificate')));
      expect(cert.height, greaterThanOrEqualTo(48 - 1e-6));
      expect(cert.width, greaterThanOrEqualTo(48));
    });

    testWidgets('kill switch course.book: no request, the book keeps its facts page', (t) async {
      final before = AppConfig.disableList;
      AppConfig.disableList = [...before, kCourseBookFeature];
      addTearDown(() => AppConfig.disableList = before);
      var asked = 0;
      await _pumpPage(
        t,
        SubjectSpace(
          title: 'الرياضيات',
          teacher: 'أ. ماجد',
          bookAuto: false,
          courseId: 41,
          imageUrl: '',
          bookmarkLoader: (_) async {
            asked++;
            return demoBookmark(CourseBookmarkState.resume);
          },
        ),
      );
      await open(t);
      expect(asked, 0);
      expect(find.byKey(const ValueKey('book_continue')), findsNothing);
      expect(_isOpen(t), isTrue);
    });

    testWidgets('no bookmark from the server: the book opens without the bookmark page', (t) async {
      await _pumpPage(
        t,
        SubjectSpace(title: 'الرياضيات', teacher: 'أ. ماجد', bookAuto: false, courseId: 41, imageUrl: '', bookmarkLoader: (_) async => null),
      );
      await open(t);
      expect(find.byKey(const ValueKey('book_continue')), findsNothing);
      expect(_isOpen(t), isTrue);
    });
  });

  group('the open spread: no layout error at any size / language / text scale', () {
    for (final state in CourseBookmarkState.values) {
      testWidgets(state.name, (t) async {
        await expectNoLayoutErrors(
          t,
          () => demoSubjectSpace(bookAuto: false, bookmark: state),
          act: (t) async {
            await t.tap(_book.first, warnIfMissed: false);
            // a phone's small book opens in a sheet: the sheet comes up, then the book turns open in it
            await _settle(t);
            await _settle(t);
            expect(_labelled('sb_subj_close_book'), findsOneWidget);
            expect(find.byKey(const ValueKey('book_continue')), findsOneWidget);
          },
        );
      });
    }

    testWidgets('opening by itself (touch)', (t) async {
      await expectNoLayoutErrors(t, () => demoSubjectSpace(bookmark: CourseBookmarkState.resume), frames: 8);
    });
  });

  group('GET /courses/{id}/bookmark', () {
    test('the payload', () {
      final b = CourseBookmark.fromJson({
        'course_id': 41,
        'state': 'continue',
        'progress': 25.0,
        'done': 6,
        'total': 24,
        'last': {'session_id': 7, 'material_id': 3, 'kind': 'material', 'title': 'الدوال', 'at': '2026-11-29T17:30:00'},
        'next': {'session_id': 8, 'material_id': null, 'kind': 'session', 'title': 'الدوال الأسية'},
        'streak_days': 5,
        'last_activity_at': '2026-11-30T18:00:00',
        'certificate_id': null,
      });
      expect(b.state, CourseBookmarkState.resume);
      expect(b.progress, .25);
      expect((b.done, b.total, b.streakDays), (6, 24, 5));
      expect(b.last!.at, DateTime.utc(2026, 11, 29, 17, 30), reason: 'the server stores naive UTC');
      expect((b.last!.sessionId, b.last!.materialId, b.last!.kind), (7, 3, 'material'));
      expect((b.next!.sessionId, b.next!.materialId), (8, null));
      expect(b.lastActivityAt, DateTime.utc(2026, 11, 30, 18));
      expect(b.certificateId, isNull);

      final start = CourseBookmark.fromJson({'course_id': 41, 'state': 'start', 'last': null, 'next': null});
      expect((start.state, start.last, start.next, start.progress), (CourseBookmarkState.start, null, null, 0.0));
      final review = CourseBookmark.fromJson({'state': 'review', 'progress': 100, 'certificate_id': 9}, courseId: 41);
      expect((review.state, review.courseId, review.progress, review.certificateId), (CourseBookmarkState.review, 41, 1.0, 9));
    });

    group('over the client', () {
      late FakeApi fake;
      setUp(mockRequestPlugins);
      tearDown(() => fake.uninstall());

      test('a bookmark', () async {
        fake = FakeApi({
          'GET /api/v1/courses/41/bookmark': (_) => {'course_id': 41, 'state': 'review', 'progress': 100, 'done': 24, 'total': 24, 'certificate_id': 9},
        }, latency: Duration.zero)
          ..install();
        final b = await const CourseBookmarkApi().fetch(41);
        expect((b!.state, b.certificateId), (CourseBookmarkState.review, 9));
      });

      test('403 feature_off: none, without an error', () async {
        fake = FakeApi({
          'GET /api/v1/courses/41/bookmark': (_) => const FakeResponse(403, {
                'detail': {'code': 'feature_off', 'message': 'هذه الميزة متوقفة حالياً', 'message_en': 'This feature is switched off'},
              }),
        }, latency: Duration.zero)
          ..install();
        expect(await const CourseBookmarkApi().fetch(41), isNull);
        expect(fake.calls.length, 1);
      });
    });
  });
}
