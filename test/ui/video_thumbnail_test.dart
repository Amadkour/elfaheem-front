// The video image of a lesson video (D-1960): parsing, helpers, and every widget that draws it at every size.
import 'package:flutter_education_app/core/app_digits.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/courses/course_space/course_sessions.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_education_app/features/sessions/material/components/lesson_material_view.dart';
import 'package:flutter_education_app/features/sessions/material/session_material_model.dart';
import 'package:flutter_education_app/features/sessions/material/video_thumbnail.dart';
import 'package:flutter_education_app/features/sessions/video/vod_lesson_page.dart';
import 'package:flutter_education_app/features/sessions/video/vod_player_parts.dart';

import 'layout_harness.dart';

// a 1×1 PNG
final Uint8List _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
const _url = 'https://alfheemacademy.com/storage/edu-images/video-thumbs/session_7/m3_abc.jpg';
const _long = 'المحاضرة الثالثة — مقدمة طويلة جدًا في الجبر الخطي والمصفوفات والتحويلات الخطية';

Map<String, dynamic> _material({Object? thumb = _url, Object? custom = true}) => {
      'id': 3,
      'session_id': 7,
      'name': 'Intro',
      'type': 'video',
      'order': 0,
      'created_at': '2026-12-03T10:00:00',
      'completed': false,
      'duration_seconds': 600,
      'thumbnail_url': thumb,
      'thumbnail_custom': custom,
    };

void main() {
  AppDigits.configure('latin'); // these expectations read Latin digits (the product default is Arabic-Indic, D-2020)
  setUp(() {
    AppConfig.lang = 'ar';
    debugVideoThumbProvider = (_) => MemoryImage(_png);
  });
  tearDown(() => debugVideoThumbProvider = null);

  group('parsing', () {
    test('material: thumbnail_url and thumbnail_custom', () {
      final m = SessionMaterialModel.fromJson(_material());
      expect(m.thumbnailUrl, _url);
      expect(m.thumbnailCustom, isTrue);
      final none = SessionMaterialModel.fromJson(_material(thumb: '', custom: null));
      expect(none.thumbnailUrl, isNull);
      expect(none.thumbnailCustom, isFalse);
      final old = SessionMaterialModel.fromJson(_material()..remove('thumbnail_url')..remove('thumbnail_custom'));
      expect(old.thumbnailUrl, isNull);
      expect(old.thumbnailCustom, isFalse);
    });

    test('material: copyWith and the play data keep / clear the image', () {
      final m = SessionMaterialModel.fromJson(_material());
      expect(m.copyWith(name: 'x').thumbnailUrl, _url);
      expect(m.copyWith(clearThumbnail: true, thumbnailCustom: false).thumbnailUrl, isNull);
      expect(m.copyWith(thumbnailUrl: 'https://x/y.jpg').thumbnailUrl, 'https://x/y.jpg');
      final played = m.withPlayData({'url': 'https://cdn/v.mp4'});
      expect(played.thumbnailUrl, _url);
      expect(played.thumbnailCustom, isTrue);
    });

    test('sessions: thumbnail_url on both session models', () {
      final j = {
        'id': 7,
        'course_id': 1,
        'name': 'L1',
        'type': 'live',
        'completeness': false,
        'thumbnail_url': _url,
      };
      final s = SessionModel.fromJson(j);
      expect(s.thumbnailUrl, _url);
      expect(s.toTeacher.thumbnailUrl, _url);
      expect(s.copyWith(isCompleted: true).thumbnailUrl, _url);
      final t = TeacherSessionItem.fromJson(j);
      expect(t.thumbnailUrl, _url);
      expect(t.copyWith(name: 'x').thumbnailUrl, _url);
      expect(SessionModel.fromJson({...j, 'thumbnail_url': null}).thumbnailUrl, isNull);
    });

    test('preview reply and the clock', () {
      expect(parseThumbnailPreview({'image': base64Encode([1, 2, 3])}), [1, 2, 3]);
      expect(parseThumbnailPreview({'image': '%%'}), isEmpty);
      expect(parseThumbnailPreview(null), isEmpty);
      expect(videoThumbClock(65), '1:05');
      expect(videoThumbClock(3725), '1:02:05');
      expect(videoThumbClock(double.nan), '0:00');
    });
  });

  group('layout', () {
    testWidgets('the teacher panel: image, preview, no length, busy', (tester) async {
      for (final p in [
        const VideoThumbnailPanel(imageUrl: _url, durationSeconds: 3725, position: 372),
        VideoThumbnailPanel(imageUrl: _url, custom: true, preview: _png, durationSeconds: 600, position: 61, previewLoading: true),
        const VideoThumbnailPanel(durationSeconds: 0),
        const VideoThumbnailPanel(imageUrl: _url, custom: true, durationSeconds: 90, busy: 'reset'),
      ]) {
        await expectNoLayoutErrors(
          tester,
          () => SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.md),
            child: AppSheetContent(title: 'vthumb_title'.tr, subtitle: _long, children: [p]),
          ),
        );
      }
    });

    testWidgets('the lesson list draws the image with its badge', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => AppAreaScope(
          area: AppArea.learn,
          child: SingleChildScrollView(
            child: VodLessonList(position: 2, total: 3, entries: [
              VodLessonEntry(number: 1, title: _long, state: VodLessonState.done, badge: '42:00', thumbnailUrl: _url, onTap: () {}),
              const VodLessonEntry(number: 2, title: _long, state: VodLessonState.current, badge: '38:10', thumbnailUrl: _url),
              const VodLessonEntry(number: 3, title: _long, state: VodLessonState.locked, badge: '32:00', thumbnailUrl: _url),
              const VodLessonEntry(number: 4, title: _long, state: VodLessonState.open),
            ]),
          ),
        ),
      );
    });

    testWidgets('the session timeline, the lesson video card and the poster', (tester) async {
      await expectNoLayoutErrors(
        tester,
        () => AppAreaScope(
          area: AppArea.learn,
          child: SingleChildScrollView(
          child: Column(children: [
            for (final s in [CourseSessionState.next, CourseSessionState.done, CourseSessionState.open])
              CourseSessionTile(
                data: CourseSessionView(number: 3, title: _long, state: s, durationMinutes: 95, materials: 4, thumbnailUrl: _url),
                trailing: const CourseSessionChevron(open: false),
              ),
            LessonVideoCard(data: LessonVideoData(minutes: 38, stoppedAt: const Duration(minutes: 4), progress: 0.1, thumbnailUrl: _url, onPlay: () {})),
            const SizedBox(height: 240, child: VodPlayerSkeleton(title: _long, posterUrl: _url)),
          ]),
          ),
        ),
        act: (t) async => expect(find.byKey(const ValueKey('vod.poster')), findsOneWidget),
      );
    });
  });
}
