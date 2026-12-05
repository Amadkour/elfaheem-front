// Group A2x split l (the last admin content pages: Quran teachers 041, educational games 042, help management 044):
// demo payloads near the reference's numbers (generic names) on top of FakeApi, for the goldens.
library;

import 'package:flutter_education_app/features/admin/help/admin_help_api.dart';
import 'package:flutter_education_app/features/help/help_models.dart';

import '../fake_api.dart';
import 'a1_fakes.dart' show a1Routes;

Map<String, dynamic> _teacher(int id, String name, String status, String gender, String ijazah, List<String> goals,
        {bool verified = false, List<String> sessions = const ['individual'], String? riwaya, int? years}) =>
    {
      'user_id': id,
      'name': name,
      'avatar_url': null,
      'gender': gender,
      'bio': '',
      'ijazah': ijazah,
      'goals': goals,
      'session_types': sessions,
      'country_code': 'EG',
      'verified': verified,
      'courses': const [],
      'status': status,
      'riwaya': riwaya,
      'years_experience': years,
    };

/// GET /api/v1/admin/quran/teachers (every card): two waiting, published and draft ones behind the other tabs.
List<Map<String, dynamic>> a2lQuranTeachers() => [
      _teacher(1, 'أ. سلطان القرني', 'pending', 'm', 'إجازة بالسند المتصل في رواية حفص', ['memorization', 'tajweed', 'revision'], verified: true,
          riwaya: 'حفص عن عاصم', years: 11),
      _teacher(2, 'أ. فاطمة الحارثي', 'pending', 'f', 'إجازة في الجزرية ورواية حفص', ['tajweed', 'memorization'], sessions: ['group'], years: 8),
      _teacher(3, 'أ. يوسف البلوي', 'pending', 'm', 'إجازة في القراءات العشر الصغرى', ['tajweed', 'revision', 'memorization'],
          riwaya: 'القراءات العشر', years: 15),
      for (var i = 0; i < 6; i++)
        _teacher(10 + i, 'أ. معلم ${i + 1}', 'published', i.isEven ? 'm' : 'f', 'إجازة في رواية حفص', ['memorization'], verified: i < 5),
      for (var i = 0; i < 2; i++) _teacher(30 + i, 'أ. مسودة ${i + 1}', 'draft', 'm', '', const []),
    ];

Map<String, FakeHandler> a2lQuranRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/quran/teachers': (o) {
        final status = o.queryParameters['status'];
        final items = [for (final t in a2lQuranTeachers()) if (status == null || t['status'] == status) t];
        return {'items': items, 'total': items.length};
      },
    };

Map<String, dynamic> _game(int id, String engine, String ar, String en, String category, String difficulty, String theme,
        {String status = 'published', Map<String, dynamic> config = const {}, int points = 200, int plays = 0, int today = 0, double? done}) =>
    {
      'id': id,
      'key': 'game-$id',
      'engine': engine,
      'title_ar': ar,
      'title_en': en,
      'category': category,
      'difficulty': difficulty,
      'theme': theme,
      'status': status,
      'sort': id,
      'points_reward': points,
      'config': config,
      'progress': null,
      'plays': plays,
      'plays_today': today,
      'completion_pct': done,
    };

const _quiz = {
  'questions': [
    {'prompt_ar': 'كم يساوي ½ + ¼ ؟', 'prompt_en': 'What is ½ + ¼?', 'options': ['¾', '⅔', '1', '¼'], 'answer': 0},
    {'prompt_ar': 'أي كسر أكبر؟', 'prompt_en': 'Which fraction is larger?', 'options': ['½', '⅓'], 'answer': 0},
    {'prompt_ar': 'كم يساوي ⅓ × 3 ؟', 'prompt_en': 'What is ⅓ × 3?', 'options': ['1', '⅓'], 'answer': 0},
  ],
};

/// GET /api/v1/admin/games: published, hidden and draft games over the app's categories.
List<Map<String, dynamic>> a2lGames() => [
      _game(1, 'quiz', 'تحدي الكسور', 'Fractions challenge', 'general', 'easy', 'sand', config: _quiz, plays: 2410, today: 96, done: 81),
      _game(2, 'match', 'سباق المعادلات', 'Equation race', 'general', 'medium', 'sea', plays: 1820, today: 54, done: 74),
      _game(3, 'memory', 'أصوات الحروف', 'Letter sounds', 'nahw', 'easy', 'garden', plays: 3040, today: 120, done: 88),
      _game(4, 'order', 'ترتيب الآيات', 'Order the verses', 'quran', 'medium', 'night', status: 'hidden'),
      _game(5, 'fill_blank', 'المرفوع والمنصوب', 'Nominative and accusative', 'nahw', 'hard', 'night', plays: 960, today: 12, done: 61),
      _game(6, 'quiz', 'أحكام التجويد', 'Tajweed rules', 'tajweed', 'medium', 'sea', status: 'draft'),
      _game(7, 'word_puzzle', 'كلمات الفقه', 'Fiqh words', 'fiqh', 'easy', 'sand', plays: 410, today: 7, done: 70),
    ];

Map<String, FakeHandler> a2lGamesRoutes() => {
      ...a1Routes(),
      'GET /api/v1/admin/games': (_) {
        final items = a2lGames();
        return {'items': items, 'total': items.length, 'has_more': false};
      },
      'GET /api/v1/admin/games/engines': (_) => {
            'items': [
              for (final e in ['quiz', 'match', 'order', 'memory', 'fill_blank', 'word_puzzle']) {'key': e, 'name_ar': e, 'name_en': e},
            ],
          },
      'GET /api/v1/admin/games/v4/hub': (_) => {
            'plays_today': 12400,
            'players_today': 3100,
            'completion_pct': 74.2,
            'avg_score_pct': 68,
            'pending_review': 3,
            'items_total': 940,
            'levels_published': 12,
            'by_day': const [],
          },
    };

/// The help pages and flows of the reference's list.
class A2lHelpApi extends AdminHelpApi {
  const A2lHelpApi();

  static const _rows = [
    ('admin.students', 'super_admin', 'صفحة الطلاب للمشرف', 'Students (admin)'),
    ('student.schedule', 'student', 'جدولي (الطالب)', 'My schedule (student)'),
    ('student.wallet', 'student', 'محفظتي ونقاطي', ''),
    ('teacher.live', 'teacher', 'الحصة المباشرة', 'The live class'),
    ('parent.link', 'parent', 'ربط ولي الأمر', ''),
    ('teacher.certificates', 'teacher', 'الشهادات', 'Certificates'),
    ('home.student', 'student', 'الرئيسية', 'Home'),
  ];

  @override
  Future<List<HelpPageRow>> pages({String? role}) async => [
        for (final r in _rows)
          if (role == null || r.$2 == role)
            HelpPageRow(pageId: r.$1, role: r.$2, title: HelpText(r.$3, r.$4), needsUpdate: r.$1 == 'student.wallet' || r.$1 == 'home.student'),
      ];

  @override
  Future<List<HelpFlow>> flows({String? role}) async => const [
        HelpFlow(
          key: 'subscribe_course',
          role: 'student',
          title: HelpText('إزاي تشترك في دورة', 'How to enroll in a course'),
          steps: [
            HelpFlowStep(pageId: 'home.student', action: HelpText('افتح الرئيسية', 'Open home'), narration: HelpText('ابدأ من هنا', 'Start here'), durationS: 6),
            HelpFlowStep(pageId: 'student.schedule', action: HelpText('افتح جدولك', 'Open your schedule'), narration: HelpText('شوف حصصك', 'See your classes'), durationS: 5),
          ],
        ),
        HelpFlow(
          key: 'go_live',
          role: 'teacher',
          title: HelpText('ابدأ حصة مباشرة', 'Start a live class'),
          steps: [HelpFlowStep(pageId: 'teacher.live', action: HelpText('اضغط ابدأ', 'Tap start'), narration: HelpText('الحصة بتبدأ', 'The class starts'), durationS: 4)],
        ),
      ];

  @override
  Future<HelpEntry> page(String pageId, String role) async => HelpEntry(
        pageId: pageId,
        role: role,
        title: const HelpText('صفحة الطلاب للمشرف', 'Students (admin)'),
        summary: const HelpText('من هنا تشوف كل الطلاب، تبحث وتفلتر، وتفتح أي طالب عشان تشوف دوراته واشتراكه وأجهزته.',
            'See every student here: search, filter, and open one to see their courses, subscription and devices.'),
        sections: const [
          HelpSection(key: 'toolbar', title: HelpText('شريط الأدوات', 'Toolbar'), body: HelpText.empty, items: [
            HelpItem(label: HelpText('البحث', 'Search'), text: HelpText('بالاسم أو البريد أو الجوال', 'By name, e-mail or phone')),
            HelpItem(label: HelpText('الفلاتر', 'Filters'), text: HelpText('الحالة والاشتراك وآخر دخول', 'Status, subscription and last sign-in')),
          ]),
        ],
      );

  @override
  Future<List<String>> pageIds() async => [for (final r in _rows) r.$1];
}
