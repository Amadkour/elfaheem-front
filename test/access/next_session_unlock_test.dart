// The next session opens as soon as the current one is finished, where the student is: the sessions list reads the
// server's `unlocks_next` (videos watched + exam passed, a file beside the videos does not count), a completion
// re-reads the sessions and tells the listeners (the course page, the player's lesson list), and "next lesson" can
// wait for a completion still being saved.
import 'dart:async';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/student/details/course_detail_provider.dart';
import 'package:flutter_education_app/features/home/student/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _session(int id, int order, {required bool done, required bool unlocks}) => {
      'id': id,
      'course_id': 42,
      'name': 's$id',
      'type': 'pre-recorded',
      'order': order,
      'created_at': '2026-12-01T10:00:00',
      'total_materials': 2,
      'complete_materials': unlocks ? 1 : 0,
      'progress': unlocks ? 50.0 : 0.0,
      'completeness': done,
      'unlocks_next': unlocks,
      'exams': <dynamic>[],
    };

/// The course's sessions as the server has them now, and the completion posts it saw.
class _FakeApi implements ApiClient {
  bool lesson1Watched = false;
  final posts = <String>[];
  Completer<void>? holdPost;

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? queryParams, bool auth = true, cancelToken, Map<String, String>? headers}) async {
    if (path == '/api/v1/courses/42/sessions') {
      return {
        'items': [
          _session(1, 1, done: false, unlocks: lesson1Watched),
          _session(2, 2, done: false, unlocks: false),
        ],
      };
    }
    if (path == '/api/v1/courses/42') return {'progress': lesson1Watched ? 25.0 : 0.0};
    return null;
  }

  @override
  Future<dynamic> post(String path,
      {dynamic body, Map<String, dynamic>? queryParams, bool auth = true, cancelToken, Map<String, String>? headers, onSendProgress, bool transfer = false}) async {
    posts.add(path);
    await holdPost?.future;
    lesson1Watched = true; // the lesson's last video: the server now says it opens the next one
    return {'ok': true};
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

CourseModel _course() => CourseModel(
      id: '42',
      imageUrl: '',
      price: 0,
      type: 'pre-recorded',
      isEnrolled: true,
      isPublished: true,
      expectedHours: 0,
    );

Future<(CourseDetailProvider, _FakeApi)> _page() async {
  final api = _FakeApi();
  final p = CourseDetailProvider(api: api)..course = _course();
  await p.refreshSessionsSilently();
  return (p, api);
}

void main() {
  setUp(() => AppConfig.lang = 'ar');

  test('unlocks_next is read; an older server falls back to completeness', () {
    final now = SessionModel.fromJson(_session(1, 1, done: false, unlocks: true));
    expect(now.unlocksNext, isTrue);
    expect(now.isCompleted, isFalse);
    final old = SessionModel.fromJson(_session(1, 1, done: true, unlocks: false)..remove('unlocks_next'));
    expect(old.unlocksNext, isTrue);
  });

  test('the videos watched open the next lesson at once, with no reload', () async {
    final (p, api) = await _page();
    expect(p.isSessionUnlockedById(1), isTrue);
    expect(p.isSessionUnlockedById(2), isFalse);

    var told = 0;
    p.addListener(() => told++);
    await p.markMaterialComplete(1, 11);

    expect(api.posts, ['/api/v1/sessions/1/materials/11/complete']);
    expect(p.isSessionUnlockedById(2), isTrue); // the list re-read the sessions after the completion
    expect(p.sessions.first.isCompleted, isFalse); // the book beside the videos is still unopened: not "done"
    expect(told, greaterThan(0)); // the course page and the player's lesson list redraw
  });

  test('"next lesson" waits for a completion still being saved', () async {
    final (p, api) = await _page();
    api.holdPost = Completer<void>();
    unawaited(p.markMaterialComplete(1, 11));
    await Future<void>.delayed(Duration.zero);
    expect(p.isSessionUnlockedById(2), isFalse); // the post is still in flight

    var settled = false;
    final wait = p.whenProgressSaved().then((_) => settled = true);
    await Future<void>.delayed(Duration.zero);
    expect(settled, isFalse);
    api.holdPost!.complete();
    await wait;
    expect(p.isSessionUnlockedById(2), isTrue);
    await p.whenProgressSaved(); // nothing pending: ends at once
  });

  test('a student who is not enrolled stays on the first lesson', () async {
    final (p, api) = await _page();
    api.lesson1Watched = true;
    p.course = _course()..isEnrolled = false;
    await p.refreshSessionsSilently();
    expect(p.isSessionUnlockedById(2), isFalse);
  });
}
