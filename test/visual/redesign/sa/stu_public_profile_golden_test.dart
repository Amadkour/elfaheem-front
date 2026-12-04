// Review renders of the student's own public profile (Stu2Profile screen=public) with the CAST demo data, 390x844
// and 1360x900, next to D:/platform/redesign-ref/ref/student/202_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/stu_public_profile_golden_test.dart --update-goldens
@Tags(['visual'])
library;

import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_page.dart';
import 'package:flutter_education_app/features/profile/public_profile/public_profile_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../ui/public_profile_stats_test.dart' show owner, studentJson;
import '../kit_golden_harness.dart';

late StorageService _storage;

void main() {
  setUpAll(() async => _storage = await kitGoldenSetUp());

  testWidgets('public profile', (tester) async {
    await kitRender(
      tester,
      'stu_public_profile',
      () => StudentMyProfileFrame(
        onEdit: () {},
        onShare: () {},
        view: PublicProfileView(
          result: PublicProfileResult(PublicProfileStatus.found,
              profile: PublicProfile.fromJson(studentJson()..['name'] = (AppConfig.lang == 'ar' ? 'فيصل' : 'Faisal'))),
          onOpenCourse: (_) {},
          onOpenCourseId: (_) {},
          ownerPanel: ProfileOwnerPanel(mine: owner(), onPublic: (_) {}, onField: (_, _) {}, onEdit: () {}, onShare: () {}, onAccount: () {}),
        ),
      ),
      storage: _storage,
      modes: const [false],
      scaffold: false,
    );
  });
}
