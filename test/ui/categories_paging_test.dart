// The categories page's course list always ends (the owner's "loading forever", v9): under the last card there is
// no loader once the server said there is no more, the next page is appended when there is, a newer chip / search
// drops an answer still on its way, and a failed first page shows the error with Retry, never an empty state.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_buttons.dart' show AppButton;
import 'package:flutter_education_app/features/courses/category/categories_provider.dart';
import 'package:flutter_education_app/features/courses/category/categories_screen.dart';
import 'package:flutter_education_app/utils/widget/app_loading_indicator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart' show layoutHost;

Map<String, dynamic> _course(int i) => {'id': i, 'name_ar': 'دورة $i', 'name_en': 'Course $i', 'image_url': null, 'fees': 100 + i};

/// GET /courses over [count] courses, paged by `skip` / `limit`; [hasMore] false: no `has_more` key (older server).
FakeHandler _courses(int count, {bool hasMore = true}) => (o) {
      final skip = int.parse('${o.queryParameters['skip'] ?? 0}');
      final limit = int.parse('${o.queryParameters['limit'] ?? 20}');
      final end = (skip + limit).clamp(0, count);
      return {
        'items': [for (var i = skip; i < end; i++) _course(i)],
        'total': count,
        if (hasMore) 'has_more': end < count,
      };
    };

void main() {
  late FakeApi fake;

  setUpAll(() => translation = jsonDecode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>);

  void serve(Map<String, FakeHandler> routes, {Duration latency = Duration.zero}) {
    fake = FakeApi({'GET /api/v1/categories': (_) => <dynamic>[], ...routes}, latency: latency)..install();
    addTearDown(fake.uninstall);
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    mockRequestPlugins();
    AppConfig.lang = 'ar';
  });

  group('CategoriesProvider', () {
    test('six courses, total 6: no more, nothing left loading', () async {
      serve({'GET /api/v1/courses': _courses(6)});
      final p = CategoriesProvider();
      await p.clearSelection();
      expect(p.filteredCourses.length, 6);
      expect(p.total, 6);
      expect(p.hasMore, isFalse);
      expect(p.isLoadingCourse, isFalse);
      await p.loadMore(); // nothing to ask
      expect(fake.calls.where((c) => c.path == '/api/v1/courses').length, 1);
    });

    test('45 courses: pages of 20 until the end, then no more', () async {
      serve({'GET /api/v1/courses': _courses(45)});
      final p = CategoriesProvider();
      await p.clearSelection();
      expect(p.filteredCourses.length, 20);
      expect(p.hasMore, isTrue);
      await p.loadMore();
      expect(p.filteredCourses.length, 40);
      await p.loadMore();
      expect(p.filteredCourses.length, 45);
      expect(p.hasMore, isFalse);
      expect(p.loadingMore, isFalse);
    });

    test('an older server without has_more: total decides', () async {
      serve({'GET /api/v1/courses': _courses(25, hasMore: false)});
      final p = CategoriesProvider();
      await p.clearSelection();
      expect(p.hasMore, isTrue);
      await p.loadMore();
      expect(p.filteredCourses.length, 25);
      expect(p.hasMore, isFalse);
    });

    test('a page that repeats what is listed stops the paging (no request loop)', () async {
      serve({
        'GET /api/v1/courses': (_) => {
              'items': [for (var i = 0; i < 20; i++) _course(i)],
              'total': 99,
            },
      });
      final p = CategoriesProvider();
      await p.clearSelection();
      await p.loadMore();
      expect(p.filteredCourses.length, 20);
      expect(p.hasMore, isFalse);
    });

    test('a newer chip wins over an answer still on its way', () async {
      serve({
        'GET /api/v1/courses': (o) => o.queryParameters['category_id'] == '1'
            ? {'items': [_course(1)], 'total': 1}
            : {'items': [_course(7), _course(8)], 'total': 2},
      }, latency: const Duration(milliseconds: 30));
      final p = CategoriesProvider();
      final first = p.selectCategory('1');
      await Future<void>.delayed(const Duration(milliseconds: 5));
      final second = p.selectCategory('2');
      await Future.wait([first, second]);
      expect(p.selectedCategoryId, '2');
      expect(p.filteredCourses.map((c) => c.id), ['7', '8']);
      expect(p.isLoadingCourse, isFalse);
    });

    test('a failed first page is an error (with Retry), not an empty list', () async {
      var fail = true;
      serve({
        'GET /api/v1/courses': (o) => fail ? const FakeResponse(500, {'detail': 'boom'}) : _courses(3)(o),
      });
      final p = CategoriesProvider();
      await p.clearSelection();
      expect(p.coursesFailed, isTrue);
      expect(p.isLoadingCourse, isFalse);
      fail = false;
      await p.retryCourses();
      expect(p.coursesFailed, isFalse);
      expect(p.filteredCourses.length, 3);
    });

    test('clearing the search lists every course again (it used to empty the list)', () async {
      serve({'GET /api/v1/courses': _courses(4)});
      final p = CategoriesProvider();
      await p.clearSelection();
      p.onSearchChanged('x');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      p.clearSearch();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(p.filteredCourses.length, 4);
    });
  });

  group('CategoriesScreen', () {
    Future<void> pumpScreen(WidgetTester t, Size size) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = size;
      addTearDown(t.view.reset);
      await t.pumpWidget(layoutHost(
        ChangeNotifierProvider(create: (_) => CategoriesProvider(), child: const CategoriesScreen()),
        scale: 1,
        scaffold: false,
      ));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    for (final size in const [Size(1270, 900), Size(390, 844)]) {
      testWidgets('six courses and no more: no loader under the grid (${size.width.toInt()})', (t) async {
        serve({'GET /api/v1/courses': _courses(6)});
        await pumpScreen(t, size);
        expect(find.byKey(const ValueKey('course-5'), skipOffstage: false), findsOneWidget);
        expect(find.byType(AppLoadingIndicator, skipOffstage: false), findsNothing);
        expect(find.byType(CircularProgressIndicator, skipOffstage: false), findsNothing);
      });
    }

    testWidgets('a failed list shows Retry, and Retry loads it', (t) async {
      var fail = true;
      serve({'GET /api/v1/courses': (o) => fail ? const FakeResponse(500, {'detail': 'boom'}) : _courses(2)(o)});
      await pumpScreen(t, const Size(390, 844));
      final retry = find.byKey(const ValueKey('categories.retry'));
      expect(retry, findsOneWidget);
      fail = false;
      await t.tap(find.descendant(of: retry, matching: find.byType(AppButton)));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byKey(const ValueKey('course-1'), skipOffstage: false), findsOneWidget);
    });
  });
}
