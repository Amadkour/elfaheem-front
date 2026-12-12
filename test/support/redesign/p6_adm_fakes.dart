// Admin pages, design match (p6): demo answers of the routes described in D:/platform/design-match/need_adm.md and of
// the existing ones they stand beside. Neutral Arabic names, EGP, Cairo.
import '../fake_api.dart';
import 'a2x_f_fakes.dart' show a2xfDataRoutes;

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

/// What the approvals pages read beyond the older fakes (reference 032-038).
Map<String, FakeHandler> p6ApprovalRoutes() {
  Map<String, dynamic> account(int id, String name, String role, int days, Map<String, dynamic> more) => {
        'id': id, 'name': name, 'role': role, 'created_at': p6Ago(days: days), 'fee_due': false, 'fee_currency': 'EGP', ...more};
  return {
    'GET /api/v1/admin/hub/approvals': (_) => {
          'facts': {
            'decisions_week': 62, 'answer_minutes': 180, 'transfers_approval_rate': 94, 'transfers_review_minutes': 20,
            'accounts_rejected_month': 12, 'devices_approved_month': 18,
          },
        },
    'GET /api/v1/admin/accounts/pending': (_) => {
          'items': [
            account(31, 'أ. ريم سعيد', 'teacher', 5, {'gmail': 'reem.s@mail.com', 'subject': 'الكيمياء', 'account_fee_paid_at': p6Ago(days: 4), 'fee_paid_amount': 200, 'documents_count': 5, 'documents_required': 5}),
            account(32, 'أ. ماجد شهاب', 'teacher', 4, {'gmail': 'majed@mail.com', 'fee_due': true, 'fee_amount': 200, 'documents_count': 4, 'documents_required': 5}),
            account(33, 'عبدالله حسن', 'parent', 3, {'phone': '+201001112233', 'fee_exempt': true, 'children_count': 1}),
            account(34, 'أ. منيرة حسن', 'teacher', 3, {'gmail': 'munira@mail.com', 'account_fee_paid_at': p6Ago(days: 2), 'fee_paid_amount': 200, 'documents_count': 5}),
            account(35, 'نورة صالح', 'parent', 1, {'phone': '+201005556677', 'account_fee_paid_at': p6Ago(days: 1), 'fee_paid_amount': 50, 'children_count': 2}),
            account(36, 'أ. سلطان كرم', 'teacher', 1, {'gmail': 'sultan@mail.com', 'account_fee_paid_at': p6Ago(hours: 20), 'fee_paid_amount': 200, 'documents_count': 6}),
          ],
          'total': 6,
          'by_role': {'teacher': 4, 'parent': 2},
        },
    'GET /api/v1/admin/subscriptions': (_) => {
          'items': [
            {'id': 71, 'plan_code': 'monthly', 'status': 'pending', 'amount': 99, 'currency': 'EGP', 'payment_method': 'bank_transfer', 'student_name': 'عبدالرحمن سمير', 'transfer_reference': 'FT2609921', 'created_at': p6Ago(days: 1)},
          ],
          'total': 1,
        },
    'GET /api/v1/admin/points/topups': (_) => {
          'items': [
            {'id': 81, 'points': 500, 'amount': 50, 'currency': 'EGP', 'method': 'instapay', 'status': 'pending', 'created_at': p6Ago(days: 1, hours: 2), 'user': {'id': 9, 'name': 'جود زهران'}},
          ],
        },
    'GET /api/v1/admin/settings': (_) => {'max_devices': 2, 'device_switch_days': 30},
    'GET /api/v1/devices/teacher/switch-requests': (_) => {
          'items': [
            {'id': 91, 'student_id': 4, 'student_name': 'سعود منصور', 'student_level': 'الثالث الثانوي', 'new_device_name': 'iPad Air', 'created_at': p6Ago(days: 2), 'last_switch_at': p6Ago(days: 12), 'note': 'أريد المذاكرة على الآيباد بدل الحاسوب لأنه تعطل.',
              'devices': [{'device_name': 'iPhone 13', 'bound_at': p6Ago(days: 160), 'last_seen_at': p6Ago(hours: 3)}, {'device_name': 'Windows laptop', 'bound_at': p6Ago(days: 200), 'last_seen_at': p6Ago(days: 9)}]},
            {'id': 92, 'student_id': 5, 'student_name': 'لمى قاسم', 'student_level': 'الأول الثانوي', 'new_device_name': 'iPhone 16', 'created_at': p6Ago(days: 1), 'last_switch_at': p6Ago(days: 40), 'note': 'غيّرت هاتفي.',
              'devices': [{'device_name': 'iPhone 11', 'bound_at': p6Ago(days: 300), 'last_seen_at': p6Ago(days: 21)}, {'device_name': 'MacBook', 'bound_at': p6Ago(days: 90), 'last_seen_at': p6Ago(days: 1)}]},
          ],
          'total': 2,
        },
  };
}

/// `GET /admin/categories` with the whole list's `totals`.
Map<String, dynamic> p6Categories() => {
      'items': [
        for (final (i, c) in const [
          ('الرياضيات', 'Mathematics', 'من الابتدائي إلى الثانوي', 214, 38, 6120),
          ('الفيزياء', 'Physics', 'الثانوي والجامعي', 96, 21, 2940),
          ('الكيمياء', 'Chemistry', 'الثانوي العام', 88, 17, 2410),
          ('اللغة العربية والنحو', 'Arabic', 'القواعد والأدب والكتابة', 120, 29, 3180),
          ('اللغة الإنجليزية', 'English', 'المحادثة والقواعد', 142, 33, 4020),
          ('القدرات', 'Aptitude', 'الكمي واللفظي', 76, 14, 2250),
          ('البرمجة', 'Programming', '', 41, 9, 980),
        ].indexed)
          {'id': i + 1, 'name_ar': c.$1, 'name_en': c.$2, 'description': c.$3, 'courses_count': c.$4, 'teachers_count': c.$5, 'students_count': c.$6},
      ],
      'total': 24,
      'page': 1,
      'pages': 2,
      'totals': {'categories': 24, 'used': 21, 'courses': 1240, 'teachers': 318, 'students': 24810},
    };

Map<String, dynamic> p6CategoryEntity() => {
      'kind': 'category',
      'id': 1,
      'name_ar': 'الرياضيات',
      'name_en': 'Mathematics',
      'description': 'من الابتدائي إلى الثانوي',
      'stats': {'courses': 214, 'teachers': 38, 'students': 6120},
      'sections': ['courses', 'teachers', 'students'],
      'can': {'manage': true},
    };

Map<String, dynamic> p6CategoryCourses() => {
      'items': [
        for (final (i, c) in const [('الدوال الأسية', 312), ('مراجعة الرياضيات', 540), ('الهندسة', 188)].indexed)
          {
            'course': {
              'id': 70 + i,
              'name_ar': c.$1,
              'name_en': c.$1,
              'teacher': {'id': 5, 'name': 'أ. منى عبد الله'},
            },
            'status': 'ongoing',
            'is_published': true,
            'students': c.$2,
            'completion_rate': 62,
          },
      ],
      'total': 3,
      'page': 1,
      'pages': 1,
    };

/// Support (AdmSupport 046-048): tickets, live sessions, the device policy.
Map<String, FakeHandler> p6SupportRoutes() {
  Map<String, dynamic> ticket(int id, String title, String who, String role, String category, String priority, String status, String at, {String? assignee}) => {
        'id': id,
        'user_id': 700 + id,
        'user_name': who,
        'user_role': role,
        'title': title,
        'description': 'اشتريت الدورة أمس ودفعت بالتحويل البنكي، وما زال الفيديو الأول مقفلًا حتى الآن.',
        'category': category,
        'priority': priority,
        'status': status,
        'created_at': p6Ago(days: 1, hours: 3),
        'updated_at': at,
        'replies_count': 2,
        'assignee': assignee == null ? null : {'id': 3, 'name': assignee},
      };
  final tickets = [
    ticket(4182, 'الفيديو لا يعمل بعد الدفع', 'ريم حسن', 'student', 'technical', 'high', 'open', p6Ago(minutes: 12), assignee: 'هالة سعيد'),
    ticket(4181, 'خُصم المبلغ مرتين', 'عبدالله حسن', 'parent', 'payment', 'urgent', 'in_progress', p6Ago(minutes: 40)),
    ticket(4179, 'تغيير موعد الحصة المباشرة', 'يوسف علي', 'student', 'course_content', 'medium', 'open', p6Ago(hours: 2)),
    ticket(4176, 'طلب إضافة مساعد للدورة', 'أ. ليلى منصور', 'teacher', 'general', 'low', 'in_progress', p6Ago(hours: 5)),
    ticket(4170, 'لا تصلني رسائل التذكير', 'سارة إبراهيم', 'student', 'technical', 'medium', 'open', p6Ago(days: 1)),
  ];
  Map<String, dynamic> session(int id, String who, String role, String detail, String device, String kind, String city, Map<String, int> used, {bool active = false, bool mine = false}) => {
        'id': id,
        'user': {'id': 800 + id, 'name': who, 'role': role, 'detail': detail},
        'device': {'name': device, 'kind': kind},
        'city': city,
        'ip': '41.38.x.x',
        'started_at': p6Ago(hours: 3 + id),
        'last_used_at': p6Ago(days: used['d'] ?? 0, hours: used['h'] ?? 0, minutes: used['m'] ?? 0),
        'active': active,
        'current': mine,
      };
  return {
    'GET /api/v1/complaints': (_) => {'items': tickets, 'complaints': tickets, 'data': tickets, 'total': 18, 'page': 1, 'pages': 2, 'per_page': 20},
    'GET /api/v1/complaints/stats': (_) =>
        {'total': 214, 'open': 12, 'in_progress': 6, 'resolved': 188, 'closed': 8, 'unread_admin': 4, 'open_urgent': 3, 'resolved_month': 64, 'first_reply_minutes': 95},
    'GET /api/v1/complaints/unread-count': (_) => {'count': 4},
    'GET /api/v1/complaints/*': (_) => {
          ...tickets.first,
          'suggested_solution': 'فتح الدورة يدويًا حتى يكتمل التحويل.',
          'assignees': [
            {'id': 3, 'name': 'هالة سعيد'},
            {'id': 4, 'name': 'كريم ناصر'},
          ],
          'events': [
            {'title': 'فُتحت التذكرة', 'at': p6Ago(days: 1, hours: 3)},
            {'title': 'أُسندت إلى هالة سعيد', 'at': p6Ago(days: 1, hours: 2)},
            {'title': 'أول رد', 'at': p6Ago(days: 1, hours: 1)},
          ],
          'replies': [
            {'id': 1, 'complaint_id': 4182, 'sender_id': 3, 'sender_name': 'هالة سعيد', 'message': 'أهلًا ريم، نراجع التحويل الآن ونفتح الدورة خلال ساعة.', 'is_admin': true, 'created_at': p6Ago(days: 1, hours: 1)},
            {'id': 2, 'complaint_id': 4182, 'sender_id': 4882, 'sender_name': 'ريم حسن', 'message': 'شكرًا لكم، أنتظر.', 'is_admin': false, 'created_at': p6Ago(minutes: 12)},
          ],
        },
    'GET /api/v1/admin/sessions': (_) => {
          'items': [
            session(1, 'ريم حسن', 'student', 'الصف الثالث الثانوي', 'iPhone 14', 'phone', 'القاهرة', {'m': 1}, active: true),
            session(2, 'أ. ليلى منصور', 'teacher', 'الرياضيات', 'Chrome على Windows', 'web', 'الجيزة', {'m': 2}, active: true),
            session(3, 'يوسف علي', 'student', 'الصف الأول الثانوي', 'Galaxy Tab S9', 'tablet', 'الإسكندرية', {'m': 38}),
            session(4, 'هالة سعيد', 'admin', 'مسؤولة الدعم', 'Safari على MacBook', 'desktop', 'القاهرة', {'m': 1}, active: true, mine: true),
            session(5, 'سارة إبراهيم', 'student', 'الصف الثاني الثانوي', 'Redmi Note 12', 'phone', 'طنطا', {'h': 4}),
          ],
          'total': 342,
          'page': 1,
          'pages': 18,
          'totals': {'active': 342, 'students': 296, 'teachers': 38, 'alerts': 2},
        },
    'GET /api/v1/admin/sessions/alerts': (_) => {
          'items': [
            {'id': 1, 'title': 'دخول من مدينتين خلال ساعة', 'line': 'القاهرة ثم أسوان', 'user': {'id': 805, 'name': 'سارة إبراهيم'}, 'at': p6Ago(minutes: 50)},
            {'id': 2, 'title': 'خمس محاولات دخول فاشلة', 'line': 'جهاز غير معروف', 'user': {'id': 803, 'name': 'يوسف علي'}, 'at': p6Ago(hours: 3)},
          ],
        },
    'GET /api/v1/admin/settings': (_) => {
          'settings': {'max_devices': 2, 'device_switch_days': 30, 'max_monthly_view': 5},
        },
  };
}

/// The store review (AdmContent 043).
Map<String, FakeHandler> p6StoreRoutes() {
  Map<String, dynamic> item(int id, String title, String owner, String kind, String file, {bool preview = true, String status = 'pending'}) => {
        'id': id,
        'kind': kind,
        'title_ar': title,
        'description_ar': 'ملخص مركّز للصف الثالث الثانوي في ٤٢ صفحة، مع ١٢٠ مسألة محلولة خطوة بخطوة.',
        'status': status,
        'base_price': 180,
        'currency': 'EGP',
        'points_price': 450,
        'pages': 42,
        'file_name': file,
        'file_size': 8400000,
        'has_file': true,
        'has_preview': preview,
        'sales_count': 0,
        'updated_at': p6Ago(days: 2),
        'submitted_at': p6Ago(days: 2),
        'owner': {'id': 60 + id, 'name': owner},
        'category_name': 'الرياضيات',
        'audience': 'الثالث الثانوي، علمي',
        'file_url': 'https://alfheemacademy.com/private/x.pdf',
        'file_checked': true,
        'preview_pages': [if (preview) for (var i = 1; i <= 6; i++) 'https://alfheemacademy.com/p$i.png'],
      };
  return {
    'GET /api/v1/admin/store/items': (o) => o.queryParameters['status'] == 'pending'
        ? {
            'items': [
              item(2, 'ملخص التفاضل والتكامل', 'أ. ماجد فؤاد', 'summary', 'calculus-summary.pdf'),
              item(5, 'بنك أسئلة القدرات', 'أ. سامي عادل', 'ebook', 'qudrat.epub', preview: false),
            ],
            'total': 2,
            'totals': {'pending': 2, 'published': 186, 'review_days': 3.2, 'rejected_month': 9},
          }
        : {
            'items': [item(9, 'مذكرة النحو', 'أ. هدى كمال', 'notes', 'nahw.pdf', status: 'published')],
            'total': 186,
          },
  };
}

/// The data center and the exports (AdmData 049, 052) with the sets' counts and neutral figures.
Map<String, FakeHandler> p6DataRoutes() {
  Map<String, dynamic> people(String key, String role, int total) => {
        'key': key,
        'total': total,
        'page': 1,
        'size': 30,
        'pages': 9,
        'columns': [
          for (final (k, ar) in const [('id', '#'), ('name', 'الاسم'), ('email', 'البريد'), ('phone', 'الهاتف'), ('status', 'الحالة'), ('created_at', 'الانضمام')]) {'key': k, 'ar': ar, 'en': k},
        ],
        'items': [
          for (final (i, n) in const ['ريم حسن', 'يوسف علي', 'سارة إبراهيم', 'عمر خالد', 'ليلى سامي', 'كريم ناصر'].indexed)
            {
              'id': 4100 + i,
              'name': n,
              'email': 'user${i + 1}@mail.com',
              'phone': '+20100441223$i',
              'role': role,
              'status': i == 3 ? 'disabled' : 'active',
              'created_at': '2026-09-${(2 + i * 3).toString().padLeft(2, '0')}T09:00:00',
            },
        ],
        'summary': {
          'field': 'status',
          'by': {'active': 21902, 'disabled': 2512, 'pending': 396},
          'delta_pct': 12,
          'per_day': [
            for (var i = 0; i < 30; i++) {'date': p6Ago(days: 29 - i).substring(0, 10), 'count': 20 + (i * 37) % 61},
          ],
        },
      };
  return {
    ...a2xfDataRoutes(),
    'GET /api/v1/datacenter/datasets': (_) => {
          'items': [
            {'key': 'users', 'title_ar': 'الطلاب', 'title_en': 'Students', 'count': 24810},
            {'key': 'parents', 'title_ar': 'أولياء الأمور', 'title_en': 'Parents', 'can_import': true, 'count': 6204},
            {'key': 'app_complaints', 'title_ar': 'الشكاوى', 'title_en': 'Complaints', 'count': 882},
            {'key': 'requests', 'title_ar': 'الطلبات', 'title_en': 'Requests', 'count': 1240},
            {'key': 'ads', 'title_ar': 'الإعلانات', 'title_en': 'Ads', 'count': 18},
          ],
        },
    'GET /api/v1/datacenter/users': (_) => people('users', 'student', 24810),
    'GET /api/v1/datacenter/parents': (_) => people('parents', 'parent', 6204),
    'GET /api/v1/exports/schedules': (_) => {
          'items': [
            {'id': 1, 'name': 'الطلاب الجدد هذا الأسبوع', 'dataset': 'users', 'format': 'xlsx', 'cadence': 'weekly', 'hour': 8, 'minute': 0, 'weekday': 6, 'timezone': 'Africa/Cairo', 'delivery': 'email', 'recipients': ['a@mail.com'], 'status': 'active', 'next_run_at': '2026-12-13T06:00:00Z'},
            {'id': 2, 'name': 'الشكاوى المفتوحة', 'dataset': 'complaints', 'format': 'pdf', 'cadence': 'daily', 'hour': 21, 'minute': 0, 'timezone': 'Africa/Cairo', 'delivery': 'list', 'status': 'active', 'next_run_at': '2026-12-07T19:00:00Z'},
            {'id': 3, 'name': 'تقرير الدورات الشهري', 'dataset': 'courses', 'format': 'docx', 'cadence': 'monthly', 'hour': 8, 'minute': 0, 'monthday': 1, 'timezone': 'Africa/Cairo', 'delivery': 'email', 'status': 'paused', 'pause_reason': 'owner'},
          ],
        },
    'GET /api/v1/exports/links': (_) => {
          'items': [
            {'id': 1, 'file_name': 'طلاب الرياضيات، نوفمبر.xlsx', 'audience': 'me', 'download_count': 3, 'expires_at': DateTime.now().toUtc().add(const Duration(days: 5)).toIso8601String()},
            {'id': 2, 'file_name': 'تقرير أولياء الأمور.pdf', 'audience': 'me', 'download_count': 1, 'expires_at': DateTime.now().toUtc().add(const Duration(days: 1)).toIso8601String()},
            {'id': 3, 'file_name': 'المعلمون الجدد.docx', 'audience': 'me', 'download_count': 8, 'expires_at': p6Ago(days: 2)},
          ],
        },
    'GET /api/v1/exports/log': (_) => {
          'total': 5,
          'page': 1,
          'size': 50,
          'pages': 1,
          'items': [
            for (final (i, (who, key, fmt, rows, ch)) in const [
              ('هالة سعيد', 'admin.users', 'xlsx', 4210, 'interactive'),
              ('كريم ناصر', 'admin.parents', 'pdf', 212, 'interactive'),
              (null, 'attendance.weekly', 'xlsx', 1840, 'schedule'),
              ('هالة سعيد', 'admin.courses', 'docx', 38, 'link'),
              ('نورة سالم', 'admin.complaints', 'pdf', 46, 'interactive'),
            ].indexed)
              {'id': 900 - i, 'user': who == null ? null : {'id': 10 + i, 'name': who}, 'channel': ch, 'page_key': key, 'format': fmt, 'rows': rows, 'columns': ['name'], 'created_at': p6Ago(hours: 1 + i * 9)},
          ],
        },
  };
}

/// The message page (030): the two whole-role totals, four messages sent, the optional `totals`.
Map<String, FakeHandler> p6MessageRoutes() => {
      'GET /api/v1/admin/users': (o) => {'total': o.queryParameters['role'] == 'teacher' ? 318 : 24810, 'items': const []},
      'GET /api/v1/admin/messages': (_) => {
            'total': 14,
            'totals': {'month': 14, 'read_pct': 84, 'scheduled': 2},
            'items': [
              {'id': 9, 'title': 'موعد اختبار الفصل الأول', 'audience': 'course', 'display_type': 'dialog_action', 'recipients': 312, 'status': 'done', 'created_at': '2026-12-06T09:00:00'},
              {'id': 8, 'title': 'صيانة المنصة ليلة الجمعة', 'audience': 'all_students', 'display_type': 'notification', 'recipients': 24810, 'status': 'done', 'created_at': '2026-12-03T09:00:00'},
              {'id': 7, 'title': 'تحديث ملف المعلم', 'audience': 'all_teachers', 'display_type': 'email', 'recipients': 318, 'status': 'done', 'created_at': '2026-11-28T09:00:00'},
              {'id': 6, 'title': 'تذكير بالاشتراك', 'audience': 'student', 'display_type': 'dialog', 'recipients': 1, 'status': 'done', 'created_at': '2026-11-24T09:00:00'},
            ],
          },
    };

/// The notices (031) with the optional `audience_total`.
Map<String, FakeHandler> p6NoticeRoutes() => {
      'GET /api/v1/admin/requirements': (_) => {
            'items': [
              {'id': 4, 'kind': 'ack', 'title': 'شروط الاستخدام ٢٠٢٦', 'body': 'حدّثنا شروط الاستخدام لنوضح سياسة الاسترداد للدورات المسجّلة. اقرأها ووافق عليها لتكمل.', 'link_url': 'https://alfheemacademy.com/terms', 'roles': [], 'version': 3, 'is_active': true, 'acks': 21402, 'audience_total': 24810},
              {'id': 3, 'kind': 'ack', 'title': 'سياسة الخصوصية', 'body': 'نص السياسة', 'roles': ['student', 'parent'], 'version': 2, 'is_active': true, 'acks': 29110, 'audience_total': 31014},
              {'id': 2, 'kind': 'ack', 'title': 'ميثاق المعلم', 'body': 'نص الميثاق', 'roles': ['teacher'], 'version': 1, 'is_active': true, 'acks': 318, 'audience_total': 318},
              {'id': 1, 'kind': 'info', 'title': 'تحديث مواعيد الاختبارات', 'body': 'المواعيد الجديدة', 'roles': ['student'], 'version': 1, 'is_active': false, 'acks': 15120, 'audience_total': 24810},
            ],
          },
    };
