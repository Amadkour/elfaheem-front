// Review renders of one nahw lesson (Stu2Nahw screen=lesson: the explanation, an exercise, after Check) with the CAST
// demo data, 390x844 and 1360x900, next to D:/platform/redesign-ref/ref/student/138_* … 140_*. Not a CI suite.
//
//   flutter test test/visual/redesign/sa/nahw_lesson_golden_test.dart --update-goldens [--plain-name explain]
@Tags(['visual'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/config/storage_service.dart';
import 'package:flutter_education_app/core/app_digits.dart';
import 'package:flutter_education_app/design/app_kit.dart';
import 'package:flutter_education_app/features/nahw/nahw_lesson_page.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_path_views.dart' show nahwStepName;
import 'package:flutter_education_app/features/profile/sd_area.dart';
import 'package:flutter_test/flutter_test.dart';

import '../kit_golden_harness.dart';

late StorageService _storage;

NahwLesson demoNahwLesson() => NahwLesson.from({
      'id': 14,
      'level_id': 1,
      'title_ar': 'الفاعل',
      'title_en': 'The subject',
      'body_ar': 'الفاعل اسم مرفوع يأتي بعد الفعل، ويدلّ على من قام بالفعل.\n'
          'مثال: كَتَبَ الطالبُ الدرسَ. اسأل: مَن كتب؟ الجواب هو الفاعل: الطالبُ.\n'
          'علامته الضمة غالبًا.',
      'stage_reached': 1,
      'exercises': [
        {
          'id': 1,
          'kind': 'choose',
          'stage': 'example',
          'prompt': 'من الفاعل في: كتب الطالب الدرس؟',
          'data': {'options': ['كتب', 'الطالب', 'الدرس']},
          'answer': {'index': 1},
          'explanation': 'الطالب هو من كتب.',
        },
        for (var i = 2; i <= 5; i++)
          {
            'id': i,
            'kind': 'choose',
            'stage': 'practice',
            'prompt': 'أين الفاعل في الجملة: يقرأُ المعلمُ القصةَ بصوتٍ عالٍ؟',
            'data': {
              'prompt_en': 'Where is the subject in the sentence?',
              'options': ['يَقْرَأُ', 'المعلمُ', 'القصةَ', 'بصوتٍ عالٍ'],
            },
            'answer': {'index': 1},
            'explanation': 'اسأل: مَن يقرأ؟ المعلمُ، فهو الفاعل.',
          },
        {
          'id': 9,
          'kind': 'choose',
          'stage': 'test',
          'prompt': 'من الفاعل؟',
          'data': {'options': ['أ', 'ب']},
          'answer': {'index': 0},
        },
      ],
    });

Widget _hero(NahwLesson l, String step) =>
    NahwLessonHero(lesson: l, current: step, kicker: appDigits(AppConfig.lang == 'ar' ? 'المستوى المبتدئ، الدرس 4' : 'Beginner level, lesson 4'), onOpen: (_) {});

Widget _explain() {
  final l = demoNahwLesson();
  return SdArea(area: AppArea.nahw, child: NahwReadingView(lesson: l, hero: _hero(l, 'explain'), onStart: () {}));
}

Widget _round({int? pick, bool checked = false}) {
  final l = demoNahwLesson();
  final list = l.stageExercises('practice');
  return SdArea(
    area: AppArea.nahw,
    child: NahwRoundView(
      hero: _hero(l, 'practice'),
      exercise: list[1],
      index: 1,
      total: list.length,
      score: 1,
      label: nahwStepName('practice'),
      response: NahwResponse(choice: pick),
      checked: checked,
      onChanged: (_) {},
      onCheck: () {},
      onNext: () {},
    ),
  );
}

void main() {
  setUpAll(() async => _storage = await kitGoldenSetUp());

  testWidgets('explain', (tester) async {
    await kitRender(tester, 'sa_nahw_lesson_explain', _explain, storage: _storage, modes: const [false]);
  });

  testWidgets('exercise', (tester) async {
    await kitRender(tester, 'sa_nahw_lesson_ex', () => _round(), storage: _storage, modes: const [false]);
  });

  testWidgets('checked wrong', (tester) async {
    await kitRender(tester, 'sa_nahw_lesson_checked', () => _round(pick: 2, checked: true),
        storage: _storage, langs: const ['ar'], modes: const [false]);
  });

  testWidgets('checked right', (tester) async {
    await kitRender(tester, 'sa_nahw_lesson_right', () => _round(pick: 1, checked: true),
        storage: _storage, langs: const ['ar'], sizes: const [Size(390, 844)], modes: const [false]);
  });
}
