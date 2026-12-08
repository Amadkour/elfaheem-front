// Review renders of the student's Quran and Nahw tabs (Stu2Quran, Stu2Nahw) with the CAST demo data (Faisal,
// الثاني ثانوي), 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/125_* … 143_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/quran_nahw_golden_test.dart --update-goldens [--plain-name quran]
@Tags(['visual'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart' show NahwLessonHero;
import 'package:flutter_education_app/features/quran/quran_teacher_page.dart' show QuranTeacherView;
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_path_views.dart';
import 'package:flutter_education_app/features/nahw/nahw_tab.dart';
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_progress.dart';
import 'package:flutter_education_app/features/quran/quran_record_sheet.dart';
import 'package:flutter_education_app/features/quran/quran_tab.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';
import 'nahw_lesson_golden_test.dart' show demoNahwLesson;

late StorageService _storage;

bool get _ar => AppConfig.lang == 'ar';

String _ago(int days) => DateTime.now().toUtc().subtract(Duration(days: days, hours: 1)).toIso8601String();

const _tabs = ['games', 'quran', 'nahw', 'store'];

SlState demoSlState() => SlState.from({
      'available': true,
      'enabled': true,
      'subjects': ['quran', 'tajweed', 'fiqh', 'nahw'],
      'progress': {
        'learned': 48,
        'due': 10,
        'streak_days': 5,
        'per_subject': {
          'quran': {'learned': 12, 'due': 3, 'lessons': 40},
          'tajweed': {'learned': 13, 'due': 2, 'lessons': 29},
          'fiqh': {'learned': 5, 'due': 1, 'lessons': 28},
          'nahw': {'learned': 18, 'due': 4, 'lessons': 30},
        },
      },
    });

List<QuranTeacher> demoQuranTeachers() {
  QuranTeacher one(int id, String ar, String en, String ijAr, String ijEn, List<String> goals, List<String> types, double? fee,
          {bool verified = true}) =>
      QuranTeacher.fromJson({
        'user_id': id,
        'name': _ar ? ar : en,
        'gender': 'm',
        'bio': '',
        'ijazah': _ar ? ijAr : ijEn,
        'goals': goals,
        'session_types': types,
        'verified': verified,
        'courses': fee == null
            ? []
            : [
                {'id': id * 10, 'name_ar': 'حلقة', 'name_en': 'Circle', 'fees': fee, 'currency': 'EGP', 'delivery_mode': 'online'},
              ],
        'gender_ok': true,
      });
  return [
    one(1, 'الشيخ فهد الدوسري', 'Sheikh Fahd Al-Dosari', 'إجازة حفص عن عاصم', 'Ijazah in Hafs from Asim', ['memorization', 'tajweed'],
        ['individual'], 220),
    one(2, 'الشيخ ماجد الغامدي', 'Sheikh Majed Al-Ghamdi', 'مجاز في رواية حفص', 'Licensed in the Hafs reading', ['revision'], ['group'], 150),
    one(3, 'الشيخ خالد الزهراني', 'Sheikh Khalid Al-Zahrani', 'حافظ ومعلم حلقات', 'Hafiz and circle teacher', ['memorization'],
        ['group'], 180),
    one(4, 'الشيخ عبدالله الجهني', 'Sheikh Abdullah Al-Juhani', 'إجازة شعبة عن عاصم', "Ijazah in Shu'bah from Asim", ['tajweed'],
        ['individual'], 260),
    one(5, 'الشيخ سعد القرني', 'Sheikh Saad Al-Qarni', 'إجازة بالقراءات العشر', 'Ijazah in the ten readings', ['tajweed', 'revision'],
        ['individual'], 340),
    one(6, 'الشيخ نايف العتيبي', 'Sheikh Nayef Al-Otaibi', 'إجازة حفص عن عاصم', 'Ijazah in Hafs from Asim', ['memorization'], ['group'],
        null),
  ];
}

List<NahwLevel> demoNahwLevels() {
  Map<String, dynamic> lesson(int id, String ar, String en, int? best, {bool done = false}) => {
        'id': id,
        'level_id': id ~/ 10,
        'title_ar': ar,
        'title_en': en,
        'exercise_count': 4,
        if (best != null) 'progress': {'lesson_id': id, 'best_score': best, 'max_score': 100, 'attempts': 1, 'completed': done},
      };
  return [
    for (final l in [
      {
        'id': 1,
        'key': 'beginner',
        'title_ar': 'المبتدئ',
        'title_en': 'Beginner',
        'total': 6,
        'completed': 3,
        'lessons': [
          lesson(11, 'الكلمة وأقسامها', 'The word and its kinds', 100, done: true),
          lesson(12, 'الجملة الاسمية', 'The nominal sentence', 90, done: true),
          lesson(13, 'الجملة الفعلية', 'The verbal sentence', 80, done: true),
          lesson(14, 'الفاعل', 'The subject', null),
          lesson(15, 'المفعول به', 'The object', null),
          lesson(16, 'المبتدأ والخبر', 'Subject and predicate', null),
        ],
      },
      {
        'id': 2,
        'key': 'intermediate',
        'title_ar': 'المتوسط',
        'title_en': 'Intermediate',
        'total': 4,
        'completed': 0,
        'lessons': [
          lesson(21, 'كان وأخواتها', 'Kana and its sisters', null),
          lesson(22, 'إنّ وأخواتها', 'Inna and its sisters', null),
          lesson(23, 'الأفعال الخمسة', 'The five verbs', null),
          lesson(24, 'الأسماء الخمسة', 'The five nouns', null),
        ],
      },
    ])
      NahwLevel.from(l),
  ];
}

QuranMeta demoQuranMeta() => QuranMeta.fromJson(jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()));

// Faisal: juz 29 and 30 whole, juz 28 from at-Tahrim back to al-Jumu'ah, al-Fatiha and the start of al-Baqarah
QuranProgress demoQuranProgress(QuranMeta meta) => QuranProgress.fromJson({
      'surahs': [
        {'surah': 1, 'memorized_ayahs': 7, 'total_ayahs': 7},
        {'surah': 2, 'memorized_ayahs': 12, 'total_ayahs': 286},
        {'surah': 62, 'memorized_ayahs': 6, 'total_ayahs': 11},
        for (final (n, a) in [(63, 11), (64, 18), (65, 12), (66, 12)]) {'surah': n, 'memorized_ayahs': a, 'total_ayahs': a},
        for (final s in meta.surahs)
          if (s.number >= 67) {'surah': s.number, 'memorized_ayahs': s.ayahs, 'total_ayahs': s.ayahs},
      ],
      'juz': [for (var j = 1; j <= 30; j++) {'juz': j, 'percent': j >= 29 ? 100.0 : (j == 28 ? 52.0 : (j == 1 ? 6.0 : 0.0))}],
      'recent': [
        {'id': 1, 'surah': 66, 'from_ayah': 1, 'to_ayah': 12, 'kind': 'memorization', 'grade': 5, 'note': 'انتبه للمدود', 'recorded_at': _ago(0)},
        {'id': 2, 'surah': 65, 'from_ayah': 1, 'to_ayah': 12, 'kind': 'revision', 'grade': 4, 'recorded_at': _ago(1)},
      ],
      'memorized_total': 1104,
      'total_ayahs': 6236,
    });

Widget _quran({bool empty = false}) => SdArea(
      area: AppArea.quran,
      child: QuranBrowseView(
        filters: QuranFilters.empty,
        onFilters: (_) {},
        items: empty ? const [] : demoQuranTeachers(),
        total: empty ? 0 : 6,
        onOpen: (_) {},
        onProgress: () {},
        progress: demoQuranProgress(demoQuranMeta()),
        daily: demoSlState(),
        onDaily: () {},
        learnTabs: _tabs,
        onLearnTab: (_) {},
      ),
    );

Widget _nahw({bool guest = false}) => SdArea(
      area: AppArea.nahw,
      child: guest
          ? NahwGuestView(learnTabs: _tabs, onLearnTab: (_) {}, onSignIn: () {}, onRegister: () {})
          : NahwLevelsView(
              levels: demoNahwLevels(),
              onOpen: (_) {},
              hero: true,
              mine: true,
              onMine: (_) {},
              daily: demoSlState(),
              onDaily: () {},
              learnTabs: _tabs,
              onLearnTab: (_) {},
            ),
    );

void main() {
  setUpAll(() async => _storage = await kitGoldenSetUp());

  testWidgets('quran', (tester) async {
    await kitRender(tester, 'sa_quran', _quran, storage: _storage, modes: const [false]);
  });

  testWidgets('quran empty', (tester) async {
    await kitRender(tester, 'sa_quran_empty', () => _quran(empty: true), storage: _storage, langs: const ['ar'], modes: const [false]);
  });

  testWidgets('nahw', (tester) async {
    await kitRender(tester, 'sa_nahw', _nahw, storage: _storage, modes: const [false]);
  });

  for (final (name, score) in [('high', 4), ('mid', 3), ('low', 1)]) {
    testWidgets('nahw result $name', (tester) async {
      await kitRender(
        tester,
        'sa_nahw_result_$name',
        () => SdArea(
          area: AppArea.nahw,
          child: NahwStageResultView(
            hero: NahwLessonHero(
                lesson: demoNahwLesson(), current: 'test', kicker: _ar ? 'المستوى المبتدئ، الدرس ٤' : 'Beginner level, lesson 4'),
            stage: 'test',
            exercises: const [],
            results: const [],
            responses: const {},
            score: score,
            max: 4,
            onReplay: () {},
            onNext: score >= 3 ? () {} : null,
            nextLabel: _ar ? 'تم، أنهيت الدرس' : 'Done: lesson finished',
            onDone: () {},
          ),
        ),
        storage: _storage,
        sizes: [const Size(390, 844), if (name == 'high') const Size(1360, 900)],
        langs: const ['ar'],
        modes: const [false],
      );
    });
  }

  testWidgets('quran teacher', (tester) async {
    await kitRender(
      tester,
      'sa_quran_teacher',
      () => SdArea(
        area: AppArea.quran,
        child: QuranTeacherView(
          onBook: (_) {},
          teacher: QuranTeacher.fromJson({
            'user_id': 1,
            'name': 'الشيخ فهد الدوسري',
            'gender': 'm',
            'bio': 'حافظ للقرآن منذ خمس عشرة سنة، ودرّس في حلقات المسجد. يبدأ مع كل طالب بخطة مراجعة واضحة.',
            'ijazah': 'إجازة حفص عن عاصم',
            'riwaya': 'حفص عن عاصم',
            'goals': ['memorization', 'tajweed', 'revision'],
            'session_types': ['individual'],
            'verified': true,
            'courses': [
              {'id': 10, 'name_ar': 'حفظ جزء عمّ للمبتدئين', 'name_en': 'Juz Amma', 'fees': 220, 'currency': 'EGP', 'delivery_mode': 'online'},
              {'id': 11, 'name_ar': 'تثبيت الحفظ والمراجعة', 'name_en': 'Revision', 'fees': 260, 'currency': 'EGP', 'delivery_mode': 'in_person'},
              {'id': 12, 'name_ar': 'الإجازة برواية حفص', 'name_en': 'Ijazah', 'fees': 600, 'currency': 'EGP', 'delivery_mode': 'both'},
            ],
          }),
        ),
      ),
      storage: _storage,
      langs: const ['ar'],
      modes: const [false],
    );
  });

  testWidgets('quran memo', (tester) async {
    final meta = QuranMeta.fromJson(jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()));
    // Faisal: juz 29 and 30 whole, juz 28 from at-Tahrim back to al-Jumu'ah, al-Fatiha and the start of al-Baqarah
    final progress = QuranProgress.fromJson({
      'surahs': [
        {'surah': 1, 'memorized_ayahs': 7, 'total_ayahs': 7},
        {'surah': 2, 'memorized_ayahs': 12, 'total_ayahs': 286},
        {'surah': 62, 'memorized_ayahs': 6, 'total_ayahs': 11},
        for (final (n, a) in [(63, 11), (64, 18), (65, 12), (66, 12)]) {'surah': n, 'memorized_ayahs': a, 'total_ayahs': a},
        for (final s in meta.surahs)
          if (s.number >= 67) {'surah': s.number, 'memorized_ayahs': s.ayahs, 'total_ayahs': s.ayahs},
      ],
      'juz': [for (var j = 1; j <= 30; j++) {'juz': j, 'percent': j >= 29 ? 100.0 : (j == 28 ? 52.0 : (j == 1 ? 6.0 : 0.0))}],
      'recent': [
        {'id': 1, 'surah': 66, 'from_ayah': 1, 'to_ayah': 12, 'kind': 'memorization', 'grade': 5, 'note': 'انتبه للمدود', 'recorded_at': _ago(0)},
        {'id': 2, 'surah': 65, 'from_ayah': 1, 'to_ayah': 12, 'kind': 'revision', 'grade': 4, 'recorded_at': _ago(1)},
      ],
      'memorized_total': 1104,
      'total_ayahs': 6236,
    });
    await kitRender(
      tester,
      'sa_quran_memo',
      () => SdArea(area: AppArea.quran, child: QuranProgressView(
              meta: meta,
              progress: progress,
              onRecord: () {},
              waiting: [
                for (final (s, a, b) in [(64, 10, 18), (63, 9, 11)])
                  QuranEntry.fromJson({'surah': s, 'from_ayah': a, 'to_ayah': b, 'kind': 'memorization', 'recorded_at': _ago(0)}),
              ])),
      storage: _storage,
      langs: const ['ar'],
      modes: const [false],
    );
  });

  testWidgets('nahw guest', (tester) async {
    await kitRender(tester, 'sa_nahw_guest', () => _nahw(guest: true), storage: _storage, langs: const ['ar'], modes: const [false]);
  });

  testWidgets('quran log sheet', (tester) async {
    final meta = QuranMeta.fromJson(jsonDecode(File('test/fixtures/quran_meta.json').readAsStringSync()));
    await kitRender(
      tester,
      'sa_quran_log',
      () => SdArea(
        area: AppArea.quran,
        child: SingleChildScrollView(
          child: AppSheetContent(
            title: _ar ? 'سجّل ما حفظت' : 'Log what I memorized',
            icon: Icons.edit_note_rounded,
            children: [QuranRecordForm(meta: meta, selfLog: true, initialSurah: 62, onSubmit: (_) async => null)],
          ),
        ),
      ),
      storage: _storage,
      sizes: const [Size(390, 844)],
      modes: const [false],
    );
  });
}
