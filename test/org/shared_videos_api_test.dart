// The course's «فيديوهات مُشاركة» API (shared_videos_api.dart, D-2331 … D-2333): every path and body handed to
// ApiClient, parsing the course list (kinds, share-only, code state, never a code), the code returned once by the
// PUT, the kill switches, and the error texts in the person's language.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/courses/shared_videos/shared_videos_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what the API hands to ApiClient (a singleton; this stands in through its interface).
class _RecordingApi implements ApiClient {
  final calls = <(Symbol, String, Object?)>[];
  Object? reply = <String, dynamic>{};
  Object? error;

  @override
  dynamic noSuchMethod(Invocation i) {
    final path = i.positionalArguments.isEmpty ? '' : '${i.positionalArguments.first}';
    calls.add((i.memberName, path, i.namedArguments[#body]));
    if (error != null) return Future<dynamic>.error(error!);
    return Future<dynamic>.value(reply);
  }
}

Map<String, dynamic> _row(int id, {String kind = 'material', bool shareOnly = false, bool hasCode = false}) => {
      'id': id,
      'token': 'v_${'a' * 31}$id',
      'link': 'https://alfheemacademy.com/s/video/v_${'a' * 31}$id',
      'expires_at': '2026-12-20T10:00:00',
      'expired': false,
      'views': 4,
      'opened_at': '2026-12-12T10:00:00',
      'last_opened_at': '2026-12-13T08:30:00',
      'created_at': '2026-12-11T09:00:00',
      'kind': kind,
      'material_id': kind == 'material' ? 50 + id : null,
      'draft_id': kind == 'draft' ? 90 + id : null,
      'session_id': 7,
      'session_name': 'Class 1',
      'title': 'Lesson $id',
      'duration_seconds': 600,
      'media': id == 3 ? 'audio' : 'video',
      'share_only': shareOnly,
      'has_code': hasCode,
      'code_set_at': hasCode ? '2026-12-10T09:00:00' : null,
    };

ApiException _coded(String code, [int status = 422]) =>
    ApiException(statusCode: status, message: 'server words', code: code, body: {'code': code});

void main() {
  setUpAll(() {
    final all = json.decode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
    all.addAll(json.decode(File('docs/teacher-home/strings/G3.json').readAsStringSync()) as Map<String, dynamic>);
    translation = all;
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

  test('the course list: one GET, rows parsed, a broken row dropped', () async {
    final api = _RecordingApi()
      ..reply = {
        'course_id': 5,
        'enabled': true,
        'code_enabled': true,
        'items': [
          _row(1, kind: 'draft', shareOnly: true),
          _row(2, hasCode: true),
          _row(3),
          {'id': 0, 'token': ''},
        ],
      };
    final items = await RemoteSharedVideosApi(api).list(5);
    expect([for (final c in api.calls) (c.$1, c.$2)], [(#get, '/api/v1/courses/5/guest-links')]);
    expect(items.length, 3);
    final a = items[0], b = items[1], c = items[2];
    expect(a.kind, SharedVideoKind.draft);
    expect(a.isDraft, isTrue);
    expect(a.draftId, 91);
    expect(a.materialId, isNull);
    expect(a.shareOnly, isTrue);
    expect(a.canAddToClass, isTrue);
    expect(b.kind, SharedVideoKind.material);
    expect(b.materialId, 52);
    expect(b.canAddToClass, isFalse);
    expect(b.hasCode, isTrue);
    expect(b.codeSetAt, DateTime.utc(2026, 12, 10, 9));
    expect(c.audio, isTrue);
    expect(a.audio, isFalse);
    expect(a.sessionId, 7);
    expect(a.sessionName, 'Class 1');
    expect(a.title, 'Lesson 1');
    expect(a.durationSeconds, 600);
    expect(a.views, 4);
    expect(a.lastOpenedAt, DateTime.utc(2026, 12, 13, 8, 30)); // last_opened_at wins over opened_at
    expect(a.expiresAt, DateTime.utc(2026, 12, 20, 10));
    expect(a.createdAt, DateTime.utc(2026, 12, 11, 9));
    expect(a.endsSoon(DateTime.utc(2026, 12, 18)), isTrue);
    expect(a.endsSoon(DateTime.utc(2026, 12, 13)), isFalse);
  });

  test('opened_at stands in when last_opened_at is missing', () {
    final j = _row(1)..remove('last_opened_at');
    expect(SharedVideo.fromJson(j)!.lastOpenedAt, DateTime.utc(2026, 12, 12, 10));
  });

  test('expiry · revoke · code · remove code · delete shared · add to class: paths and bodies', () async {
    final api = _RecordingApi()..reply = _row(2);
    final r = RemoteSharedVideosApi(api);
    await r.setExpiry(2, 30);
    await r.setExpiry(2, null);
    await r.revoke(2);
    await r.removeCode(2);
    await r.deleteSharedDraft(91);
    await r.addToClass(91, title: '  Lesson 1 ', sessionId: 7);
    expect([for (final c in api.calls) (c.$1, c.$2)], [
      (#patch, '/api/v1/guest-links/2'),
      (#patch, '/api/v1/guest-links/2'),
      (#delete, '/api/v1/guest-links/2'),
      (#delete, '/api/v1/guest-links/2/code'),
      (#delete, '/api/v1/studio/drafts/91/shared'),
      (#post, '/api/v1/studio/drafts/91/publish'),
    ]);
    expect([for (final c in api.calls) c.$3], [
      {'expires_days': 30},
      {'expires_days': null},
      null,
      null,
      null,
      {'mode': 'new', 'title': 'Lesson 1', 'session_id': 7},
    ]);
  });

  test('the code: generate or typed, returned this once with the row', () async {
    final api = _RecordingApi()..reply = {..._row(2, hasCode: true), 'code': '482913'};
    final r = RemoteSharedVideosApi(api);
    final (v, code) = await r.setCode(2);
    expect(code, '482913');
    expect(v.hasCode, isTrue);
    await r.setCode(2, code: '  tea-4321 ');
    await r.setCode(2, code: '   ');
    expect([for (final c in api.calls) (c.$1, c.$2)], [
      (#put, '/api/v1/guest-links/2/code'),
      (#put, '/api/v1/guest-links/2/code'),
      (#put, '/api/v1/guest-links/2/code'),
    ]);
    expect([for (final c in api.calls) c.$3], [
      {'generate': true},
      {'code': 'tea-4321'},
      {'generate': true},
    ]);
  });

  test('a row wrapped under item is read too; an unreadable answer throws', () async {
    final api = _RecordingApi()..reply = {'item': _row(4)};
    expect((await RemoteSharedVideosApi(api).setExpiry(4, 7)).id, 4);
    api.reply = {'ok': true};
    expect(() => RemoteSharedVideosApi(api).setExpiry(4, 7), throwsA(isA<ApiException>()));
  });

  test('the kill switches', () {
    expect(sharedVideosOn, isTrue);
    expect(guestCodeOn, isTrue);
    AppConfig.disableList = [kSharedVideosFeatureKey];
    expect(sharedVideosOn, isFalse);
    AppConfig.disableList = ['materials.guest_link'];
    expect(sharedVideosOn, isFalse);
    AppConfig.disableList = [kGuestCodeFeatureKey];
    expect(sharedVideosOn, isTrue);
    expect(guestCodeOn, isFalse);
    expect(kSharedVideosFeatureKey, 'materials.shared_videos');
    expect(kGuestCodeFeatureKey, 'materials.guest_code');
  });

  test('error texts in both languages', () {
    expect(sharedVideoErrorText(_coded('link_not_found', 404)), 'This link is not there any more');
    expect(sharedVideoErrorText(_coded('bad_expiry')), 'Pick how long the link works');
    expect(sharedVideoErrorText(_coded('bad_code_format')), 'The code must be 4 to 32 characters');
    expect(sharedVideoErrorText(_coded('feature_disabled', 403)), 'This is switched off right now');
    expect(sharedVideoErrorText(_coded('too_many_links')), contains('revoke an old one'));
    AppConfig.lang = 'ar';
    expect(sharedVideoErrorText(_coded('link_not_found', 404)), 'هذا الرابط لم يعد موجوداً');
    expect(sharedVideoErrorText(_coded('bad_code_format')), 'يجب أن يكون الرمز من ٤ إلى ٣٢ حرفاً');
  });
}
