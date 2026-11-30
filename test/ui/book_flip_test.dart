// The book reader's widget (D-1926): the curl's geometry, no overflow at any size / language, and the ways a page
// turns (keys follow the book's direction, the edges, the controller, Reduce motion turns at once).
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/book/book_curl.dart';
import 'package:flutter_education_app/design/book/book_flip_view.dart';
import 'package:flutter_education_app/features/store/store_reader.dart' show storeBookRtl, StoreReaderBar;
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

Widget _page(BuildContext context, int i) => ColoredBox(
      color: Color.lerp(Colors.white, Colors.blueGrey, (i % 7) / 10)!,
      child: Center(child: Text('p$i')),
    );

Widget _book({bool? rtl, BookFlipController? c, ValueChanged<int>? onPage, int initial = 0, bool open = false}) =>
    BookFlipView(
      pageCount: 12,
      pageAspect: 0.7,
      rtl: rtl,
      controller: c,
      onPageChanged: onPage,
      initialPage: initial,
      startOpen: open,
      pageBuilder: _page,
    );

void main() {
  setUp(() => AppConfig.lang = 'ar');

  group('BookCurl', () {
    const page = Size(300, 400);

    test('flat until the corner moves', () {
      final c = BookCurl(page, const Offset(300, 400), const Offset(300, 400));
      expect(c.isFlat, isTrue);
      expect(c.flap, isEmpty);
      expect(c.kept.length, 4);
    });

    test('halfway: the fold is the bisector, the flap lands on the kept side', () {
      final c = BookCurl(page, const Offset(300, 400), const Offset(100, 400));
      expect(c.progress, closeTo(1 / 3, 1e-9));
      // a vertical fold at x = 200
      for (final p in c.foldLine) {
        expect(p.dx, closeTo(200, 1e-6));
      }
      expect(c.reflect(const Offset(300, 400)), const Offset(100, 400));
      for (final p in c.folded) {
        expect(p.dx, inInclusiveRange(100 - 1e-6, 200 + 1e-6));
      }
      // the back page's matrix lands the back's spine edge (x = 0 in its box ↔ x = 300 on the front) on the touch
      final m = c.backMatrix;
      final v = MatrixUtils.transformPoint(m, const Offset(0, 400));
      expect(v.dx, closeTo(100, 1e-6));
      expect(v.dy, closeTo(400, 1e-6));
    });

    test('a corner carried past the spine is held at the page width', () {
      final p = BookCurl.clampTouch(page, 400, const Offset(-500, 400));
      expect(p.dx, closeTo(-300, 1e-6));
    });

    test('the path goes from flat to laid over', () {
      expect(BookCurl.pathAt(page, 400, 0), const Offset(300, 400));
      final end = BookCurl.pathAt(page, 400, 1);
      expect(end.dx, closeTo(-300, 1e-6));
      expect(BookCurl(page, const Offset(300, 400), BookCurl.pathAt(page, 400, 0.5)).progress, closeTo(0.5, 0.05));
    });
  });

  test('storeBookRtl follows the titles', () {
    expect(storeBookRtl('كتاب', ''), isTrue);
    expect(storeBookRtl('', 'Book'), isFalse);
    expect(storeBookRtl('كتاب', 'Book'), isNull);
  });

  testWidgets('no layout errors: closed, open, mid-turn, the reader bar', (tester) async {
    await expectNoLayoutErrors(tester, () => _book());
    await expectNoLayoutErrors(tester, () => _book(initial: 4, open: true));
    final c = BookFlipController();
    await expectNoLayoutErrors(tester, () => _book(c: c, initial: 4, open: true), act: (t) async => c.debugPose(turn: 0.4));
    await expectNoLayoutErrors(
        tester, () => StoreReaderBar(page: 3, pages: 120, onPrevious: () {}, onNext: () {}));
  });

  testWidgets('keys turn the way the book reads; the cover opens first', (tester) async {
    tester.view.physicalSize = const Size(1360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    var page = -1;
    await tester.pumpWidget(layoutHost(_book(rtl: true, onPage: (p) => page = p)));
    await tester.pump();
    // closed: the next key opens the cover (an Arabic book: left arrow is forward)
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(page, 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(page, 3); // the spread of pages 2 and 3
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(page, 1);
  });

  testWidgets('one page on a phone: the controller and the outer edge turn it', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final c = BookFlipController();
    await tester.pumpWidget(layoutHost(_book(rtl: false, c: c, initial: 2, open: true)));
    await tester.pump();
    expect(c.page, 2);
    c.next();
    await tester.pumpAndSettle();
    expect(c.page, 3);
    // a tap on the right edge (forward in a left-to-right book), after the double-tap window
    await tester.tapAt(const Offset(370, 422));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(c.page, 4);
    c.previous();
    await tester.pumpAndSettle();
    expect(c.page, 3);
  });

  testWidgets('Reduce motion: a turn lands at once', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final c = BookFlipController();
    await tester.pumpWidget(layoutHost(MediaQuery(
      data: const MediaQueryData(size: Size(390, 844), disableAnimations: true),
      child: _book(rtl: false, c: c, initial: 2, open: true),
    )));
    await tester.pump();
    c.next();
    await tester.pump();
    expect(c.page, 3);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a drag from the corner turns the page; a short one falls back', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    final c = BookFlipController();
    await tester.pumpWidget(layoutHost(_book(rtl: true, c: c, initial: 2, open: true)));
    await tester.pump();
    // an Arabic book: the free edge is on the left, carried to the right
    final g = await tester.startGesture(const Offset(30, 600));
    for (var i = 1; i <= 12; i++) {
      await g.moveBy(const Offset(30, -4));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(c.page, 3);
    await tester.dragFrom(const Offset(30, 600), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(c.page, 3);
  });
}
