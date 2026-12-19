// The four learning sections (Games, daily learning, Quran, Arabic grammar) opened as pushed pages: the way a teacher
// reaches them, since the teacher's shell has no such tabs. The screens are the students' own (no second copy); only
// the frame differs: a Back button instead of the shell's tools (`learningPushed`). Light on purpose: the heavy pages
// come only through the deferred factories.
import 'package:flutter/material.dart';
import 'package:flutter_education_app/config/app_config.dart';
import 'package:flutter_education_app/core/routing/deferred_screens.dart';

enum LearningSection { games, daily, quran, nahw }

/// The kill switch of a section (the same `student_tab_*` keys for students and teachers).
String learningSectionKey(LearningSection s) => switch (s) {
      LearningSection.games => 'student_tab_games',
      LearningSection.daily => 'student_tab_self_learning',
      LearningSection.quran => 'student_tab_quran',
      LearningSection.nahw => 'student_tab_nahw',
    };

bool learningSectionOff(LearningSection s) => AppConfig.disableList.contains(learningSectionKey(s));

/// The section for a student-tab id (`games`, `quran`, `nahw`) or null.
LearningSection? learningSectionOfTab(String? tab) => switch (tab) {
      'games' => LearningSection.games,
      'quran' => LearningSection.quran,
      'nahw' => LearningSection.nahw,
      _ => null,
    };

/// True under a section pushed as its own page: the screen draws a Back button and no shell tools.
class LearningPushed extends InheritedWidget {
  const LearningPushed({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LearningPushed>() != null;

  @override
  bool updateShouldNotify(LearningPushed oldWidget) => false;
}

/// The section's page inside the pushed frame.
class LearningSectionPage extends StatelessWidget {
  const LearningSectionPage(this.section, {super.key});

  final LearningSection section;

  @override
  Widget build(BuildContext context) => LearningPushed(
        child: switch (section) {
          LearningSection.games => deferredGamesTab(),
          LearningSection.daily => deferredSelfLearningPage(),
          LearningSection.quran => deferredQuranTab(),
          LearningSection.nahw => deferredNahwTab(),
        },
      );
}

String learningSectionRoute(LearningSection s) => switch (s) {
      LearningSection.games => '/games',
      LearningSection.daily => '/learn/daily',
      LearningSection.quran => '/quran',
      LearningSection.nahw => '/nahw',
    };

/// The pushed page of a section (for a caller that holds a navigator, not a context).
Route<void> learningSectionPageRoute(LearningSection section) => MaterialPageRoute<void>(
      settings: RouteSettings(name: learningSectionRoute(section)),
      builder: (_) => LearningSectionPage(section),
    );

/// Opens a section as a pushed page. A switched-off section opens nothing.
Future<void> openLearningSection(BuildContext context, LearningSection section) async {
  if (learningSectionOff(section)) return;
  await Navigator.of(context).push<void>(learningSectionPageRoute(section));
}
