// Redesign group A2x-e (super admin ads, SupAds 091–096): demo ads, the teacher ads settings, the message history
// and the role totals on top of FakeApi, for the review renders and the layout test. Numbers near the reference's;
// names from CAST.md; `currency` is optional on the server (need_sup3.md).
import '../fake_api.dart';

String _iso(DateTime d) => d.toIso8601String();

/// The ads list of the reference: two teacher ads waiting, a platform ad and a teacher ad live.
List<Map<String, dynamic>> a2eAds() {
  final now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day);
  return [
    {
      'id': 41, 'owner_kind': 'teacher', 'owner': {'id': 7, 'name': 'أ. خالد منصور'},
      'title': 'خصم ٢٠٪ على دورة الكيمياء', 'body': 'سجّل قبل نهاية الأسبوع', 'media_type': 'image', 'media_url': null,
      'target_type': 'course', 'target_value': '12', 'audience': {'roles': [], 'course_ids': [12]},
      'starts_at': _iso(day.add(const Duration(days: 1))), 'ends_at': _iso(day.add(const Duration(days: 8))),
      'is_active': true, 'status': 'pending', 'currency': 'EGP', 'cost': 105.0, 'paid': false, 'impressions': 0, 'clicks': 0, 'likes': 0, 'dislikes': 0,
    },
    {
      'id': 42, 'owner_kind': 'teacher', 'owner': {'id': 8, 'name': 'أ. ماجد حسن'},
      'title': 'مراجعة نهائية للفيزياء', 'body': '٣ حصص قبل الاختبار، مع أ. ماجد', 'media_type': 'video',
      'media_url': 'https://alfheemacademy.com/media/review-physics.mp4',
      'target_type': 'course', 'target_value': '21', 'audience': {'roles': [], 'course_ids': [21]},
      'starts_at': _iso(day.add(const Duration(days: 1))), 'ends_at': _iso(day.add(const Duration(days: 15))),
      'is_active': true, 'status': 'pending', 'currency': 'EGP', 'cost': 210.0, 'paid': true, 'impressions': 0, 'clicks': 0, 'likes': 0, 'dislikes': 0,
    },
    {
      'id': 43, 'owner_kind': 'platform', 'owner': {'id': 1, 'name': 'سلمان فؤاد'},
      'title': 'التسجيل للفصل الثاني مفتوح', 'body': 'اختر دوراتك الآن', 'media_type': 'link', 'media_url': null,
      'target_type': 'page', 'target_value': '/subscription', 'audience': {'roles': ['student', 'parent']},
      'starts_at': _iso(day.subtract(const Duration(days: 10))), 'ends_at': _iso(day.add(const Duration(days: 20))),
      'is_active': true, 'status': 'approved', 'currency': 'EGP', 'cost': 0.0, 'paid': true, 'impressions': 48200, 'clicks': 3100, 'likes': 210, 'dislikes': 4,
    },
    {
      'id': 44, 'owner_kind': 'teacher', 'owner': {'id': 9, 'name': 'أ. عبدالله سالم'},
      'title': 'حلقات تحفيظ مسائية', 'body': 'كل يوم بعد العشاء', 'media_type': 'link', 'media_url': null,
      'target_type': 'url', 'target_value': 'https://alfheemacademy.com/quran', 'audience': {'roles': [], 'course_ids': [30]},
      'starts_at': _iso(day.subtract(const Duration(days: 5))), 'ends_at': _iso(day.add(const Duration(days: 25))),
      'is_active': true, 'status': 'approved', 'currency': 'EGP', 'cost': 450.0, 'paid': true, 'impressions': 12400, 'clicks': 620, 'likes': 64, 'dislikes': 2,
    },
  ];
}

Map<String, dynamic> a2eAdsSettings() => {'teacher_ads_enabled': true, 'price_per_day': 15.0, 'currency': 'EGP', 'requires_approval': true, 'max_days': 30};

/// GET /api/v1/admin/ads, /settings, /api/v1/ads/course-options, the role totals and the message history.
Map<String, FakeHandler> a2eAdsRoutes() => {
      'GET /api/v1/admin/ads': (o) {
        final st = o.queryParameters['status'];
        final items = a2eAds().where((a) => st == null || a['status'] == st).toList();
        return {'total': items.length, 'page': 1, 'size': 20, 'pages': 1, 'items': items};
      },
      'GET /api/v1/admin/ads/settings': (_) => a2eAdsSettings(),
      'GET /api/v1/ads/course-options': (_) => {
            'items': [
              {'id': 21, 'title': 'الفيزياء ٣ ث'},
              {'id': 12, 'title': 'الكيمياء'},
            ],
          },
      'GET /api/v1/admin/users': (o) => {
            'total': o.queryParameters['role'] == 'teacher' ? 612 : 15840,
            'items': const [],
          },
      'GET /api/v1/admin/courses': (_) => {'total': 0, 'items': const []},
      'GET /api/v1/admin/messages': (_) => {
            'total': 14,
            'items': [
              {'id': 3, 'title': 'تحديث الشروط والأحكام', 'audience': 'all_students', 'display_type': 'dialog', 'recipients': 15210, 'status': 'sent', 'created_at': '2026-11-12T09:00:00'},
              {'id': 2, 'title': 'اختبارات منتصف الفصل', 'audience': 'all_students', 'display_type': 'notification', 'recipients': 15400, 'status': 'sent', 'created_at': '2026-11-01T09:00:00'},
            ],
          },
    };
