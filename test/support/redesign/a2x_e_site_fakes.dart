// Group A2x-e (super admin, the website pages): demo data near the reference's SupSite numbers, NextBrain-neutral, on
// top of FakeApi — the website's home page (rate limit, featured reviews), the theme presets, About us, the privacy
// policy and the terms of service.
library;

import '../fake_api.dart';

Map<String, dynamic> _review(int id, String name, String course, String text, {String kind = 'course'}) => {
      'id': id,
      'student_name': name,
      'display_name': name,
      'stars': 5,
      'text': text,
      'kind': kind,
      if (kind == 'course') 'course': course else 'teacher': course,
      'created_at': '2026-11-0${id % 9 + 1}T10:00:00',
      'featured': true,
    };

/// GET /api/v1/admin/landing.
Map<String, dynamic> a2eLanding({int reviews = 3}) => {
      'rate_limit': {'enabled': true, 'per_minute': 60},
      'limits': {'min': 10, 'max': 600},
      'traffic': {'visits_30d': 48210, 'signup_pct': 6.4},
      'content': {
        'hero': {
          'title_ar': 'تعلّم بذكاء، مع أفضل المعلمين',
          'title_en': 'Learn smart, with the best teachers',
          'line_ar': 'دورات مباشرة ومسجّلة لكل المراحل، واختبارات تقيس مستواك.',
          'line_en': 'Live and recorded courses for every stage, and exams that measure your level.',
          'button_ar': 'ابدأ الآن',
          'button_en': 'Start now',
          'target': 'signup',
        },
        'sections': [
          for (final k in ['hero', 'numbers', 'subjects', 'teachers', 'reviews', 'app', 'faq', 'footer']) {'key': k, 'visible': k != 'faq'},
        ],
      },
      'testimonials': [
        _review(1, 'ريم ح.', 'الفيزياء مع أ. ماجد', 'لأول مرة أفهم قوانين نيوتن دون حفظ. الحصص المسجّلة أنقذتني قبل الاختبار.'),
        _review(2, 'فيصل ع.', 'الرياضيات مع أ. نورة', 'الشرح مرتب والواجبات تُصحح بسرعة، وارتفعت درجتي من ٧٠ إلى ٩٤.'),
        _review(3, 'سلمى ز.', 'الكيمياء مع أ. هند', 'بنك الأسئلة والاختبارات التجريبية كانت في مستوى الاختبار الحقيقي.'),
      ].take(reviews).toList(),
    };

Map<String, dynamic> _preset(int id, String key, String ar, String en, bool builtin, List<String> c) => {
      'id': id,
      'key': key,
      'name_ar': ar,
      'name_en': en,
      'is_builtin': builtin,
      'colors': {
        'primary_dark_hex': c[0],
        'primary_hex': c[1],
        'primary_light_hex': c[2],
        'accent1_hex': c[3],
        'accent2_hex': c[3],
        'background_hex': '#F7F5F0',
        'text_dark': '#1E2A2E',
        'surface_card': '#FFFFFF',
      },
    };

/// GET /api/v1/admin/themes (NextBrain's own presets: petrol + orange first).
Map<String, dynamic> a2eThemes() => {
      'active_preset': 'kit_default',
      'items': [
        _preset(1, 'kit_default', 'نكست برين', 'NextBrain', true, ['#0B3F4A', '#12606F', '#2D8A99', '#F28C38']),
        _preset(2, 'editorial', 'تحريري دافئ', 'Warm editorial', true, ['#123D2E', '#1F6B4F', '#3E8E6E', '#E9B44C']),
        _preset(3, 'ramadan', 'رمضان', 'Ramadan', false, ['#1A2238', '#2E3A63', '#55628F', '#D9A441']),
        _preset(4, 'school', 'العودة للمدارس', 'Back to school', false, ['#3B2A6B', '#5B44A0', '#8A77C9', '#F2854A']),
      ],
    };

Map<String, dynamic> _row(int id, Map<String, dynamic> m, {bool active = true}) => {'id': id, 'is_active': active, ...m};

/// GET /api/v1/admin/content/about.
Map<String, dynamic> a2eAbout() => {
      'info': {
        'name_ar': 'نكست برين',
        'name_en': 'NextBrain',
        'tagline_ar': 'تعلّم بذكاء، مع أفضل المعلمين',
        'tagline_en': 'Learn smart, with the best teachers',
        'mission_ar': 'نجعل التعليم المتميز في متناول كل طالب، من أي مكان وفي أي وقت',
        'mission_en': 'Great teaching within reach of every student, anywhere, any time',
        'splash_footer_ar': 'من دبل واي',
        'splash_footer_en': 'by Double Y',
      },
      'stats': [
        _row(1, {'value_ar': '٢٠ ألف', 'value_en': '20K', 'label_ar': 'طالب', 'label_en': 'Students'}),
        _row(2, {'value_ar': '٦١٢', 'value_en': '612', 'label_ar': 'معلم', 'label_en': 'Teachers'}),
      ],
      'team': [
        _row(1, {'name_ar': 'م. سامي الحسيني', 'name_en': 'Eng. Sami', 'role_ar': 'المؤسس والرئيس التنفيذي', 'role_en': 'Founder & CEO'}),
        _row(2, {'name_ar': 'د. أمل فؤاد', 'name_en': 'Dr. Amal', 'role_ar': 'المديرة الأكاديمية', 'role_en': 'Academic director'}),
        _row(3, {'name_ar': 'هند سالم', 'name_en': 'Hind', 'role_ar': 'العمليات', 'role_en': 'Operations'}),
        _row(4, {'name_ar': 'عبدالرحمن علي', 'name_en': 'Abdulrahman', 'role_ar': 'التقنية', 'role_en': 'Technology'}),
      ],
      'contacts': [
        _row(1, {'type': 'email', 'label_ar': 'البريد', 'label_en': 'Email', 'value': 'hello@nextbrain.site'}),
        _row(2, {'type': 'whatsapp', 'label_ar': 'واتساب', 'label_en': 'WhatsApp', 'value': '+201000000000'}),
        _row(3, {'type': 'address', 'label_ar': 'العنوان', 'label_en': 'Address', 'value': 'القاهرة'}),
      ],
    };

/// GET /api/v1/admin/content/terms (the sections older app versions read).
Map<String, dynamic> a2eOldTerms() => {
      'meta': {'version': '4', 'last_updated_ar': '٣١ يوليو ٢٠٢٦', 'last_updated_en': 'July 31, 2026'},
      'sections': [
        _row(1, {'title_ar': 'قبول الشروط', 'title_en': 'Acceptance of terms', 'body_ar': 'باستخدامك التطبيق توافق على هذه الشروط.', 'body_en': 'Using the app means you accept these terms.', 'icon_name': 'gavel'}),
        _row(2, {'title_ar': 'سياسة الاسترداد', 'title_en': 'Refund policy', 'body_ar': 'الاسترداد خلال ٤٨ ساعة من الدفع.', 'body_en': 'Refunds within 48 hours of payment.', 'icon_name': 'payments'}),
        _row(3, {'title_ar': 'الملكية الفكرية', 'title_en': 'Intellectual property', 'body_ar': 'المحتوى ملك المعلّم والمنصة.', 'body_en': 'The content belongs to the teacher and the platform.', 'icon_name': 'lock'}, active: false),
      ],
    };

Map<String, String> _p(String ar, String en) => {'ar': ar, 'en': en};

Map<String, dynamic> _doc(String version, String date, Map<String, String> title, List<Map<String, String>> points) => {
      'version': version,
      'effective_date': date,
      'title': title,
      'intro': _p('', ''),
      'highlights': points,
      'sections': [
        for (var i = 0; i < 6; i++) {'id': 's$i', 'icon': 'description', 'title': _p('قسم ${i + 1}', 'Section ${i + 1}'), 'body': _p('…', '…')},
      ],
    };

Map<String, dynamic> _old(String version, String from, String until, Map<String, String> title) => {
      'version': version,
      'effective_date': from,
      'until': until,
      'title': title,
      'sections': [
        {'title': _p('قبول الشروط', 'Acceptance'), 'body': _p('باستخدامك التطبيق توافق على هذه الشروط.', 'Using the app means you accept these terms.')},
      ],
    };

/// GET /api/v1/admin/legal/{privacy|terms}, with the draft and the history the server does not keep yet.
Map<String, dynamic> a2eLegal(String doc) => doc == 'privacy'
    ? {
        'customized': true,
        'affected_users': 20581,
        'draft': _doc('4', '2026-12-01', _p('سياسة الخصوصية', 'Privacy policy'), const []),
        'history': [_old('2', '2026-02-01', '2026-08-31', _p('سياسة الخصوصية', 'Privacy policy'))],
        'current': _doc('3', '2026-09-01', _p('سياسة الخصوصية', 'Privacy policy'), [
          _p('نجمع ما نحتاجه لتشغيل الدورات فقط', 'We collect only what running the courses needs'),
          _p('لا نبيع بياناتك لأي جهة', 'We never sell your data'),
          _p('يمكنك طلب حذف حسابك في أي وقت', 'You can ask to delete your account at any time'),
        ]),
      }
    : {
        'customized': false,
        'draft': null,
        'history': [
          _old('4', '2026-01-01', '2026-07-31', _p('الشروط والأحكام', 'Terms of service')),
          _old('3', '2025-06-01', '2025-12-31', _p('الشروط والأحكام', 'Terms of service')),
        ],
        'current': _doc('5', '2026-08-01', _p('الشروط والأحكام', 'Terms of service'), [
          _p('الاشتراك شخصي ولا يُشارك', 'A subscription is personal'),
          _p('الاسترداد خلال ٤٨ ساعة من الدفع', 'Refunds within 48 hours of payment'),
          _p('المحتوى ملك المعلّم والمنصة', 'The content belongs to the teacher and the platform'),
        ]),
      };

/// Every route the site pages read.
Map<String, FakeHandler> a2eSiteRoutes({int reviews = 3}) => {
      'GET /api/v1/admin/landing': (_) => a2eLanding(reviews: reviews),
      'GET /api/v1/public/landing/stats': (_) => {'students': 20581, 'teachers': 612, 'courses': 1840, 'rating': 4.8},
      'GET /api/v1/admin/themes': (_) => a2eThemes(),
      'GET /api/v1/admin/content/about': (_) => a2eAbout(),
      'GET /api/v1/admin/content/terms': (_) => a2eOldTerms(),
      'GET /api/v1/admin/legal/privacy': (_) => a2eLegal('privacy'),
      'GET /api/v1/admin/legal/terms': (_) => a2eLegal('terms'),
    };
