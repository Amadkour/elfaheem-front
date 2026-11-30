// The book shelves (D-1925) on a phone and a wide window, ar / en, text 1.3: the home's shelf (one book, eight
// books, long titles), the course shelf card with owned books, and a hovered book; plus the /me/home `library`
// block's parsing.
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_education_app/core/home/me_home.dart';
import 'package:flutter_education_app/features/store/store_models.dart';
import 'package:flutter_education_app/features/store/store_shelf.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

List<StoreShelfBook> _books(int n, {bool owned = true}) => [
      for (var i = 1; i <= n; i++)
        StoreShelfBook(
          id: i,
          title: i.isEven ? 'ملخص الفيزياء الشامل للصف الثالث الثانوي مع الحلول النموذجية' : 'Notes $i',
          owned: owned && i.isOdd,
        ),
    ];

void main() {
  testWidgets('home shelf: one book and eight', (tester) async {
    for (final n in [1, 8]) {
      await expectNoLayoutErrors(
        tester,
        () => SingleChildScrollView(child: StoreBookShelf(books: _books(n), onOpen: (_) {})),
      );
    }
  });

  testWidgets('course shelf card, a hovered book', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => SingleChildScrollView(child: CourseBookShelfCard(books: _books(6), onOpen: (_) {})),
      act: (tester) async {
        final g = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await g.addPointer(location: tester.getCenter(find.byKey(const ValueKey('store.shelf.2'))));
        await g.moveBy(const Offset(1, 1));
        await tester.pump(const Duration(milliseconds: 300));
        await g.removePointer();
      },
    );
  });

  test('/me/home library block', () {
    final home = MeHome.fromJson({
      'role': 'student',
      'library': [
        {'id': 7, 'kind': 'ebook', 'title_ar': 'كتاب', 'title_en': 'Book', 'cover_url': null, 'file_name': 'b.pdf', 'pages': 40},
        {'id': 0, 'kind': 'notes'},
        'junk',
      ],
    });
    final books = homeLibraryBooks(home.library);
    expect(books.length, 1);
    expect(books.single.id, 7);
    expect(books.single.owned, isTrue);
    expect(books.single.library!.isPdf, isTrue);
    expect(homeLibraryBooks(MeHome.fromJson({'role': 'student'}).library), isEmpty);
    final lib = StoreLibraryItem.fromItem(StoreItem.fromJson({'id': 3, 'kind': 'summary', 'title_ar': 'م', 'title_en': 'S', 'owned': true}));
    expect(lib.itemId, 3);
    expect(lib.isPdf, isTrue);
  });
}
