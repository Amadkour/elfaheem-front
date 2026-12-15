// The fake server of the content manager (U7): banks, history, reported questions, hub switches, the package queue. Shapes
// as in ../back/docs/hubs/api_content.md, api_reports.md, api_packages.md. Ayat and hadith come from
// test/fixtures/hubs/u7_texts.json, which a script copied from the back's verified data: none is typed here.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_education_app/config/app_config.dart';

import '../ui/teachers_models_test.dart' show packageJson;
import 'fake_api.dart';

typedef J = Map<String, dynamic>;

final J _texts = jsonDecode(File('test/fixtures/hubs/u7_texts.json').readAsStringSync()) as J;

void u7Strings() => translation.addAll(jsonDecode(File('docs/hubs/strings/new_u7.json').readAsStringSync()) as J);

String _ago(Duration d) => DateTime.now().toUtc().subtract(d).toIso8601String().split('.').first;

J u7Ayah({int id = 12, String status = 'approved', String? note}) => {
      'id': id,
      'kind': 'ayah',
      'status': status,
      'note': note,
      'source_ref': 'Quran 94:5-6',
      'surah': 94,
      'ayah_from': 5,
      'ayah_to': 6,
      'resolved': true,
      'ayah': {
        'surah': 94,
        'surah_name_ar': 'الشرح',
        'surah_name_en': 'Ash-Sharh',
        'ayah_from': 5,
        'ayah_to': 6,
        'ref': '94:5-6',
        'ayat': [
          for (final n in [5, 6]) {'ayah': n, 'text': (_texts['quran'] as Map)['94:$n']},
        ],
        'attribution': {'text': 'Tanzil.net', 'url': 'https://tanzil.net', 'version': '1.1'},
      },
      'hadith': null,
    };

J u7Hadith({int id = 13, String status = 'pending_review'}) => {
      'id': id,
      'kind': 'hadith',
      'status': status,
      'note': 'تذكير بحسن التعامل مع الزملاء.',
      'source_ref': 'Sahih al-Bukhari 13',
      'collection': 'bukhari',
      'number': '13',
      'resolved': true,
      'ayah': null,
      'hadith': {
        'id': 13,
        'collection': 'bukhari',
        'collection_ar': 'صحيح البخاري',
        'collection_en': 'Sahih al-Bukhari',
        'number': '13',
        'grade': '',
        'text': (_texts['bukhari'] as Map)['13'],
      },
    };

List<J> u7Reminders() => [u7Hadith(), u7Ayah(note: 'لوقت الاختبارات.'), {...u7Ayah(id: 14, status: 'draft'), 'ayah_to': 5}];

List<J> u7Notes() => [
      {
        'id': 31, 'kind': 'tajweed', 'scope': 'surah', 'ref_no': 94, 'ayah_from': 5, 'ayah_to': 6, 'lang': 'ar', //
        'title': 'ملاحظة تجويد على الآيتين', 'body': 'نص ملاحظة التجويد كما كتبه المحرر، ويراجعه مختص قبل أن يظهر للطلاب.',
        'source_ref': 'كتاب التجويد المعتمد، ص 14', 'sort': 0, 'status': 'pending_review',
      },
      {
        'id': 32, 'kind': 'info', 'scope': 'page', 'ref_no': 596, 'ayah_from': null, 'ayah_to': null, 'lang': 'ar', //
        'title': 'معلومة عن الصفحة', 'body': 'نص المعلومة.', 'source_ref': 'مصحف المدينة', 'sort': 1, 'status': 'approved',
      },
    ];

List<J> u7Rules() => [
      {'id': 1, 'key': 'parts_of_speech', 'title_ar': 'أقسام الكلمة', 'title_en': 'Parts of speech', 'band': 'primary', 'level': 1, //
        'summary': 'الكلمة اسم وفعل وحرف.', 'sort': 0, 'active': true, 'lessons': 2, 'items': 48},
      {'id': 2, 'key': 'fail', 'title_ar': 'الفاعل', 'title_en': 'The doer (subject of a verb)', 'band': null, 'level': 2, //
        'summary': null, 'sort': 1, 'active': false, 'lessons': 1, 'items': 31},
    ];

J u7Lesson() => {
      'id': 7, 'level_id': 1, 'key': 'l7', 'title_ar': 'أقسام الكلمة', 'title_en': 'Parts of speech', 'rule_key': 'parts_of_speech', //
      'body_ar': 'الكلمة في العربية ثلاثة أقسام: اسم، وفعل، وحرف.',
      'examples': [
        {'text': 'ذهبَ الطالب إلى المدرسة', 'note': 'فعل ثم اسم ثم حرف ثم اسم'},
        {'surah': 94, 'ayah': 5, 'word_index': 1, 'role': 'harf', 'source_ref': 'Quran 94:5', 'status': 'approved'},
      ],
      'mistakes': [
        {'wrong': 'نجح الطالبَ', 'right': 'نجح الطالبُ', 'why': 'الفاعل مرفوع.'},
      ],
      'sort': 0, 'active': true, 'level_title_ar': 'المستوى الأول', 'level_title_en': 'Level one', 'exercises': 5,
    };

J u7Exercise() => {
      'id': 2, 'lesson_id': 7, 'kind': 'choose', 'prompt': 'أيّ الكلمات الآتية فعل؟', //
      'data': {'prompt_en': 'Which word is a verb?', 'options': ['قلم', 'جلسَ', 'إلى', 'بيت']},
      'answer': {'index': 1}, 'explanation': 'جلسَ فعل ماضٍ.', 'stage': 'practice', 'difficulty': 2, 'sort': 1, 'active': true,
      'lesson_title_ar': 'أقسام الكلمة', 'lesson_title_en': 'Parts of speech', 'level_id': 1, 'rule_key': 'parts_of_speech',
    };

J u7Page(List<J> items) => {'items': items, 'total': items.length, 'has_more': false};

J u7Revision(int id, String action, J changes, {String table = 'reminders', bool revertible = true, String? note, int hours = 2}) => {
      'id': id, 'table': table, 'row_id': '12', 'rev': 3, 'action': action, 'at': _ago(Duration(hours: hours)), 'note': note, //
      'actor': {'id': 2, 'name': 'سارة المحمدي'}, 'revertible': revertible, 'changes': changes,
    };

List<J> u7Revisions() => [
      u7Revision(91, 'update', {
        'note': {'before': 'لوقت الاختبارات.', 'after': 'لوقت الاختبارات والمراجعة.'},
        'status': {'before': 'draft', 'after': 'approved'},
      }),
      u7Revision(90, 'create', {'title_ar': {'before': null, 'after': 'الفاعل'}}, table: 'nahw_rules', hours: 26),
      u7Revision(89, 'review', {'status': {'before': 'pending_review', 'after': 'rejected'}}, note: 'المصدر غير مكتمل.', revertible: false, hours: 49),
      u7Revision(88, 'delete', {'active': {'before': true, 'after': false}}, table: 'nahw_exercises', hours: 72),
    ];

J _gameItem(int id, String lang, String prompt, List<String> options) => {
      'id': id, 'type': 'mcq', 'lang': lang, 'subject_id': 3, 'prompt': {lang: prompt}, 'status': 'approved', //
      'body': {'options': [for (final o in options) {'text': o}], 'answer': 1},
    };

J u7Report({int id = 41, bool detail = false, String? decision}) => {
      'id': id, 'source': 'game_item', 'ref': '812', 'refs': ['812', '813'], 'status': decision == null ? 'waiting' : 'decided', //
      'reports': 6, 'viewers': 11, 'share': 54.5, 'reasons': {'wrong_answer': 3, 'unclear': 2, 'typo': 1},
      'last_report_at': _ago(const Duration(hours: 3)), 'alerted_at': _ago(const Duration(hours: 3)),
      'decision': decision, 'reviewed_at': decision == null ? null : _ago(Duration.zero),
      'reviewed_by': decision == null ? null : {'id': 2, 'name': 'سارة المحمدي'},
      'question': {
        'editable': true, 'deleted': false, 'subject': {'id': 3, 'key': 'math', 'name_ar': 'الرياضيات', 'name_en': 'Math'}, //
        'items': [
          _gameItem(812, 'ar', 'كم يساوي ٧ × ٨؟', ['٥٤', '٥٨', '٥٦', '٦٤']),
          _gameItem(813, 'en', 'What is 7 × 8?', ['54', '58', '56', '64']),
        ],
      },
      if (detail)
        'notes': [
          {'reason': 'wrong_answer', 'note': 'الإجابة الصحيحة هي ٥٦', 'at': '2026-12-07'},
          {'reason': 'unclear', 'note': 'لم أفهم المطلوب من السؤال', 'at': '2026-12-06'},
        ],
    };

List<J> u7Reports() => [
      u7Report(),
      {
        ...u7Report(id: 42), 'source': 'nahw_exercise', 'ref': '2', 'refs': ['2'], 'reports': 4, 'viewers': 12, 'share': 33.3, //
        'reasons': {'unclear': 4},
        'question': {'editable': true, 'deleted': false, 'exercise': u7Exercise(), 'lesson': {'id': 7, 'title_ar': 'أقسام الكلمة', 'title_en': 'Parts of speech', 'level_id': 1}},
      },
      {
        ...u7Report(id: 43), 'source': 'quran_test', 'ref': 'x', 'refs': ['x'], 'reports': 3, 'viewers': 9, 'share': 33.3, //
        'reasons': {'not_my_level': 3},
        'question': {
          'editable': false, 'kind': 'next_ayah', 'surah': 94, 'ayah': 5, 'surah_name_ar': 'الشرح', 'surah_name_en': 'Ash-Sharh', //
          'ayat': [{'surah': 94, 'ayah': 5, 'text': (_texts['quran'] as Map)['94:5']}],
          'attribution': {'text': 'Tanzil.net', 'url': 'https://tanzil.net'},
        },
      },
    ];

J u7Hubs({Map<String, bool> off = const {}}) {
  J s(String key, String ar, String en, {bool main = false, bool partial = false}) => {
        'key': key, 'title_ar': ar, 'title_en': en, 'main': main, 'on': !(partial || off[key] == false), 'partial': partial, //
        'platforms_off': partial ? ['ios'] : <String>[],
      };
  J g(String key, String ar, String en, List<J> sw) => {'key': key, 'title_ar': ar, 'title_en': en, 'on': sw.first['on'], 'switches': sw};
  return {
    'hubs': [
      g('games', 'الألعاب', 'Games', [
        s('student_tab_games', 'مركز الألعاب كاملًا', 'The whole games hub', main: true),
        s('games.daily', 'التحدي اليومي', 'Daily challenge'),
        s('games.powerups', 'أدوات المساعدة', 'Power-ups', partial: true),
      ]),
      g('quran', 'القرآن الكريم', 'Quran', [
        s('student_tab_quran', 'مركز القرآن كاملًا', 'The whole Quran hub', main: true),
        s('quran.reminders', 'التذكير اليومي', 'Daily reminder'),
      ]),
      g('nahw', 'النحو', 'Grammar', [s('student_tab_nahw', 'مركز النحو كاملًا', 'The whole grammar hub', main: true)]),
    ],
  };
}

J u7Package({bool changes = true}) => {
      ...packageJson(), 'kind': changes ? 'changes' : 'new', 'review_status': 'pending', 'review_submitted_at': '2026-12-07T10:00:00.123456', //
      if (changes) ...{
        'pending_changes': {'price': 350, 'max_students': 12},
        'live': {'price': 300, 'max_students': 10},
      },
    };

/// Every route of U7's pages. [extra] wins.
Map<String, FakeHandler> u7Routes([Map<String, FakeHandler> extra = const {}]) => {
      'GET /api/v1/admin/content/reminders': (o) {
        final st = o.uri.queryParameters['status'];
        return u7Page([for (final r in u7Reminders()) if (st == null || r['status'] == st) r]);
      },
      'GET /api/v1/admin/content/quran/notes': (_) => u7Page(u7Notes()),
      'GET /api/v1/admin/content/nahw/rules': (_) => u7Page(u7Rules()),
      'GET /api/v1/admin/content/nahw/lessons': (_) => u7Page([u7Lesson()]),
      'GET /api/v1/admin/content/nahw/exercises': (_) => u7Page([u7Exercise()]),
      'GET /api/v1/admin/nahw/levels': (_) => {
            'levels': [
              {'id': 1, 'key': 'l1', 'title_ar': 'المستوى الأول', 'title_en': 'Level one', 'active': true, 'lessons': []},
            ],
          },
      'GET /api/v1/quran/surahs': (_) => {
            'surahs': [
              {'number': 94, 'name_ar': 'الشرح', 'name_en': 'Ash-Sharh', 'ayat': 8, 'revelation': 'meccan', 'juz_from': 30, 'page_from': 596},
            ],
          },
      'POST /api/v1/admin/content/reminders/check': (_) => {'preview': {...u7Ayah(), 'id': null}},
      'GET /api/v1/admin/content/revisions': (_) => {
            ...u7Page(u7Revisions()),
            'tables': ['reminders', 'quran_notes', 'game_items', 'nahw_rules', 'nahw_levels', 'nahw_lessons', 'nahw_exercises', 'hub_switches'],
          },
      'GET /api/v1/admin/content/question-reports': (_) => {
            ...u7Page(u7Reports()),
            'counts': {'waiting': 3, 'open': 5, 'decided': 12},
            'rule': {'min_reports': 3, 'share': 30},
          },
      'GET /api/v1/admin/content/question-reports/41': (_) => u7Report(detail: true),
      'GET /api/v1/admin/content/question-reports/42': (_) => {...u7Reports()[1], 'notes': <J>[]},
      'GET /api/v1/admin/content/question-reports/43': (_) => {...u7Reports()[2], 'notes': <J>[]},
      'GET /api/v1/admin/hubs': (_) => u7Hubs(),
      'GET /api/v1/admin/packages/review': (_) => {...u7Page([u7Package(), {...u7Package(changes: false), 'id': 12}]), 'page': 1, 'review_on': true},
      ...extra,
    };
