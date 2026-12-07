// Admin pages, design match (p6): demo answers of the routes described in D:/platform/design-match/need_adm.md and of
// the existing ones they stand beside. Neutral Arabic names, EGP, Cairo.
import '../fake_api.dart';

String p6Ago({int days = 0, int hours = 0, int minutes = 0}) =>
    DateTime.now().toUtc().subtract(Duration(days: days, hours: hours, minutes: minutes)).toIso8601String();

Map<String, FakeHandler> p6HubRoutes() => {
      'GET /api/v1/admin/hub/people': (_) => {
            'figures': [
              {'key': 'parents', 'value': 6204},
              {'key': 'linked_children', 'value': 9880},
              {'key': 'link_requests', 'value': 3},
              {'key': 'messages_month', 'value': 14},
            ],
            'facts': {'last_reach': 312, 'links_approved_month': 38, 'links_answer_minutes': 240},
            'panels': {
              'broadcasts': [
                {'id': 1, 'title': 'حصة مراجعة إضافية يوم الخميس', 'line': 'طلاب دورة الرياضيات', 'value': '312 وصلت', 'kind': 'students', 'at': p6Ago(days: 1)},
                {'id': 2, 'title': 'موعد تسليم كشوف الدرجات', 'line': 'كل المعلمين', 'value': '318 وصلت', 'kind': 'teachers', 'at': p6Ago(days: 3)},
                {'id': 3, 'title': 'تقرير الشهر جاهز', 'line': 'أولياء الأمور', 'value': '6204 وصلت', 'kind': 'parents', 'at': p6Ago(days: 6)},
              ],
              'link_requests': [
                {'id': 5, 'title': 'عبدالله حسن وابنه ريم حسن', 'line': 'مستندان', 'status': 'pending', 'at': p6Ago(hours: 2)},
                {'id': 6, 'title': 'منى سالم وابنها يوسف علي', 'line': 'مستند واحد', 'status': 'pending', 'at': p6Ago(hours: 5)},
                {'id': 7, 'title': 'سامي فؤاد وابنته ليلى سامي', 'line': 'بلا مستندات', 'status': 'needs_docs', 'at': p6Ago(days: 1)},
              ],
            },
          },
      'GET /api/v1/admin/hub/learning': (_) => {
            'figures': [
              {'key': 'sections', 'value': 24},
              {'key': 'quran_pending', 'value': 2},
              {'key': 'games_published', 'value': 48},
              {'key': 'store_pending', 'value': 2},
            ],
            'panels': {
              'edits': [
                {'id': 1, 'title': 'نشر لعبة «سباق المعادلات»', 'line': 'الألعاب، سلمى فؤاد', 'kind': 'game', 'at': p6Ago(hours: 1)},
                {'id': 2, 'title': 'توثيق أ. سامح عادل', 'line': 'معلمو القرآن، سلمى فؤاد', 'kind': 'quran', 'at': p6Ago(days: 1)},
                {'id': 3, 'title': 'تعديل وصف قسم الفيزياء', 'line': 'الأقسام، نادية سالم', 'kind': 'category', 'at': p6Ago(days: 2)},
                {'id': 4, 'title': 'رفض «ملخص الأحياء»', 'line': 'المتجر، سلمى فؤاد', 'kind': 'store', 'at': p6Ago(days: 3)},
              ],
            },
          },
      'GET /api/v1/admin/hub/support': (_) => {
            'figures': [
              {'key': 'complaints_open', 'value': 4},
              {'key': 'sessions_active', 'value': 1920},
              {'key': 'security_alerts', 'value': 2},
              {'key': 'operations_week', 'value': 1284},
            ],
            'facts': {'complaints_urgent': 1},
            'panels': {
              'alerts': [
                {'id': 9, 'title': 'دخول كريم عادل من القاهرة وأسوان خلال ساعة', 'line': 'جهازان مختلفان', 'at': p6Ago(hours: 2)},
                {'id': 10, 'title': 'خمس محاولات دخول خاطئة على حساب مشرف', 'line': 'نادية سالم', 'at': p6Ago(days: 1)},
              ],
            },
          },
    };

/// The parts of GET /api/v1/admin/courses/{id} the design's overview adds.
Map<String, dynamic> p6CourseExtras() => {
      'performance': {'days': 30, 'active': 274, 'finished': 81, 'new': 44, 'lessons': 36, 'live_lessons': 8},
      'recent_students': [
        {'id': 1, 'name': 'ريم حسن', 'plan': 'yearly', 'at': p6Ago(hours: 2)},
        {'id': 2, 'name': 'يوسف علي', 'plan': 'monthly', 'at': p6Ago(days: 1)},
        {'id': 3, 'name': 'ليلى سامي', 'plan': 'six_months', 'at': p6Ago(days: 3)},
      ],
      'exams_summary': {'published': 6, 'average': 78},
    };
