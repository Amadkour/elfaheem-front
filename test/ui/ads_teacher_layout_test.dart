// The teacher's own ads page (Profile > My ads) over FakeApi: no overflow at 320x640 and 1400x900, Arabic + English,
// textScaler 1.3, with long titles, every status and big counts; and the empty list.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/features/ads/ads_pages.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import 'layout_harness.dart';

const _long = 'إعلان دورة أساسيات الرياضيات المتقدمة للمرحلة الثانوية مع خصم خاص Advanced Mathematics Foundations Course';

Map<String, dynamic> _ad(int id, String status, {bool active = true}) => {
      'id': id,
      'title': _long,
      'body': _long,
      'status': status,
      'is_active': active,
      'media_type': 'none',
      'target_type': 'none',
      'impressions': 1234567,
      'clicks': 98765,
      'likes': 12,
      'dislikes': 3,
      'duration_days': 14,
      'cost': 250,
    };

FakeApi _api(List<Map<String, dynamic>> items) => FakeApi({
      'GET /api/v1/teacher/ads': (_) => {
            'items': items,
            'settings': {'price_per_day': 25, 'max_days': 30},
          },
    });

void main() {
  setUp(() {
    AppConfig.disableList = [];
    mockRequestPlugins();
  });

  testWidgets('teacher ads: every status', (tester) async {
    final api = _api([_ad(1, 'approved'), _ad(2, 'pending'), _ad(3, 'rejected'), _ad(4, 'approved', active: false)])..install();
    addTearDown(api.uninstall);
    await expectNoLayoutErrors(tester, () => const TeacherAdsPage(), frames: 8);
  });

  testWidgets('teacher ads: empty list', (tester) async {
    final api = _api(const [])..install();
    addTearDown(api.uninstall);
    await expectNoLayoutErrors(tester, () => const TeacherAdsPage(), frames: 8);
  });
}
