// Group A2 split d (super admin · SupPlatform: settings, modules, sign-in, levels): demo payloads near the
// reference's numbers (EGP, generic names) on top of FakeApi, for the goldens and the layout test.
library;

import 'package:flutter_education_app/core/api_client.dart';
import 'package:flutter_education_app/core/app_time.dart';

import '../fake_api.dart';

/// GET /api/v1/admin/platform-settings: teachers pay 200 EGP then wait for approval, parents and students are free.
Map<String, dynamic> a2dPlatformSettings() => {
      'can_edit': true,
      'orgs_enabled': true,
      'sharing_enabled': true,
      'org_creation_fee': {
        'amount': 500,
        'currency': 'EGP',
        'methods': ['paymob_card', 'bank_transfer'],
      },
      'account_fee': {
        'teacher': {'mode': 'paid_approval', 'required': true, 'amount': 200, 'currency': 'EGP'},
        'parent': {'mode': 'free', 'required': false, 'amount': 0, 'currency': 'EGP'},
        'student': {'mode': 'free', 'required': false, 'amount': 0, 'currency': 'EGP'},
        'methods': ['paymob_card', 'bank_transfer'],
      },
      'timezone': 'Asia/Riyadh',
      'time_format': '12h',
      'maps_enabled': true,
      'maps_web_key': '',
      'map_center': '',
      'currencies': ['EGP', 'SAR', 'USD'],
      'awaiting_fee_review': 1,
      'awaiting_account_fee_review': 4,
      'available_methods': [
        {'id': 'paymob_card', 'label_ar': 'البطاقات', 'label_en': 'Cards', 'kind': 'card', 'ready': true, 'currency': null},
        {'id': 'bank_transfer', 'label_ar': 'تحويل بنكي', 'label_en': 'Bank transfer', 'kind': 'transfer', 'ready': true, 'currency': null},
        {'id': 'wallet', 'label_ar': 'محفظة إلكترونية', 'label_en': 'Mobile wallet', 'kind': 'transfer', 'ready': false, 'reason': 'disabled'},
      ],
    };

Map<String, dynamic> a2dDeviceSettings() => {
      'max_devices': 2,
      'device_switch_days': 30,
      'max_monthly_view': 500,
      'allow_resubscribe': true,
      'subscription_end_reminder': true,
    };

Map<String, dynamic> a2dParentLinkSettings() => {
      'mode': 'easy',
      'code_ttl_minutes': 30,
      'advanced': {
        'fields': [
          {'key': 'national_id', 'label_ar': 'رقم الهوية', 'label_en': 'ID number', 'type': 'text', 'required': true},
        ],
        'documents': [
          {'key': 'family_card', 'label_ar': 'كرت العائلة', 'label_en': 'Family card', 'required': true},
        ],
      },
      'external': {
        'provider_name': 'خدمة التحقق',
        'url': 'https://verify.example.test/link',
        'method': 'POST',
        'auth_type': 'header',
        'auth_header': 'X-API-Key',
        'timeout_seconds': 10,
        'body_template': {'student': '{{student_id}}'},
        'success_path': 'verified',
        'success_value': 'true',
        'fields': [],
        'secret_set': true,
      },
    };

Map<String, dynamic> a2dStudySettings() => {
      'signup_step': true,
      'home_prompt': true,
      'required': ['track', 'governorate'],
    };

/// Every route the four pages read.
Map<String, FakeHandler> a2dRoutes() => {
      'GET /api/v1/admin/platform-settings': (_) => a2dPlatformSettings(),
      'PUT /api/v1/admin/platform-settings': (o) => {...a2dPlatformSettings(), ...(o.data as Map).cast<String, dynamic>()},
      'GET /api/v1/admin/settings': (_) => a2dDeviceSettings(),
      'PUT /api/v1/admin/settings': (o) => {...a2dDeviceSettings(), ...(o.data as Map).cast<String, dynamic>()},
      'GET /api/v1/admin/parent-link/settings': (_) => a2dParentLinkSettings(),
      'GET /api/v1/admin/study-profile/settings': (_) => a2dStudySettings(),
      'GET /api/v1/governance/audit-log': (_) => {'items': <Object>[], 'next_cursor': null},
    };

/// Plugs [routes] into the app's Dio for one test.
FakeApi a2dInstall([Map<String, FakeHandler>? routes]) {
  AppTime.configurePlatform(zone: 'Asia/Riyadh', timeFormat: '12h');
  final fake = FakeApi(routes ?? a2dRoutes(), latency: const Duration(milliseconds: 10))..install();
  ApiClient.instance; // the client exists before the page asks
  return fake;
}

// ── modules (SupPlatform screen=modules) ─────────────────────────────────────

Map<String, dynamic> _feat(String key, String ar, String en, String tab, {List<String> off = const [], bool org = false}) => {
      'key': key,
      'title_ar': ar,
      'title_en': en,
      'tab': tab,
      'platforms': off,
      'hidden': off.isNotEmpty,
      'hidden_everywhere': off.length >= 3,
      'org_manageable': org,
      'builtin': true,
    };

/// GET /api/v1/admin/features/catalog: a dozen features, three hidden (one on iOS only), every emergency key running.
Map<String, dynamic> a2dFeatureCatalog() => {
      'is_super_admin': true,
      'platforms': ['android', 'ios', 'web'],
      'tabs': [
        {'id': 'student', 'title_ar': 'الطالب', 'title_en': 'Student'},
        {'id': 'teacher', 'title_ar': 'المعلم', 'title_en': 'Teacher'},
        {'id': 'platform', 'title_ar': 'المنصة', 'title_en': 'Platform'},
      ],
      'items': [
        _feat('register', 'التسجيل الجديد', 'New sign-ups', 'platform'),
        _feat('payments', 'الدفع', 'Payments', 'platform'),
        _feat('live_sessions', 'الحصص المباشرة', 'Live sessions', 'teacher', org: true),
        _feat('chat', 'الرسائل', 'Messages', 'platform', org: true),
        _feat('student_tab_store', 'المتجر', 'Store', 'student', org: true),
        _feat('student_tab_games', 'الألعاب', 'Games', 'student', org: true),
        _feat('student_tab_quran', 'القرآن', 'Quran', 'student', off: ['ios']),
        _feat('profile.logout', 'تسجيل الخروج', 'Sign out', 'student'),
        _feat('teacher_tab_analysis', 'التحليلات', 'Analytics', 'teacher', off: ['android', 'ios', 'web']),
        _feat('help.info', 'زر المساعدة', 'Help button', 'platform'),
        _feat('models.admin', 'نماذج الذكاء', 'AI models', 'platform', off: ['android', 'ios', 'web']),
      ],
    };

Map<String, dynamic> a2dAiControls() => {
      'items': [
        {'key': 'rag.assistant', 'title_ar': 'المساعد الذكي', 'title_en': 'The assistant', 'off_ar': 'يختفي الزر العائم', 'off_en': 'The floating button goes', 'on': true},
        {'key': 'exam.ai_grading', 'title_ar': 'التصحيح بالذكاء', 'title_en': 'AI grading', 'off_ar': 'التصحيح يدوي', 'off_en': 'Grading by hand', 'on': true, 'partial': true},
        {'key': 'exam.generate', 'title_ar': 'توليد الأسئلة', 'title_en': 'Question generation', 'on': false},
        {'key': 'bg.remove', 'title_ar': 'إزالة الخلفية', 'title_en': 'Background removal', 'on': true, 'enforced': 'app'},
      ],
    };

Map<String, dynamic> a2dModulePayload(String module, String scope, {String key = ''}) {
  final defaults = switch (module) {
    'store' => {'download_daily_limit': 10, 'points_enabled': true, 'teacher_items': true, 'review_required': true},
    'games' => {'points_rewards': true, 'points_daily_cap': 20},
    'self_learning' => {
        'enabled': false, 'subject_quran': true, 'subject_tajweed': true, 'subject_fiqh': false, 'subject_nahw': true,
        'interval_minutes': 240, 'daily_limit': 3, 'active_from_min': 480, 'active_to_min': 1260, 'quiet_from_min': 1320,
        'quiet_to_min': 420, 'student_can_toggle': true, 'notify': true,
      },
    _ => {'teacher_verification_required': true, 'content_review_required': false, 'gender_matching': 'same', 'self_log': true},
  };
  return {
    'module': module,
    'scope': scope,
    'scope_key': key,
    'values': switch (module) {
      'store' => {'teacher_items': true, 'download_daily_limit': 10},
      'quran' => {'teacher_verification_required': true, 'gender_matching': 'same'},
      _ => <String, dynamic>{},
    },
    'effective': defaults,
    'defaults': defaults,
    'fields': [
      for (final e in defaults.entries)
        {
          'key': e.key,
          'type': e.value is bool ? 'bool' : (e.value is int ? 'int' : 'str'),
          'default': e.value,
          if (e.key == 'gender_matching') 'choices': ['off', 'same', 'prefer'],
        },
    ],
    'rows': [
      {'scope': 'country', 'scope_key': 'EG', 'values': {'points_enabled': true}},
    ],
  };
}

Map<String, FakeHandler> a2dModuleRoutes() => {
      'GET /api/v1/admin/features/catalog': (_) => a2dFeatureCatalog(),
      'GET /api/v1/admin/ai-controls': (_) => a2dAiControls(),
      for (final m in ['store', 'games', 'quran', 'self_learning'])
        'GET /api/v1/admin/module-settings/$m': (_) => a2dModulePayload(m, 'platform'),
    };

// ── sign-in (SupPlatform screen=auth) ────────────────────────────────────────

/// GET /api/v1/admin/settings with the sign-in keys: e-mail and WhatsApp on, SMS not set up on the server.
Map<String, dynamic> a2dAuthSettings() => {
      ...a2dDeviceSettings(),
      'verification_methods': ['email', 'whatsapp'],
      'login_identifiers': ['email', 'phone'],
      'verification_require_all': false,
      'default_verification_way': 'auto',
      'whatsapp_delivery': 'auto',
      'username_login': true,
      'test_send': true,
      'otp_stats': {'success_pct': 98.2, 'days': 7},
      'admin_security': {'mfa_required': true, 'auto_logout': true, 'auto_logout_hours': 12},
      'notifications': [
        {'key': 'push', 'ok': true, 'title_ar': 'إشعارات التطبيق', 'title_en': 'App notifications', 'detail_ar': 'أندرويد وآيفون والويب', 'detail_en': 'Android, iPhone and web'},
        {'key': 'email', 'ok': true, 'title_ar': 'البريد للإشعارات', 'title_en': 'E-mail notifications', 'detail_ar': 'اسم المرسل: المنصة', 'detail_en': 'Sender: the platform'},
        {'key': 'whatsapp', 'ok': true, 'title_ar': 'واتساب للتذكيرات', 'title_en': 'WhatsApp reminders', 'detail_ar': 'تذكير الحصص قبل ساعة', 'detail_en': 'Session reminders an hour before'},
      ],
      'availability': {
        'email': {'ok': true},
        'telegram': {'ok': true},
        'whatsapp_link': {'ok': true},
        'whatsapp_code': {'ok': true},
        'sms': {'ok': false, 'missing': ['SMS_PROVIDER', 'SMS_API_KEY']},
      },
    };

Map<String, FakeHandler> a2dAuthRoutes() => {
      'GET /api/v1/admin/settings': (_) => a2dAuthSettings(),
    };

// ── education levels (SupPlatform screen=levels) ─────────────────────────────

Map<String, dynamic> _eg() => {
      'code': 'EG',
      'name_ar': 'مصر',
      'name_en': 'Egypt',
      'currency': 'EGP',
      'vat_percent': 14,
      'prices_include_vat': true,
      'geo_labels': {
        '1': {'ar': 'محافظة', 'en': 'Governorate'},
        '2': {'ar': 'مركز', 'en': 'District'},
      },
    };

Map<String, dynamic> _row(int id, String ar, String en, {List<int> subjects = const [], int? parent, bool active = true}) => {
      'id': id,
      'key': 'k$id',
      'name_ar': ar,
      'name_en': en,
      'active': active,
      'subject_ids': subjects,
      'parent_id': ?parent,
    };

/// GET /api/v1/admin/edu/catalog?country=EG: three stages, nine grades, six subjects, three governorates.
Map<String, dynamic> a2dEduCatalog() => {
      'country': _eg(),
      'stages': [
        {
          ..._row(1, 'المرحلة الابتدائية', 'Primary'),
          'grades': [
            for (var i = 1; i <= 3; i++) _row(10 + i, 'الصف ${const ['', 'الأول', 'الثاني', 'الثالث'][i]} الابتدائي', 'Grade $i', subjects: [100, 101, 102]),
          ],
        },
        {
          ..._row(2, 'المرحلة الإعدادية', 'Preparatory'),
          'grades': [
            for (var i = 1; i <= 3; i++) _row(20 + i, 'الصف ${const ['', 'الأول', 'الثاني', 'الثالث'][i]} الإعدادي', 'Prep $i', subjects: [100, 101, 102, 103]),
          ],
        },
        {
          ..._row(3, 'المرحلة الثانوية', 'Secondary'),
          'grades': [
            _row(31, 'الصف الأول الثانوي', 'Secondary 1', subjects: [100, 101, 103, 104]),
            _row(32, 'الصف الثاني الثانوي', 'Secondary 2', subjects: [100, 104, 105]),
            _row(33, 'الصف الثالث الثانوي', 'Secondary 3', active: false),
          ],
        },
      ],
      'subjects': [
        _row(100, 'الرياضيات', 'Mathematics'),
        _row(101, 'اللغة العربية', 'Arabic'),
        _row(102, 'العلوم', 'Science'),
        _row(103, 'اللغة الإنجليزية', 'English'),
        _row(104, 'الفيزياء', 'Physics'),
        _row(105, 'الكيمياء', 'Chemistry'),
      ],
      'areas': [
        _row(200, 'القاهرة', 'Cairo'),
        _row(201, 'مدينة نصر', 'Nasr City', parent: 200),
        _row(202, 'الجيزة', 'Giza'),
        _row(203, 'الإسكندرية', 'Alexandria'),
      ],
    };

Map<String, FakeHandler> a2dEduRoutes() => {
      'GET /api/v1/admin/edu/countries': (_) => [
            _eg(),
            {'code': 'SA', 'name_ar': 'السعودية', 'name_en': 'Saudi Arabia', 'active': false},
          ],
      'GET /api/v1/admin/edu/catalog': (_) => a2dEduCatalog(),
    };
