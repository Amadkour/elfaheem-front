// The course book's Continue (D-1938): openCourseMaterial opens the exact material the bookmark names, over fake
// loaders and a recording opener —
//   • per type   a video gets the session's videos as its playlist and the server's position; a pdf / an image
//                opens with every material and no position
//   • fallbacks  locked → the lesson panel (no load); a whole-session step → the lesson panel; a material that is
//                gone → a notice + the lesson panel; a session the page does not know → the lessons page
//   • the shared opener refuses a material without a link (notice, nothing pushed)
//   • the bookmark payload: the server's real answer parses, Continue prefers resume over next
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/theme/theme_config_provider.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/course_space/course_bookmark_api.dart';
import 'package:flutter_education_app/features/courses/course_space/course_material_open.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/main.dart' show navigatorKey;
import 'package:flutter_test/flutter_test.dart';

SessionMaterialModel _mat(int id, SessionMaterialType type) => SessionMaterialModel(
      id: id,
      sessionId: 4,
      name: 'm$id',
      type: type,
      order: id,
      createdAt: DateTime(2026),
      completed: false,
      urlLow: 'https://media.test/$id',
    );

final _all = [
  _mat(1, SessionMaterialType.pdf),
  _mat(2, SessionMaterialType.video),
  _mat(3, SessionMaterialType.image),
  _mat(4, SessionMaterialType.recorded),
];

class _Opened {
  _Opened(this.m, this.playlist, this.startAt);
  final SessionMaterialModel m;
  final List<SessionMaterialModel>? playlist;
  final Duration? startAt;
}

void main() {
  setUp(() => AppConfig.lang = 'en');

  late BuildContext ctx;
  Future<void> host(WidgetTester t) async {
    final theme = ThemeConfigProvider(api: ApiClient());
    await t.pumpWidget(ThemeConfigScope(
      provider: theme,
      child: MaterialApp(
        navigatorKey: navigatorKey,
        theme: theme.materialTheme(dark: false),
        home: Scaffold(body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox.expand();
        })),
      ),
    ));
  }

  // what the links saw
  late List<_Opened> opened;
  late List<int> loads, lessons;
  late int lessonsPage;

  CourseMaterialLinks links({List<SessionMaterialModel>? materials, bool known = true}) {
    opened = [];
    loads = [];
    lessons = [];
    lessonsPage = 0;
    return CourseMaterialLinks(
      loadMaterials: (sid) async {
        loads.add(sid);
        return materials;
      },
      openLesson: (sid) {
        if (known) lessons.add(sid);
        return known;
      },
      openLessons: () => lessonsPage++,
      open: (context, m, {playlist, startAt, onViewed}) async => opened.add(_Opened(m, playlist, startAt)),
    );
  }

  Future<void> go(WidgetTester t, {int? materialId, int? position, bool locked = false, required CourseMaterialLinks links}) async {
    await openCourseMaterial(ctx, sessionId: 4, materialId: materialId, positionSeconds: position, locked: locked, links: links);
    await t.pump(const Duration(milliseconds: 300));
  }

  group('per type', () {
    testWidgets('a video plays at the server\'s position with the session\'s videos as its playlist', (t) async {
      await host(t);
      await go(t, materialId: 2, position: 95, links: links(materials: _all));
      expect(loads, [4]);
      expect(opened.single.m.id, 2);
      expect(opened.single.startAt, const Duration(seconds: 95));
      expect(opened.single.playlist!.map((m) => m.id), [2, 4], reason: 'only the playable lectures');
      expect(lessons, isEmpty);
    });

    testWidgets('a recorded lecture without a position starts as the player decides', (t) async {
      await host(t);
      await go(t, materialId: 4, links: links(materials: _all));
      expect(opened.single.m.id, 4);
      expect(opened.single.startAt, isNull);
    });

    testWidgets('a pdf opens with every material and never a position', (t) async {
      await host(t);
      await go(t, materialId: 1, position: 95, links: links(materials: _all));
      expect(opened.single.m.type, SessionMaterialType.pdf);
      expect(opened.single.startAt, isNull);
      expect(opened.single.playlist!.length, 4);
    });

    testWidgets('an image opens in place', (t) async {
      await host(t);
      await go(t, materialId: 3, links: links(materials: _all));
      expect(opened.single.m.type, SessionMaterialType.image);
    });
  });

  group('fallbacks', () {
    testWidgets('locked: the lesson panel (it shows the gate), nothing loaded', (t) async {
      await host(t);
      await go(t, materialId: 2, locked: true, links: links(materials: _all));
      expect(loads, isEmpty);
      expect(opened, isEmpty);
      expect(lessons, [4]);
    });

    testWidgets('a whole-session step (or an exam-only lesson): the lesson panel', (t) async {
      await host(t);
      await go(t, links: links(materials: _all));
      expect(loads, isEmpty);
      expect(lessons, [4]);
    });

    testWidgets('a material that is gone: a notice and the lesson panel', (t) async {
      await host(t);
      await go(t, materialId: 99, links: links(materials: _all));
      expect(opened, isEmpty);
      expect(lessons, [4]);
      expect(find.text('v6_book_material_gone'.tr), findsOneWidget);
      await t.pump(const Duration(seconds: 4)); // the notice goes away
    });

    testWidgets('a session the page does not know: the lessons page, no notice', (t) async {
      await host(t);
      await go(t, materialId: 2, links: links(materials: null, known: false));
      expect(loads, [4]);
      expect(opened, isEmpty);
      expect(lessonsPage, 1);
      expect(find.text('v6_book_material_gone'.tr), findsNothing);
    });

    testWidgets('a locked session the page does not know: the lessons page', (t) async {
      await host(t);
      await go(t, materialId: 2, locked: true, links: links(materials: _all, known: false));
      expect(lessonsPage, 1);
    });
  });

  testWidgets('the shared opener refuses a material with no link: a notice, nothing pushed', (t) async {
    await host(t);
    final pushed = Navigator.of(ctx).widget.pages.length;
    final m = SessionMaterialModel(
      id: 7, sessionId: 4, name: 'x', type: SessionMaterialType.video, order: 1, createdAt: DateTime(2026), completed: false);
    await openSessionMaterial(ctx, m);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('video_not_available'.tr), findsOneWidget);
    expect(Navigator.of(ctx).widget.pages.length, pushed);
    expect(Navigator.of(ctx).canPop(), isFalse);
    await t.pump(const Duration(seconds: 4));
  });

  group('the bookmark payload (real server answers)', () {
    Map<String, dynamic> fixture(String name) {
      final j = jsonDecode(File('test/fixtures/payloads/$name.json').readAsStringSync()) as Map<String, dynamic>;
      return Map<String, dynamic>.from(j['payload'] as Map);
    }

    test('resume: an unfinished video with its position; Continue opens it, not next', () {
      final b = CourseBookmark.fromJson(fixture('course_bookmark_resume'));
      final r = b.resume!;
      expect(r.materialType, 'video');
      expect(r.positionSeconds, greaterThan(0));
      expect(r.locked, isFalse);
      expect(r.materialId, isNotNull);
      expect(b.continueStep, same(r));
      expect(b.next!.materialType, isNotNull);
    });

    test('locked: the next lesson waits for an exam; nothing to resume → Continue is next', () {
      final b = CourseBookmark.fromJson(fixture('course_bookmark_locked'));
      expect(b.resume, isNull);
      expect(b.next!.locked, isTrue);
      expect(b.continueStep, same(b.next));
    });

    test('an older server (no new fields) still parses: no type, no position, unlocked', () {
      final s = CourseBookmarkStep.fromJson({'session_id': 3, 'material_id': 5, 'kind': 'material', 'title': 't'})!;
      expect(s.materialType, isNull);
      expect(s.positionSeconds, isNull);
      expect(s.locked, isFalse);
    });
  });
}
