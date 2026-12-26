// The quick share link of a merged draft (merge_share_link.dart, teacher-home C3): the three calls and their
// paths, the 7-day default, parsing the server's list, the kill switches, the refusals in the person's language
// (a discard refused while a link lives shows the server's own words), the pick of one class's videos, each
// video's number in its class, and the watermark on the guest card.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/records/course_merge_api.dart';
import 'package:flutter_education_app/features/records/course_merge_parts.dart' show mergeVideoNumbers;
import 'package:flutter_education_app/features/records/merge_share_link.dart';
import 'package:flutter_education_app/features/records/records_guests_api.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records what the API hands to ApiClient (a singleton; this stands in through its interface).
class _RecordingApi implements ApiClient {
  final calls = <(Symbol, String, Object?)>[];
  Map<String, dynamic> reply = {};
  Object? error;

  @override
  dynamic noSuchMethod(Invocation i) {
    final path = i.positionalArguments.isEmpty ? '' : '${i.positionalArguments.first}';
    calls.add((i.memberName, path, i.namedArguments[#body]));
    if (error != null) return Future<dynamic>.error(error!);
    return Future<dynamic>.value(reply);
  }
}

Map<String, dynamic> _row(int id, {bool expired = false, String? expires = '2026-12-20T10:00:00'}) => {
      'id': id,
      'token': 'v_${'a' * 31}$id',
      'link': 'https://alfheemacademy.com/s/video/v_${'a' * 31}$id',
      'expires_at': expires,
      'expired': expired,
      'views': id == 1 ? 3 : 0,
      'opened_at': id == 1 ? '2026-12-13T10:00:00' : null,
      'created_at': '2026-12-13T09:00:00',
    };

void main() {
  setUpAll(() {
    translation = json.decode(File('assets/translation.json').readAsStringSync()) as Map<String, dynamic>;
  });
  setUp(() {
    AppConfig.lang = 'en';
    AppConfig.disableList = [];
  });

  test('list · create (7 days unless told) · revoke go to the draft’s own guest-links', () async {
    final api = _RecordingApi()
      ..reply = {
        'draft_id': 9,
        'links': [_row(2), _row(1), _row(3, expired: true)],
        'enabled': true,
        'created': _row(2),
      };
    final links = RemoteMergeShareLinkApi(api);
    final l = await links.list(9);
    await links.create(9);
    await links.create(9, expiresDays: null);
    await links.create(9, shareOnly: true);
    await links.revoke(9, 2);
    expect([for (final c in api.calls) (c.$1, c.$2)], [
      (#get, '/api/v1/studio/drafts/9/guest-links'),
      (#post, '/api/v1/studio/drafts/9/guest-links'),
      (#post, '/api/v1/studio/drafts/9/guest-links'),
      (#post, '/api/v1/studio/drafts/9/guest-links'),
      (#delete, '/api/v1/studio/drafts/9/guest-links/2'),
    ]);
    expect(api.calls[1].$3, {'expires_days': 7});
    expect(api.calls[2].$3, {'expires_days': null});
    expect(api.calls[3].$3, {'expires_days': 7, 'share_only': true});
    expect(l.enabled, isTrue);
    expect(l.links.map((x) => x.id), [2, 1, 3]);
    expect(liveMergeLinks(l).map((x) => x.id), [2, 1]);
    expect(l.created?.link, endsWith('/s/video/v_${'a' * 31}2'));
    expect(kMergeLinkDefaultDays, 7);
  });

  test('either kill switch hides the destination', () {
    expect(mergeShareLinkOn, isTrue);
    AppConfig.disableList = ['materials.merge_link'];
    expect(mergeShareLinkOn, isFalse);
    AppConfig.disableList = ['materials.guest_link'];
    expect(mergeShareLinkOn, isFalse);
  });

  test('refusals in the person’s language; a discard refused while a link lives shows the server’s words', () {
    String text(String code, [String message = 'x']) => mergeLinkErrorText(ApiException(message: message, statusCode: 409, code: code));
    expect(text('material_draft_not_ready'), contains('still being made'));
    expect(text('material_draft_published'), contains('share it from its class'));
    expect(text('feature_disabled'), contains('switched off'));
    expect(text('too_many_links'), contains('revoke an old one'));
    expect(text('material_draft_shared', 'This draft has a live share link — revoke it first'), 'This draft has a live share link — revoke it first');
    AppConfig.lang = 'ar';
    expect(text('material_draft_not_ready'), contains('للحين يتجهّز'));
    for (final k in translation.entries.where((e) => e.key.startsWith('vmerge_link_')).map((e) => e.value)) {
      final m = k as Map<String, dynamic>;
      expect((m['en'] as String).isNotEmpty && (m['ar'] as String).isNotEmpty, isTrue);
      expect(m['ar'], isNot(contains('كورس')));
    }
  });

  test('"merge this class’s videos" picks that class’s videos in order; numbers count per class', () {
    const v = [
      MergeVideo(id: 11, title: 'a', sessionId: 1),
      MergeVideo(id: 12, title: 'b', sessionId: 1),
      MergeVideo(id: 21, title: 'c', sessionId: 2),
      MergeVideo(id: 22, title: 'd', sessionId: 2),
      MergeVideo(id: 23, title: 'e', sessionId: 2),
    ];
    expect(MergePick.ofSession(v, 2).ids, [21, 22, 23]);
    expect(MergePick.ofSession(v, 2, max: 2).ids, [21, 22]);
    expect(MergePick.ofSession(v, 9).ids, isEmpty);
    expect(mergeVideoNumbers(v), {11: 1, 12: 2, 21: 1, 22: 2, 23: 3});
  });

  test('the guest card carries the watermark (the teacher’s public name)', () {
    final c = GuestRecordCard.fromJson({'title': 'Unit 1', 'kind': 'video', 'personal': false, 'watermark': 'Dr. Ahmed'});
    expect(c.watermark, 'Dr. Ahmed');
    expect(GuestRecordCard.fromJson({'title': 'x'}).watermark, isNull);
  });
}
