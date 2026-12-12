// Group A2x-e (super admin, releases): demo data near the reference's SupReleases numbers (Alfaheem-neutral).
library;

import 'package:flutter_education_app/features/admin/admin_update_policy.dart';

/// GET /app/policy: six platforms, a newer live iOS build than its prompt, a Windows build with no link.
Map<String, dynamic> a2eRelPolicy() => {
      'platforms': [
        {
          'platform': 'android',
          'kind': 'versions',
          'enabled': true,
          'latest_version': '3.8.0',
          'min_supported': '3.5.0',
          'message_ar': 'إصدار 3.8.0 فيه دفتر أسرع، وإشعارات الحصص قبل ساعة، وإصلاحات.',
          'message_en': 'Version 3.8.0: a faster notebook, class reminders an hour before, and fixes.',
          'store_url': 'https://play.google.com/store/apps/details?id=com.doubley.alfaheem',
          'link_ok': true,
          'history_count': 4,
          'adoption': {'latest_pct': 74, 'blocked_pct': 4, 'devices': 3200},
          'release': {'version': '3.8.0', 'build_number': 412, 'notes_ar': 'دفتر أسرع', 'channel': 'store', 'source': 'google_play'},
        },
        {
          'platform': 'ios',
          'kind': 'versions',
          'enabled': true,
          'latest_version': '3.7.2',
          'min_supported': '3.5.0',
          'store_url': 'https://apps.apple.com/app/id1',
          'link_ok': true,
          'history_count': 2,
          'adoption': {'latest_pct': 61, 'blocked_pct': 2, 'devices': 2100},
          'release': {'version': '3.8.1', 'build_number': 415, 'channel': 'store', 'source': 'app_store'},
          'suggestion': {'version': '3.8.1', 'min_supported': '3.5.0'},
        },
        {
          'platform': 'windows',
          'kind': 'releases',
          'enabled': true,
          'latest_version': '3.8.0',
          'min_supported': '3.6.0',
          'link_ok': true,
          'adoption': {'latest_pct': 69, 'blocked_pct': 8, 'devices': 640},
          'release': {'version': '3.8.0', 'build_number': 410, 'download_url': 'https://alfheemacademy.com/d/w'},
        },
        {
          'platform': 'macos',
          'kind': 'releases',
          'enabled': true,
          'latest_version': '3.8.0',
          'min_supported': '3.6.0',
          'link_ok': false,
          'adoption': {'latest_pct': 83, 'blocked_pct': 5, 'devices': 210},
          'release': {'version': '3.8.0', 'build_number': 410},
        },
        {
          'platform': 'linux',
          'kind': 'releases',
          'enabled': true,
          'latest_version': '3.6.0',
          'link_ok': true,
          'adoption': {'latest_pct': 90, 'blocked_pct': 0, 'devices': 40},
          'release': {'version': '3.6.0', 'build_number': 380, 'download_url': 'https://alfheemacademy.com/d/l'},
        },
        {'platform': 'web', 'kind': 'versions', 'enabled': false},
      ],
    };

List<UpdatePolicy> a2eRelPolicies() => [
      for (final x in a2eRelPolicy()['platforms'] as List) UpdatePolicy.fromJson(Map<String, dynamic>.from(x as Map)),
    ];

/// GET /app/: the update prompt history.
List<Map<String, dynamic>> a2eRelHistory() => [
      {'id': 4, 'version': '3.8.0', 'platform': 'android', 'recommend_update': true, 'is_active': true},
      {'id': 3, 'version': '3.5.0', 'platform': 'android', 'force_update': true, 'is_active': true},
      {'id': 2, 'version': '3.7.2', 'platform': 'ios', 'recommend_update': true, 'is_active': true},
      {'id': 1, 'version': '3.4.0', 'platform': 'all', 'force_update': true, 'is_active': false},
    ];
