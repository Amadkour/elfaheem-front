// The sign-up extras (D-2230, D-2231): the study profile's address + pin, the interests a stage offers, the join
// draft's pin, the step bar, and the photo that waits for the first sign-in.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/features/auth/auth_step_progress.dart';
import 'package:flutter_education_app/features/auth/signup_photo.dart';
import 'package:flutter_education_app/features/onboarding/join/join_draft.dart';
import 'package:flutter_education_app/features/profile/study_profile/study_profile_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';

import '../ui/layout_harness.dart';

class _FakeApi implements ApiClient {
  _FakeApi({this.fail = false});
  final bool fail;
  int posts = 0;

  @override
  Future<dynamic> postForm(String path,
      {required Map<String, dynamic> fields,
      String? fileField,
      String? fileName,
      Uint8List? fileBytes,
      bool auth = true,
      Map<String, String>? headers}) async {
    posts++;
    if (fail) throw Exception('down');
    return {'image_url': 'x'};
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Uint8List _png(int w, int h) => Uint8List.fromList(img.encodePng(img.Image(width: w, height: h)));

void main() {
  setUp(() {
    AppConfig.lang = 'ar';
    SharedPreferences.setMockInitialValues({});
    PendingSignupPhoto.clock = DateTime.now;
  });

  test('keepOffered keeps only the picks the stage still offers', () {
    expect(keepOffered([1, 2, 3], [(2, 'b'), (3, 'c'), (9, 'z')]), [2, 3]);
    expect(keepOffered([1], const []), isEmpty);
  });

  test('StudyProfile carries address and pin; a half pair is never sent', () {
    final p = StudyProfile.fromJson({'address': ' 5 Nile St ', 'lat': 30.05, 'lng': 31.2});
    expect(p.address, '5 Nile St');
    expect(p.toJson()['lat'], 30.05);
    expect(p.toJson()['lng'], 31.2);
    final half = StudyProfile.fromJson({'address': 'x', 'lat': 30.0});
    expect(half.toJson()['lat'], isNull);
    expect(half.toJson()['lng'], isNull);
    expect(StudyProfile.empty.toJson().containsKey('address'), isTrue);
  });

  test('typing another address drops the pin, the same text keeps it', () {
    final p = StudyProfile.empty.withPlace(lat: 30.0, lng: 31.0, address: 'A');
    expect(p.withAddress('A').lat, 30.0);
    expect(p.withAddress('B').lat, isNull);
    expect(p.withAddress('B').address, 'B');
    expect(p.withAddress('').address, isNull);
    // other edits keep it
    expect(p.withText('school_name', 'S').lat, 30.0);
    expect(p.withInterests([1]).address, 'A');
  });

  test('the legacy stage labels know kg and intermediate', () {
    expect(studyStageLabel('kg'), isNot('أخرى'));
    expect(studyStageLabel('intermediate'), isNot('أخرى'));
  });

  test('JoinDraft round trip keeps the pin and hands it to the study profile', () {
    final d = JoinDraft(address: 'Street 1', lat: 30.1, lng: 31.3, stageId: 4);
    final back = JoinDraft.fromJson(jsonDecode(jsonEncode(d.toJson())));
    expect(back.lat, 30.1);
    expect(back.lng, 31.3);
    expect(back.studyProfile.address, 'Street 1');
    expect(back.studyProfile.lat, 30.1);
    expect(JoinDraft(address: 'x', lat: 1).studyProfile.lat, isNull);
  });

  group('PendingSignupPhoto', () {
    test('save scales to 512 px and flush uploads for the same account, then clears', () async {
      expect(await PendingSignupPhoto.save('A@x.com', _png(1200, 800)), isTrue);
      final api = _FakeApi();
      expect(await PendingSignupPhoto.flush(api, gmail: 'other@x.com'), isFalse);
      expect(api.posts, 0);
      expect(await PendingSignupPhoto.flush(api, gmail: 'a@x.com'), isTrue);
      expect(api.posts, 1);
      expect(await PendingSignupPhoto.flush(api, gmail: 'a@x.com'), isFalse);
      expect(api.posts, 1);
    });

    test('a failure keeps it for the next sign-in, the third drops it', () async {
      await PendingSignupPhoto.save('a@x.com', _png(100, 100));
      final api = _FakeApi(fail: true);
      expect(await PendingSignupPhoto.flush(api, gmail: 'a@x.com'), isFalse);
      expect(await PendingSignupPhoto.flush(api, gmail: 'a@x.com'), isFalse);
      expect(api.posts, 2);
      expect(await PendingSignupPhoto.flush(api, gmail: 'a@x.com'), isFalse);
      expect(api.posts, 3);
      expect(await PendingSignupPhoto.flush(_FakeApi(), gmail: 'a@x.com'), isFalse);
    });

    test('a photo older than 7 days is dropped unread', () async {
      PendingSignupPhoto.clock = () => DateTime.now().subtract(const Duration(days: 8));
      await PendingSignupPhoto.save('a@x.com', _png(50, 50));
      PendingSignupPhoto.clock = DateTime.now;
      final api = _FakeApi();
      expect(await PendingSignupPhoto.flush(api, gmail: 'a@x.com'), isFalse);
      expect(api.posts, 0);
    });

    test('a file that is not an image is not stored', () async {
      expect(await PendingSignupPhoto.save('a@x.com', Uint8List.fromList([1, 2, 3])), isFalse);
    });
  });

  Widget scroll(List<Widget> children) =>
      SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));

  testWidgets('AuthStepProgress has no layout errors', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => scroll([
        AuthStepProgress(step: 2, of: 3, onSkip: () {}),
        const SizedBox(height: 12),
        const AuthStepProgress(step: 3, of: 3, last: true),
      ]),
    );
  });

  testWidgets('SignupPhotoField empty has no layout errors', (tester) async {
    await expectNoLayoutErrors(tester, () => scroll([SignupPhotoField(value: null, initial: 'م', onPick: () {}, onClear: () {})]));
  });

  testWidgets('SignupPhotoField with a photo has no layout errors', (tester) async {
    await expectNoLayoutErrors(tester, () => scroll([SignupPhotoField(value: _png(40, 40), initial: '', onPick: () {}, onClear: () {})]));
  });
}
