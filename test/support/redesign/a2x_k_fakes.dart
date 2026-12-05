// Group A2x split k (the remaining admin / super admin pages: parent links, notices, transfers, certificates,
// publish queue, admins' sheets, View as, store orders, payouts, payments, feedback settings, content): demo
// payloads near the reference's numbers (generic names, Alfaheem e-mails) on top of FakeApi, for the goldens.
library;

import '../fake_api.dart';
import 'a1_fakes.dart' show a1Routes;

Map<String, dynamic> _linkRow(int id, String parent, String student, String status, String at, {int docs = 2}) => {
      'id': id,
      'parent_name': parent,
      'student_id': 100 + id,
      'student_name': student,
      'status': status,
      'mode': 'advanced',
      'documents_count': docs,
      'created_at': at,
    };

/// GET /api/v1/admin/parent-link/requests/{id}: a pending request with its answers and two documents.
Map<String, dynamic> a2kLinkDetail(int id) => {
      ..._linkRow(id, 'عبدالله الحربي', 'ريم الحربي', 'pending', '2026-12-04T05:20:00Z'),
      'parent': {'id': 501, 'name': 'عبدالله الحربي', 'email': 'a.harbi@mail.com', 'phone': '+201004412237'},
      'student': {'id': 105, 'name': 'ريم الحربي', 'email': 'reem.h@mail.com', 'phone': ''},
      'answers': [
        {'key': 'relation', 'label_ar': 'صلة القرابة', 'label_en': 'Relation', 'value': 'أب'},
        {'key': 'id_no', 'label_ar': 'رقم الهوية', 'label_en': 'ID number', 'value': '21••••••044'},
        {'key': 'school', 'label_ar': 'المدرسة', 'label_en': 'School', 'value': 'مدرسة النور الثانوية'},
        {'key': 'family', 'label_ar': 'رقم السجل العائلي', 'label_en': 'Family record', 'value': '•••7721'},
      ],
      'documents': [
        {'id': 1, 'doc_key': 'family', 'label_ar': 'سجل الأسرة', 'label_en': 'Family record', 'file_name': 'family.pdf', 'file_type': 'pdf', 'file_size': 412000},
        {'id': 2, 'doc_key': 'id', 'label_ar': 'صورة الهوية', 'label_en': 'ID photo', 'file_name': 'id.jpg', 'file_type': 'image', 'file_size': 238000},
      ],
      'verification_result': null,
      'reviewed_by': null,
      'reviewer_name': null,
    };

/// The parent link requests on top of the A1 routes: three waiting, one approved, one rejected.
Map<String, FakeHandler> a2kLinkRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/parent-link/requests': (o) => switch (o.queryParameters['status']) {
            'approved' => {'items': const [], 'total': 128, 'page': 1, 'pages': 128, 'pending_count': 3},
            'rejected' => {'items': const [], 'total': 9, 'page': 1, 'pages': 9, 'pending_count': 3},
            _ => {
            'items': [
              _linkRow(5, 'عبدالله الحربي', 'ريم الحربي', 'pending', '2026-12-04T05:20:00Z'),
              _linkRow(4, 'منصور القرني', 'رياض القرني', 'pending', '2026-12-04T03:00:00Z'),
              _linkRow(3, 'نورة الدوسري', 'يزن الدوسري', 'pending', '2026-12-03T09:00:00Z'),
              _linkRow(2, 'فهد الغامدي', 'لين الغامدي', 'approved', '2026-12-02T09:00:00Z'),
              _linkRow(1, 'حصة الشهري', 'عمر الشهري', 'rejected', '2026-12-01T09:00:00Z'),
            ],
            'total': 5,
            'page': 1,
            'pages': 1,
            'pending_count': 3,
          },
          },
      'GET /api/v1/admin/parent-link/requests/5': (_) => a2kLinkDetail(5),
      'GET /api/v1/admin/parent-link/requests/4': (_) => a2kLinkDetail(4),
    };

/// GET /api/v1/admin/requirements: three active (terms, privacy, teacher charter) and one off.
Map<String, FakeHandler> a2kRequirementRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/requirements': (_) => {
            'items': [
              {'id': 4, 'kind': 'ack', 'title': 'شروط الاستخدام ٢٠٢٦', 'body': 'حدّثنا شروط الاستخدام عشان نوضح سياسة الاسترداد للدورات المسجّلة. اقرأها ووافق عليها عشان تكمل.', 'link_url': 'https://alfheemacademy.com/terms', 'roles': [], 'version': 3, 'is_active': true, 'acks': 21402},
              {'id': 3, 'kind': 'ack', 'title': 'سياسة الخصوصية', 'body': 'نص السياسة', 'link_url': null, 'roles': ['student', 'parent'], 'version': 2, 'is_active': true, 'acks': 29110},
              {'id': 2, 'kind': 'ack', 'title': 'ميثاق المعلم', 'body': 'نص الميثاق', 'link_url': null, 'roles': ['teacher'], 'version': 1, 'is_active': true, 'acks': 318},
              {'id': 1, 'kind': 'info', 'title': 'تحديث مواعيد الاختبارات', 'body': 'المواعيد الجديدة', 'link_url': null, 'roles': ['student'], 'version': 1, 'is_active': false, 'acks': 15120},
            ],
          },
    };

/// One transfer waiting, with the fee breakdown the server quotes.
Map<String, dynamic> a2kTransfer(int i, String student, double amount, {String ref = 'FT2611847'}) => {
      'payment_id': 48210 + i,
      'course_id': 41,
      'student_id': 101 + i,
      'course_name': 'الكيمياء العضوية',
      'student_name': student,
      'student_phone': '+201001234567',
      'method': 'bank_transfer',
      'amount': amount,
      'currency': 'EGP',
      'sender_name': 'عبدالله الحربي (الأب)',
      'sender_phone': '+201004412237',
      'transfer_reference': ref,
      'proof_image_url': '',
      'submitted_at': '2026-12-04T05:40:00Z',
      'status': 'pending',
      'plan': 'six_months',
      'course_price': 390,
      'fees': {
        'course_price': 390,
        'platform_fee': 39,
        'vat_on_platform': 5.85,
        'gateway_fee': 15.15,
        'total': amount,
        'gateway_label': 'Bank transfer',
        'amount_minor': (amount * 100).round(),
        'plan': 'six_months',
      },
    };

/// Five transfers waiting (the admins' review).
Map<String, FakeHandler> a2kTransferRoutes() => {
      ...a1Routes(),
      'GET /api/v1/payments/transfers/pending': (_) => {
            'total': 5,
            'items': [
              a2kTransfer(0, 'ريم الحربي', 450),
              a2kTransfer(1, 'فيصل العنزي', 450, ref: 'FT2611852'),
              a2kTransfer(2, 'سلمى الزهراني', 450, ref: 'FT2611860'),
              a2kTransfer(3, 'مها الزهراني', 390, ref: 'FT2611871'),
              a2kTransfer(4, 'عمر الدوسري', 410, ref: 'FT2611880'),
            ],
          },
    };

Map<String, dynamic> _storeItem(int id, String title, String kind, double price, {int pages = 36, bool preview = true, int? points}) => {
      'id': id,
      'kind': kind,
      'title_ar': title,
      'title_en': title,
      'description_ar': '',
      'description_en': '',
      'status': 'pending',
      'base_price': price,
      'price': {'net': price, 'vat': 0, 'gross': price, 'currency': 'EGP', 'vat_percent': 0, 'includes_vat': false},
      'points_price': points,
      'currency': 'EGP',
      'pages': pages,
      'file_name': 'file.pdf',
      'file_size': 4200000,
      'has_file': true,
      'has_preview': preview,
      'sales_count': 0,
      'owner_id': 7,
      'updated_at': '2026-12-02T10:00:00Z',
    };

Map<String, dynamic> _order(int id, String buyer, List<String> items, double total, String method, String status,
        {int? points, bool refund = false, double vat = 0}) =>
    {
      'id': id,
      'status': status,
      'method': method,
      'currency': 'EGP',
      'subtotal': total - vat,
      'vat_percent': vat > 0 ? 14 : 0,
      'vat_amount': vat,
      'total': total,
      'points_spent': points,
      'created_at': '2026-12-03T10:00:00Z',
      'user': {'id': id, 'name': buyer, 'username': null},
      'items': [for (final t in items) {'title': t}],
      'needs_refund': refund,
    };

/// The store: five orders (two need a refund), three teacher items waiting.
Map<String, FakeHandler> a2kStoreRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/store/orders': (_) => {
            'items': [
              _order(20841, 'ريم الحربي', ['ملخص الدوال، ٤٢ صفحة'], 49, 'card', 'paid', refund: true, vat: 6.02),
              _order(20839, 'فيصل العنزي', ['بنك أسئلة القدرات ١'], 79, 'card', 'paid', vat: 9.7),
              _order(20830, 'سلمى الزهراني', ['خرائط ذهنية للكيمياء'], 0, 'points', 'paid', points: 400),
              _order(20822, 'مها الزهراني', ['Grammar in Use، ملخص'], 39, 'card', 'paid', vat: 4.79),
              _order(20817, 'عمر الدوسري', ['ملخص الدوال، ٤٢ صفحة'], 49, 'card', 'paid', refund: true, vat: 6.02),
            ],
            'total': 1240,
            'has_more': true,
          },
      'GET /api/v1/admin/store/items': (_) => {
            'items': [
              _storeItem(31, 'ملخص قوانين نيوتن', 'summary', 39, points: 300),
              _storeItem(32, 'بنك أسئلة التحصيلي', 'other', 89, pages: 120, preview: false),
              _storeItem(33, 'قصص قصيرة بالإنجليزي', 'ebook', 35, pages: 54),
            ],
            'total': 3,
            'has_more': false,
          },
      'GET /api/v1/store/manage/items': (_) => {'items': const [], 'total': 0, 'has_more': false},
    };

Map<String, dynamic> _payTeacher(int id, String name, bool? override, List<String> methods, int accounts) => {
      'id': id,
      'name': name,
      'gmail': 'teacher$id@example.com',
      'override_enabled': override,
      'override_methods': null,
      'effective_allowed': override ?? true,
      'effective_methods': methods,
      'accounts_count': accounts,
    };

/// The payouts' teachers and settings tabs (SupFinance 015-016), on top of split a's requests.
Map<String, FakeHandler> a2kPayoutRoutes() => {
      'GET /api/v1/admin/payouts/teachers': (o) {
        final only = o.queryParameters['only'];
        final all = [
          _payTeacher(1, 'نورا القحطاني', null, ['moyasar', 'bank_account'], 2),
          _payTeacher(2, 'ماجد الشهري', true, ['bank_account'], 1),
          _payTeacher(3, 'ريم المالكي', false, [], 0),
          _payTeacher(4, 'خالد المطيري', null, ['instapay', 'bank_account'], 3),
          _payTeacher(5, 'سارة الغامدي', true, ['paymob'], 1),
        ];
        final rows = all.where((r) => only == null || (only == 'allowed' ? r['effective_allowed'] == true : r['effective_allowed'] == false)).toList();
        return {'items': rows, 'total': rows.length, 'page': 1, 'pages': 1};
      },
      'GET /api/v1/admin/payouts/settings': (_) => {
            'payouts_enabled_for_all': true,
            'payout_auto_enabled': true,
            'payout_min_amount': 200,
            'default_min_amount': 100,
            'payout_allowed_methods': ['bank_account', 'instapay', 'moyasar'],
            'methods': [
              {'id': 'moyasar', 'label_ar': 'تحويل تلقائي عبر Moyasar', 'label_en': 'Automatic via Moyasar', 'automatic': true, 'configured': true, 'currency': 'EGP'},
              {'id': 'paymob', 'label_ar': 'تحويل تلقائي عبر Paymob', 'label_en': 'Automatic via Paymob', 'automatic': true, 'configured': false, 'currency': 'EGP'},
              {'id': 'bank_account', 'label_ar': 'تحويل بنكي يدوي', 'label_en': 'Manual bank transfer', 'automatic': false, 'configured': true},
              {'id': 'instapay', 'label_ar': 'InstaPay', 'label_en': 'InstaPay', 'automatic': false, 'configured': true},
            ],
          },
    };
