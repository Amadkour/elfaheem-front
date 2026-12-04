// The v7 student Quran and Nahw tabs (Stu2Quran, Stu2Nahw) on a phone and a wide window, ar / en, text 1.3: the
// hero with the play-and-learn switch, the memorization card, the daily lessons cards, the filter chips, the teacher
// cards, the levels with their lesson tiles and the guest state.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/features/nahw/nahw_models.dart';
import 'package:flutter_education_app/features/nahw/nahw_tab.dart';
import 'package:flutter_education_app/features/quran/quran_models.dart';
import 'package:flutter_education_app/features/quran/quran_tab.dart';
import 'package:flutter_education_app/features/self_learning/sl_daily_cards.dart';
import 'package:flutter_education_app/features/self_learning/sl_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'layout_harness.dart';

const _tabs = ['games', 'quran', 'nahw', 'store'];

final _daily = SlState.from({
  'available': true,
  'enabled': true,
  'progress': {
    'streak_days': 128,
    'per_subject': {
      'quran': {'learned': 1200, 'due': 300, 'lessons': 4000},
      'tajweed': {'learned': 13, 'due': 0, 'lessons': 29},
      'fiqh': {'learned': 5, 'due': 1},
      'nahw': {'learned': 18, 'due': 4, 'lessons': 30},
    },
  },
});

QuranTeacher _teacher(int id, {bool? genderOk, bool courses = true}) => QuranTeacher.fromJson({
      'user_id': id,
      'name': 'Sheikh Abdullah ibn Mohammed ibn Abdulrahman Al-Qahtani the reciter of the ten readings',
      'gender': 'm',
      'ijazah': 'إجازة برواية حفص عن عاصم بالسند المتصل، وإجازة في الشاطبية والجزرية',
      'goals': ['memorization', 'tajweed', 'revision'],
      'session_types': ['individual', 'group'],
      'verified': true,
      'courses': courses
          ? [
              {'id': id * 10, 'name_ar': 'حلقة', 'name_en': 'Circle', 'fees': 123456.5, 'currency': 'EGP'},
            ]
          : [],
      'gender_ok': genderOk,
    });

List<NahwLevel> _levels() => [
      NahwLevel.from({
        'id': 1,
        'title_ar': 'المستوى المبتدئ في قواعد اللغة العربية للمرحلة الثانوية',
        'title_en': 'The beginner level of Arabic grammar for secondary school',
        'total': 120,
        'completed': 99,
        'lessons': [
          for (var i = 1; i <= 5; i++)
            {
              'id': 10 + i,
              'title_ar': 'الجملة الاسمية والجملة الفعلية وأحكام المبتدأ والخبر',
              'title_en': 'The nominal and the verbal sentence and the rules of subject and predicate',
              'exercise_count': i * 7,
              if (i < 3) 'progress': {'best_score': 9, 'max_score': 10, 'attempts': 2, 'completed': i < 2},
            },
        ],
      }),
    ];

void main() {
  testWidgets('quran tab view', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => QuranBrowseView(
        filters: const QuranFilters(gender: 'm', goal: 'tajweed'),
        onFilters: (_) {},
        items: [_teacher(1), _teacher(2, genderOk: false), _teacher(3, courses: false), _teacher(4)],
        total: 4,
        genderMatching: 'same',
        onProgress: () {},
        daily: _daily,
        onDaily: () {},
        learnTabs: _tabs,
        onLearnTab: (_) {},
      ),
    );
  });

  testWidgets('daily cards: on, invitation', (tester) async {
    for (final s in [_daily, SlState.from({'enabled': false})]) {
      await expectNoLayoutErrors(
        tester,
        () => ListView(children: [
          SlDailyLessonsCard(state: s, subjects: const ['quran', 'tajweed', 'fiqh'], onOpen: () {}),
          SlNahwTodayCard(state: s, onOpen: () {}),
        ]),
      );
    }
  });

  testWidgets('nahw tab view and guest', (tester) async {
    await expectNoLayoutErrors(
      tester,
      () => NahwLevelsView(
        levels: _levels(),
        onOpen: (_) {},
        hero: true,
        mine: false,
        onMine: (_) {},
        daily: _daily,
        onDaily: () {},
        learnTabs: _tabs,
        onLearnTab: (_) {},
      ),
    );
    await expectNoLayoutErrors(tester, () => NahwLevelsView(levels: _levels()));
    await expectNoLayoutErrors(
      tester,
      () => NahwGuestView(onSignIn: () {}, onRegister: () {}, learnTabs: _tabs, onLearnTab: (_) {}),
    );
  });
}
